import 'package:calorai/l10n/app_localizations.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/api/api_call.dart';
import 'package:calorai/models/UserRegisterData.dart';
import 'package:calorai/screens/v3/navigation/v3_shell.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_continue_button.dart';
import 'package:calorai/screens/v3/profile_setup_screen.dart';
import 'package:calorai/screens/v3/subscription_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Network is never touched: the final "Create my plan" CTA is never pressed.

const String _email = 'test@example.com';
const String _draftKey = 'ob_draft_v2_test@example.com';

Widget app(Widget home) => MaterialApp(
      theme: v3Theme(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: home,
    );

ProfileSetupScreen screen({String? name}) => ProfileSetupScreen(
      email: _email,
      password: 'test-uid',
      name: name,
    );

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360 * 3, 640 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _cta(WidgetTester tester, String label) async {
  await tester.pump();
  await tester.tap(find.text(label));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

/// Registration that always fails (no network in tests).
class _FailingApiCall extends ApiCall {
  @override
  Future<UserRegisterData> register(
    String name,
    String email,
    String password,
    String dob,
    String gender,
    String height,
    String weight,
    String activity,
    String goal, {
    String? firebaseUid,
    int? targetWeightKg,
  }) async {
    throw Exception('offline');
  }
}

Future<void> _choose(WidgetTester tester, String option, String label) async {
  await tester.pump();
  await tester.tap(find.text(option));
  await tester.pump();
  await _cta(tester, label);
}

/// Walks all 28 screens with valid answers, stopping on the final screen.
Future<void> _walkToFinal(WidgetTester tester) async {
  await _cta(tester, "Let's go!");
  await _cta(tester, 'Open');
  await tester.pump(const Duration(milliseconds: 200));
  await _cta(tester, 'Continue'); // meet
  await _cta(tester, 'Continue'); // name companion
  await _cta(tester, 'Continue'); // name companion -> user name (prefilled)
  await _cta(tester, 'Continue'); // user name -> reaction
  await _cta(tester, 'Continue'); // reaction -> personality
  await _choose(tester, 'Cheerleader', 'Continue'); // personality
  await _choose(tester, 'Lose weight', 'Continue'); // goal
  await _cta(tester, 'Continue'); // progress info
  await _choose(tester, 'A little', 'Continue'); // tried tracking
  await _cta(tester, 'Set up reminders'); // reminders intro
  await _choose(tester, 'In the morning', 'Continue');
  await _choose(tester, '3 meals', 'Continue');
  await _cta(tester, 'Continue'); // eating schedule
  await _choose(tester, 'No', 'Continue'); // fasting
  await _choose(tester, 'Cook at home', 'Continue');
  await _choose(tester, 'Balanced', 'Continue');
  await _cta(tester, 'I eat everything'); // allergies
  await _choose(tester, 'Not sure', 'Continue'); // hydration
  await tester.tap(find.text('I understand')); // health guidance
  await tester.pump();
  await _cta(tester, 'Continue');
  await _cta(tester, 'Skip'); // challenges
  await _cta(tester, 'Continue'); // profile intro
  await _choose(tester, 'Female', 'Continue'); // gender
  await _cta(tester, 'Continue'); // age
  await _cta(tester, 'Continue'); // body
  await _cta(tester, 'Continue'); // target weight
  await _choose(tester, 'Lightly active', 'Continue'); // activity
  await tester.pump(const Duration(milliseconds: 1300)); // plan bar
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a failed registration shows a message, re-enables the CTA, and stays put',
      (tester) async {
    _phone(tester);
    await tester.pumpWidget(app(ProfileSetupScreen(
      email: _email,
      password: 'test-uid',
      name: 'Ana Lopez',
      apiCall: _FailingApiCall(),
    )));
    await tester.pump();
    await _walkToFinal(tester);
    expect(find.text('Create my plan'), findsOneWidget);

    await tester.tap(find.text('Create my plan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text('Could not create your account. Please check your connection and try again.'),
      findsOneWidget,
    );
    expect(find.byType(V3Shell), findsNothing);
    expect(find.byType(SubscriptionPage), findsNothing);
    expect(find.byType(ProfileSetupScreen), findsOneWidget);

    final cta = tester.widget<OnboardingContinueButton>(
      find.byKey(const ValueKey('onboarding-cta')),
    );
    expect(cta.enabled, isTrue, reason: 'the user can retry');
    expect(cta.loading, isFalse);

    final raw = await tester.runAsync(() async {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_draftKey);
    });
    expect(raw, isNotNull, reason: 'the draft is kept on failure');
    expect(raw, contains('"stepId":"final"'));
  });

  testWidgets('shows the flow and prefills the name from the sign-up', (tester) async {
    _phone(tester);
    await tester.pumpWidget(app(screen(name: 'Ana Lopez')));
    await tester.pump();

    expect(find.text('Snap meals. Track calories. Build habits.'), findsOneWidget);
    await _cta(tester, "Let's go!");
    await _cta(tester, 'Open');
    await tester.pump(const Duration(milliseconds: 200));
    await _cta(tester, 'Continue'); // meet
    await _cta(tester, 'Continue'); // name your buddy
    await _cta(tester, 'Continue'); // user name

    expect(find.text("Kalo! I like it. And what's your name?"), findsWidgets);
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.controller.text, 'Ana Lopez');
  });

  testWidgets('back keeps the draft for this account', (tester) async {
    _phone(tester);
    await tester.pumpWidget(app(screen(name: 'Ana Lopez')));
    await tester.pump();
    await _cta(tester, "Let's go!");
    await _cta(tester, 'Open');
    await tester.pump(const Duration(milliseconds: 200));
    await _cta(tester, 'Continue');
    await _cta(tester, 'Continue');

    await tester.tap(find.byKey(const ValueKey('onboarding-back')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    final raw = await tester.runAsync(() async {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_draftKey);
    });
    expect(raw, isNotNull);
    expect(raw, contains('"stepId":"meet"'));
    expect(raw, contains('"userName":"Ana Lopez"'));
  });

  testWidgets('an interrupted draft resumes at its step', (tester) async {
    _phone(tester);
    SharedPreferences.setMockInitialValues({
      _draftKey: '{"stepId":"goal","state":{"companionName":"Momo","userName":"Ali"}}',
    });
    await tester.pumpWidget(app(screen(name: 'Ana')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.text("What's your main goal?"), findsWidgets);
  });
}
