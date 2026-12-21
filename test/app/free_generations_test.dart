import 'dart:convert';

import 'package:calorai/screens/meal_plan/services/meal_plan_service.dart';
import 'package:calorai/services/free_generations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _usage({bool premium = false, Map<String, int>? remaining}) {
  final r = remaining ?? {};
  return http.Response(
    jsonEncode({
      'success': true,
      'isPremium': premium,
      'limit': 3,
      'features': {
        for (final f in ['food_scan', 'meal_plan', 'ai_meal_logger', 'barcode'])
          f: {'used': 3 - (r[f] ?? 3), 'remaining': r[f] ?? 3},
      },
    }),
    200,
  );
}

http.Response _limit(String feature) => http.Response(
      jsonEncode({'success': false, 'subscriptionRequired': true, 'limitReached': true, 'feature': feature, 'limit': 3}),
      403,
    );

void main() {
  setUp(() {
    FreeGenerations.reset();
    FreeGenerations.client = null;
    SharedPreferences.setMockInitialValues({'token': 'token-a'});
  });

  test('free tries left: access; none left: no access; the other features are separate', () async {
    FreeGenerations.client = MockClient((_) async => _usage(remaining: {'food_scan': 0, 'meal_plan': 2}));
    expect(await FreeGenerations.hasAccess('food_scan'), isFalse);
    expect(await FreeGenerations.hasAccess('meal_plan'), isTrue);
    expect(await FreeGenerations.hasAccess('barcode'), isTrue);
    expect(FreeGenerations.remaining('meal_plan'), 2);
  });

  test('Premium (from the server or from the purchase) always has access', () async {
    FreeGenerations.client = MockClient((_) async => _usage(premium: true, remaining: {'food_scan': 0}));
    expect(await FreeGenerations.hasAccess('food_scan'), isTrue);

    FreeGenerations.reset();
    SharedPreferences.setMockInitialValues({'token': 'token-a', 'isPremium': true});
    var asked = false;
    FreeGenerations.client = MockClient((_) async {
      asked = true;
      return _usage(remaining: {'food_scan': 0});
    });
    expect(await FreeGenerations.hasAccess('food_scan'), isTrue);
    expect(asked, isFalse, reason: 'a known subscriber needs no question');
  });

  test('when the server cannot be reached the answer is yes (the server still decides)', () async {
    FreeGenerations.client = MockClient((_) async => throw Exception('offline'));
    expect(await FreeGenerations.hasAccess('food_scan'), isTrue);
    FreeGenerations.client = MockClient((_) async => http.Response('oops', 500));
    expect(await FreeGenerations.hasAccess('meal_plan'), isTrue);
  });

  test('a different login starts from its own numbers', () async {
    var calls = 0;
    FreeGenerations.client = MockClient((req) async {
      calls++;
      return req.headers['Authorization'] == 'Bearer token-a'
          ? _usage(remaining: {'barcode': 0})
          : _usage(remaining: {'barcode': 3});
    });
    expect(await FreeGenerations.hasAccess('barcode'), isFalse);
    SharedPreferences.setMockInitialValues({'token': 'token-b'});
    expect(await FreeGenerations.hasAccess('barcode'), isTrue);
    expect(calls, 2);
  });

  test('markUsed shows one try less at once, never below 0', () async {
    FreeGenerations.client = MockClient((_) async => _usage(remaining: {'meal_plan': 1}));
    await FreeGenerations.refresh();
    expect(FreeGenerations.remaining('meal_plan'), 1);
    FreeGenerations.markUsed('meal_plan');
    expect(FreeGenerations.remaining('meal_plan'), 0);
    FreeGenerations.markUsed('meal_plan');
    expect(FreeGenerations.remaining('meal_plan'), 0);
  });

  test('isLimitResponse reads only the "free tries used up" 403', () {
    expect(FreeGenerations.isLimitResponse(_limit('food_scan')), isTrue);
    expect(FreeGenerations.isLimitResponse(http.Response(jsonEncode({'subscriptionRequired': true}), 403)), isFalse, reason: 'a plain subscription 403 is different');
    expect(FreeGenerations.isLimitResponse(http.Response('{}', 200)), isFalse);
    expect(FreeGenerations.isLimitResponse(http.Response('not json', 403)), isFalse);
  });

  test('the meal plan service raises FreeLimitReached on the limit answer, and counts a success', () async {
    FreeGenerations.client = MockClient((_) async => _usage(remaining: {'meal_plan': 3}));
    await FreeGenerations.refresh();

    await http.runWithClient(() async {
      await expectLater(MealPlanService().generateMealPlan('u1'), throwsA(isA<FreeLimitReached>()));
    }, () => MockClient((_) async => _limit('meal_plan')));
    expect(FreeGenerations.remaining('meal_plan'), 3, reason: 'a refused try is not used up');

    await http.runWithClient(() async {
      await expectLater(MealPlanService().generateMealPlan('u1'), throwsA(isA<Exception>().having((e) => e is FreeLimitReached, 'is limit', isFalse)));
    }, () => MockClient((_) async => http.Response(jsonEncode({'success': false, 'message': 'Server is busy'}), 503)));
    expect(FreeGenerations.remaining('meal_plan'), 3, reason: 'a failed try is not used up');
  });
}
