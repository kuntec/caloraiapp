import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {bool reduce = false}) => MaterialApp(
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: c!,
      ),
      home: Scaffold(body: Center(child: child)),
    );

/// Parses the clips before the test pumps, since asset loading is real I/O.
Future<void> _warm(WidgetTester tester, Iterable<KaloClip> clips) =>
    tester.runAsync(() => Future.wait(clips.map(KaloCompositions.load)));

/// Lets the real event loop deliver the (already parsed) composition, then
/// pumps so the player applies it.
Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
  await tester.pump();
}

void main() {
  setUp(() => KaloCompositions.clear());

  testWidgets('a once clip reports completion and holds the last frame',
      (tester) async {
    await _warm(tester, [KaloClip.welcome]);
    var completed = 0;
    await tester.pumpWidget(_host(KaloLottie(
      clip: KaloClip.welcome,
      width: 200,
      onCompleted: () => completed++,
    )));
    await _settle(tester);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(completed, 0, reason: 'still playing');
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(completed, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(completed, 1, reason: 'reported once');
  });

  testWidgets('a loop clip keeps animating and never reports completion',
      (tester) async {
    await _warm(tester, [KaloClip.idle]);
    var completed = 0;
    await tester.pumpWidget(_host(KaloLottie(
      clip: KaloClip.idle,
      width: 200,
      onCompleted: () => completed++,
    )));
    await _settle(tester);
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    expect(completed, 0);
  });

  testWidgets('frozen shows the poster frame with no running ticker',
      (tester) async {
    await _warm(tester, [KaloClip.idle]);
    await tester.pumpWidget(_host(const KaloLottie(
      clip: KaloClip.idle,
      width: 200,
      frozen: true,
    )));
    await _settle(tester);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.transientCallbackCount, 0);
    expect(find.byType(KaloLottie), findsOneWidget);
  });

  testWidgets('reduced motion is static, and a once clip completes at once',
      (tester) async {
    await _warm(tester, [KaloClip.welcome, KaloClip.idle]);
    var completed = 0;
    await tester.pumpWidget(_host(
      KaloLottie(clip: KaloClip.welcome, width: 200, onCompleted: () => completed++),
      reduce: true,
    ));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(completed, 1);
    expect(tester.binding.transientCallbackCount, 0);

    await tester.pumpWidget(_host(
      const KaloLottie(clip: KaloClip.idle, width: 200),
      reduce: true,
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('switching the clip cross-fades to the new clip', (tester) async {
    await _warm(tester, [KaloClip.idle, KaloClip.talking]);
    await tester.pumpWidget(_host(const KaloLottie(clip: KaloClip.idle, width: 200)));
    await _settle(tester);
    await tester.pump();
    await tester.pumpWidget(_host(const KaloLottie(clip: KaloClip.talking, width: 200)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.byType(KaloLottie), findsOneWidget);
    final lottie = tester.widget<KaloLottie>(find.byType(KaloLottie));
    expect(lottie.clip, KaloClip.talking);
  });

  group('frame pacing', () {
    /// Counts value changes of the Lottie controller while pumping 16 ms frames.
    Future<int> changesOverOneSecond(WidgetTester tester) async {
      final controller = tester.widget<Lottie>(find.byType(Lottie)).controller!;
      var changes = 0;
      void count() => changes++;
      controller.addListener(count);
      for (var i = 0; i < 63; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      controller.removeListener(count);
      return changes;
    }

    testWidgets('a small looping clip advances about 30 times a second',
        (tester) async {
      await _warm(tester, [KaloClip.idle]);
      await tester.pumpWidget(_host(const KaloLottie(clip: KaloClip.idle, width: 100)));
      await _settle(tester);
      final changes = await changesOverOneSecond(tester);
      expect(changes, inInclusiveRange(27, 33));
    });

    testWidgets('a hero clip stays on the 60 fps controller', (tester) async {
      await _warm(tester, [KaloClip.idle]);
      await tester.pumpWidget(_host(const KaloLottie(clip: KaloClip.idle, width: 200)));
      await _settle(tester);
      final changes = await changesOverOneSecond(tester);
      expect(changes, greaterThanOrEqualTo(55));
    });

    testWidgets('a small once clip completes exactly once and holds the last frame',
        (tester) async {
      await _warm(tester, [KaloClip.welcome]);
      var completed = 0;
      await tester.pumpWidget(_host(KaloLottie(
        clip: KaloClip.welcome,
        width: 100,
        onCompleted: () => completed++,
      )));
      await _settle(tester);
      for (var i = 0; i < 300; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();
      expect(completed, 1);
      final controller = tester.widget<Lottie>(find.byType(Lottie)).controller!;
      expect(controller.value, 1.0, reason: 'holds the last frame');
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(completed, 1, reason: 'reported once');
      expect(controller.value, 1.0);
    });

    testWidgets('a frozen small clip never changes value', (tester) async {
      await _warm(tester, [KaloClip.idle]);
      await tester.pumpWidget(_host(const KaloLottie(
        clip: KaloClip.idle,
        width: 100,
        frozen: true,
      )));
      await _settle(tester);
      expect(await changesOverOneSecond(tester), 0);
    });

    testWidgets('reduced motion never changes the value of a small clip',
        (tester) async {
      await _warm(tester, [KaloClip.idle]);
      await tester.pumpWidget(_host(
        const KaloLottie(clip: KaloClip.idle, width: 100),
        reduce: true,
      ));
      await _settle(tester);
      expect(await changesOverOneSecond(tester), 0);
    });

    testWidgets('the success hero updates about 30 times a second', (tester) async {
      await _warm(tester, [KaloClip.success]);
      await tester.pumpWidget(_host(const KaloLottie(clip: KaloClip.success, width: 300)));
      await _settle(tester);
      final changes = await changesOverOneSecond(tester);
      expect(changes, inInclusiveRange(27, 33));
    });
  });

  group('effective fps', () {
    test('success is 30 fps at any width', () {
      expect(KaloClip.success.preferredFps, 30);
      expect(kaloEffectiveFps(KaloClip.success, 300), 30);
      expect(kaloEffectiveFps(KaloClip.success, 100), 30);
    });

    test('small widgets are 30 fps and heroes are 60 fps', () {
      expect(kaloEffectiveFps(KaloClip.idle, 68), 30);
      expect(kaloEffectiveFps(KaloClip.idle, 200), 60);
      expect(kaloEffectiveFps(KaloClip.welcome, 200), 60);
      expect(KaloClip.welcome.preferredFps, 60);
      expect(kaloEffectiveFps(KaloClip.processing, 200), 60);
    });

    test('an explicit override wins over the default', () {
      expect(kaloEffectiveFps(KaloClip.idle, 200, override: 30), 30);
      expect(kaloEffectiveFps(KaloClip.idle, 68, override: 60), 60);
      expect(kaloEffectiveFps(KaloClip.success, 300, override: 60), 60);
    });
  });

  group('smoothness', () {
    testWidgets('a parsed clip builds on the first frame, with no placeholder',
        (tester) async {
      await _warm(tester, [KaloClip.idle]);
      expect(KaloCompositions.peek(KaloClip.idle), isNotNull);
      await tester.pumpWidget(_host(const KaloLottie(clip: KaloClip.idle, width: 200)));
      await tester.pump();
      expect(find.byType(Lottie), findsOneWidget);
    });

    testWidgets('crossFade zero swaps clips directly, with no AnimatedSwitcher',
        (tester) async {
      await _warm(tester, [KaloClip.idle, KaloClip.talking]);
      await tester.pumpWidget(_host(const KaloLottie(
        clip: KaloClip.idle,
        width: 200,
        crossFade: Duration.zero,
      )));
      await _settle(tester);
      expect(find.byType(AnimatedSwitcher), findsNothing);
      await tester.pumpWidget(_host(const KaloLottie(
        clip: KaloClip.talking,
        width: 200,
        crossFade: Duration.zero,
      )));
      await tester.pump();
      expect(find.byType(AnimatedSwitcher), findsNothing);
      expect(find.byType(Lottie), findsOneWidget);
    });

    testWidgets('the default crossFade uses an AnimatedSwitcher', (tester) async {
      await _warm(tester, [KaloClip.idle]);
      await tester.pumpWidget(_host(const KaloLottie(clip: KaloClip.idle, width: 200)));
      await _settle(tester);
      expect(find.byType(AnimatedSwitcher), findsOneWidget);
    });
  });

  group('playback range', () {
    testWidgets('plays only its part once, holds the last frame, and reports once',
        (tester) async {
      await _warm(tester, [KaloClip.sideComplete]);
      var completed = 0;
      await tester.pumpWidget(_host(KaloLottie(
        clip: KaloClip.sideComplete,
        width: 200,
        range: const KaloRange(0, 0.5),
        onCompleted: () => completed++,
      )));
      await _settle(tester);
      final controller = tester.widget<Lottie>(find.byType(Lottie)).controller!;
      for (var i = 0; i < 75; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();
      expect(completed, 1);
      expect(controller.value, closeTo(0.5, 0.02), reason: 'holds the range end');
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(controller.value, closeTo(0.5, 0.02));
      expect(completed, 1);
    });
  });
}
