import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:calorai/screens/v3/onboarding/flow/companion_gaze.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_companion.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_companion_layer.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_screen.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/chat_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/input_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

/// Pumps [ms] of fake time in 16 ms frames. A single long pump advances the
/// clock in one frame, so tweens would skip their middle.
Future<void> pumpMs(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 16) {
    await tester.pump(Duration(milliseconds: math.min(16, ms - t)));
  }
}

void main() {
  group('gazeOffsetFor', () {
    const eye = Offset(100, 100);

    test('a tap to the right moves the pupil right, with strength from distance', () {
      final g = gazeOffsetFor(eyeCenterGlobal: eye, tapGlobal: const Offset(300, 100));
      expect(g.dx, closeTo(9 * 0.8, 1e-9), reason: '200 px away: strength 0.8');
      expect(g.dy, closeTo(0, 1e-9));
    });

    test('a tap left and above moves the pupil left and up', () {
      final g = gazeOffsetFor(eyeCenterGlobal: eye, tapGlobal: const Offset(0, 0));
      expect(g.dx, lessThan(0));
      expect(g.dy, lessThan(0));
      expect(g.distance, closeTo(9 * (math.sqrt(2) * 100 / 250), 1e-9));
    });

    test('a tap right and below moves the pupil right and down', () {
      final g = gazeOffsetFor(eyeCenterGlobal: eye, tapGlobal: const Offset(300, 300));
      expect(g.dx, greaterThan(0));
      expect(g.dy, greaterThan(0));
    });

    test('a tap on the eye returns zero', () {
      expect(gazeOffsetFor(eyeCenterGlobal: eye, tapGlobal: eye), Offset.zero);
    });

    test('strength is clamped: near taps keep at least 35%, far taps cap at full', () {
      final near = gazeOffsetFor(eyeCenterGlobal: eye, tapGlobal: const Offset(101, 100));
      expect(near.distance, closeTo(9 * 0.35, 1e-9));
      final far = gazeOffsetFor(eyeCenterGlobal: eye, tapGlobal: const Offset(2100, 100));
      expect(far.distance, closeTo(9, 1e-9));
    });
  });

  group('applyGaze', () {
    test('a zero gaze returns the authored value unchanged', () {
      expect(applyGaze(const Offset(3, -2), Offset.zero), const Offset(3, -2));
    });

    test('the result never exceeds the radius', () {
      final rng = math.Random(7);
      for (var i = 0; i < 500; i++) {
        final animated = Offset(rng.nextDouble() * 18 - 9, rng.nextDouble() * 18 - 9);
        final gaze = Offset(rng.nextDouble() * 18 - 9, rng.nextDouble() * 18 - 9);
        expect(applyGaze(animated, gaze).distance, lessThanOrEqualTo(10 + 1e-9));
      }
      expect(applyGaze(const Offset(8, 0), const Offset(8, 0)).distance, closeTo(10, 1e-9));
    });
  });

  group('pupil gaze moves the eyes (pixel proof on the real side_watch.json)', () {
    Future<LottieComposition> loadSideWatch() async {
      final bytes = File('assets/animations/side_watch.json').readAsBytesSync();
      return LottieComposition.fromBytes(bytes);
    }

    /// Renders one fixed frame of side_watch at 300x400 (1 px per composition
    /// unit) and returns raw RGBA bytes.
    Future<Uint8List> render(
        WidgetTester tester, LottieComposition c, LottieDelegates? delegates) async {
      final key = GlobalKey();
      final ctrl = AnimationController(vsync: tester, duration: c.duration, value: 0.5);
      addTearDown(ctrl.dispose);
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 300,
              height: 400,
              child: Lottie(
                composition: c,
                controller: ctrl,
                width: 300,
                height: 400,
                delegates: delegates,
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      final bytes = await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        return data!.buffer.asUint8List();
      });
      return bytes!;
    }

    int differing(Uint8List a, Uint8List b) {
      var n = 0;
      for (var i = 0; i < a.length; i += 4) {
        if ((a[i] - b[i]).abs() > 24 ||
            (a[i + 1] - b[i + 1]).abs() > 24 ||
            (a[i + 2] - b[i + 2]).abs() > 24) {
          n++;
        }
      }
      return n;
    }

    /// Centre of the pure-black pupil inside the LEFT eye only (the outline is
    /// green-black, so it is excluded). Box measured from a rendered frame.
    Offset leftPupil(Uint8List px) {
      var sx = 0.0, sy = 0.0, n = 0;
      for (var y = 165; y < 211; y++) {
        for (var x = 178; x < 221; x++) {
          final i = (y * 300 + x) * 4;
          if (px[i] < 30 && px[i + 1] < 30 && px[i + 2] < 30 && (px[i + 1] - px[i]) < 8 && px[i + 3] > 200) {
            sx += x;
            sy += y;
            n++;
          }
        }
      }
      return n == 0 ? const Offset(double.nan, double.nan) : Offset(sx / n, sy / n);
    }

    testWidgets('a gaze moves the pupils the way it points (right, left, down, up)',
        (tester) async {
      final c = await tester.runAsync(loadSideWatch) as LottieComposition;
      final base = leftPupil(await render(tester, c, null));
      final right = leftPupil(await render(tester, c, pupilGazeDelegates(const Offset(6, 0))));
      final left = leftPupil(await render(tester, c, pupilGazeDelegates(const Offset(-6, 0))));
      final down = leftPupil(await render(tester, c, pupilGazeDelegates(const Offset(0, 6))));
      final up = leftPupil(await render(tester, c, pupilGazeDelegates(const Offset(0, -6))));
      // ignore: avoid_print
      print('GAZEPX right=${right - base} left=${left - base} down=${down - base} up=${up - base}');
      expect(right.dx - base.dx, greaterThan(2), reason: 'gaze +x moves the pupil right');
      expect(left.dx - base.dx, lessThan(-2), reason: 'gaze -x moves the pupil left');
      expect(down.dy - base.dy, greaterThan(2), reason: 'gaze +y moves the pupil down');
      expect(up.dy - base.dy, lessThan(-2), reason: 'gaze -y moves the pupil up');
    });

    testWidgets('moving only the pupil LAYER position changes nothing (lottie ignores it)',
        (tester) async {
      final c = await tester.runAsync(loadSideWatch) as LottieComposition;
      final base = await render(tester, c, null);
      final viaLayer = await render(
        tester,
        c,
        LottieDelegates(values: [
          for (final name in kPupilKeyPaths)
            ValueDelegate.transformPosition(
              [name],
              callback: (info) => (info.startValue ?? Offset.zero) + const Offset(6, 0),
            ),
        ]),
      );
      // Documents the limitation that made the first approach a no-op.
      expect(differing(base, viaLayer), 0);
    });
  });

  group('companion size and visible part', () {
    test('one size: 40% of the short side, 120-170 wide, 4:3 tall', () {
      final phone = OnboardingCompanionLayer.sizeFor(screen: const Size(411, 891));
      expect(phone.width, closeTo(164.4, 0.01));
      expect(phone.height, closeTo(219.2, 0.01));
      final small = OnboardingCompanionLayer.sizeFor(screen: const Size(360, 640));
      expect(small.width, closeTo(144, 0.01));
      expect(OnboardingCompanionLayer.sizeFor(screen: const Size(200, 800)).width, 120);
      expect(OnboardingCompanionLayer.sizeFor(screen: const Size(1000, 800)).width, 170);
    });

    test('the visible part is the right 65% of the clip box', () {
      final visible = OnboardingCompanionLayer.visibleRectFor(
          const Rect.fromLTWH(100, 50, 300, 400));
      expect(visible.left, closeTo(100 + 0.35 * 300, 1e-9));
      expect(visible.right, 400);
      expect(visible.top, 50);
      expect(visible.bottom, 450);
    });

    test('a narrow centred content rect beside the companion does not block it', () {
      final box = Rect.fromLTWH(247, 538, 164, 219);
      const centred = Rect.fromLTWH(115, 200, 180, 300);
      expect(OnboardingCompanionLayer.fits(box, centred), isTrue);
      const fullWidth = Rect.fromLTWH(0, 200, 411, 400);
      expect(OnboardingCompanionLayer.fits(box, fullWidth), isFalse);
      expect(OnboardingCompanionLayer.fits(box, null), isTrue, reason: 'not measured');
    });
  });

  /// A layer in a 411x891 screen, watching (the enter clip is completed by hand).
  Future<OnboardingCompanionController> watchingHarness(
    WidgetTester tester, {
    bool reduce = false,
    bool completeEnter = true,
  }) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = OnboardingCompanionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: child!,
      ),
      home: Scaffold(
        body: Stack(children: [
          Positioned.fill(child: OnboardingCompanionLayer(controller: controller)),
        ]),
      ),
    ));
    // The scaffold normally sets this; the harness does it directly.
    controller.setReduceMotion(reduce);
    controller.stepEntered(supported: true);
    // After stepEntered, which resets the measurement. Top-left, so it never
    // overlaps the companion at the bottom-right.
    controller.contentBounds.value = const Rect.fromLTWH(0, 0, 120, 120);
    await pumpMs(tester, 300);
    if (completeEnter) controller.clipCompleted(KaloClip.sideEnter);
    await tester.pump();
    return controller;
  }

  Offset offsetOf(WidgetTester tester) =>
      tester.state<CompanionGazeState>(find.byType(CompanionGaze)).offset;

  Offset eyeOf(WidgetTester tester) {
    final r = tester.getRect(find.byType(CompanionGaze));
    return Offset(r.left + r.width * 222 / 300, r.top + r.height * 184 / 400);
  }

  group('gaze on the watching companion', () {
    testWidgets('a tap turns the eyes toward it, and they return to zero', (tester) async {
      final controller = await watchingHarness(tester);
      final eye = eyeOf(tester);

      controller.look(Offset(eye.dx + 120, eye.dy));
      await tester.pump();
      await pumpMs(tester, 160);
      expect(offsetOf(tester).dx, greaterThan(0), reason: 'looks right');
      await pumpMs(tester, 800);
      expect(offsetOf(tester).dx, greaterThan(0), reason: 'holds');

      await pumpMs(tester, 2500);
      expect(offsetOf(tester), Offset.zero, reason: 'back to the authored glances');
    });

    testWidgets('a tap on the other side turns the eyes the other way', (tester) async {
      final controller = await watchingHarness(tester);
      final eye = eyeOf(tester);

      controller.look(Offset(eye.dx + 120, eye.dy));
      await tester.pump();
      await pumpMs(tester, 300);
      final right = offsetOf(tester).dx;
      await pumpMs(tester, 2200);

      controller.look(Offset(eye.dx - 120, eye.dy));
      await tester.pump();
      await pumpMs(tester, 300);
      final left = offsetOf(tester).dx;
      expect(right, greaterThan(0));
      expect(left, lessThan(0));
    });

    testWidgets('a tap while entering is ignored', (tester) async {
      final controller = await watchingHarness(tester, completeEnter: false);
      controller.look(const Offset(300, 300));
      await pumpMs(tester, 400);
      expect(offsetOf(tester), Offset.zero);
    });

    testWidgets('a tap while exiting is ignored', (tester) async {
      final controller = await watchingHarness(tester);
      controller.stepEntered(supported: false);
      // stepEntered clears the measurement; keep the layer placed to watch the exit.
      controller.contentBounds.value = const Rect.fromLTWH(0, 0, 120, 120);
      await tester.pump();
      expect(controller.phase, CompanionPhase.exiting);
      controller.look(const Offset(300, 300));
      await pumpMs(tester, 400);
      expect(offsetOf(tester), Offset.zero);
    });

    testWidgets('reduced motion never shows the companion, so it never looks', (tester) async {
      final controller = await watchingHarness(tester, reduce: true);
      controller.look(const Offset(300, 300));
      await pumpMs(tester, 400);
      expect(find.byType(CompanionGaze), findsNothing);
      expect(find.byType(KaloLottie), findsNothing);
    });
  });

  group('the real screen', () {
    /// The companion's clip in the layer, or null while it is not drawn.
    KaloClip? companionClipOrNull(WidgetTester tester) {
      final finder = find.descendant(
        of: find.byType(OnboardingCompanionLayer),
        matching: find.byType(KaloLottie),
      );
      if (finder.evaluate().isEmpty) return null;
      return tester.widget<KaloLottie>(finder).clip;
    }

    /// Steps 16 ms at a time (fake time) until the companion plays side_watch.
    /// The bound makes a stuck companion fail fast instead of looping.
    Future<void> pumpUntilWatching(WidgetTester tester) async {
      for (var i = 0; i < 120; i++) {
        if (companionClipOrNull(tester) == KaloClip.sideWatch) return;
        await tester.pump(const Duration(milliseconds: 16));
      }
      fail('the companion never reached watching (clip: ${companionClipOrNull(tester)})');
    }

    Future<void> pumpFlow(WidgetTester tester, List<OnboardingStep> steps) async {
      tester.view.physicalSize = const Size(411, 891);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: OnboardingFlowScreen(
          onFinished: (_) {},
          steps: steps,
          initial: const OnboardingState(companionName: 'Kalo', userName: 'Sara'),
        ),
      ));
      await tester.pump();
      await tester.pump();
      await pumpUntilWatching(tester);
    }

    testWidgets('a real tap to the right turns the eyes right, to the left turns them left',
        (tester) async {
      await pumpFlow(tester, [NameCompanionStep(), UserNameStep()]);
      final eye = eyeOf(tester);

      await tester.tapAt(Offset(math.min(eye.dx + 40, 405), eye.dy));
      await tester.pump();
      await pumpMs(tester, 300);
      final right = offsetOf(tester).dx;
      await pumpMs(tester, 2200);
      expect(offsetOf(tester), Offset.zero, reason: 'back to zero after the hold');

      await tester.tapAt(const Offset(6, 500));
      await tester.pump();
      await pumpMs(tester, 300);
      final left = offsetOf(tester).dx;
      expect(right, greaterThan(0));
      expect(left, lessThan(0));
    });

    testWidgets('the Listener does not block the CTA underneath', (tester) async {
      await pumpFlow(tester, [NameCompanionStep(), UserNameStep()]);
      await tester.tap(find.text('Continue'));
      await pumpMs(tester, 2000);
      expect(find.text("Kalo! I like it. And what's your name?"), findsWidgets,
          reason: 'the Continue tap still navigates');
    });
  });
}
