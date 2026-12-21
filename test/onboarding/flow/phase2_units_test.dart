
import 'package:calorai/screens/v3/onboarding/flow/animated_option_card.dart';
import 'package:calorai/screens/v3/onboarding/flow/animated_speech_bubble.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_info_widgets.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/wheel_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {bool reduce = false}) => MaterialApp(
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: c!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: child)),
      ),
    );

void main() {
  group('wheel window', () {
    test('8:00 am to 6:00 pm is 10 hours', () {
      expect(eatingWindowHours(480, 1080), 10);
      expect(formatWindowHours(eatingWindowHours(480, 1080)), '10h');
    });

    test('half hours are shown with one decimal', () {
      expect(formatWindowHours(eatingWindowHours(480, 1110)), '10.5h');
    });

    test('overnight window wraps past midnight', () {
      // 10:00 pm to 6:00 am
      expect(eatingWindowHours(1320, 360), 8);
    });

    test('equal start and finish is invalid (0 hours)', () {
      expect(eatingWindowHours(600, 600), 0);
    });

    test('clock labels', () {
      expect(formatClock(480), '8:00 am');
      expect(formatClock(1080), '6:00 pm');
      expect(formatClock(0), '12:00 am');
      expect(formatClock(720), '12:00 pm');
    });

    test('default wheel values match the spec (8:00 am, 6:00 pm)', () {
      expect(eatStartOptions.contains(480), isTrue);
      expect(eatEndOptions.contains(1080), isTrue);
      expect(eatStartOptions.first, 300);
      expect(eatStartOptions.last, 660);
      expect(eatEndOptions.first, 720);
      expect(eatEndOptions.last, 1380);
    });
  });

  group('tilt-in', () {
    test('starts at -10 degrees and scale 0.9', () {
      final v = tiltInTransform(0);
      expect(v.angle, closeTo(-10 * 3.141592653589793 / 180, 1e-9));
      expect(v.scale, closeTo(0.9, 1e-9));
    });

    test('settles at 0 degrees and scale 1', () {
      final v = tiltInTransform(1);
      expect(v.angle, closeTo(0, 1e-9));
      expect(v.scale, closeTo(1, 1e-9));
    });

    testWidgets('the card child is visible after the entrance', (tester) async {
      await tester.pumpWidget(_host(const TiltInCard(child: Text('Chart card'))));
      await tester.pump(TiltInCard.duration + const Duration(milliseconds: 50));
      expect(find.text('Chart card'), findsOneWidget);
      final t = tester.widget<Transform>(find.byType(Transform).first);
      expect(t.transform.storage[0], closeTo(1, 1e-6), reason: 'scale settles to 1');
    });
  });

  group('option cards', () {
    testWidgets('a non-selected card shows its poster frame (frozen, no ticking)',
        (tester) async {
      await tester.pumpWidget(_host(SizedBox(
        width: 160,
        height: 200,
        child: AnimatedOptionCard(
          label: 'Gentle & kind',
          clip: KaloClip.goodbye,
          tall: true,
          selected: false,
          onTap: () {},
        ),
      )));
      await tester.pump();
      final lottie = tester.widget<KaloLottie>(find.byType(KaloLottie));
      expect(lottie.clip, KaloClip.goodbye);
      expect(lottie.frozen, isTrue);
    });

    testWidgets('the selected card animates', (tester) async {
      await tester.pumpWidget(_host(SizedBox(
        width: 160,
        height: 200,
        child: AnimatedOptionCard(
          label: 'Cheerleader',
          clip: KaloClip.happy,
          tall: true,
          selected: true,
          onTap: () {},
        ),
      )));
      await tester.pump();
      final lottie = tester.widget<KaloLottie>(find.byType(KaloLottie));
      expect(lottie.clip, KaloClip.happy);
      expect(lottie.frozen, isFalse);
    });
  });

  group('speech bubble height', () {
    const question = 'How should I talk to you?';
    const reply = "You've got this! I'll cheer every win.";
    const reserve = [question, reply];

    Future<double> bubbleHeight(WidgetTester tester, String text) async {
      await tester.pumpWidget(_host(
        SizedBox(
          width: 300,
          child: AnimatedSpeechBubble(
            text: text,
            reserveTexts: reserve,
            minLines: 2,
          ),
        ),
        reduce: true,
      ));
      await tester.pump();
      return tester.getSize(find.byKey(const ValueKey('speech-bubble-surface'))).height;
    }

    testWidgets('height is identical before and after the reply replaces the question',
        (tester) async {
      final before = await bubbleHeight(tester, question);
      final after = await bubbleHeight(tester, reply);
      expect(after, before);
    });

    testWidgets('a two-line minimum reserves at least two lines', (tester) async {
      final one = await bubbleHeight(tester, 'Hi');
      final oneLineText = tester.widget<Text>(find.text('Hi').first).style!;
      final lineHeight = (oneLineText.fontSize ?? 14) * (oneLineText.height ?? 1.2);
      expect(one, greaterThan(lineHeight * 2 - 1));
    });
  });
}
