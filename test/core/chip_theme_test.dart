import 'package:campus_mobile/core/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('chip labels are dark when unselected and white when selected', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Row(
            children: [
              FilterChip(label: const Text('Off'), selected: false, onSelected: (_) {}),
              FilterChip(label: const Text('On'), selected: true, onSelected: (_) {}),
              ChoiceChip(label: const Text('Choice off'), selected: false, onSelected: (_) {}),
              InputChip(label: const Text('Input off'), onPressed: () {}),
            ],
          ),
        ),
      ),
    );

    Color? labelColor(String text) => DefaultTextStyle.of(tester.element(find.text(text))).style.color;

    expect(labelColor('Off'), AppColors.ink);
    expect(labelColor('On'), Colors.white);
    expect(labelColor('Choice off'), AppColors.ink);
    expect(labelColor('Input off'), AppColors.ink);
  });
}
