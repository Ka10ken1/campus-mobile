import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../connections_providers.dart';
import '../widgets/connection_tabs.dart';

class ConnectionsScreen extends ConsumerWidget {
  const ConnectionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(incomingRequestCountProvider);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final connected = ref.watch(connectionsProvider).value?.length;
    final sent = ref.watch(sentRequestsProvider).value?.length;

    Widget count(int? value) =>
        value == null ? const SizedBox.shrink() : Text(' $value', style: const TextStyle(fontWeight: FontWeight.w500));

    return DefaultTabController(
      length: 3,
      initialIndex: pending > 0 ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(title: const Text('Connections')),
        body: Column(
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: scheme.outlineVariant, borderRadius: BorderRadius.circular(18)),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 4, offset: const Offset(0, 1))],
                ),
                labelColor: AppColors.ink,
                unselectedLabelColor: scheme.onSurfaceVariant,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                splashBorderRadius: BorderRadius.circular(14),
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                tabs: [
                  Tab(
                    height: 42,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [const Text('Connected'), count(connected)]),
                    ),
                  ),
                  Tab(
                    height: 42,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Received'),
                          if (pending > 0) ...[
                            const SizedBox(width: 6),
                            Badge(label: Text('$pending'), backgroundColor: scheme.primary),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Tab(
                    height: 42,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [const Text('Sent'), count(sent)]),
                    ),
                  ),
                ],
              ),
            ),
            const Expanded(child: TabBarView(children: [ConnectedTab(), ReceivedTab(), SentTab()])),
          ],
        ),
      ),
    );
  }
}
