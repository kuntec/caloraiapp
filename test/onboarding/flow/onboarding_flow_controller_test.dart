import 'package:calorai/screens/v3/onboarding/flow/onboarding_draft_store.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_controller.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  OnboardingFlowController makeController({OnboardingDraftStore? store}) {
    return OnboardingFlowController(
      steps: onboardingSteps,
      onFinished: (_) {},
      store: store,
    );
  }

  testWidgets('forward and back move through steps and reverse direction',
      (tester) async {
    final c = makeController();
    addTearDown(c.dispose);

    expect(c.index, 0);
    expect(c.isFirst, isTrue);

    c.back(); // no-op on the first step
    expect(c.index, 0);

    c.next();
    expect(c.index, 1);
    expect(c.forward, isTrue);

    await tester.pump(const Duration(milliseconds: 400));
    c.back();
    expect(c.index, 0);
    expect(c.forward, isFalse);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('navigation lock ignores a second next() during the lock',
      (tester) async {
    final c = makeController();
    addTearDown(c.dispose);

    c.next();
    c.next();
    expect(c.index, 1, reason: 'second next() during lock must be ignored');
    expect(c.navLocked, isTrue);

    await tester.pump(const Duration(milliseconds: 349));
    c.next();
    expect(c.index, 1, reason: 'still locked just before 350 ms');

    await tester.pump(const Duration(milliseconds: 2));
    expect(c.navLocked, isFalse);
    c.next();
    expect(c.index, 2);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('progress is hidden on steps 1-6 and monotonic after',
      (tester) async {
    final c = makeController();
    addTearDown(c.dispose);

    for (var i = 0; i < 6; i++) {
      expect(c.current.showsProgress, isFalse, reason: 'step ${i + 1}');
      expect(c.progress, 0);
      c.next();
      await tester.pump(const Duration(milliseconds: 400));
    }

    var last = -1.0;
    for (var i = 6; i < onboardingSteps.length; i++) {
      expect(c.current.showsProgress, isTrue, reason: 'step ${i + 1}');
      expect(c.progress, greaterThan(last), reason: 'step ${i + 1}');
      expect(c.progress, lessThanOrEqualTo(3.0));
      last = c.progress;
      c.next();
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(c.progress, 3.0, reason: 'final step completes the bar');
  });

  testWidgets('update() changes state and flags reset on navigation',
      (tester) async {
    final c = makeController();
    addTearDown(c.dispose);

    c.update((s) => s.copyWith(userName: 'Sara'));
    expect(c.state.userName, 'Sara');

    c.setFlag('x');
    expect(c.flag('x'), isTrue);
    c.next();
    expect(c.flag('x'), isFalse);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('finishing calls onFinished with the final state',
      (tester) async {
    OnboardingState? finished;
    final c = OnboardingFlowController(
      steps: const [_OneStep()],
      onFinished: (s) => finished = s,
    );
    addTearDown(c.dispose);
    c.update((s) => s.copyWith(goal: 'gain'));
    c.next();
    expect(finished?.goal, 'gain');
    expect(c.finished, isTrue);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('draft is saved after a step change and restored',
      (tester) async {
    final store = OnboardingDraftStore('draft@example.com');
    final c = makeController(store: store);
    addTearDown(c.dispose);

    // Walk to the personality step (index 6), one lock at a time.
    for (var i = 0; i < 6; i++) {
      c.next();
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(c.current.id, 'personality');

    await tester.runAsync(() async {
      c.update((s) => s.copyWith(userName: 'Ana', coachStyle: 'gentle'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    // Debounced state edit is written after 300 ms.
    c.update((s) => s.copyWith(goal: 'maintain'));
    await tester.pump(OnboardingDraftStore.debounce + const Duration(milliseconds: 10));

    final draft = await tester.runAsync(() => store.load());
    expect(draft, isNotNull);
    expect(draft!.stepId, 'personality');
    expect(draft.state.userName, 'Ana');
    expect(draft.state.coachStyle, 'gentle');
    expect(draft.state.goal, 'maintain');

    final restored = makeController(store: store);
    addTearDown(restored.dispose);
    restored.restore(draft);
    expect(restored.current.id, 'personality');
    expect(restored.state.userName, 'Ana');
  });

  test('draft load returns null for unknown or corrupt data', () async {
    SharedPreferences.setMockInitialValues({
      'ob_draft_v2_bad@example.com': 'not json',
    });
    final store = OnboardingDraftStore('bad@example.com');
    expect(await store.load(), isNull);
    expect(await store.load(), isNull);
    await store.clear();
  });

  test('clear() removes the saved draft', () async {
    final store = OnboardingDraftStore('clear@example.com');
    await store.save('goal', const OnboardingState(userName: 'Z'));
    expect(await store.load(), isNotNull);
    await store.clear();
    expect(await store.load(), isNull);
  });

  test('restore falls back to the first step for an unknown id', () {
    final c = makeController();
    c.restore(const OnboardingDraft(
        stepId: 'does_not_exist', state: OnboardingState()));
    expect(c.index, 0);
    c.dispose();
  });
}

class _OneStep extends OnboardingStep {
  const _OneStep();

  @override
  String get id => 'only';

  @override
  StepKind get kind => StepKind.hero;

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) =>
      const SizedBox.shrink();
}
