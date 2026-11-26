import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../chat/chat_providers.dart';
import '../../connections/connections_providers.dart';
import 'profile_summary_card.dart';

class NetworkStats extends ConsumerWidget {
  const NetworkStats({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connections = ref.watch(connectionsProvider).value?.length;
    final groups = ref.watch(conversationsProvider).value?.where((x) => x.isGroup).length;
    final requests = ref.watch(incomingRequestCountProvider);

    return Row(
      spacing: 10,
      children: [
        _StatTile(value: connections, label: 'Connections', onTap: () => context.push('/profile/connections')),
        _StatTile(value: groups, label: 'Groups', onTap: () => context.go('/chats')),
        _StatTile(
          value: requests,
          label: requests > 0 ? 'New requests' : 'Requests',
          highlight: requests > 0,
          onTap: () => context.push('/profile/connections'),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label, required this.onTap, this.highlight = false});

  final int? value;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = highlight ? scheme.onPrimaryContainer : AppColors.ink;

    return Expanded(
      child: Semantics(
        button: true,
        label: '${value ?? 'Unknown number of'} $label',
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: highlight ? scheme.primaryContainer : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: highlight ? scheme.primaryContainer : scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 78,
              child: Stack(
                children: [
                  if (highlight) const Positioned(top: 10, right: 12, child: StatusDot(size: 8, color: AppColors.coral)),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          value?.toString() ?? '–',
                          style: theme.textTheme.titleLarge?.copyWith(fontSize: 24, color: foreground),
                        ),
                        Text(
                          label,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: highlight ? foreground : scheme.onSurfaceVariant,
                            fontWeight: highlight ? FontWeight.w700 : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
