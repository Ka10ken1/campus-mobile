import 'package:campus_mobile/core/theme.dart';
import 'package:campus_mobile/shared/widgets/picker_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, {String? selected, required ValueChanged<String?> onChanged}) {
    return tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: PickerField<String>(
              label: 'University',
              icon: Icons.school_outlined,
              anyLabel: 'Any university',
              value: selected,
              valueLabel: selected,
              options: [
                for (final name in ['Alpha', 'Beta', 'Gamma', 'Delta', 'Epsilon', 'Zeta', 'Eta', 'Theta'])
                  PickerOption(value: name, label: name, subtitle: '$name city'),
              ],
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('shows the current choice, filters by search and returns the picked option', (tester) async {
    String? picked = 'unset';

    await pump(tester, onChanged: (value) => picked = value);

    expect(find.text('Any university'), findsOneWidget);

    await tester.tap(find.byType(PickerField<String>));
    await tester.pumpAndSettle();

    expect(find.text('Gamma'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'gam');
    await tester.pumpAndSettle();

    expect(find.text('Gamma'), findsOneWidget);
    expect(find.text('Beta'), findsNothing);

    await tester.tap(find.text('Gamma'));
    await tester.pumpAndSettle();

    expect(picked, 'Gamma');
  });

  testWidgets('the Any option clears the choice and the check marks the selected one', (tester) async {
    String? picked = 'unset';

    await pump(tester, selected: 'Beta', onChanged: (value) => picked = value);
    await tester.tap(find.byType(PickerField<String>));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    await tester.tap(find.text('Any university').last);
    await tester.pumpAndSettle();

    expect(picked, isNull);
  });

  testWidgets('a dismissed sheet changes nothing', (tester) async {
    var calls = 0;

    await pump(tester, onChanged: (_) => calls++);
    await tester.tap(find.byType(PickerField<String>));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(calls, 0);
  });
}
