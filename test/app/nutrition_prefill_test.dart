import 'package:calorai/screens/meal_plan/nutrition_prefill.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 17);
  final account = {
    'gender': 'female',
    'dateOfBirth': '1996-06-15T00:00:00.000Z',
    'heightCm': 165,
    'weightKg': 70,
    'targetWeightKg': 62,
    'activityLevel': 'light',
    'goalType': 'weight_loss',
  };

  test('a first visit is filled from the account and the onboarding answers', () {
    final f = buildNutritionPrefill(
      account: account,
      onboardingDiet: 'halal',
      onboardingAllergies: ['Peanut', 'Dairy'],
      onboardingMeals: 3,
      now: now,
    );
    expect(f.gender, 'female');
    expect(f.age, 30);
    expect(f.heightCm, 165);
    expect(f.weightKg, 70);
    expect(f.targetWeightKg, 62);
    expect(f.activityLevel, 'light');
    expect(f.goal, 'weight_loss');
    expect(f.dietType, 'non_veg');
    expect(f.halalRequired, isTrue);
    expect(f.mealsPerDay, 3);
    expect(f.allergies, 'Peanut, Dairy');
  });

  test('the account goal names are mapped to the form chips', () {
    expect(goalForForm('maintenance'), 'maintain');
    expect(goalForForm('muscle_gain'), 'muscle_gain');
    expect(goalForForm('weight_loss'), 'weight_loss');
    expect(goalForForm('gain'), 'weight_gain');
    expect(goalForForm('nonsense'), isNull);
    expect(goalForForm(null), isNull);
  });

  test('onboarding diets: halal turns the halal switch on, others turn it off', () {
    expect(dietForForm('vegetarian'), (diet: 'veg', halal: false));
    expect(dietForForm('vegan'), (diet: 'vegan', halal: false));
    expect(dietForForm('ketogenic'), (diet: 'keto', halal: false));
    expect(dietForForm('halal'), (diet: 'non_veg', halal: true));
    expect(dietForForm('balanced'), (diet: 'non_veg', halal: false));
    expect(dietForForm('paleo'), (diet: 'non_veg', halal: false));
  });

  test('age: whole years, a birthday not yet reached, bad dates', () {
    expect(ageFromDob('1996-06-15T00:00:00.000Z', now), 30);
    expect(ageFromDob('1996-12-18', now), 29, reason: 'birthday tomorrow');
    expect(ageFromDob('2099-01-01', now), isNull);
    expect(ageFromDob('not a date', now), isNull);
    expect(ageFromDob(null, now), isNull);
  });

  test('meals a day: 2 becomes the smallest chip (3), 5 stays, 0 means unknown', () {
    expect(buildNutritionPrefill(account: account, onboardingMeals: 2, now: now).mealsPerDay, 3);
    expect(buildNutritionPrefill(account: account, onboardingMeals: 5, now: now).mealsPerDay, 5);
    expect(buildNutritionPrefill(account: account, onboardingMeals: 0, now: now).mealsPerDay, isNull);
  });

  test('unknown or missing data leaves the field empty so the form keeps its default', () {
    final f = buildNutritionPrefill(account: {'gender': 'other', 'activityLevel': 'extreme'}, now: now);
    expect(f.gender, isNull);
    expect(f.activityLevel, isNull);
    expect(f.age, isNull);
    expect(f.dietType, isNull);
    expect(f.halalRequired, isNull);
    final none = buildNutritionPrefill(now: now);
    expect(none.heightCm, isNull);
    expect(none.allergies, '');
  });

  test('a profile saved earlier beats the account, and the account fills the gaps', () {
    final f = buildNutritionPrefill(
      saved: {
        'age': 31,
        'gender': 'female',
        'heightCm': 166,
        'weightKg': 66,
        'activityLevel': 'moderate',
        'goal': 'maintain',
        'dietType': 'veg',
        'halalRequired': false,
        'mealsPerDay': 5,
        'cuisinePreference': ['Pakistani'],
        'allergies': ['peanuts'],
        'excludedFoods': ['mushroom'],
        'notes': 'no spicy food',
      },
      account: account,
      onboardingDiet: 'halal',
      onboardingAllergies: ['Dairy'],
      now: now,
    );
    expect(f.age, 31);
    expect(f.weightKg, 66);
    expect(f.goal, 'maintain');
    expect(f.dietType, 'veg');
    expect(f.halalRequired, isFalse, reason: 'the saved choice wins over onboarding');
    expect(f.mealsPerDay, 5);
    expect(f.cuisine, 'Pakistani');
    expect(f.allergies, 'peanuts', reason: 'not mixed with the onboarding list');
    expect(f.excludedFoods, 'mushroom');
    expect(f.notes, 'no spicy food');
    expect(f.targetWeightKg, 62, reason: 'saved had none: taken from the account');
  });

  test('a saved profile with empty numbers is topped up from the account', () {
    final f = buildNutritionPrefill(saved: {'heightCm': 0, 'weightKg': 0, 'age': 0, 'goal': ''}, account: account, now: now);
    expect(f.heightCm, 165);
    expect(f.weightKg, 70);
    expect(f.age, 30);
    expect(f.goal, 'weight_loss');
  });
}
