import 'package:calorai/screens/v3/onboarding/flow/onboarding_draft_store.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_controller.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_steps.dart';
import 'package:flutter_test/flutter_test.dart';

const List<String> _specOrder = [
  'intro', // 1
  'reveal', // 2
  'meet', // 3
  'name_companion', // 4
  'user_name', // 5
  'reaction', // 6
  'personality', // 7
  'goal', // 8
  'progress_info', // 9
  'tried_tracking', // 10
  'reminders_intro', // 11
  'reminder_prefs', // 12
  'meals_per_day', // 13
  'eating_schedule', // 14
  'fasting', // 15
  'eating_places', // 16
  'diet', // 17
  'allergies', // 18
  'hydration', // 19
  'health_guidance', // 20
  'challenges', // 21
  'profile_intro', // 22
  'gender', // 23
  'age', // 24
  'body', // 25
  'target_weight', // 26
  'activity', // 27
  'final', // 28
];

void main() {
  test('step ids are unique and non-empty', () {
    final ids = onboardingSteps.map((s) => s.id).toList();
    expect(ids.toSet().length, ids.length, reason: 'duplicate step id');
    expect(ids.every((id) => id.trim().isNotEmpty), isTrue);
  });

  test('all 28 screens are in spec order and the last one is the final step', () {
    final ids = onboardingSteps.map((s) => s.id).toList();
    expect(ids.length, 28);
    expect(ids, _specOrder);
    expect(onboardingSteps.last.isFinal, isTrue);
    expect(onboardingSteps.where((s) => s.isFinal).length, 1);
  });

  test('progress bar is hidden on screens 1-6 and shown from screen 7', () {
    for (var i = 0; i < 6; i++) {
      expect(onboardingSteps[i].showsProgress, isFalse, reason: 'screen ${i + 1}');
    }
    for (var i = 6; i < onboardingSteps.length; i++) {
      expect(onboardingSteps[i].showsProgress, isTrue, reason: 'screen ${i + 1}');
    }
  });

  test('progress is monotonic and within 0..3 across the flow', () {
    final c = OnboardingFlowController(steps: onboardingSteps, onFinished: (_) {});
    addTearDown(c.dispose);
    var last = -1.0;
    for (final step in onboardingSteps) {
      c.restore(OnboardingDraft(stepId: step.id, state: const OnboardingState()));
      final p = c.progress;
      expect(p, inInclusiveRange(0, 3), reason: step.id);
      if (step.showsProgress) {
        expect(p, greaterThan(last), reason: step.id);
        last = p;
      } else {
        expect(p, 0, reason: step.id);
      }
    }
    expect(last, 3.0);
    expect(onboardingSteps.last.id, 'final');
  });

  test('chat steps are the ones with a bubble', () {
    final chat = onboardingSteps.whereType<ChatStep>().map((s) => s.id).toList();
    expect(chat, [
      'user_name',
      'personality',
      'goal',
      'tried_tracking',
      'reminder_prefs',
      'meals_per_day',
      'eating_schedule',
      'fasting',
      'eating_places',
      'diet',
      'allergies',
      'hydration',
      'challenges',
      'gender',
      'age',
      'body',
      'target_weight',
      'activity',
    ]);
  });

  test('hero screens are 2, 3, 6, 11, 20, 22 and 28', () {
    final heroes = [
      for (var i = 0; i < onboardingSteps.length; i++)
        if (onboardingSteps[i].isHero) i + 1,
    ];
    expect(heroes, [2, 3, 6, 11, 20, 22, 28]);
  });

  test('multi-input steps require both inputs before the companion thumbs-up', () {
    final byId = {for (final s in onboardingSteps) s.id: s};
    expect(byId['eating_schedule']!.requiredInteractions, {'start', 'finish'});
    expect(byId['body']!.requiredInteractions, {'height', 'weight'});
    expect(byId['age']!.requiredInteractions, isEmpty, reason: 'one wheel');
  });
}
