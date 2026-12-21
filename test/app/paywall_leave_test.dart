import 'package:calorai/screens/v3/subscription_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _shell() => const Scaffold(body: Text('DASHBOARD'));

void main() {
  testWidgets('paywall is the only screen (after onboarding): leaving opens the dashboard',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => SubscriptionPage.leaveToDashboard(context, shell: _shell),
          child: const Text('Start exploring'),
        ),
      ),
    ));
    await tester.tap(find.text('Start exploring'));
    await tester.pumpAndSettle();
    expect(find.text('DASHBOARD'), findsOneWidget);
    // Nothing is left under it to go back to.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    expect(navigator.canPop(), isFalse);
  });

  testWidgets('paywall pushed over the app: leaving goes back, no second dashboard',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Column(children: [
            const Text('HOME'),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (inner) => TextButton(
                    onPressed: () => SubscriptionPage.leaveToDashboard(inner, shell: _shell),
                    child: const Text('Start exploring'),
                  ),
                ),
              ),
              child: const Text('open paywall'),
            ),
          ]),
        ),
      ),
    ));
    await tester.tap(find.text('open paywall'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start exploring'));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(find.text('DASHBOARD'), findsNothing);
  });
}
