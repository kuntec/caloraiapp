import 'package:calorai/constants/subscription_guard.dart';
import 'package:calorai/screens/v3/widgets/pro_lock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  testWidgets('the badge shows when there is no access and the tap still reaches the child',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(ProLockOverlay(
      accessCheck: () async => false,
      child: ElevatedButton(onPressed: () => taps++, child: const Text('Generate')),
    )));
    await tester.pump();
    expect(find.text('PRO'), findsOneWidget);
    await tester.tap(find.text('Generate'));
    expect(taps, 1);
  });

  testWidgets('no badge when the user has access', (tester) async {
    await tester.pumpWidget(_app(ProLockOverlay(
      accessCheck: () async => true,
      child: const Text('Generate'),
    )));
    await tester.pump();
    expect(find.text('PRO'), findsNothing);
  });

  testWidgets('the inline badge follows the real guard (trial, premium, expired)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(_app(const ProLockInline()));
    await tester.pump();
    await tester.pump();
    expect(find.text('PRO'), findsOneWidget, reason: 'no trial, no premium');

    SharedPreferences.setMockInitialValues({'isPremium': true});
    SubscriptionGuard.changes.value++;
    await tester.pump();
    await tester.pump();
    expect(find.text('PRO'), findsNothing, reason: 'premium');

    SharedPreferences.setMockInitialValues({
      'trialStartDate': DateTime.now().subtract(const Duration(days: 8)).toIso8601String(),
    });
    SubscriptionGuard.changes.value++;
    await tester.pump();
    await tester.pump();
    expect(find.text('PRO'), findsOneWidget, reason: 'trial expired');
  });
}
