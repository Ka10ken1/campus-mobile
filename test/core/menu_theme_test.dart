import 'package:campus_mobile/core/theme.dart';
import 'package:campus_mobile/shared/widgets/brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('popup menus are rounded and white, with destructive items in red', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Center(
            child: PopupMenuButton<void>(
              itemBuilder: (_) => [
                menuItem(icon: Icons.lock_open_outlined, label: 'Unblock', onTap: () {}),
                menuItem(icon: Icons.block, label: 'Block', destructive: true, onTap: () {}),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(PopupMenuButton<void>));
    await tester.pumpAndSettle();

    final panel = tester.widget<Material>(
      find.descendant(of: find.byType(Overlay), matching: find.byType(Material)).last,
    );
    final shape = panel.shape as RoundedRectangleBorder;

    expect(find.text('Block'), findsOneWidget);
    expect(find.byIcon(Icons.block), findsOneWidget);
    expect(shape.borderRadius, BorderRadius.circular(18));
    expect(tester.widget<Text>(find.text('Block')).style?.color, AppColors.danger);
    expect(tester.widget<Text>(find.text('Unblock')).style?.color, AppColors.ink);
  });
}
