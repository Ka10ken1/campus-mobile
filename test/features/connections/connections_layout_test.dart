import 'package:campus_mobile/features/connections/connections_providers.dart';
import 'package:campus_mobile/features/connections/screens/connections_screen.dart';
import 'package:campus_mobile/features/connections/data/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sizes = [const Size(320, 640), const Size(360, 740), const Size(411, 860)];
  final scales = [1.0, 1.15, 1.3, 1.6];

  for (final size in sizes) {
    for (final scale in scales) {
      testWidgets('connections tabs at ${size.width}w x$scale', (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final connections = [
          for (var i = 0; i < 12; i++)
            Connection(userId: 'u$i', displayName: 'Student number $i with a long name', connectedAt: DateTime(2026, 11, 1)),
        ];
        final requests = [
          for (var i = 0; i < 12; i++)
            ConnectionRequest(id: 'r$i', userId: 'q$i', displayName: 'Requester $i', createdAt: DateTime(2026, 11, 1)),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              connectionsProvider.overrideWith((ref) async => connections),
              incomingRequestsProvider.overrideWith((ref) async => requests),
              sentRequestsProvider.overrideWith((ref) async => requests),
            ],
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
                child: const ConnectionsScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      });
    }
  }
}
