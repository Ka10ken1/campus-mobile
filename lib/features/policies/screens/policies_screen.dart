import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/utils/async_action.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/error_banner.dart';
import '../../auth/session_controller.dart';
import '../data/models.dart';
import '../widgets/open_policy.dart';
import '../data/policies_repository.dart';

/// Shown after sign-in while the user has current policies they haven't accepted.
class PoliciesScreen extends ConsumerStatefulWidget {
  const PoliciesScreen({super.key});

  @override
  ConsumerState<PoliciesScreen> createState() => _PoliciesScreenState();
}

class _PoliciesScreenState extends ConsumerState<PoliciesScreen> with AsyncActionState<PoliciesScreen> {
  var _agreed = false;

  Future<void> _accept(List<Policy> policies) async {
    try {
      final user = await ref.read(policiesRepositoryProvider).accept([for (final policy in policies) policy.id]);

      ref.read(sessionProvider.notifier).setUser(user);
    } catch (_) {
      // A newer version may have been published meanwhile; show the current list with the error.
      try {
        await ref.read(sessionProvider.notifier).reload();
      } catch (_) {}

      if (mounted) setState(() => _agreed = false);

      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final policies = ref.watch(sessionProvider.select((session) => session.value?.pendingPolicies ?? const <Policy>[]));
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isUpdate = policies.any((policy) => policy.version > 1);

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: busy ? null : () => runAction(ref.read(sessionProvider.notifier).signOut),
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isUpdate ? 'We\'ve updated our policies' : 'Before you start',
                      style: theme.textTheme.headlineMedium?.copyWith(height: 1.1),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isUpdate
                          ? 'Please review the changes and accept them to keep using Campus.'
                          : 'Please read how Campus works and how we handle your data.',
                      style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 24),
                    for (final policy in policies) ...[
                      _PolicyCard(policy: policy),
                      const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      value: _agreed,
                      onChanged: busy ? null : (value) => setState(() => _agreed = value ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'I have read and agree to the ${policies.map((policy) => policy.title).join(' and ')}.',
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: busy || !_agreed || policies.isEmpty ? null : () => runAction(() => _accept(policies)),
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
                      child: busy ? const ButtonSpinner() : const Text('Agree and continue'),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 16),
                      ErrorBanner(message: error!),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PolicyCard extends StatelessWidget {
  const _PolicyCard({required this.policy});

  final Policy policy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isPrivacy = policy.slug == privacyPolicySlug;

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: scheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openPolicy(context, policy.url),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              IconBadge(
                icon: isPrivacy ? Icons.lock_outline : Icons.description_outlined,
                background: isPrivacy ? AppColors.mintContainer : scheme.primaryContainer,
                foreground: isPrivacy ? AppColors.onMintContainer : scheme.onPrimaryContainer,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(policy.title, style: theme.textTheme.titleMedium),
                    Text(
                      'Version ${policy.version} · Effective ${_formatDate(policy.publishedAt)}',
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Text('Read', style: theme.textTheme.labelLarge?.copyWith(color: AppColors.irisDeep)),
              const Icon(Icons.open_in_new, size: 18, color: AppColors.irisDeep),
            ],
          ),
        ),
      ),
    );
  }
}

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

String _formatDate(DateTime date) {
  final local = date.toLocal();

  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}
