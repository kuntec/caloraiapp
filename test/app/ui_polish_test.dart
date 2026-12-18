import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_screen.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/choice_steps.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/profile_steps.dart';
import 'package:calorai/screens/v3/widgets/activity_cards.dart';
import 'package:calorai/screens/v3/widgets/confetti_burst.dart';
import 'package:calorai/screens/v3/widgets/kalo_mood.dart';
import 'package:calorai/screens/v3/widgets/kalo_name.dart';
import 'package:calorai/screens/v3/widgets/kalo_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('KaloName', () {
    test('defaults to Kalo, follows set(), blank falls back', () {
      KaloName.set('Kalo');
      expect(KaloName.value, 'Kalo');
      KaloName.set('  Pip ');
      expect(KaloName.value, 'Pip');
      KaloName.set('   ');
      expect(KaloName.value, 'Kalo');
    });

    test('load() reads the name saved in onboarding', () async {
      SharedPreferences.setMockInitialValues({KaloName.prefsKey: 'Mango'});
      await KaloName.load();
      expect(KaloName.value, 'Mango');
      KaloName.set('Kalo');
    });
  });

  group('kaloMoodFor', () {
    test('nothing logged', () {
      final m = kaloMoodFor(consumed: 0, goal: 2000, water: 0, waterGoal: 2000);
      expect(m.clip, KaloClip.waving);
    });
    test('on track, near goal, over goal, water done', () {
      expect(kaloMoodFor(consumed: 800, goal: 2000, water: 500, waterGoal: 2000).message,
          contains('1200 kcal left'));
      expect(kaloMoodFor(consumed: 1900, goal: 2000, water: 500, waterGoal: 2000).clip,
          KaloClip.happy);
      expect(kaloMoodFor(consumed: 1900, goal: 2000, water: 2000, waterGoal: 2000).clip,
          KaloClip.dancing);
      expect(kaloMoodFor(consumed: 2400, goal: 2000, water: 0, waterGoal: 2000).clip,
          KaloClip.thinking);
      expect(kaloMoodFor(consumed: 500, goal: 2000, water: 2000, waterGoal: 2000).clip,
          KaloClip.drinking);
    });
  });

  testWidgets('the water glass fills with the goal and shows a tick when full',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: Center(child: WaterGlass(fraction: 0.5)))));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    final box = tester.widget<FractionallySizedBox>(find.byType(FractionallySizedBox));
    expect(box.heightFactor, closeTo(0.5, 0.01));

    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: Center(child: WaterGlass(fraction: 1.7)))));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('confetti plays once, then reports done', (tester) async {
    var done = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ConfettiBurst(onDone: () => done++)),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('confetti')), findsOneWidget);
    expect(done, 0);
    await tester.pump(const Duration(seconds: 2));
    expect(done, 1);
  });

  testWidgets('a toast with confetti shows the message and the confetti', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showKaloToast(context, message: '7-day streak!', confetti: true),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('7-day streak!'), findsOneWidget);
    expect(find.byKey(const ValueKey('confetti')), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  group('onboarding', () {
    Future<void> pumpStep(WidgetTester tester, step) async {
      tester.view.physicalSize = const Size(411, 891);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: OnboardingFlowScreen(
          onFinished: (_) {},
          steps: [step],
          initial: const OnboardingState(
            userName: 'Sara', goal: 'lose', gender: 'female', age: 30, heightCm: 165,
            weightKg: 70, targetWeightKg: 65, activity: 'light',
          ),
        ),
      ));
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    testWidgets('Kalo reacts to an answer with a short line, and the pick counts at once',
        (tester) async {
      await pumpStep(tester, ChoiceChatStep.hydration());
      await tester.tap(find.text('Not sure'));
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text('No problem. Tracking it will show you.'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the plan shows a graph, confetti, and how it was calculated', (tester) async {
      await pumpStep(tester, const FinalStep());
      expect(find.byKey(const ValueKey('plan-graph')), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-confetti')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('plan-how')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('plan-how-sheet')), findsOneWidget);
      expect(find.text('Resting energy'), findsOneWidget);
      expect(find.text('Your daily target'), findsOneWidget);
    });
  });
}
