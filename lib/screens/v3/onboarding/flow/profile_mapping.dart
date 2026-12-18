import 'package:calorai/screens/v3/onboarding/flow/onboarding_draft_store.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/plan_calculator.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_preferences.dart';
import 'package:calorai/screens/v3/widgets/kalo_name.dart';
import 'package:calorai/services/notification_service.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Values in the shape the existing registration request expects.
class ProfileDraft {
  const ProfileDraft({
    required this.name,
    required this.gender,
    required this.dob,
    required this.height,
    required this.weight,
    required this.activity,
    required this.goal,
    required this.dietLegacy,
  });

  final String name;
  final String gender;
  final DateTime dob;

  /// Whole centimetres and kilograms as strings, as the API takes them.
  final String height;
  final String weight;
  final String activity;

  /// weight_loss | maintenance | muscle_gain.
  final String goal;

  /// any | halal | veg | non-veg | keto.
  final String dietLegacy;
}

const Map<String, String> _goalMap = {
  'lose': 'weight_loss',
  'maintain': 'maintenance',
  'gain': 'muscle_gain',
};

/// Maps the flow answers onto the existing profile fields.
///
/// Date of birth: the flow asks for an age, not a birthday, so the date is
/// approximated as `DateTime(now.year - age, now.month, now.day)`. On 29 Feb
/// in a non-leap target year Dart rolls the date forward to 1 Mar.
///
/// Defaults match the old profile screen when an answer is missing (gender
/// male, activity moderate, goal maintenance, diet any).
ProfileDraft mapStateToProfile(OnboardingState s, {DateTime? now}) {
  final n = now ?? DateTime.now();
  return ProfileDraft(
    name: s.userName.trim(),
    gender: s.gender.isEmpty ? 'male' : s.gender,
    // The age wheel gives whole years only, so any date that makes the person
    // exactly that age will do. One day before the "birthday" is used so that a
    // server whose date is a day behind this phone's (UTC against a phone ahead
    // of it) still counts the same age instead of one year less.
    dob: DateTime(n.year - s.age, n.month, n.day - 1),
    height: '${s.heightCm}',
    weight: '${s.weightKg}',
    activity: s.activity.isEmpty ? 'moderate' : s.activity,
    goal: _goalMap[s.goal] ?? 'maintenance',
    dietLegacy: OnboardingPreferences.legacyDiet(s.dietType),
  );
}

/// Notification toggles implied by the reminder preference. Null means leave
/// that toggle unchanged.
class ReminderPlan {
  const ReminderPlan({this.breakfast, this.lunch, this.dinner, this.water});

  final bool? breakfast;
  final bool? lunch;
  final bool? dinner;
  final bool? water;

  bool get isNoop => breakfast == null && lunch == null && dinner == null && water == null;
}

/// morning -> breakfast only; meals -> breakfast, lunch, dinner;
/// personalized -> all four; later or unanswered -> no change.
ReminderPlan reminderPlanFor(String reminderPref) {
  switch (reminderPref) {
    case 'morning':
      return const ReminderPlan(breakfast: true, lunch: false, dinner: false);
    case 'meals':
      return const ReminderPlan(breakfast: true, lunch: true, dinner: true);
    case 'personalized':
      return const ReminderPlan(breakfast: true, lunch: true, dinner: true, water: true);
    default:
      return const ReminderPlan();
  }
}

/// Writes the plan into the notification SharedPreferences booleans. This does
/// not request notification permission.
Future<void> applyReminderPlan(SharedPreferences prefs, ReminderPlan plan) async {
  if (plan.breakfast != null) await prefs.setBool(NotificationService.kBreakfast, plan.breakfast!);
  if (plan.lunch != null) await prefs.setBool(NotificationService.kLunch, plan.lunch!);
  if (plan.dinner != null) await prefs.setBool(NotificationService.kDinner, plan.dinner!);
  if (plan.water != null) await prefs.setBool(NotificationService.kWater, plan.water!);
}

