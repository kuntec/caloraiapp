import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_screen.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/plan_calculator.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/profile_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, OnboardingStep step, OnboardingState s) async {
  tester.view.physicalSize = const Size(411, 891);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: OnboardingFlowScreen(onFinished: (_) {}, steps: [step], initial: s),
  ));
  for (var i = 0; i < 200; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  group('TargetWeightStep', () {
    test('lose needs a lower target, gain a higher one, maintain anything', () {
      const base = OnboardingState(weightKg: 80);
      expect(TargetWeightStep.validTarget(base.copyWith(goal: 'lose', targetWeightKg: 75)), isTrue);
      expect(TargetWeightStep.validTarget(base.copyWith(goal: 'lose', targetWeightKg: 85)), isFalse);
      expect(TargetWeightStep.validTarget(base.copyWith(goal: 'gain', targetWeightKg: 85)), isTrue);
      expect(TargetWeightStep.validTarget(base.copyWith(goal: 'gain', targetWeightKg: 80)), isFalse);
      expect(TargetWeightStep.validTarget(base.copyWith(goal: 'maintain')), isTrue);
      // Untouched wheel: the default (5 kg towards the goal) is valid.
      expect(TargetWeightStep.validTarget(base.copyWith(goal: 'lose')), isTrue);
    });

    test('a lose target under a healthy BMI of 18.5 is not valid', () {
      // 170 cm: the minimum is 54 kg.
      expect(minHealthyWeightKg(170), 54);
      const base = OnboardingState(goal: 'lose', weightKg: 80, heightCm: 170);
      expect(TargetWeightStep.validTarget(base.copyWith(targetWeightKg: 54)), isTrue);
      expect(TargetWeightStep.validTarget(base.copyWith(targetWeightKg: 53)), isFalse);
      // Already at the minimum: no valid lose target at all.
      expect(TargetWeightStep.validTarget(const OnboardingState(
          goal: 'lose', weightKg: 52, heightCm: 170)), isFalse);
    });

    testWidgets('shows the question for the goal and the default difference', (tester) async {
      await _pump(tester, const TargetWeightStep(),
          const OnboardingState(goal: 'lose', weightKg: 80));
      expect(find.text("What's your goal weight?"), findsWidgets);
      expect(find.text('−5 kg · now 80 kg'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('final plan reveal', () {
    testWidgets('shows calories, macros and the goal date once the plan is ready',
        (tester) async {
      await _pump(
        tester,
        const FinalStep(),
        const OnboardingState(
          userName: 'Sara', goal: 'lose', gender: 'female', age: 30, heightCm: 165,
          weightKg: 70, targetWeightKg: 65, activity: 'light',
        ),
      );
      expect(find.byKey(const ValueKey('plan-card')), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-calories')), findsOneWidget);
      expect(find.textContaining('Lose 5 kg by'), findsOneWidget);
      expect(find.text('Protein'), findsOneWidget);
      expect(find.text('Create my plan'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
