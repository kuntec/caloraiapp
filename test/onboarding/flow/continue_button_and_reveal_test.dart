import 'package:calorai/screens/v3/onboarding/flow/mascot_reveal_widget.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_continue_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {bool reduce = false}) => MaterialApp(
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: c!,
      ),
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(20), child: child),
      ),
    );

void main() {
  group('OnboardingContinueButton', () {
    testWidgets('disabled CTA ignores taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(OnboardingContinueButton(
        label: 'Continue',
        enabled: false,
        onPressed: () => taps++,
      )));
      await tester.tap(find.text('Continue'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(taps, 0);
    });

    testWidgets('enabled CTA fires once; a quick second tap is ignored',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(OnboardingContinueButton(
        label: 'Continue',
        enabled: true,
        onPressed: () => taps++,
      )));
      await tester.tap(find.text('Continue'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Continue'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(taps, 1, reason: 'double-tap guard');

      await tester.pump(OnboardingContinueButton.guard);
      await tester.tap(find.text('Continue'));
      await tester.pump();
      expect(taps, 2);
    });

    testWidgets('label cross-fades to the new label', (tester) async {
      await tester.pumpWidget(_host(OnboardingContinueButton(
        label: 'Open',
        enabled: true,
        onPressed: () {},
      )));
      await tester.pump();
      expect(find.text('Open'), findsOneWidget);

      await tester.pumpWidget(_host(OnboardingContinueButton(
        label: 'Continue',
        enabled: true,
        onPressed: () {},
      )));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('Open'), findsNothing);
    });

    testWidgets('loading shows a spinner and blocks taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(OnboardingContinueButton(
        label: 'Create my plan',
        enabled: true,
        loading: true,
        onPressed: () => taps++,
      )));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(CircularProgressIndicator));
      expect(taps, 0);
    });
  });

  group('MascotRevealWidget', () {
    testWidgets('does not reveal while closed', (tester) async {
      var revealed = 0;
      await tester.pumpWidget(_host(MascotRevealWidget(
        open: false,
        onRevealed: () => revealed++,
      )));
      await tester.pump(const Duration(seconds: 2));
      expect(revealed, 0);
    });

    testWidgets('opening runs the sequence and reports revealed once',
        (tester) async {
      var revealed = 0;
      Widget build(bool open) => _host(MascotRevealWidget(
            open: open,
            onRevealed: () => revealed++,
          ));
      await tester.pumpWidget(build(false));
      await tester.pumpWidget(build(true));
      await tester.pump(const Duration(milliseconds: 300));
      expect(revealed, 0, reason: 'still animating');
      // Welcome is not parsed in this test, so the 2.0 s fallback reports.
      await tester.pump(const Duration(milliseconds: 1000));
      expect(revealed, 0, reason: 'before the fallback');
      await tester.pump(const Duration(milliseconds: 1000));
      expect(revealed, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(revealed, 1);
    });

    testWidgets('reduced motion reveals without animating', (tester) async {
      var revealed = 0;
      Widget build(bool open) => _host(
            MascotRevealWidget(open: open, onRevealed: () => revealed++),
            reduce: true,
          );
      await tester.pumpWidget(build(false));
      await tester.pumpWidget(build(true));
      await tester.pump();
      await tester.pump();
      expect(revealed, 1);
    });
  });
}
