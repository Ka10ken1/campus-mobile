import 'package:campus_mobile/core/theme.dart';
import 'package:campus_mobile/shared/widgets/brand.dart';
import 'package:campus_mobile/shared/widgets/error_banner.dart';
import 'package:campus_mobile/shared/widgets/feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget home) => MaterialApp(theme: buildAppTheme(), home: Scaffold(body: home));

void main() {
  testWidgets('confirmDestructive returns true only when confirmed', (tester) async {
    bool? result;

    await tester.pumpWidget(_app(Builder(
      builder: (context) => TextButton(
        onPressed: () async => result = await confirmDestructive(
          context,
          title: 'Delete?',
          message: 'This cannot be undone.',
          confirmLabel: 'Delete',
        ),
        child: const Text('open'),
      ),
    )));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, isFalse);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('showUndoSnack runs the undo callback', (tester) async {
    var undone = false;

    await tester.pumpWidget(_app(Builder(
      builder: (context) => TextButton(
        onPressed: () => showUndoSnack(context, 'Blocked Alex', () => undone = true),
        child: const Text('go'),
      ),
    )));

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Blocked Alex'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    expect(undone, isTrue);
  });

  testWidgets('ButtonSpinner takes its colour from the button', (tester) async {
    await tester.pumpWidget(_app(
      FilledButton.icon(onPressed: () {}, icon: const ButtonSpinner(), label: const Text('Save')),
    ));

    final spinner = tester.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator));
    expect(spinner.color, Colors.white);
  });

  testWidgets('ErrorBanner is a live region', (tester) async {
    await tester.pumpWidget(_app(const ErrorBanner(message: 'Nope')));

    expect(tester.getSemantics(find.text('Nope')).label, contains('Nope'));
    expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.liveRegion == true), findsOneWidget);
  });
}
