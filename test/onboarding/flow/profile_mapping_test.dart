import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/profile_mapping.dart';
import 'package:calorai/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 12);

  group('mapStateToProfile', () {
    test('copies name, height, weight and trims the name', () {
      final p = mapStateToProfile(
        const OnboardingState(userName: '  Sara Lee ', heightCm: 165, weightKg: 58),
        now: now,
      );
      expect(p.name, 'Sara Lee');
      expect(p.height, '165');
      expect(p.weight, '58');
    });

    test('goal ids map to the API goal values', () {
      String goal(String g) =>
          mapStateToProfile(OnboardingState(goal: g), now: now).goal;
      expect(goal('lose'), 'weight_loss');
      expect(goal('maintain'), 'maintenance');
      expect(goal('gain'), 'muscle_gain');
      expect(goal(''), 'maintenance', reason: 'unanswered falls back to the old default');
    });

    test('diet types map to the legacy diet values', () {
      String diet(String d) =>
          mapStateToProfile(OnboardingState(dietType: d), now: now).dietLegacy;
      expect(diet('balanced'), 'any');
      expect(diet('halal'), 'halal');
      expect(diet('vegetarian'), 'veg');
      expect(diet('vegan'), 'veg');
      expect(diet('paleo'), 'non-veg');
      expect(diet('ketogenic'), 'keto');
      expect(diet('low_carb'), 'any');
      expect(diet(''), 'any');
    });

    test('activity and gender are copied, with the old defaults when blank', () {
      final filled = mapStateToProfile(
        const OnboardingState(activity: 'very-active', gender: 'female'),
        now: now,
      );
      expect(filled.activity, 'very-active');
      expect(filled.gender, 'female');
      final blank = mapStateToProfile(const OnboardingState(), now: now);
      expect(blank.activity, 'moderate');
      expect(blank.gender, 'male');
    });

    test('date of birth is the day before today minus the age', () {
      for (final age in [13, 25, 47, 90]) {
        final p = mapStateToProfile(OnboardingState(age: age), now: now);
        expect(p.dob, DateTime(2026 - age, 12, 11), reason: 'age $age');
      }
    });

    test('birthday edge: 29 Feb today, target year not a leap year', () {
      final leapNow = DateTime(2024, 2, 29);
      final p = mapStateToProfile(const OnboardingState(age: 25), now: leapNow);
      expect(p.dob, DateTime(1999, 2, 28));
    });

    test('birthday edge: 29 Feb target year that is a leap year is kept', () {
      final leapNow = DateTime(2024, 2, 29);
      final p = mapStateToProfile(const OnboardingState(age: 28), now: leapNow);
      expect(p.dob, DateTime(1996, 2, 28));
    });

    test('a server whose date is a day behind (or ahead) still counts the same age', () {
      int ageOn(DateTime dob, DateTime day) {
        var a = day.year - dob.year;
        if (day.month < dob.month || (day.month == dob.month && day.day < dob.day)) a -= 1;
        return a;
      }

      for (final age in [18, 25, 40]) {
        final p = mapStateToProfile(OnboardingState(age: age), now: now);
        for (final shift in [-1, 0, 1]) {
          final serverDay = DateTime(now.year, now.month, now.day + shift);
          expect(ageOn(p.dob, serverDay), age, reason: 'age $age, server day shift $shift');
        }
      }
    });

    test('a 13-year-old is at least five years old on the 5-year check', () {
      final p = mapStateToProfile(const OnboardingState(age: 13), now: now);
      expect(p.dob.isAfter(DateTime(now.year - 5, now.month, now.day)), isFalse);
    });
  });

  group('reminderPlanFor', () {
    test('morning turns breakfast on and lunch/dinner off, water unchanged', () {
      final plan = reminderPlanFor('morning');
      expect(plan.breakfast, isTrue);
      expect(plan.lunch, isFalse);
      expect(plan.dinner, isFalse);
      expect(plan.water, isNull);
    });

    test('meals turns the three meal reminders on', () {
      final plan = reminderPlanFor('meals');
      expect([plan.breakfast, plan.lunch, plan.dinner], [true, true, true]);
      expect(plan.water, isNull);
    });

    test('personalized turns all four on', () {
      final plan = reminderPlanFor('personalized');
      expect([plan.breakfast, plan.lunch, plan.dinner, plan.water], [true, true, true, true]);
    });

    test('later and unanswered leave every toggle unchanged', () {
      expect(reminderPlanFor('later').isNoop, isTrue);
      expect(reminderPlanFor('').isNoop, isTrue);
    });
  });

  group('applyReminderPlan', () {
    test('writes the existing notification booleans and leaves others alone', () async {
      SharedPreferences.setMockInitialValues({
        NotificationService.kWater: false,
      });
      final prefs = await SharedPreferences.getInstance();
      await applyReminderPlan(prefs, reminderPlanFor('morning'));
      expect(prefs.getBool(NotificationService.kBreakfast), isTrue);
      expect(prefs.getBool(NotificationService.kLunch), isFalse);
      expect(prefs.getBool(NotificationService.kDinner), isFalse);
      expect(prefs.getBool(NotificationService.kWater), isFalse, reason: 'unchanged');
    });

    test('a later choice writes nothing', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await applyReminderPlan(prefs, reminderPlanFor('later'));
      expect(prefs.getKeys(), isEmpty);
    });
  });

  group('persistOnboardingExtras', () {
    const answers = OnboardingState(reminderPref: 'morning', userName: 'Sara');

    test('when the answers save throws, the reminders and draft clear still run', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var reminders = 0;
      var cleared = <String>[];
      await persistOnboardingExtras(
        prefs,
        answers,
        'a@example.com',
        savePreferences: (_) async => throw StateError('disk full'),
        applyReminders: (p, plan) async {
          reminders++;
          await applyReminderPlan(p, plan);
        },
        clearDraft: (e) async => cleared.add(e),
      );
      expect(reminders, 1);
      expect(prefs.getBool(NotificationService.kBreakfast), isTrue);
      expect(cleared, ['a@example.com']);
    });

    test('when reminders throw, the save and draft clear still run', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var saved = 0;
      var cleared = 0;
      await persistOnboardingExtras(
        prefs,
        answers,
        'a@example.com',
        savePreferences: (_) async => saved++,
        applyReminders: (_, __) async => throw StateError('prefs'),
        clearDraft: (_) async => cleared++,
      );
      expect(saved, 1);
      expect(cleared, 1);
    });

    test('when the draft clear throws, nothing propagates', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await expectLater(
        persistOnboardingExtras(
          prefs,
          answers,
          'a@example.com',
          savePreferences: (_) async {},
          clearDraft: (_) async => throw StateError('clear'),
        ),
        completes,
      );
    });
  });
}
