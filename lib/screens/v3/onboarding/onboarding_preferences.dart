import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Onboarding answers persisted locally after registration. Keys written by
/// earlier builds are still read (see [kAdditionalGoals]).
class OnboardingPreferences {
  const OnboardingPreferences({
    this.challenges = const [],
    this.eatingPlaces = const [],
    this.dietType = '',
    this.allergies = const [],
    this.waterHabit = '',
    this.companionName = 'Kalo',
    this.coachStyle = '',
    this.triedTracking = '',
    this.reminderPref = '',
    this.mealsPerDay = 0,
    this.eatStart = 480,
    this.eatEnd = 1080,
    this.knowsFasting = '',
    this.disclaimerAck = false,
  });

  final List<String> challenges;
  final List<String> eatingPlaces;
  final String dietType;
  final List<String> allergies;
  final String waterHabit;
  final String companionName;
  final String coachStyle;
  final String triedTracking;
  final String reminderPref;
  final int mealsPerDay;

  /// Minutes since midnight.
  final int eatStart;
  final int eatEnd;
  final String knowsFasting;
  final bool disclaimerAck;

  /// Legacy key: earlier builds stored the challenges list under this name.
  static const kAdditionalGoals = 'ob_additional_goals';
  static const kChallenges = 'ob_challenges';
  static const kEatingPlaces = 'ob_eating_places';
  static const kDietType = 'ob_diet_type';
  static const kAllergies = 'ob_allergies';
  static const kWaterHabit = 'ob_water_habit';
  static const kCompanionName = 'ob_companion_name';
  static const kCoachStyle = 'ob_coach_style';
  static const kTriedTracking = 'ob_tried_tracking';
  static const kReminderPref = 'ob_reminder_pref';
  static const kMealsPerDay = 'ob_meals_per_day';
  static const kEatStart = 'ob_eat_start';
  static const kEatEnd = 'ob_eat_end';
  static const kKnowsFasting = 'ob_knows_fasting';
  static const kDisclaimerAck = 'ob_disclaimer_ack';
  static const kCompleted = 'ob_completed';

  /// Builds the saved answers from the flow state.
  factory OnboardingPreferences.fromState(OnboardingState s) {
    return OnboardingPreferences(
      challenges: s.challenges.toList(),
      eatingPlaces: s.eatingPlaces.toList(),
      dietType: s.dietType,
      allergies: s.allergies.toList(),
      waterHabit: s.waterHabit,
      companionName: s.companionDisplay,
      coachStyle: s.coachStyle,
      triedTracking: s.triedTracking,
      reminderPref: s.reminderPref,
      mealsPerDay: s.mealsPerDay,
      eatStart: s.eatStart,
      eatEnd: s.eatEnd,
      knowsFasting: s.knowsFasting,
      disclaimerAck: s.disclaimerAck,
    );
  }

  static Future<void> save(OnboardingPreferences p) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(kChallenges, p.challenges);
    await prefs.setStringList(kEatingPlaces, p.eatingPlaces);
    await prefs.setString(kDietType, p.dietType);
    await prefs.setStringList(kAllergies, p.allergies);
    await prefs.setString(kWaterHabit, p.waterHabit);
    await prefs.setString(kCompanionName, p.companionName);
    await prefs.setString(kCoachStyle, p.coachStyle);
    await prefs.setString(kTriedTracking, p.triedTracking);
    await prefs.setString(kReminderPref, p.reminderPref);
    await prefs.setInt(kMealsPerDay, p.mealsPerDay);
    await prefs.setInt(kEatStart, p.eatStart);
    await prefs.setInt(kEatEnd, p.eatEnd);
    await prefs.setString(kKnowsFasting, p.knowsFasting);
    await prefs.setBool(kDisclaimerAck, p.disclaimerAck);
    await prefs.setBool(kCompleted, true);
  }

  /// Returns null until [save] has completed at least once.
  static Future<OnboardingPreferences?> load() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(kCompleted) != true) return null;
    return OnboardingPreferences(
      challenges: prefs.getStringList(kChallenges) ??
          prefs.getStringList(kAdditionalGoals) ??
          const [],
      eatingPlaces: prefs.getStringList(kEatingPlaces) ?? const [],
      dietType: prefs.getString(kDietType) ?? '',
      allergies: prefs.getStringList(kAllergies) ?? const [],
      waterHabit: prefs.getString(kWaterHabit) ?? '',
      companionName: prefs.getString(kCompanionName) ?? 'Kalo',
      coachStyle: prefs.getString(kCoachStyle) ?? '',
      triedTracking: prefs.getString(kTriedTracking) ?? '',
      reminderPref: prefs.getString(kReminderPref) ?? '',
      mealsPerDay: prefs.getInt(kMealsPerDay) ?? 0,
      eatStart: prefs.getInt(kEatStart) ?? 480,
      eatEnd: prefs.getInt(kEatEnd) ?? 1080,
      knowsFasting: prefs.getString(kKnowsFasting) ?? '',
      disclaimerAck: prefs.getBool(kDisclaimerAck) ?? false,
    );
  }

  /// Maps the diet types onto the legacy `_diet` values the API uses.
  static String legacyDiet(String dietType) {
    switch (dietType) {
      case 'balanced':
        return 'any';
      case 'halal':
        return 'halal';
      case 'vegetarian':
      case 'vegan':
        return 'veg';
      case 'paleo':
        return 'non-veg';
      case 'ketogenic':
        return 'keto';
      case 'high_protein':
      case 'low_carb':
        return 'any';
      default:
        return 'any';
    }
  }

  bool get eatsEverything => allergies.isEmpty;

  Map<String, dynamic> toJson() => {
        'challenges': challenges,
        'eatingPlaces': eatingPlaces,
        'dietType': dietType,
        'allergies': allergies,
        'waterHabit': waterHabit,
        'companionName': companionName,
        'coachStyle': coachStyle,
        'triedTracking': triedTracking,
        'reminderPref': reminderPref,
        'mealsPerDay': mealsPerDay,
        'eatStart': eatStart,
        'eatEnd': eatEnd,
        'knowsFasting': knowsFasting,
        'disclaimerAck': disclaimerAck,
      };

  factory OnboardingPreferences.fromJson(Map<String, dynamic> json) {
    List<String> strings(Object? v) =>
        v is List ? v.map((e) => e.toString()).toList() : const [];
    int integer(Object? v, int fallback) => v is num ? v.toInt() : fallback;
    String text(Object? v, String fallback) => v is String ? v : fallback;
    return OnboardingPreferences(
      challenges: strings(json['challenges'] ?? json['additionalGoals']),
      eatingPlaces: strings(json['eatingPlaces']),
      dietType: text(json['dietType'], ''),
      allergies: strings(json['allergies']),
      waterHabit: text(json['waterHabit'], ''),
      companionName: text(json['companionName'], 'Kalo'),
      coachStyle: text(json['coachStyle'], ''),
      triedTracking: text(json['triedTracking'], ''),
      reminderPref: text(json['reminderPref'], ''),
      mealsPerDay: integer(json['mealsPerDay'], 0),
      eatStart: integer(json['eatStart'], 480),
      eatEnd: integer(json['eatEnd'], 1080),
      knowsFasting: text(json['knowsFasting'], ''),
      disclaimerAck: json['disclaimerAck'] == true,
    );
  }
}
