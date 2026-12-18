import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_screen.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/profile_mapping.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/choice_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/hero_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 120; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(411, 891);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: OnboardingFlowScreen(
      onFinished: (_) {},
      steps: [
        const RemindersIntroStep(),
        ChoiceChatStep.reminderPrefs(),
        ChoiceChatStep.mealsPerDay(),
      ],
      initial: const OnboardingState(userName: 'Sara'),
    ),
  ));
  await _settle(tester);
}

void main() {
  testWidgets('Skip leaves out the reminder question and sets no reminders', (tester) async {
    await _pump(tester);
    expect(find.text('Gentle reminders help habits stick'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await _settle(tester);

    expect(find.text('When should I remind you?'), findsNothing,
        reason: 'the reminder question must not open');
    expect(find.text('How many meals do you eat per day?'), findsWidgets,
        reason: 'it goes straight to the next topic');
  });

  testWidgets('Back after Skip returns to the intro, not to the question that was skipped',
      (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Skip'));
    await _settle(tester);
    expect(find.text('How many meals do you eat per day?'), findsWidgets);

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await _settle(tester);
    expect(find.text('Gentle reminders help habits stick'), findsOneWidget);
    expect(find.text('When should I remind you?'), findsNothing);
  });

  testWidgets('Back follows the same way in the normal order', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Set up reminders'));
    await _settle(tester);
    expect(find.text('When should I remind you?'), findsWidgets);
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await _settle(tester);
    expect(find.text('Gentle reminders help habits stick'), findsOneWidget);
  });

  testWidgets('"Set up reminders" still opens the reminder question', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Set up reminders'));
    await _settle(tester);
    expect(find.text('When should I remind you?'), findsWidgets);
  });

  test('a skipped reminder choice changes no notification toggles', () {
    expect(reminderPlanFor('later').isNoop, isTrue);
  });
}
