import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:padel_up/core/theme/app_colors.dart';
import 'package:padel_up/features/onboarding/presentation/onboarding_screen.dart';

Color? _iconColor(WidgetTester tester, IconData icon) =>
    tester.widget<Icon>(find.byIcon(icon)).color;

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('one "Passer" button, and icons match their black labels',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));
    await tester.pumpAndSettle();

    // Only the bottom "Passer" remains.
    expect(find.text('Passer'), findsOneWidget);

    // "Suivant": black label on lime, so the arrow is black too.
    expect(_iconColor(tester, Icons.arrow_forward_rounded), AppColors.textOnPrimary);

    // Go to the last slide.
    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suivant'));
    await tester.pumpAndSettle();

    expect(find.text('Commencer sur PadelUp'), findsOneWidget);
    expect(find.text('Passer'), findsNothing);
    expect(_iconColor(tester, Icons.rocket_launch_rounded), AppColors.textOnPrimary);
  });
}
