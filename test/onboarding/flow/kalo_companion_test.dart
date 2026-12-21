import 'package:calorai/screens/v3/onboarding/flow/kalo_chat_avatar.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {bool reduce = false}) => MaterialApp(
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: c!,
      ),
      home: Scaffold(body: Align(alignment: Alignment.bottomRight, child: child)),
    );

Future<void> _warm(WidgetTester tester, Iterable<KaloClip> clips) =>
    tester.runAsync(() => Future.wait(clips.map(KaloCompositions.load)));

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
  await tester.pump();
}

KaloClip? _clip(WidgetTester tester) {
  final found = find.byType(KaloLottie);
  if (found.evaluate().isEmpty) return null;
  return tester.widget<KaloLottie>(found.first).clip;
}

void main() {
  setUp(() => KaloCompositions.clear());

  group('chat avatar', () {
    testWidgets('talking -> base -> reaction (once) -> base', (tester) async {
      await _warm(tester, [KaloClip.idle, KaloClip.talking, KaloClip.happy]);
      await tester.pumpWidget(_host(const KaloChatAvatar(base: KaloClip.idle, talking: true)));
      await _settle(tester);
      expect(_clip(tester), KaloClip.talking);

      await tester.pumpWidget(_host(const KaloChatAvatar(base: KaloClip.idle)));
      await _settle(tester);
      expect(_clip(tester), KaloClip.idle);

      await tester.pumpWidget(_host(const KaloChatAvatar(base: KaloClip.idle, reactionTick: 1)));
      await _settle(tester);
      expect(_clip(tester), KaloClip.happy);
      final reaction = tester.widget<KaloLottie>(find.byType(KaloLottie).first);
      expect(reaction.repeat, isFalse, reason: 'the reaction plays once');

      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      await tester.pump();
      expect(_clip(tester), KaloClip.idle, reason: 'back to the base clip');
    });

    testWidgets('a base change shows the new base clip', (tester) async {
      await _warm(tester, [KaloClip.walking, KaloClip.workout, KaloClip.happy]);
      await tester.pumpWidget(_host(const KaloChatAvatar(base: KaloClip.walking)));
      await _settle(tester);
      expect(_clip(tester), KaloClip.walking);
      await tester.pumpWidget(_host(const KaloChatAvatar(base: KaloClip.workout)));
      await _settle(tester);
      expect(_clip(tester), KaloClip.workout);
    });
  });
}
