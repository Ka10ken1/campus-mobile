import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../auth/session_controller.dart';
import '../chat/chat_providers.dart';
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
                          'Students who study what you study',
                          style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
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
                      decoration: const InputDecoration(hintText: 'Search by name', prefixIcon: Icon(Icons.search)),
                      onChanged: _onSearchChanged,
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
            _QuickFilters(filters: _filters, me: me, onChanged: _setFilters),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _reload,
                child: _buildList(me),
              ),
            ),
          ],
        ),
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
          FilterChip(
            label: const Text('All'),
            selected: filters.activeCount == 0,
            onSelected: (_) => onChanged(DiscoverFilters(search: filters.search)),
          ),
          const SizedBox(width: 8),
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

String? _reasonLabel(MatchReason reason, StudentSummary student) {
  final value = reason.value;

  return switch (reason.code) {
    'SameFieldOfStudy' => 'Same field',
    'SameDegreeLevel' => value == null ? null : 'Both $value',
    'SameStartYear' => value == null ? null : 'Both started $value',
    'SimilarStartYear' => value == null ? null : 'Started $value',
    'SameUniversity' => 'Your university',
    'NearbyUniversity' => value == null ? null : '$value km away',
    'SkillSwap' => value == null ? 'Skill swap' : 'Swap: $value',
    'CanTeachYou' => value == null ? null : 'Teaches $value',
    'WantsToLearnFromYou' => value == null ? null : 'Wants to learn $value',
    'SharedInterests' => student.sharedInterests.isEmpty
        ? null
        : '♥ ${student.sharedInterests.take(2).join(', ')}',
    _ => null,
  };
}

(Color, Color) _reasonColors(String code, ColorScheme scheme) => switch (code) {
      'SameFieldOfStudy' => (scheme.primaryContainer, scheme.onPrimaryContainer),
      'SameUniversity' => (AppColors.mintContainer, AppColors.onMintContainer),
      'SharedInterests' => (AppColors.sun, AppColors.ink),
      'SkillSwap' || 'CanTeachYou' || 'WantsToLearnFromYou' => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      _ => (scheme.secondaryContainer, scheme.onSecondaryContainer),
    };

class _StudentCard extends ConsumerWidget {
  const _StudentCard({required this.student, required this.me, required this.onTap});

  final StudentSummary student;
  final Enrollment? me;
  final VoidCallback onTap;

  Future<void> _connect(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);

    try {
      await ref.read(connectionsRepositoryProvider).sendRequest(student.id);
      refreshConnections(ref);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    }
  }

  Future<void> _message(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    try {
      final conversation = await ref.read(chatRepositoryProvider).startConversation(student.id);

      router.push('/chats/${conversation.id}');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    final isConnected = ref.watch(connectedUserIdsProvider.select((ids) => ids.contains(student.id)));
    final isRequested = ref.watch(
      sentRequestsProvider.select((requests) => requests.value?.any((x) => x.userId == student.id) ?? false),
    );
    final wantsToConnect = ref.watch(
      incomingRequestsProvider.select((requests) => requests.value?.any((x) => x.userId == student.id) ?? false),
    );
    final sameUniversity = student.university == me?.university;
    final reasonChips = [
      for (final reason in student.matchReasons)
        if (_reasonLabel(reason, student) case final label?) (code: reason.code, label: label),
    ].take(2).toList();
    final hasTags = isConnected || wantsToConnect || reasonChips.isNotEmpty;

    final Widget action;

    if (isConnected) {
      action = IconButton.outlined(
        tooltip: 'Message ${student.displayName}',
        onPressed: () => _message(context, ref),
        style: IconButton.styleFrom(
          foregroundColor: AppColors.irisDeep,
          side: const BorderSide(color: AppColors.iris, width: 2),
          fixedSize: const Size(44, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        ),
        icon: const Icon(Icons.chat_bubble_outline),
      );
    } else if (isRequested) {
      action = Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: scheme.outlineVariant, borderRadius: BorderRadius.circular(15)),
        child: Text('Requested', style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
      );
    } else if (wantsToConnect) {
      action = FilledButton.tonal(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        child: const Text('Review'),
      );
    } else {
      action = IconButton.filled(
        tooltip: 'Connect with ${student.displayName}',
        onPressed: () => _connect(context, ref),
        style: IconButton.styleFrom(
          fixedSize: const Size(44, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        ),
        icon: const Icon(Icons.person_add_alt_1_outlined),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAvatar(name: student.displayName, url: student.avatarUrl, radius: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            student.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const VerifiedBadge(size: 17),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text('${student.degreeLevel.label} · ${student.fieldOfStudy.name}', style: muted),
                    // Your own university is implied by its tag below, so only others are spelled out.
                    if (!sameUniversity) Text(student.university.name, style: muted),
                    if (hasTags) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (isConnected)
                            InfoChip(
                              label: '✓ Connected',
                              background: scheme.tertiaryContainer,
                              foreground: scheme.onTertiaryContainer,
                            ),
                          if (wantsToConnect)
                            InfoChip(
                              label: 'Wants to connect',
                              background: scheme.secondaryContainer,
                              foreground: scheme.onSecondaryContainer,
                            ),
                          for (final chip in reasonChips)
                            InfoChip(
                              label: chip.label,
                              background: _reasonColors(chip.code, scheme).$1,
                              foreground: _reasonColors(chip.code, scheme).$2,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              action,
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
