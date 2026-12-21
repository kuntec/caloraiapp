import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';

/// A personalised daily plan estimated from the onboarding answers.
///
/// It is an estimate (Mifflin-St Jeor + activity factor), shown to motivate
/// the user. The account's own targets come from the server.
class NutritionPlan {
  const NutritionPlan({
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.startKg,
    required this.targetKg,
    required this.weeklyKg,
    required this.weeks,
    required this.reachDate,
    required this.goal,
    required this.bmr,
    required this.tdee,
    required this.adjustKcal,
    this.floorApplied = false,
  });

  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final int startKg;
  final int targetKg;

  /// Signed: negative when losing, positive when gaining, 0 when maintaining.
  final double weeklyKg;

  /// Whole weeks to reach [targetKg] (0 when maintaining).
  final int weeks;
  final DateTime reachDate;

  /// lose | maintain | gain.
  final String goal;

  /// Resting energy, maintenance energy and the daily change for the goal
  /// (negative when losing), all in kcal. They explain [calories].
  final int bmr;
  final int tdee;
  final int adjustKcal;

  /// True when the daily minimum (1200 kcal, 1500 for men) raised the target,
  /// so the real weekly change is smaller than the usual 0.5 kg.
  final bool floorApplied;

  bool get isMaintain => goal == 'maintain' || weeks == 0;
  int get deltaKg => (targetKg - startKg).abs();
}

const Map<String, double> _activityFactor = {
  'sedentary': 1.2,
  'light': 1.375,
  'moderate': 1.55,
  'active': 1.725,
  'very-active': 1.9,
};

/// Lowest goal weight the app will plan for: a BMI of 18.5 at [heightCm].
int minHealthyWeightKg(int heightCm) {
  final m = heightCm / 100;
  return (18.5 * m * m).ceil();
}

/// Safe weekly change in kg (never faster than this).
const double kSafeWeeklyKg = 0.5;

/// Basal metabolic rate (Mifflin-St Jeor), kcal per day.
double bmrFor({
  required String gender,
  required int age,
  required int heightCm,
  required int weightKg,
}) {
  final base = 10 * weightKg + 6.25 * heightCm - 5 * age;
  switch (gender) {
    case 'female':
      return base - 161;
    case 'male':
      return base + 5;
    default:
      return base - 78; // midpoint for "other" / unanswered
  }
}

/// Builds the plan for [s]. [now] only exists for tests.
NutritionPlan buildPlan(OnboardingState s, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final goal = s.goal.isEmpty ? 'maintain' : s.goal;
  final bmr = bmrFor(
    gender: s.gender,
    age: s.age,
    heightCm: s.heightCm,
    weightKg: s.weightKg,
  );
  final tdee = bmr * (_activityFactor[s.activity] ?? 1.55);

  // A lose target is never planned below a healthy BMI of 18.5.
  final floorKg = minHealthyWeightKg(s.heightCm);
  final wanted = goal == 'maintain' ? s.weightKg : s.effectiveTargetKg;
  final target = goal == 'lose' && wanted < floorKg ? floorKg : wanted;
  final delta = target - s.weightKg;
  // Direction follows the goal; a target on the wrong side counts as maintain.
  final goingRight = (goal == 'lose' && delta < 0) || (goal == 'gain' && delta > 0);
  final weekly = goingRight ? (goal == 'lose' ? -kSafeWeeklyKg : kSafeWeeklyKg) : 0.0;

  // ~7700 kcal per kg of body weight.
  var adjust = weekly * 7700 / 7;
  final floor = s.gender == 'male' ? 1500.0 : 1200.0;
  var kcal = tdee + adjust;
  var weeklyAbs = weekly.abs();
  final floorApplied = kcal < floor;
  if (floorApplied) {
    // The daily minimum is reached before the usual 0.5 kg a week: the real
    // change is smaller, so the pace (and the date) must follow it.
    kcal = floor;
    adjust = kcal - tdee;
    if (goingRight) weeklyAbs = (adjust.abs() * 7 / 7700).clamp(0.2, kSafeWeeklyKg);
  }
  final calories = (kcal / 10).round() * 10;

  // Protein 1.8 g/kg while losing, 1.6 otherwise; fat 27% of calories.
  final protein = ((goal == 'lose' ? 1.8 : 1.6) * s.weightKg).round();
  final fat = (calories * 0.27 / 9).round();
  final carbs = ((calories - protein * 4 - fat * 9) / 4).round().clamp(0, 2000);

  final weeks = weekly == 0 ? 0 : (delta.abs() / weeklyAbs).ceil();
  return NutritionPlan(
    calories: calories,
    proteinG: protein,
    carbsG: carbs,
    fatG: fat,
    startKg: s.weightKg,
    targetKg: weekly == 0 ? s.weightKg : target,
    weeklyKg: weekly == 0 ? 0 : (weekly < 0 ? -weeklyAbs : weeklyAbs),
    weeks: weeks,
    reachDate: DateTime(today.year, today.month, today.day).add(Duration(days: weeks * 7)),
    goal: goal,
    bmr: bmr.round(),
    tdee: tdee.round(),
    adjustKcal: adjust.round(),
    floorApplied: floorApplied,
  );
}

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "12 Mar 2027".
String formatPlanDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
