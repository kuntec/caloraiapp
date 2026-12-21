import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/plan_calculator.dart';
import 'package:calorai/screens/v3/onboarding/flow/profile_mapping.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 1, 1);

  test('Mifflin-St Jeor for a male and a female', () {
    expect(bmrFor(gender: 'male', age: 30, heightCm: 180, weightKg: 80), 1780);
    expect(bmrFor(gender: 'female', age: 30, heightCm: 180, weightKg: 80), 1614);
  });

  test('losing 5 kg: 550 kcal under maintenance, 10 weeks, date follows', () {
    const s = OnboardingState(
      goal: 'lose', gender: 'male', age: 30, heightCm: 180, weightKg: 80,
      targetWeightKg: 75, activity: 'moderate',
    );
    final p = buildPlan(s, now: now);
    expect(p.calories, 2210);
    expect(p.proteinG, 144);
    expect(p.weeks, 10);
    expect(p.deltaKg, 5);
    expect(p.targetKg, 75);
    expect(p.reachDate, DateTime(2026, 3, 12));
    expect(p.isMaintain, isFalse);
    // Macros add back up to the calories (within rounding).
    expect(p.proteinG * 4 + p.carbsG * 4 + p.fatG * 9, closeTo(p.calories, 20));
  });

  test('gaining adds calories', () {
    const s = OnboardingState(
      goal: 'gain', gender: 'male', age: 30, heightCm: 180, weightKg: 80,
      targetWeightKg: 84, activity: 'moderate',
    );
    final p = buildPlan(s, now: now);
    expect(p.calories, 3310);
    expect(p.weeks, 8);
  });

  test('maintain keeps the weight and has no date offset', () {
    const s = OnboardingState(
      goal: 'maintain', gender: 'female', age: 30, heightCm: 165, weightKg: 60,
      activity: 'light',
    );
    final p = buildPlan(s, now: now);
    expect(p.isMaintain, isTrue);
    expect(p.weeks, 0);
    expect(p.targetKg, 60);
    expect(p.reachDate, DateTime(2026, 1, 1));
  });

  test('never goes under 1200 (female) or 1500 (male)', () {
    const f = OnboardingState(
      goal: 'lose', gender: 'female', age: 60, heightCm: 150, weightKg: 45,
      targetWeightKg: 40, activity: 'sedentary',
    );
    expect(buildPlan(f, now: now).calories, 1200);
    final m = f.copyWith(gender: 'male');
    expect(buildPlan(m, now: now).calories, greaterThanOrEqualTo(1500));
  });

  test('when the daily minimum is reached first, the pace and the date follow the real deficit', () {
    // Male 25, 170 cm, 70 kg, sedentary: maintenance 1971, minus 550 would be 1421,
    // below the 1500 minimum, so the real deficit is 471 kcal (about 0.43 kg a week).
    const s = OnboardingState(
      goal: 'lose', gender: 'male', age: 25, heightCm: 170, weightKg: 70,
      targetWeightKg: 60, activity: 'sedentary',
    );
    final p = buildPlan(s, now: now);
    expect(p.calories, 1500);
    expect(p.adjustKcal, -471);
    expect(p.weeklyKg, closeTo(-0.43, 0.01));
    expect(p.floorApplied, isTrue);
    expect(p.weeks, 24, reason: '10 kg at 0.43 kg a week, not 20 weeks at 0.5');
    expect(p.proteinG * 4 + p.carbsG * 4 + p.fatG * 9, closeTo(1500, 20));
  });

  test('a target on the wrong side of the goal counts as maintain', () {
    const s = OnboardingState(
      goal: 'lose', gender: 'male', age: 30, heightCm: 180, weightKg: 80,
      targetWeightKg: 90, activity: 'moderate',
    );
    final p = buildPlan(s, now: now);
    expect(p.isMaintain, isTrue);
    expect(p.targetKg, 80);
  });

  test('a lose plan never goes under a healthy BMI of 18.5', () {
    const s = OnboardingState(
      goal: 'lose', gender: 'female', age: 30, heightCm: 170, weightKg: 70,
      targetWeightKg: 35, activity: 'light',
    );
    final p = buildPlan(s, now: now);
    expect(p.targetKg, 54);
    expect(p.deltaKg, 16);
  });

  test('effectiveTargetKg defaults 5 kg towards the goal, never outside 30-200', () {
    expect(const OnboardingState(goal: 'lose', weightKg: 70).effectiveTargetKg, 65);
    expect(const OnboardingState(goal: 'gain', weightKg: 70).effectiveTargetKg, 75);
    expect(const OnboardingState(goal: 'maintain', weightKg: 70).effectiveTargetKg, 70);
    expect(const OnboardingState(goal: 'lose', weightKg: 32).effectiveTargetKg, 30);
    expect(const OnboardingState(goal: 'lose', weightKg: 70, targetWeightKg: 60)
        .effectiveTargetKg, 60);
  });

  test('targetWeightKg survives json', () {
    final s = const OnboardingState(targetWeightKg: 61).toJson();
    expect(OnboardingState.fromJson(s).targetWeightKg, 61);
  });

  test('formatPlanDate', () {
    expect(formatPlanDate(DateTime(2027, 3, 5)), '5 Mar 2027');
  });

  test('the plan is saved and read back as one paywall line', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(savedPlanLine(prefs), isNull);
    const s = OnboardingState(
      goal: 'lose', gender: 'male', age: 30, heightCm: 180, weightKg: 80,
      targetWeightKg: 75, activity: 'moderate',
    );
    await persistOnboardingExtras(prefs, s.copyWith(userName: ' Sara  Khan '), 'a@b.c',
        savePreferences: (_) async {}, applyReminders: (_, __) async {}, clearDraft: (_) async {});
    await savePlanSummary(prefs, s, now: now);
    expect(prefs.getString(kUserName), 'Sara  Khan');
    expect(savedPlanLine(prefs), 'Your plan: 2210 kcal a day · 75 kg by 12 Mar 2026');
  });
}
