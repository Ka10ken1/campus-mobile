import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../auth/session_controller.dart';
import '../connections/connections_providers.dart';
import '../connections/connections_screen.dart';
import '../onboarding/models.dart';
import 'discover_providers.dart';
import 'filter_sheet.dart';
import 'models.dart';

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
  var _students = <StudentSummary>[];
  var _page = 0;
  var _hasMore = true;
  var _loading = false;
  String? _error;

  // Bumped on every reset so responses for old filters are dropped.
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _reload();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.extentAfter < 400) _loadMore();
  }

  Future<void> _reload() {
    _generation++;
    _students = [];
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
      final result = await ref.read(discoverRepositoryProvider).discover(_filters, page: _page + 1);

      if (!mounted || generation != _generation) return;

      setState(() {
        _students = [..._students, ...result.items];
        _page = result.page;
        _hasMore = result.hasMore;
      });
    } catch (e) {
      if (mounted && generation == _generation) setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted && generation == _generation) setState(() => _loading = false);
    }
  }

  void _setFilters(DiscoverFilters filters) {
    _filters = filters;
    _reload();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () => _setFilters(_filters.copyWith(search: value)));
  }

  Future<void> _openFilters() async {
    final filters = await showModalBottomSheet<DiscoverFilters>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FilterSheet(initial: _filters),
    );

    if (filters != null) _setFilters(filters.copyWith(search: _search.text));
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider).value?.currentEnrollment;

    return Scaffold(
      appBar: AppBar(title: const Text('Discover'), actions: const [ConnectionsButton()]),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search by name',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'More filters',
                  onPressed: _openFilters,
                  icon: Badge(
                    isLabelVisible: _filters.interest != null,
                    smallSize: 8,
                    child: const Icon(Icons.tune),
                  ),
                ),
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          _QuickFilters(filters: _filters, me: me, onChanged: _setFilters),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _reload,
              child: _buildList(me),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(Enrollment? me) {
    if (_students.isEmpty && _error != null) {
      return _Message(
        icon: Icons.cloud_off_rounded,
        title: 'Couldn\'t load students',
        message: _error!,
        action: FilledButton(onPressed: _reload, child: const Text('Try again')),
      );
    }

    if (_students.isEmpty && !_loading && !_hasMore) {
      return _Message(
        icon: Icons.travel_explore_rounded,
        title: 'No students found',
        message: 'Try a different name or fewer filters.',
        action: _filters.activeCount > 0
            ? OutlinedButton(
                onPressed: () => _setFilters(DiscoverFilters(search: _filters.search)),
                child: const Text('Clear filters'),
              )
            : null,
      );
    }

    return ListView.separated(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: _students.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index < _students.length) {
          final student = _students[index];

          return _StudentCard(
            student: student,
            me: me,
            onTap: () => context.push('/discover/${student.id}'),
          );
        }

        if (_loading) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (_error != null) {
          return Center(child: TextButton(onPressed: _loadMore, child: const Text('Couldn\'t load more. Retry')));
        }

        return const SizedBox.shrink();
      },
    );
  }
}

/// One-tap filters for "students like me", plus chips for anything set in the full filter sheet.
class _QuickFilters extends StatelessWidget {
  const _QuickFilters({required this.filters, required this.me, required this.onChanged});

  final DiscoverFilters filters;
  final Enrollment? me;
  final ValueChanged<DiscoverFilters> onChanged;

  @override
  Widget build(BuildContext context) {
    final me = this.me;
    final university = filters.university;
    final field = filters.fieldOfStudy;
    final otherUniversity = university != null && university != me?.university;
    final otherField = field != null && field != me?.fieldOfStudy;

    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        children: [
          if (me != null) ...[
            FilterChip(
              label: const Text('My university'),
              selected: university == me.university,
              onSelected: (on) => onChanged(filters.copyWith(university: () => on ? me.university : null)),
            ),
            const SizedBox(width: 8),
            FilterChip(
              label: const Text('My field'),
              selected: field == me.fieldOfStudy,
              onSelected: (on) => onChanged(filters.copyWith(fieldOfStudy: () => on ? me.fieldOfStudy : null)),
            ),
            const SizedBox(width: 8),
          ],
          for (final level in DegreeLevel.values) ...[
            FilterChip(
              label: Text(level.label),
              selected: filters.degreeLevel == level,
              onSelected: (on) => onChanged(filters.copyWith(degreeLevel: () => on ? level : null)),
            ),
            const SizedBox(width: 8),
          ],
          // Filters from the sheet that the quick chips above can't show.
          if (otherUniversity) ...[
            InputChip(
              label: Text(university.name),
              selected: true,
              onDeleted: () => onChanged(filters.copyWith(university: () => null)),
            ),
            const SizedBox(width: 8),
          ],
          if (otherField) ...[
            InputChip(
              label: Text(field.name),
              selected: true,
              onDeleted: () => onChanged(filters.copyWith(fieldOfStudy: () => null)),
            ),
            const SizedBox(width: 8),
          ],
          if (filters.interest != null)
            InputChip(
              label: Text('♥ ${filters.interest}'),
              selected: true,
              onDeleted: () => onChanged(filters.copyWith(interest: () => null)),
            ),
        ],
      ),
    );
  }
}

class _StudentCard extends ConsumerWidget {
  const _StudentCard({required this.student, required this.me, required this.onTap});

  final StudentSummary student;
  final Enrollment? me;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    final isConnected = ref.watch(connectedUserIdsProvider.select((ids) => ids.contains(student.id)));
    final sameUniversity = student.university == me?.university;
    final sameField = student.fieldOfStudy == me?.fieldOfStudy;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAvatar(name: student.displayName, url: student.avatarUrl, radius: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(student.displayName, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text('${student.degreeLevel.label} · ${student.fieldOfStudy.name}', style: muted),
                    // Your own university is implied by its tag below, so only others are spelled out.
                    if (!sameUniversity) Text(student.university.name, style: muted),
                    if (isConnected || sameUniversity || sameField || student.sharedInterests.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (isConnected)
                            _Tag(
                              label: '✓ Connected',
                              background: scheme.tertiaryContainer,
                              foreground: scheme.onTertiaryContainer,
                            ),
                          if (sameUniversity)
                            const _Tag(
                              label: 'Your university',
                              background: AppColors.mintContainer,
                              foreground: AppColors.onMintContainer,
                            ),
                          if (sameField)
                            _Tag(
                              label: 'Your field',
                              background: scheme.primaryContainer,
                              foreground: scheme.onPrimaryContainer,
                            ),
                          for (final interest in student.sharedInterests)
                            _Tag(label: '♥ $interest', background: AppColors.sun, foreground: AppColors.ink),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.background, required this.foreground});

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: foreground)),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.message, this.action});

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Scrollable so pull-to-refresh still works on an empty list.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(32, 64, 32, 32),
      children: [
        Icon(icon, size: 56, color: theme.colorScheme.primary),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        if (action != null) ...[const SizedBox(height: 20), Center(child: action)],
      ],
    );
  }
}
