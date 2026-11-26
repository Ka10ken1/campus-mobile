import 'package:campus_mobile/core/theme.dart';
import 'package:campus_mobile/shared/models/enrollment.dart';
import 'package:campus_mobile/features/profile/widgets/profile_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ProfileView shows the headline, interests and study stats on a phone screen', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              ProfileView(
                displayName: 'Ana Beridze',
                isStudent: true,
                bio: 'Into chess and hackathons.',
                interests: const ['Chess', 'Hiking'],
                sharedInterests: const {'chess'},
                enrollment: const Enrollment(
                  id: 'e1',
                  university: University(id: 'u1', name: 'Tbilisi State University'),
                  fieldOfStudy: FieldOfStudy(id: 'f1', name: 'Computer Science'),
                  degreeLevel: DegreeLevel.master,
                  startYear: 2024,
                  expectedGraduationYear: 2026,
                ),
                action: FilledButton(onPressed: () {}, child: const Text('Message')),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Master · Computer Science'), findsOneWidget);
    expect(find.text('Tbilisi State University'), findsOneWidget);
    expect(find.text('Chess'), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
