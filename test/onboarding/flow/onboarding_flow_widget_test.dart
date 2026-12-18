import 'package:calorai/screens/v3/onboarding/flow/onboarding_continue_button.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_screen.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/choice_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/chat_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/info_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/profile_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home, {required bool reduce}) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: child!,
      ),
      home: home,
    );

void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(360 * 3, 640 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// Taps the CTA (by label). One frame first so post-frame flags apply; then
/// two timed frames so the transition runs; then one more so the old page is
/// removed.
Future<void> _cta(WidgetTester tester, String label) async {
  await tester.pump();
  await tester.tap(find.text(label));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

Future<void> _choose(WidgetTester tester, String option, String cta) async {
  await tester.pump();
  await tester.tap(find.text(option));
  await tester.pump();
  await _cta(tester, cta);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('walks screens 1-21 with reduced motion and finishes',
      (tester) async {
    _phoneSize(tester);

    OnboardingState? result;
    await tester.pumpWidget(_app(
      OnboardingFlowScreen(
        onFinished: (s) => result = s,
        initial: const OnboardingState(companionName: 'Kalo'),
      ),
      reduce: true,
    ));
    await tester.pump();

    // 1-6
    expect(find.text('Snap meals. Track calories. Build habits.'), findsOneWidget);
    await _cta(tester, "Let's go!");
    expect(find.text('Your buddy is hiding in here!'), findsOneWidget);
    await _cta(tester, 'Open');
    await tester.pump(const Duration(milliseconds: 200));
    await _cta(tester, 'Continue');
    await _cta(tester, 'Continue'); // meet
    await _cta(tester, 'Continue'); // name companion
    await tester.enterText(find.byType(TextField), 'Sara');
    await tester.pump();
    await _cta(tester, 'Continue'); // user name
    await _cta(tester, 'Continue'); // reaction

    // 7-8
    await tester.tap(find.text('Cheerleader'));
    await tester.pump();
    await _cta(tester, 'Continue');
    await _choose(tester, 'Lose weight', 'Continue');

    // 9 progress info
    expect(find.text('Steady progress beats quick fixes'), findsOneWidget);
    await _cta(tester, 'Continue');

    // 10
    await _choose(tester, 'A little', 'Continue');

    // 11 reminders intro (no permission request): CTA then skip-free path
    expect(find.text('Gentle reminders help habits stick'), findsOneWidget);
    await _cta(tester, 'Set up reminders');

    // 12-13
    await _choose(tester, 'In the morning', 'Continue');
    await _choose(tester, '3 meals', 'Continue');

    // 14 eating schedule: defaults are valid
    expect(find.text('Eating window: 10h'), findsOneWidget);
    await _cta(tester, 'Continue');

    // 15-17
    await _choose(tester, 'No', 'Continue');
    await _choose(tester, 'Cook at home', 'Continue');
    await _choose(tester, 'Balanced', 'Continue');

    // 18 allergies: none picked, CTA reads "I eat everything"
    await _cta(tester, 'I eat everything');

    // 19-20
    await _choose(tester, 'Not sure', 'Continue');
    await tester.tap(find.text('I understand'));
    await tester.pump();
    await _cta(tester, 'Continue');

    // 21 challenges: nothing picked means Skip
    expect(find.text('Skip'), findsOneWidget);
    await _cta(tester, 'Skip');

    // 22 profile intro
    expect(find.text('Almost there, Sara!'), findsOneWidget);
    await _cta(tester, 'Continue');

    // 23 gender (no default: CTA needs a pick)
    await _choose(tester, 'Female', 'Continue');

    // 24 age (default 25 accepted), 25 body, 26 target weight (defaults accepted)
    await _cta(tester, 'Continue');
    await _cta(tester, 'Continue');
    await _cta(tester, 'Continue');

    // 27 activity
    await _choose(tester, 'Lightly active', 'Continue');

    // 28 final: the plan bar runs 1.2 s before the CTA is enabled
    expect(find.text("You're all set, Sara!"), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1300));
    await _cta(tester, 'Create my plan');

    expect(result, isNotNull);
    expect(result!.userName, 'Sara');
    expect(result!.coachStyle, 'cheerleader');
    expect(result!.goal, 'lose');
    expect(result!.mealsPerDay, 3);
    expect(result!.dietType, 'balanced');
    expect(result!.waterHabit, 'not_sure');
    expect(result!.disclaimerAck, isTrue);
    expect(result!.gender, 'female');
    expect(result!.age, 25);
    expect(result!.activity, 'light');
  });

  testWidgets('final CTA shows a spinner and ignores taps while saving',
      (tester) async {
    _phoneSize(tester);
    final saving = ValueNotifier<bool>(false);
    var finished = 0;
    await tester.pumpWidget(_app(
      OnboardingFlowScreen(
        onFinished: (_) => finished++,
        saving: saving,
        initial: const OnboardingState(userName: 'Sara', gender: 'female', age: 25),
        steps: const [FinalStep()],
      ),
      reduce: true,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump();

    saving.value = true;
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboarding-cta')), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(finished, 0, reason: 'taps are ignored while saving');

    saving.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Create my plan'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(finished, 1);
  });

  testWidgets('user-name field takes focus once the bubble has typed',
      (tester) async {
    _phoneSize(tester);
    await tester.pumpWidget(_app(
      OnboardingFlowScreen(
        onFinished: (_) {},
        initial: const OnboardingState(companionName: 'Kalo'),
        steps: const [UserNameStep(), EndOfPhaseTestStep()],
      ),
      reduce: true,
    ));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.textCapitalization, TextCapitalization.words);
    expect(field.focusNode?.hasFocus ?? false, isTrue);
  });

  testWidgets('back from screen 2 returns to screen 1 and the header is inert',
      (tester) async {
    _phoneSize(tester);
    await tester.pumpWidget(_app(
      OnboardingFlowScreen(onFinished: (_) {}),
      reduce: true,
    ));
    await tester.pump();
    await _cta(tester, "Let's go!");
    await tester.tap(find.byKey(const ValueKey('onboarding-back')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Snap meals. Track calories. Build habits.'), findsOneWidget);
  });

  testWidgets('a draft for the account resumes at the saved step',
      (tester) async {
    _phoneSize(tester);
    SharedPreferences.setMockInitialValues({
      'ob_draft_v2_resume@example.com':
          '{"stepId":"goal","state":{"companionName":"Momo","userName":"Ali"}}',
    });

    await tester.pumpWidget(_app(
      OnboardingFlowScreen(draftKey: 'resume@example.com', onFinished: (_) {}),
      reduce: true,
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text("What's your main goal?"), findsWidgets);
  });

  testWidgets('health guidance CTA stays disabled until acknowledged',
      (tester) async {
    _phoneSize(tester);
    await tester.pumpWidget(_app(
      OnboardingFlowScreen(
        onFinished: (_) {},
        initial: const OnboardingState(companionName: 'Kalo'),
        steps: [HealthGuidanceStep(), const EndOfPhaseTestStep()],
      ),
      reduce: true,
    ));
    await tester.pump();

    OnboardingContinueButton cta() =>
        tester.widget<OnboardingContinueButton>(find.byKey(const ValueKey('onboarding-cta')));

    expect(cta().enabled, isFalse);
    await tester.tap(find.text('Read details'));
    // The sheet slide-in starts on the first timed frame, so pump twice.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('About AI guidance'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('About AI guidance'), findsNothing);
    expect(cta().enabled, isFalse, reason: 'reading the sheet is not acknowledgement');

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump(const Duration(milliseconds: 100));
    expect(cta().enabled, isTrue);
  });

  testWidgets('challenges CTA reads Skip, then Continue after a pick',
      (tester) async {
    _phoneSize(tester);
    await tester.pumpWidget(_app(
      OnboardingFlowScreen(
        onFinished: (_) {},
        steps: [ChoiceChatStep.challenges(), const EndOfPhaseTestStep()],
      ),
      reduce: true,
    ));
    await tester.pump();
    await tester.pump();

    expect(find.text('Skip'), findsOneWidget);
    await tester.ensureVisible(find.text('Sleep better'));
    await tester.pump();
    await tester.tap(find.text('Sleep better'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    await tester.tap(find.text('Sleep better'));
    await tester.pump();
    expect(find.text('Skip'), findsOneWidget);
  });
}

/// Minimal end step for the single-screen tests above.
class EndOfPhaseTestStep extends OnboardingStep {
  const EndOfPhaseTestStep();

  @override
  String get id => 'test_end';

  @override
  StepKind get kind => StepKind.hero;

  @override
  bool get isFinal => true;

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) =>
      const Text('End of test flow');
}
