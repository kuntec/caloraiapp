import 'package:calorai/screens/meal_plan/models/nutrition_profile_model.dart';

/// Values for the Nutrition Profile form, worked out from what the app already
/// knows, so the user does not type it all again. A null field means "nothing
/// known": the form keeps its own default.
class NutritionPrefill {
  const NutritionPrefill({
    this.gender,
    this.age,
    this.heightCm,
    this.weightKg,
    this.targetWeightKg,
    this.activityLevel,
    this.goal,
    this.dietType,
    this.halalRequired,
    this.mealsPerDay,
    this.cuisine = '',
    this.allergies = '',
    this.excludedFoods = '',
    this.notes = '',
  });

  final String? gender; // male | female
  final int? age;
  final num? heightCm;
  final num? weightKg;
  final num? targetWeightKg;
  final String? activityLevel;
  final String? goal; // weight_loss | muscle_gain | maintain | weight_gain
  final String? dietType; // non_veg | veg | keto | vegan
  final bool? halalRequired;
  final int? mealsPerDay; // 3..6
  final String cuisine;
  final String allergies;
  final String excludedFoods;
  final String notes;
}

const _activityLevels = ['sedentary', 'light', 'moderate', 'active', 'very-active'];

/// The form's goal chips use `maintain`; the account stores `maintenance`.
String? goalForForm(String? accountGoal) {
  switch (accountGoal) {
    case 'weight_loss':
    case 'lose':
      return 'weight_loss';
    case 'muscle_gain':
      return 'muscle_gain';
    case 'weight_gain':
    case 'gain':
      return 'weight_gain';
    case 'maintenance':
    case 'maintain':
      return 'maintain';
    default:
      return null;
  }
}

/// Whole years from an ISO date of birth, or null.
int? ageFromDob(Object? dob, DateTime now) {
  final d = DateTime.tryParse(dob?.toString() ?? '');
  if (d == null || d.isAfter(now)) return null;
  var age = now.year - d.year;
  if (now.month < d.month || (now.month == d.month && now.day < d.day)) age -= 1;
  return age >= 0 && age < 120 ? age : null;
}

/// Onboarding diet ids -> the form's diet chip, and whether it means halal.
({String diet, bool halal}) dietForForm(String onboardingDiet) {
  switch (onboardingDiet) {
    case 'vegetarian':
      return (diet: 'veg', halal: false);
    case 'vegan':
      return (diet: 'vegan', halal: false);
    case 'ketogenic':
      return (diet: 'keto', halal: false);
    case 'halal':
      return (diet: 'non_veg', halal: true);
    default: // balanced, high_protein, low_carb, paleo, unknown
      return (diet: 'non_veg', halal: false);
  }
}

num? _num(Object? v) => v is num ? v : num.tryParse(v?.toString() ?? '');

/// What to put in the form. In order of trust:
/// 1. the nutrition profile the user saved before ([saved], the server's JSON);
/// 2. the account's profile ([account]: gender, height, weight, goal...);
/// 3. the answers from onboarding (diet, allergies, meals a day).
/// A value the first source has wins; the others fill what is still empty.
NutritionPrefill buildNutritionPrefill({
  Map<String, dynamic>? saved,
  Map<String, dynamic>? account,
  String onboardingDiet = '',
  List<String> onboardingAllergies = const [],
  int onboardingMeals = 0,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  String? pickGender(Object? g) => (g == 'male' || g == 'female') ? g as String : null;
  String? pickActivity(Object? a) => _activityLevels.contains(a) ? a as String : null;

  if (saved != null && saved.isNotEmpty) {
    final p = NutritionProfile.fromJson({'userId': '', ...saved});
    return NutritionPrefill(
      gender: pickGender(p.gender) ?? pickGender(account?['gender']),
      age: p.age > 0 ? p.age : ageFromDob(account?['dateOfBirth'], today),
      heightCm: p.heightCm > 0 ? p.heightCm : _num(account?['heightCm']),
      weightKg: p.weightKg > 0 ? p.weightKg : _num(account?['weightKg']),
      targetWeightKg: p.targetWeightKg ?? _num(account?['targetWeightKg']),
      activityLevel: pickActivity(p.activityLevel) ?? pickActivity(account?['activityLevel']),
      goal: goalForForm(p.goal) ?? goalForForm(account?['goalType']),
      dietType: p.dietType.isNotEmpty ? p.dietType : null,
      halalRequired: p.halalRequired,
      mealsPerDay: p.mealsPerDay.clamp(3, 6),
      cuisine: p.cuisinePreference.join(', '),
      allergies: p.allergies.join(', '),
      excludedFoods: p.excludedFoods.join(', '),
      notes: p.notes,
    );
  }

  final diet = onboardingDiet.isEmpty ? null : dietForForm(onboardingDiet);
  return NutritionPrefill(
    gender: pickGender(account?['gender']),
    age: ageFromDob(account?['dateOfBirth'], today),
    heightCm: _num(account?['heightCm']),
    weightKg: _num(account?['weightKg']),
    targetWeightKg: _num(account?['targetWeightKg']),
    activityLevel: pickActivity(account?['activityLevel']),
    goal: goalForForm(account?['goalType']),
    dietType: diet?.diet,
    halalRequired: diet?.halal,
    mealsPerDay: onboardingMeals > 0 ? onboardingMeals.clamp(3, 6) : null,
    allergies: onboardingAllergies.join(', '),
  );
}
