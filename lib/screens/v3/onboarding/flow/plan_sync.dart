import 'package:calorai/models/UserRegisterData.dart';

/// Older servers give every new account the same fixed targets
/// (2000 kcal, 100 g protein, 250 g carbs, 70 g fat) instead of working them
/// out from the profile. Newer servers work them out, so a user would then see
/// one number on the plan screen and another on the dashboard.
bool hasServerDefaultTargets(DailyTargets? t) {
  if (t == null) return false;
  num? n(dynamic v) => v is num ? v : num.tryParse('$v');
  return n(t.targetCalories) == 2000 &&
      n(t.targetProteinG) == 100 &&
      n(t.targetCarbsG) == 250 &&
      n(t.targetFatsG) == 70;
}

/// Whether the plan shown at sign-up must be sent to the server so the
/// dashboard shows the same number: only when the server kept its default and
/// the plan is different from it.
bool shouldPushPlanTargets(DailyTargets? server, int? planCalories) =>
    planCalories != null && planCalories != 2000 && hasServerDefaultTargets(server);
