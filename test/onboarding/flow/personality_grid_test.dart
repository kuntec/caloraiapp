import 'package:calorai/screens/v3/onboarding/flow/animated_option_card.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_screen.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/chat_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget home) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: false),
        child: child!,
      ),
      home: home,
    );

/// Every option card's nearest Opacity ancestor must be fully opaque.
void _expectCardsVisible(WidgetTester tester, {required String when}) {
  expect(find.byType(AnimatedOptionCard), findsNWidgets(4), reason: when);
  final opacities = tester
      .widgetList<Opacity>(find.ancestor(
        of: find.byType(AnimatedOptionCard),
        matching: find.byType(Opacity),
      ))
      .map((o) => o.opacity)
      .toList();
  expect(opacities, isNotEmpty, reason: when);
  for (final o in opacities) {
    expect(o, closeTo(1.0, 1e-6), reason: when);
  }
}

void main() {
  testWidgets('selecting a card keeps the grid visible while the reply types',
      (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(OnboardingFlowScreen(
      onFinished: (_) {},
      initial: const OnboardingState(userName: 'Sara'),
      steps: const [PersonalityStep()],
    )));
    await tester.pump();

    // The question types (about 1 s), then the cards stagger in.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('How should I talk to you?'), findsWidgets);
    _expectCardsVisible(tester, when: 'after the question');

    await tester.tap(find.text('Gentle & kind'));
    await tester.pump();

    // The reply retypes for about 2 s. Sample every 100 ms.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      _expectCardsVisible(tester, when: 'frame ${i + 1} after the selection');
      expect(find.byIcon(Icons.check_rounded), findsOneWidget,
          reason: 'selected state is set');
    }
    expect(find.text("No pressure. We'll go step by step."), findsWidgets);
  });
}
