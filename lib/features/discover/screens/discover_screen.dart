import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme.dart';
import '../../../shared/models/enrollment.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/status_view.dart';
import '../../auth/session_controller.dart';
import '../../connections/widgets/connections_button.dart';
import '../../service_tier/data/models.dart';
import '../../service_tier/service_tier_providers.dart';
import '../data/models.dart';
import '../discover_providers.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/map/map_view.dart';
import '../widgets/quick_filters.dart';
import '../widgets/student_card.dart';

enum _DiscoverView { list, map }

const _viewPreferenceKey = 'discover_view';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _searchDebounce;

  var _filters = const DiscoverFilters();
  var _view = _DiscoverView.list;
  var _students = <StudentSummary>[];
  var _page = 0;
  var _hasMore = true;
  var _loading = false;
  var _refreshing = false;
  String? _error;

  // Bumped on every reset so responses for old filters are dropped.
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _reload();
    _restoreView();
  }

  Future<void> _restoreView() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_viewPreferenceKey);
      final view = _DiscoverView.values.where((x) => x.name == saved).firstOrNull;

      if (view != null && mounted) setState(() => _view = view);
    } catch (_) {
      // Without saved preferences Discover just opens on the list.
    }
  }

  void _setView(_DiscoverView view) {
    if (view == _view) return;

    setState(() => _view = view);

    SharedPreferences.getInstance().then((prefs) => prefs.setString(_viewPreferenceKey, view.name)).ignore();
  }

  /// From a university on the map to the full list of its students.
  void _seeAllAt(University university) {
    _setView(_DiscoverView.list);
    _setFilters(_filters.copyWith(university: () => university));
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _allUniversities =>
      ref.read(serviceTierProvider).value?.isEnabled(Features.crossUniversityDiscovery) ?? false;

  void _onScroll() {
    if (_scroll.position.extentAfter < 400) _loadMore();
  }

  /// Starts over from page 1. A pull-to-refresh ([keepItems]) leaves the current list on screen
  /// until the new one arrives, so a failed refresh doesn't wipe what the user was looking at.
  Future<void> _reload({bool keepItems = false}) {
    _generation++;
    if (!keepItems) _students = [];
    _refreshing = keepItems && _students.isNotEmpty;
    _page = 0;
    _hasMore = true;
    _loading = false;

    return _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;

    final generation = _generation;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await ref
          .read(discoverRepositoryProvider)
          .discover(_filters, page: _page + 1, allUniversities: _allUniversities);

      if (!mounted || generation != _generation) return;

      setState(() {
        // Page 1 replaces the list (a reload); later pages are appended.
        _students = result.page <= 1 ? result.items : [..._students, ...result.items];
        _page = result.page;
        _hasMore = result.hasMore;
      });
    } catch (e) {
      if (mounted && generation == _generation) {
        final error = ApiException.from(e);

        // The tier changed since it was loaded (e.g. Pro ended); reloading it reloads the list.
        if (error.errorCode == 'ServiceTierLimitReached') ref.invalidate(serviceTierProvider);

        final message = error.message;

        setState(() => _error = message);
        if (_refreshing) showInfoSnack(context, 'Couldn\'t refresh. $message');
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  void _setFilters(DiscoverFilters filters) {
    _filters = filters;
    _reload();
  }

  void _applySearch(String value) {
    _searchDebounce?.cancel();

    // The text hasn't changed since the last search (e.g. submitting after the debounce fired).
    if (value == _filters.search) return;

    _setFilters(_filters.copyWith(search: value));
  }

  void _onSearchChanged(String value) {
    setState(() {}); // Shows or hides the clear button.
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () => _applySearch(value));
  }

  void _clearSearch() {
    _search.clear();
    _applySearch('');
    setState(() {});
  }

  Future<void> _openFilters() async {
    final filters = await showModalBottomSheet<DiscoverFilters>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FilterSheet(
        initial: _filters,
        allUniversities: _allUniversities,
        myUniversity: ref.read(sessionProvider).value?.currentEnrollment?.university,
      ),
    );

    if (filters != null) _setFilters(filters.copyWith(search: _search.text));
  }

  /// Moving between all universities and the user's own plus nearby ones changes which students can show up.
  void _onScopeChanged(bool? previous, bool? next) {
    if ((previous ?? false) == (next ?? false)) return;

    final mine = ref.read(sessionProvider).value?.currentEnrollment?.university;
    final university = _filters.university;

    if (next != true && university != null && university != mine) {
      _filters = _filters.copyWith(university: () => null);
    }

    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider).value?.currentEnrollment;
    final allUniversities = ref.watch(
      serviceTierProvider.select((tier) => tier.value?.isEnabled(Features.crossUniversityDiscovery)),
    );

    ref.listen<bool?>(
      serviceTierProvider.select((tier) => tier.value?.isEnabled(Features.crossUniversityDiscovery)),
      _onScopeChanged,
    );

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Discover', style: theme.textTheme.headlineMedium),
                        const SizedBox(height: 2),
                        Text(
                          allUniversities == true
                              ? 'Students who study what you study, at every university'
                              : 'Students at your university and nearby',
                          style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  SegmentedButton<_DiscoverView>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    segments: const [
                      ButtonSegment(value: _DiscoverView.list, icon: Icon(Icons.view_list_outlined), tooltip: 'List'),
                      ButtonSegment(value: _DiscoverView.map, icon: Icon(Icons.map_outlined), tooltip: 'Map'),
                    ],
                    selected: {_view},
                    onSelectionChanged: (selection) => _setView(selection.single),
                  ),
                  const SizedBox(width: 4),
                  const ConnectionsButton(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search by name',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close),
                              ),
                      ),
                      onChanged: _onSearchChanged,
                      onSubmitted: _applySearch,
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    tooltip: _filters.activeCount == 0 ? 'Filters' : 'Filters, ${_filters.activeCount} active',
                    onPressed: _openFilters,
                    style: IconButton.styleFrom(
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: AppColors.irisDeep,
                      fixedSize: const Size(56, 56),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: Badge(
                      isLabelVisible: _filters.activeCount > 0,
                      label: Text('${_filters.activeCount}'),
                      backgroundColor: AppColors.iris,
                      textColor: Colors.white,
                      child: const Icon(Icons.tune),
                    ),
                  ),
                ],
              ),
            ),
            QuickFilters(
              filters: _filters,
              me: me,
              showUniversity: _view == _DiscoverView.list,
              onChanged: _setFilters,
            ),
            Expanded(
              child: switch (_view) {
                _DiscoverView.list => RefreshIndicator(
                    onRefresh: () => _reload(keepItems: true),
                    child: _buildList(me),
                  ),
                _DiscoverView.map => DiscoverMapView(filters: _filters, onSeeAll: _seeAllAt),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(Enrollment? me) {
    if (_students.isEmpty && _error != null) {
      return ErrorRetryView(
        scrollable: true,
        icon: Icons.cloud_off_rounded,
        title: 'Couldn\'t load students',
        message: _error!,
        onRetry: _reload,
      );
    }

    if (_students.isEmpty && !_loading && !_hasMore) {
      final searching = _filters.search.isNotEmpty;
      final filtering = _filters.activeCount > 0;

      if (!searching && !filtering) {
        return StatusView(
          scrollable: true,
          icon: Icons.groups_2_outlined,
          title: 'No students yet',
          message: _allUniversities
              ? 'Nobody else has finished setting up their profile. Check back soon, or pull down to refresh.'
              : 'Nobody at your university or nearby has finished setting up their profile yet. Check back soon, or pull down to refresh.',
          action: OutlinedButton(onPressed: () => _reload(), child: const Text('Refresh')),
        );
      }

      return StatusView(
        scrollable: true,
        icon: Icons.travel_explore_rounded,
        title: 'No students found',
        message: 'Try a different name or fewer filters.',
        action: Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            if (searching) OutlinedButton(onPressed: _clearSearch, child: const Text('Clear search')),
            if (filtering)
              OutlinedButton(
                onPressed: () => _setFilters(DiscoverFilters(search: _filters.search)),
                child: const Text('Clear filters'),
              ),
          ],
        ),
      );
    }

    // First load: placeholder cards instead of a lone spinner.
    if (_students.isEmpty && _loading) {
      return ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        itemCount: 5,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, _) => const StudentCardSkeleton(),
      );
    }

    return ListView.separated(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: _students.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index < _students.length) {
          final student = _students[index];

          return StudentCard(
            key: ValueKey(student.id),
            student: student,
            me: me,
            onTap: () => context.push('/discover/${student.id}', extra: ProfilePreview.fromSummary(student)),
          );
        }

        if (_loading && !_refreshing) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (_error != null && !_refreshing) {
          return Center(child: TextButton(onPressed: _loadMore, child: const Text('Couldn\'t load more. Retry')));
        }

        return const SizedBox.shrink();
      },
    );
  }
}
