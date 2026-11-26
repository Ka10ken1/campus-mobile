import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../shared/models/enrollment.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/feedback.dart';
import '../../chat/chat_providers.dart';
import '../../connections/connections_providers.dart';
import '../../connections/data/connections_repository.dart';
import '../../service_tier/widgets/limit_dialog.dart';
import '../data/models.dart';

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

/// A suggested student with why they were suggested and a one-tap connect, message or review action.
class StudentCard extends ConsumerStatefulWidget {
  const StudentCard({super.key, required this.student, required this.me, required this.onTap});

  final StudentSummary student;
  final Enrollment? me;
  final VoidCallback onTap;

  @override
  ConsumerState<StudentCard> createState() => _StudentCardState();
}

class _StudentCardState extends ConsumerState<StudentCard> {
  bool _busy = false;

  StudentSummary get student => widget.student;

  /// Runs one action at a time for this card, showing failures as a snackbar.
  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() => _busy = true);

    try {
      await action();

      return true;
    } catch (e) {
      if (!showServiceTierLimit(navigator, e)) messenger.showError(e);

      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Withdraws my pending request to this student. The request id isn't on the card, so look it up.
  Future<void> _withdrawRequest(ConnectionsRepository repository) async {
    final sent = await repository.getSentRequests();
    final request = sent.where((x) => x.userId == student.id).firstOrNull;

    if (request != null) await repository.cancel(request.id);
  }

  Future<void> _connect() async {
    final repository = ref.read(connectionsRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);

    if (!await _run(() => repository.sendRequest(student.id))) return;

    if (mounted) refreshConnections(ref);

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Request sent to ${student.displayName}'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await _withdrawRequest(repository);
              } catch (e) {
                messenger.showError(e);
              }

              if (mounted) refreshConnections(ref);
            },
          ),
        ),
      );
  }

  Future<void> _cancelRequest() async {
    final repository = ref.read(connectionsRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    if (!await _run(() => _withdrawRequest(repository))) return;

    if (mounted) refreshConnections(ref);

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Request to ${student.displayName} cancelled'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await repository.sendRequest(student.id);
              } catch (e) {
                if (!showServiceTierLimit(navigator, e)) {
                  messenger.showError(e);
                }
              }

              if (mounted) refreshConnections(ref);
            },
          ),
        ),
      );
  }

  Future<void> _message() async {
    final router = GoRouter.of(context);
    final chat = ref.read(chatRepositoryProvider);

    await _run(() async {
      final conversation = await chat.startConversation(student.id);

      router.push('/chats/${conversation.id}');
    });
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final me = widget.me;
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
        onPressed: _busy ? null : _message,
        style: IconButton.styleFrom(
          foregroundColor: AppColors.irisDeep,
          side: const BorderSide(color: AppColors.iris, width: 2),
          fixedSize: const Size(44, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        ),
        icon: _busy ? const ButtonSpinner() : const Icon(Icons.chat_bubble_outline),
      );
    } else if (isRequested) {
      // Tapping cancels the request (with Undo), matching the Cancel button on the profile screen.
      action = Tooltip(
        message: 'Cancel request to ${student.displayName}',
        child: Material(
          color: scheme.outlineVariant,
          borderRadius: BorderRadius.circular(15),
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: _busy ? null : _cancelRequest,
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              child: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text('Requested', style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
            ),
          ),
        ),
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
        onPressed: _busy ? null : _connect,
        style: IconButton.styleFrom(
          fixedSize: const Size(44, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        ),
        icon: _busy ? const ButtonSpinner() : const Icon(Icons.person_add_alt_1_outlined),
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

class StudentCardSkeleton extends StatelessWidget {
  const StudentCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outlineVariant;

    Widget bar(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(radius: 26, backgroundColor: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [bar(140, 16), const SizedBox(height: 8), bar(200, 12), const SizedBox(height: 8), bar(90, 12)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
