import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/brand.dart';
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

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      _filters = _filters.withSearch(value);
      _reload();
    });
  }

  Future<void> _openFilters() async {
    final filters = await showModalBottomSheet<DiscoverFilters>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FilterSheet(initial: _filters),
    );

    if (filters == null) return;

    _filters = filters.withSearch(_search.text);
    _reload();
  }

  void _clearFilter(DiscoverFilters filters) {
    _filters = filters;
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Highlight('Discover', style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Students who study what you study come first.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search by name',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: 'Filters',
                        onPressed: _openFilters,
                        icon: Badge(
                          isLabelVisible: _filters.activeCount > 0,
                          label: Text('${_filters.activeCount}'),
                          child: const Icon(Icons.tune),
                        ),
                      ),
                    ),
                    onChanged: _onSearchChanged,
                  ),
                  _ActiveFilters(filters: _filters, onChanged: _clearFilter),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _reload,
                child: _buildList(theme),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(ThemeData theme) {
    if (_students.isEmpty && _error != null) {
      return _Message(
        icon: Icons.cloud_off_rounded,
        title: 'Couldn\'t load students',
        message: _error!,
        action: FilledButton(onPressed: _reload, child: const Text('Try again')),
      );
    }

    if (_students.isEmpty && !_loading && !_hasMore) {
      return const _Message(
        icon: Icons.travel_explore_rounded,
        title: 'No students found',
        message: 'Try a different name or fewer filters.',
      );
    }

    return ListView.separated(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      itemCount: _students.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index < _students.length) {
          final student = _students[index];

          return _StudentCard(student: student, onTap: () => context.push('/discover/${student.id}'));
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

class _ActiveFilters extends StatelessWidget {
  const _ActiveFilters({required this.filters, required this.onChanged});

  final DiscoverFilters filters;
  final ValueChanged<DiscoverFilters> onChanged;

  DiscoverFilters _without({bool university = false, bool field = false, bool degree = false, bool interest = false}) =>
      DiscoverFilters(
        search: filters.search,
        university: university ? null : filters.university,
        fieldOfStudy: field ? null : filters.fieldOfStudy,
        degreeLevel: degree ? null : filters.degreeLevel,
        interest: interest ? null : filters.interest,
      );

  @override
  Widget build(BuildContext context) {
    if (filters.activeCount == 0) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (filters.university != null)
            InputChip(
              label: Text(filters.university!.name),
              onDeleted: () => onChanged(_without(university: true)),
            ),
          if (filters.fieldOfStudy != null)
            InputChip(
              label: Text(filters.fieldOfStudy!.name),
              onDeleted: () => onChanged(_without(field: true)),
            ),
          if (filters.degreeLevel != null)
            InputChip(
              label: Text(filters.degreeLevel!.label),
              onDeleted: () => onChanged(_without(degree: true)),
            ),
          if (filters.interest != null)
            InputChip(
              label: Text('Likes ${filters.interest}'),
              onDeleted: () => onChanged(_without(interest: true)),
            ),
        ],
      ),
    );
  }
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.student, required this.onTap});

  final StudentSummary student;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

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
                    Text(student.university.name, style: muted),
                    if (student.sharedInterests.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final interest in student.sharedInterests)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                interest,
                                style: theme.textTheme.labelMedium
                                    ?.copyWith(color: theme.colorScheme.onSecondaryContainer),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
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
