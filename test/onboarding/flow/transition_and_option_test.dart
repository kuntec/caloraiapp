import 'package:calorai/screens/v3/onboarding/flow/animated_option_card.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_transition.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/chat_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/hero_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/input_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  group('TransitionKind.choose', () {
    test('chat to chat is in place', () {
      expect(
        TransitionKind.choose(const UserNameStep(), const PersonalityStep()),
        TransitionKind.inPlace,
      );
      expect(
        TransitionKind.choose(const PersonalityStep(), const GoalStep()),
        TransitionKind.inPlace,
      );
    });

    test('hero or input screens push', () {
      expect(TransitionKind.choose(null, const IntroStep()), TransitionKind.push);
      expect(
        TransitionKind.choose(const IntroStep(), const RevealStep()),
        TransitionKind.push,
      );
      expect(
        TransitionKind.choose(const NameCompanionStep(), const UserNameStep()),
        TransitionKind.push,
      );
      expect(
        TransitionKind.choose(const UserNameStep(), const ReactionStep()),
        TransitionKind.push,
      );
      expect(
        TransitionKind.choose(const ReactionStep(), const PersonalityStep()),
        TransitionKind.push,
      );
    });
  });

  group('AnimatedOptionCard', () {
    testWidgets('tap calls onTap and selected shows a check', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(AnimatedOptionCard(
        label: 'Lose weight',
        icon: Icons.trending_down_rounded,
        selected: true,
        onTap: () => taps++,
      )));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('Lose weight'));
      expect(taps, 1);
    });

    testWidgets('unselected card shows no check', (tester) async {
      await tester.pumpWidget(_host(AnimatedOptionCard(
        label: 'Maintain',
        selected: false,
        onTap: () {},
      )));
      await tester.pump();
      expect(find.byIcon(Icons.check_rounded), findsNothing);
    });

    testWidgets('multi cards use a rounded-square check', (tester) async {
      await tester.pumpWidget(_host(AnimatedOptionCard(
        label: 'Eat out',
        selected: true,
        multi: true,
        onTap: () {},
      )));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });
  });

  group('AnimatedOptionGrid', () {
    const options = [
      OptionSpec(id: 'a', label: 'Cheerleader', clip: KaloClip.happy),
      OptionSpec(id: 'b', label: 'Gentle', clip: KaloClip.eating),
      OptionSpec(id: 'c', label: 'Straight', clip: KaloClip.talking),
      OptionSpec(id: 'd', label: 'Mindful', clip: KaloClip.talking),
    ];

    testWidgets('lays out two columns and reports the tapped id',
        (tester) async {
      tester.view.physicalSize = const Size(360 * 2, 800 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      final tapped = <String>[];
      await tester.pumpWidget(_host(AnimatedOptionGrid(
        options: options,
        selected: const {'b'},
        ready: true,
        onTap: tapped.add,
      )));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      final a = tester.getCenter(find.text('Cheerleader'));
      final b = tester.getCenter(find.text('Gentle'));
      expect(a.dy, closeTo(b.dy, 200), reason: 'same row for first two');
      expect(a.dx, lessThan(b.dx), reason: 'first column left of second');

      await tester.tap(find.text('Straight'));
      expect(tapped, ['c']);
    });
  });
}
