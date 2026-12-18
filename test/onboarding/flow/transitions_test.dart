import 'package:calorai/screens/v3/onboarding/flow/onboarding_transition.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/chat_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/hero_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/input_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _tr(
  String key,
  String label, {
  required TransitionKind kind,
  bool outgoingHero = false,
  bool incomingHero = false,
}) =>
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 300,
          height: 400,
          child: OnboardingTransition(
            page: Text(label),
            pageKey: key,
            forward: true,
            kind: kind,
            reduceMotion: false,
            outgoingHero: outgoingHero,
            incomingHero: incomingHero,
          ),
        ),
      ),
    );

/// Opacity of the widget showing [label]: the nearest Opacity wrapper, or 1.
double _opacityOf(WidgetTester tester, String label) {
  if (find.text(label).evaluate().isEmpty) return 0; // gone
  final wrappers = find.ancestor(
    of: find.text(label),
    matching: find.byType(Opacity),
  );
  if (wrappers.evaluate().isEmpty) return 1;
  return tester.widget<Opacity>(wrappers.first).opacity;
}

void main() {
  group('transition choice', () {
    test('hero to hero is a fade-through; chat to chat stays in place', () {
      expect(
        TransitionKind.choose(const RevealStep(), const MeetStep()),
        TransitionKind.fadeThrough,
      );
      expect(
        TransitionKind.choose(const UserNameStep(), const PersonalityStep()),
        TransitionKind.inPlace,
      );
    });

    test('a hero on one side pushes', () {
      expect(
        TransitionKind.choose(const MeetStep(), const NameCompanionStep()),
        TransitionKind.push,
      );
      expect(
        TransitionKind.choose(const GoalStep(), const MeetStep()),
        TransitionKind.push,
      );
    });
  });

  testWidgets('hero to hero: fade-through with no slide', (tester) async {
    await tester.pumpWidget(_tr('a', 'A', kind: TransitionKind.fadeThrough, outgoingHero: true));
    await tester.pumpWidget(_tr('b', 'B', kind: TransitionKind.fadeThrough, incomingHero: true));
    await tester.pump(Duration.zero);
    await tester.pump(const Duration(milliseconds: 60));
    for (final t in tester.widgetList<FractionalTranslation>(find.descendant(
      of: find.byType(OnboardingTransition),
      matching: find.byType(FractionalTranslation),
    ))) {
      expect(t.translation, Offset.zero, reason: 'no slide');
    }
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('hero to hero: the outgoing hero is gone by 35% of the transition',
      (tester) async {
    await tester.pumpWidget(_tr('a', 'A', kind: TransitionKind.fadeThrough, outgoingHero: true));
    await tester.pumpWidget(_tr('b', 'B', kind: TransitionKind.fadeThrough, incomingHero: true));
    await tester.pump(Duration.zero);
    await tester.pump(const Duration(milliseconds: 126)); // 35% of 360 ms
    expect(_opacityOf(tester, 'A'), lessThanOrEqualTo(0.05));
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('one hero at a time: the two heroes never both show above 10%',
      (tester) async {
    await tester.pumpWidget(_tr('a', 'A', kind: TransitionKind.fadeThrough, outgoingHero: true));
    await tester.pumpWidget(_tr('b', 'B', kind: TransitionKind.fadeThrough, incomingHero: true));
    await tester.pump(Duration.zero);
    for (var i = 0; i < 26; i++) {
      await tester.pump(const Duration(milliseconds: 14));
      final both = [_opacityOf(tester, 'A'), _opacityOf(tester, 'B')];
      expect(both.reduce((a, b) => a < b ? a : b), lessThanOrEqualTo(0.1),
          reason: 'sample ${i + 1}');
    }
  });

  testWidgets('a hero on one side fades out by 40% of a push (outgoing hero)',
      (tester) async {
    await tester.pumpWidget(_tr('a', 'A-hero', kind: TransitionKind.push, incomingHero: true));
    await tester.pumpWidget(_tr('b', 'B-chat', kind: TransitionKind.push, outgoingHero: true));
    await tester.pump(Duration.zero);
    await tester.pump(const Duration(milliseconds: 112)); // 40% of 280 ms
    expect(_opacityOf(tester, 'A-hero'), lessThanOrEqualTo(0.1));
    expect(_opacityOf(tester, 'B-chat'), 1);
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('a hero on one side fades in from 40% of a push (incoming hero)',
      (tester) async {
    await tester.pumpWidget(_tr('a', 'A-chat', kind: TransitionKind.push));
    await tester.pumpWidget(_tr('b', 'B-hero', kind: TransitionKind.push, incomingHero: true));
    await tester.pump(Duration.zero);
    await tester.pump(const Duration(milliseconds: 112));
    expect(_opacityOf(tester, 'B-hero'), lessThanOrEqualTo(0.1));
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('chat to chat is unchanged: an in-place swap, no slide', (tester) async {
    await tester.pumpWidget(_tr('chat-page', 'A', kind: TransitionKind.inPlace));
    await tester.pumpWidget(_tr('chat-page', 'B', kind: TransitionKind.inPlace));
    await tester.pump(Duration.zero);
    await tester.pump(const Duration(milliseconds: 100));
    for (final t in tester.widgetList<FractionalTranslation>(find.descendant(
      of: find.byType(OnboardingTransition),
      matching: find.byType(FractionalTranslation),
    ))) {
      expect(t.translation, Offset.zero);
    }
    expect(find.text('B'), findsOneWidget);
  });
}
