import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_companion.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_companion_layer.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_screen.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/companion_scope.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_continue_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _ms(WidgetTester tester, int ms) async {
  await tester.pump(Duration(milliseconds: ms));
}

void main() {
  group('companion state machine', () {
    testWidgets('a supported step waits 280 ms, then plays side_enter',
        (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true);
      await _ms(tester, 279);
      expect(c.phase, CompanionPhase.hidden);
      await _ms(tester, 2);
      expect(c.phase, CompanionPhase.entering);
      expect(c.clip, KaloClip.sideEnter);
    });

    testWidgets('side_enter then becomes side_watch', (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);
      expect(c.phase, CompanionPhase.watching);
      expect(c.clip, KaloClip.sideWatch);
    });

    testWidgets('a valid answer with an unsupported next step plays the full side_complete, once',
        (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);

      c.answerValid();
      expect(c.clip, KaloClip.sideComplete);
      expect(c.thumbsUpOnly, isFalse, reason: 'the full clip hops off');

      c.answerValid();
      expect(c.clip, KaloClip.sideComplete, reason: 'later triggers are ignored');

      c.clipCompleted(KaloClip.sideComplete);
      expect(c.phase, CompanionPhase.hidden);
      await _ms(tester, 2000);
      expect(c.phase, CompanionPhase.hidden, reason: 'nothing re-enters without a new step');
    });

    testWidgets('with a supported next step, a valid answer plays only the thumbs-up, then watches with a 200 ms cross-fade',
        (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true, nextSupported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);

      c.answerValid();
      expect(c.clip, KaloClip.sideComplete);
      expect(c.thumbsUpOnly, isTrue);

      c.clipCompleted(KaloClip.sideComplete);
      expect(c.phase, CompanionPhase.watching, reason: 'stays on the screen');
      expect(c.clip, KaloClip.sideWatch);
      expect(c.clipFade, const Duration(milliseconds: 200));
    });

    testWidgets('a carried-over companion keeps watching and does not replay side_enter',
        (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true, nextSupported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);
      c.answerValid();
      c.clipCompleted(KaloClip.sideComplete);

      c.stepEntered(supported: true, nextSupported: false, prevSupported: true);
      expect(c.clip, KaloClip.sideWatch, reason: 'no side_enter');
      expect(c.phase, CompanionPhase.watching);

      c.answerValid();
      expect(c.clip, KaloClip.sideComplete, reason: 'the next answer triggers again');
    });

    testWidgets('a step change during the thumbs-up waits, then exits if the new step is unsupported',
        (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true, nextSupported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);
      c.answerValid();

      c.stepEntered(supported: false);
      expect(c.clip, KaloClip.sideComplete, reason: 'the thumbs-up finishes first');
      c.clipCompleted(KaloClip.sideComplete);
      expect(c.clip, KaloClip.sideExit);
      c.clipCompleted(KaloClip.sideExit);
      expect(c.phase, CompanionPhase.hidden);
    });

    testWidgets('a step change during the thumbs-up stays if the new step is supported',
        (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true, nextSupported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);
      c.answerValid();

      c.stepEntered(supported: true);
      c.clipCompleted(KaloClip.sideComplete);
      expect(c.clip, KaloClip.sideWatch);
    });

    testWidgets('Continue with an unsupported next step starts side_exit at once and fades out',
        (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);

      c.continuePressed();
      expect(c.clip, KaloClip.sideExit);
      expect(c.fadingOut, isTrue);
      c.clipCompleted(KaloClip.sideExit);
      expect(c.phase, CompanionPhase.hidden);
      expect(c.fadingOut, isFalse);
    });

    testWidgets('Continue with a supported next step plays the thumbs-up',
        (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true, nextSupported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);
      c.continuePressed();
      expect(c.thumbsUpOnly, isTrue);
    });

    testWidgets('a valid answer waits until every required input was touched',
        (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(
        supported: true,
        nextSupported: true,
        required: const {'height', 'weight'},
      );
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);

      c.touch('height');
      c.answerValid();
      expect(c.clip, KaloClip.sideWatch, reason: 'only one input touched');

      c.touch('weight');
      c.answerValid();
      expect(c.clip, KaloClip.sideComplete);
    });

    testWidgets('Continue ignores the required inputs', (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true, required: const {'start', 'finish'});
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);
      c.continuePressed();
      expect(c.clip, KaloClip.sideExit);
    });

    testWidgets('back stays on a supported previous step, and exits otherwise',
        (tester) async {
      final stay = OnboardingCompanionController();
      addTearDown(stay.dispose);
      stay.stepEntered(supported: true, prevSupported: true);
      await _ms(tester, 300);
      stay.clipCompleted(KaloClip.sideEnter);
      stay.backPressed();
      expect(stay.clip, KaloClip.sideWatch, reason: 'the previous step supports it');

      final leave = OnboardingCompanionController();
      addTearDown(leave.dispose);
      leave.stepEntered(supported: true, prevSupported: false);
      await _ms(tester, 300);
      leave.clipCompleted(KaloClip.sideEnter);
      leave.backPressed();
      expect(leave.clip, KaloClip.sideExit);
      leave.clipCompleted(KaloClip.sideExit);
      expect(leave.phase, CompanionPhase.hidden);
    });

    testWidgets('a step change while watching to an unsupported step exits, then stays hidden',
        (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);
      c.stepEntered(supported: false);
      expect(c.clip, KaloClip.sideExit);
      c.clipCompleted(KaloClip.sideExit);
      await _ms(tester, 1000);
      expect(c.phase, CompanionPhase.hidden);
    });

    testWidgets('a step change during a full side_complete waits, then enters the next step',
        (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);
      c.answerValid();

      c.stepEntered(supported: true);
      expect(c.clip, KaloClip.sideComplete, reason: 'not cut');
      c.clipCompleted(KaloClip.sideComplete);
      expect(c.phase, CompanionPhase.hidden);
      await _ms(tester, 279);
      expect(c.phase, CompanionPhase.hidden);
      await _ms(tester, 2);
      expect(c.clip, KaloClip.sideEnter);
    });

    testWidgets('rapid step changes are latest-wins', (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);
      c.stepEntered(supported: false);
      c.stepEntered(supported: true);
      c.stepEntered(supported: false);
      expect(c.clip, KaloClip.sideExit, reason: 'one clip at a time, nothing queued');
      c.clipCompleted(KaloClip.sideExit);
      await _ms(tester, 1000);
      expect(c.phase, CompanionPhase.hidden);
    });

    testWidgets('reduced motion keeps the companion hidden', (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.setReduceMotion(true);
      c.stepEntered(supported: true);
      await _ms(tester, 1000);
      expect(c.phase, CompanionPhase.hidden);
      expect(c.supported, isFalse);
    });

    testWidgets('turning reduced motion on hides a visible companion', (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true);
      await _ms(tester, 300);
      c.setReduceMotion(true);
      expect(c.phase, CompanionPhase.hidden);
    });

    testWidgets('no room exits; room returns it', (tester) async {
      final c = OnboardingCompanionController();
      addTearDown(c.dispose);
      c.stepEntered(supported: true);
      await _ms(tester, 300);
      c.clipCompleted(KaloClip.sideEnter);
      c.setRoom(false);
      expect(c.clip, KaloClip.sideExit);
      c.clipCompleted(KaloClip.sideExit);
      expect(c.phase, CompanionPhase.hidden);
      c.setRoom(true);
      await _ms(tester, 300);
      expect(c.clip, KaloClip.sideEnter);
    });

    testWidgets('dispose cancels the pending enter', (tester) async {
      final c = OnboardingCompanionController();
      c.stepEntered(supported: true);
      c.dispose();
      await _ms(tester, 1000);
      expect(tester.takeException(), isNull);
    });
  });

  group('companion layer', () {
    test('ONE size per device: 3:4 at 40% of the short side (120-170 wide), never shrunk', () {
      final big = OnboardingCompanionLayer.sizeFor(screen: const Size(411, 891));
      expect(big.width, closeTo(164.4, 0.5));
      expect(big.height, closeTo(219.2, 0.5));

      final small = OnboardingCompanionLayer.sizeFor(screen: const Size(360, 640));
      expect(small.width, closeTo(144, 0.01));
      expect(small.height, closeTo(192, 0.01));

      // Same device => same size, whatever the screen's content (no band input).
      expect(OnboardingCompanionLayer.sizeFor(screen: const Size(411, 891)), big);

      // Clamped on very small and very large screens.
      expect(OnboardingCompanionLayer.sizeFor(screen: const Size(240, 400)).width, 120);
      expect(OnboardingCompanionLayer.sizeFor(screen: const Size(800, 1200)).width, 170);
    });

    testWidgets('nothing is drawn before the content has been measured',
        (tester) async {
      final controller = OnboardingCompanionController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Stack(children: [
          OnboardingCompanionLayer(controller: controller),
        ])),
      ));
      controller.stepEntered(supported: true);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(KaloLottie), findsNothing);
    });
  });

  group('companion placement on every supported step', () {
    const supportedIds = [
      'name_companion', 'user_name', 'personality', 'goal', 'tried_tracking',
      'reminder_prefs', 'meals_per_day', 'eating_schedule', 'fasting',
      'eating_places', 'allergies', 'hydration', 'gender', 'age', 'body',
    ];
    const keyboardIds = {'name_companion', 'user_name'};

    Future<void> pumpStep(
      WidgetTester tester,
      OnboardingStep step,
      Size size, {
      double keyboard = 0,
    }) async {
      tester.view.physicalSize = size * 1;
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      // Unmount first so each run starts from a fresh flow.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(
        home: OnboardingFlowScreen(
          onFinished: (_) {},
          steps: [step],
          initial: const OnboardingState(companionName: 'Kalo', userName: 'Sara'),
        ),
      ));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2500));
      await tester.pump();
    }

    /// The companion is the Kalo inside the layer (the chat avatar is also one).
    Finder companionFinder() => find.descendant(
          of: find.byType(OnboardingCompanionLayer),
          matching: find.byType(KaloLottie),
        );

    /// Checks the fixed-size rule for one step at one size: the companion is
    /// shown exactly when its full-size visible part clears the step's tight
    /// content bounds, and then it has the one size of the device, fully on
    /// screen and above the CTA. Returns (shown, companion height).
    Future<({bool shown, double height})> checkStep(
      WidgetTester tester,
      OnboardingStep step,
      Size size, {
      double keyboard = 0,
      required String label,
    }) async {
      await pumpStep(tester, step, size, keyboard: keyboard);
      final cta = tester.getRect(find.byType(OnboardingContinueButton));
      final probe = tester.renderObject<CompanionProbeRender>(
          find.byType(CompanionContentProbe));
      final content = probe.tightBoundsGlobal() ??
          tester.getRect(find.byType(CompanionContentProbe));
      final areaBottom = cta.top - 8; // the step area ends above the CTA padding
      final want = OnboardingCompanionLayer.sizeFor(screen: size);
      final box = Rect.fromLTWH(size.width - want.width,
          areaBottom - want.height, want.width, want.height);
      final expected = OnboardingCompanionLayer.fits(box, content);
      final shown = companionFinder().evaluate().isNotEmpty;
      debugPrint('GEOM $label ${step.id} content.bottom='
          '${content.bottom.toStringAsFixed(1)} box.top='
          '${box.top.toStringAsFixed(1)} shown=$shown');
      expect(shown, expected,
          reason: '$label ${step.id}: shown iff the full-size companion fits');
      if (!shown) return (shown: false, height: 0.0);
      final companion = tester.getRect(companionFinder());
      expect(companion.size.width, closeTo(want.width, 0.01),
          reason: "$label ${step.id}: the one width");
      expect(companion.size.height, closeTo(want.height, 0.01), reason: '$label ${step.id}: the one size');
      expect(OnboardingCompanionLayer.visibleRectFor(companion).overlaps(content),
          isFalse, reason: '$label ${step.id}: no intersection');
      expect(companion.bottom, lessThanOrEqualTo(cta.top + 0.5),
          reason: '$label ${step.id}: above the CTA');
      expect(companion.top >= 0 && companion.bottom <= size.height, isTrue,
          reason: '$label ${step.id}: fully on screen');
      return (shown: true, height: companion.height);
    }

    for (final id in supportedIds) {
      testWidgets('$id: fixed-size rule at 411x891 and 360x640', (tester) async {
        final step = onboardingSteps.firstWhere((s) => s.id == id);
        await checkStep(tester, step, const Size(411, 891), label: '411x891');
        await checkStep(tester, step, const Size(360, 640), label: '360x640');
        if (keyboardIds.contains(id)) {
          await checkStep(tester, step, const Size(411, 891), keyboard: 300, label: '411x891 kb');
          await checkStep(tester, step, const Size(360, 640), keyboard: 280, label: '360x640 kb');
        }
      });
    }

    testWidgets('step 8 at 411x891 has the full-size companion', (tester) async {
      final step = onboardingSteps.firstWhere((s) => s.id == 'goal');
      final result = await checkStep(tester, step, const Size(411, 891), label: 'step8');
      expect(result.shown, isTrue);
      expect(result.height, greaterThanOrEqualTo(180));
    });
  });

  group('supported steps', () {
    test('the supportsCompanion list matches the table', () {
      final supported = onboardingSteps
          .where((s) => s.supportsCompanion)
          .map((s) => s.id)
          .toList();
      expect(supported, [
        'name_companion', // 4
        'user_name', // 5
        'personality', // 7
        'goal', // 8
        'tried_tracking', // 10
        'reminder_prefs', // 12
        'meals_per_day', // 13
        'eating_schedule', // 14
        'fasting', // 15
        'eating_places', // 16
        'allergies', // 18
        'hydration', // 19
        'gender', // 23
        'age', // 24
        'body', // 25
      ]);
    });

    testWidgets('no RenderFlex overflow on any supported step at 360x640, text scale 1.3',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final step in onboardingSteps.where((s) => s.supportsCompanion)) {
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.3),
            ),
            child: child!,
          ),
          home: OnboardingFlowScreen(
            onFinished: (_) {},
            steps: [step],
            initial: const OnboardingState(companionName: 'Kalo', userName: 'Sara'),
          ),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull, reason: step.id);
      }
    });
  });
}
