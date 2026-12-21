import 'dart:convert';

import 'package:calorai/screens/v3/widgets/free_tries_badge.dart';
import 'package:calorai/services/free_generations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _usage({bool premium = false, Map<String, int>? left}) => http.Response(
      jsonEncode({
        'success': true,
        'isPremium': premium,
        'limit': 3,
        'features': {
          for (final f in ['food_scan', 'meal_plan', 'ai_meal_logger', 'barcode'])
            f: {'used': 3 - (left?[f] ?? 3), 'remaining': left?[f] ?? 3},
        },
      }),
      200,
    );

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  setUp(() {
    FreeGenerations.reset();
    SharedPreferences.setMockInitialValues({'token': 't'});
  });

  testWidgets('shows how many free tries are left, and counts down after a try', (tester) async {
    var serverLeft = 3; // what the server would answer
    FreeGenerations.client = MockClient((_) async => _usage(left: {'meal_plan': serverLeft}));
    await tester.pumpWidget(_app(const FreeTriesBadge(feature: FreeGenerations.mealPlan)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(find.text('3 free left'), findsOneWidget);

    serverLeft = 2;
    FreeGenerations.markUsed(FreeGenerations.mealPlan);
    await tester.pump();
    expect(find.text('2 free left'), findsOneWidget);
    serverLeft = 1;
    FreeGenerations.markUsed(FreeGenerations.mealPlan);
    await tester.pump();
    expect(find.text('1 free left'), findsOneWidget);
    serverLeft = 0;
    FreeGenerations.markUsed(FreeGenerations.mealPlan);
    await tester.pump();
    expect(find.text('PRO'), findsOneWidget, reason: 'none left: the lock');
    expect(find.byKey(const ValueKey('free-tries-badge')), findsNothing);
  });

  testWidgets('compact text, and each feature has its own number', (tester) async {
    FreeGenerations.client = MockClient((_) async => _usage(left: {'food_scan': 2, 'barcode': 0}));
    await tester.pumpWidget(_app(const Column(children: [
      FreeTriesBadge(feature: FreeGenerations.foodScan, compact: true),
      FreeTriesBadge(feature: FreeGenerations.barcode),
    ])));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(find.text('2 free'), findsOneWidget);
    expect(find.text('PRO'), findsOneWidget);
  });

  testWidgets('nothing for a subscriber, and nothing until the numbers are known', (tester) async {
    FreeGenerations.client = MockClient((_) async => _usage(premium: true, left: {'meal_plan': 0}));
    await tester.pumpWidget(_app(const FreeTriesBadge(feature: FreeGenerations.mealPlan)));
    expect(find.byType(Container), findsNothing, reason: 'before the answer there is no badge');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(find.text('PRO'), findsNothing);
    expect(find.textContaining('free'), findsNothing);
  });

  testWidgets('the overlay does not take touches from the button under it', (tester) async {
    FreeGenerations.client = MockClient((_) async => _usage());
    var taps = 0;
    await tester.pumpWidget(_app(FreeTriesOverlay(
      feature: FreeGenerations.foodScan,
      child: SizedBox(width: 120, height: 60, child: ElevatedButton(onPressed: () => taps++, child: const Text('Go'))),
    )));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(find.text('3 free left'), findsOneWidget);
    await tester.tapAt(tester.getTopRight(find.byType(ElevatedButton)) + const Offset(-10, 10));
    expect(taps, 1);
  });

  group('tapping to subscribe', () {
    testWidgets('the badge is a button to the paywall, with free tries left and with none', (tester) async {
      var left = 3;
      FreeGenerations.client = MockClient((_) async => _usage(left: {'meal_plan': left}));
      var taps = 0;
      await tester.pumpWidget(_app(FreeTriesBadge(feature: FreeGenerations.mealPlan, onTap: () => taps++)));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('free-tries-tap')));
      expect(taps, 1, reason: 'with 3 tries left it still opens the paywall');

      left = 0;
      FreeGenerations.markUsed(FreeGenerations.mealPlan);
      FreeGenerations.markUsed(FreeGenerations.mealPlan);
      FreeGenerations.markUsed(FreeGenerations.mealPlan);
      await tester.pump();
      expect(find.text('PRO'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('free-tries-tap')));
      expect(taps, 2, reason: 'the PRO lock opens it too');
    });

    testWidgets('Upgrade is shown to a free user and opens the paywall', (tester) async {
      FreeGenerations.client = MockClient((_) async => _usage());
      var taps = 0;
      await tester.pumpWidget(_app(UpgradeButton(onTap: () => taps++)));
      expect(find.text('Upgrade'), findsNothing, reason: 'nothing until it is known whether this is a subscriber');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(find.text('Upgrade'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('upgrade-button')));
      expect(taps, 1);
    });

    testWidgets('Upgrade is never shown to a subscriber (from the server or from the purchase)', (tester) async {
      FreeGenerations.client = MockClient((_) async => _usage(premium: true));
      await tester.pumpWidget(_app(const UpgradeButton()));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(find.text('Upgrade'), findsNothing);

      FreeGenerations.reset();
      SharedPreferences.setMockInitialValues({'token': 't', 'isPremium': true});
      FreeGenerations.client = MockClient((_) async => _usage());
      await tester.pumpWidget(_app(const UpgradeButton(key: ValueKey('second'))));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(find.text('Upgrade'), findsNothing);
    });
  });
}