/// Saves the onboarding extras after a successful registration: the answers,
/// the reminder toggles, and the draft clear. Each step runs on its own. A
/// failure is logged and the next step still runs, so none of them can block
/// navigation. The hooks are for tests; leave them out in app code.
Future<void> persistOnboardingExtras(
  SharedPreferences prefs,
  OnboardingState answers,
  String email, {
  @visibleForTesting
  Future<void> Function(OnboardingPreferences p)? savePreferences,
  @visibleForTesting
  Future<void> Function(SharedPreferences prefs, ReminderPlan plan)? applyReminders,
  @visibleForTesting
  Future<void> Function(String email)? clearDraft,
}) async {
  try {
    await (savePreferences ?? OnboardingPreferences.save)(
      OnboardingPreferences.fromState(answers),
    );
  } catch (e, st) {
    debugPrint('persistOnboardingExtras: saving answers failed: $e\n$st');
  }
  try {
    await (applyReminders ?? applyReminderPlan)(
      prefs,
      reminderPlanFor(answers.reminderPref),
    );
  } catch (e, st) {
    debugPrint('persistOnboardingExtras: applying reminders failed: $e\n$st');
  }
  try {
    KaloName.set(answers.companionDisplay);
  } catch (e, st) {
    debugPrint('persistOnboardingExtras: setting the companion name failed: $e\n$st');
  }
  try {
    await prefs.setString(kUserName, answers.userName.trim());
  } catch (e, st) {
    debugPrint('persistOnboardingExtras: saving the name failed: $e\n$st');
  }
  try {
    await savePlanSummary(prefs, answers);
  } catch (e, st) {
    debugPrint('persistOnboardingExtras: saving the plan failed: $e\n$st');
  }
  try {
    await (clearDraft ?? _clearDraftFor)(email);
  } catch (e, st) {
    debugPrint('persistOnboardingExtras: clearing draft failed: $e\n$st');
  }
}

/// SharedPreferences keys of the saved plan summary.
const String kPlanCalories = 'ob_plan_calories';
const String kPlanProtein = 'ob_plan_protein';
const String kPlanCarbs = 'ob_plan_carbs';
const String kPlanFat = 'ob_plan_fat';
const String kPlanTargetKg = 'ob_plan_target_kg';
const String kPlanReachDate = 'ob_plan_reach_date';
const String kPlanGoal = 'ob_plan_goal';

/// The first name typed in onboarding, for greetings.
const String kUserName = 'ob_user_name';

/// Saves the estimated plan so later screens (paywall, home) can mention it.
Future<void> savePlanSummary(SharedPreferences prefs, OnboardingState s, {DateTime? now}) async {
  final plan = buildPlan(s, now: now);
  await prefs.setInt(kPlanCalories, plan.calories);
  await prefs.setInt(kPlanProtein, plan.proteinG);
  await prefs.setInt(kPlanCarbs, plan.carbsG);
  await prefs.setInt(kPlanFat, plan.fatG);
  await prefs.setInt(kPlanTargetKg, plan.targetKg);
  await prefs.setString(kPlanReachDate, plan.reachDate.toIso8601String());
  await prefs.setString(kPlanGoal, plan.goal);
}

/// One line for the paywall, or null when no plan was saved.
String? savedPlanLine(SharedPreferences prefs) {
  final kcal = prefs.getInt(kPlanCalories);
  if (kcal == null) return null;
  final goal = prefs.getString(kPlanGoal) ?? '';
  final target = prefs.getInt(kPlanTargetKg);
  final date = DateTime.tryParse(prefs.getString(kPlanReachDate) ?? '');
  if (goal == 'maintain' || target == null || date == null) {
    return 'Your plan: $kcal kcal a day';
  }
  return 'Your plan: $kcal kcal a day · $target kg by ${formatPlanDate(date)}';
}

Future<void> _clearDraftFor(String email) => OnboardingDraftStore(email).clear();
