import 'package:calorai/screens/v3/onboarding/onboarding_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('load returns null before anything is saved', () async {
    expect(await OnboardingPreferences.load(), isNull);
  });

  test('save then load round-trips every field', () async {
    const saved = OnboardingPreferences(
      challenges: ['nutrition', 'sleep'],
      eatingPlaces: ['home', 'delivery'],
      dietType: 'vegan',
      allergies: ['peanut', 'kiwi fruit'],
      waterHabit: 'not_sure',
    );
    await OnboardingPreferences.save(saved);

    final loaded = await OnboardingPreferences.load();
    expect(loaded, isNotNull);
    expect(loaded!.challenges, ['nutrition', 'sleep']);
    expect(loaded.eatingPlaces, ['home', 'delivery']);
    expect(loaded.dietType, 'vegan');
    expect(loaded.allergies, ['peanut', 'kiwi fruit']);
    expect(loaded.waterHabit, 'not_sure');
    expect(loaded.eatsEverything, isFalse);
    expect(loaded.toJson(), saved.toJson());
  });

  test('save round-trips the new flow answers', () async {
    const saved = OnboardingPreferences(
      companionName: 'Momo',
      coachStyle: 'gentle',
      triedTracking: 'a_little',
      reminderPref: 'meals',
      mealsPerDay: 3,
      eatStart: 510,
      eatEnd: 1200,
      knowsFasting: 'skip',
      disclaimerAck: true,
    );
    await OnboardingPreferences.save(saved);
    final loaded = await OnboardingPreferences.load();
    expect(loaded!.companionName, 'Momo');
    expect(loaded.coachStyle, 'gentle');
    expect(loaded.triedTracking, 'a_little');
    expect(loaded.reminderPref, 'meals');
    expect(loaded.mealsPerDay, 3);
    expect(loaded.eatStart, 510);
    expect(loaded.eatEnd, 1200);
    expect(loaded.knowsFasting, 'skip');
    expect(loaded.disclaimerAck, isTrue);
    expect(loaded.toJson(), saved.toJson());
  });

  test('a build that stored challenges under the legacy key still loads', () async {
    SharedPreferences.setMockInitialValues({
      'ob_completed': true,
      'ob_additional_goals': ['sleep'],
    });
    final loaded = await OnboardingPreferences.load();
    expect(loaded!.challenges, ['sleep']);
  });

  test('save writes the documented keys and completion flag', () async {
    await OnboardingPreferences.save(const OnboardingPreferences(
      eatingPlaces: ['out'],
      dietType: 'halal',
      waterHabit: 'yes',
    ));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(OnboardingPreferences.kEatingPlaces), ['out']);
    expect(prefs.getString(OnboardingPreferences.kDietType), 'halal');
    expect(prefs.getString(OnboardingPreferences.kWaterHabit), 'yes');
    expect(prefs.getBool(OnboardingPreferences.kCompleted), isTrue);
    expect(OnboardingPreferences.kAllergies, 'ob_allergies');
  });

  test('legacyDiet maps all eight diet types', () {
    expect(OnboardingPreferences.legacyDiet('balanced'), 'any');
    expect(OnboardingPreferences.legacyDiet('halal'), 'halal');
    expect(OnboardingPreferences.legacyDiet('vegetarian'), 'veg');
    expect(OnboardingPreferences.legacyDiet('vegan'), 'veg');
    expect(OnboardingPreferences.legacyDiet('paleo'), 'non-veg');
    expect(OnboardingPreferences.legacyDiet('ketogenic'), 'keto');
    expect(OnboardingPreferences.legacyDiet('high_protein'), 'any');
    expect(OnboardingPreferences.legacyDiet('low_carb'), 'any');
    expect(OnboardingPreferences.legacyDiet('unknown'), 'any');
  });

  test('eatsEverything is true only when there are no allergies', () {
    expect(const OnboardingPreferences().eatsEverything, isTrue);
    expect(
      const OnboardingPreferences(allergies: ['nuts']).eatsEverything,
      isFalse,
    );
  });

  test('fromJson reverses toJson', () {
    const p = OnboardingPreferences(
      challenges: ['stress'],
      eatingPlaces: ['home'],
      dietType: 'paleo',
      allergies: ['dairy'],
      waterHabit: 'no',
    );
    final back = OnboardingPreferences.fromJson(p.toJson());
    expect(back.toJson(), p.toJson());
  });
}
