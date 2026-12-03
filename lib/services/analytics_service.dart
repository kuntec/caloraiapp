import 'package:firebase_analytics/firebase_analytics.dart';

/// Central analytics service for Calorai.
/// Usage: AnalyticsService.foodLogged(mealType: 'breakfast', calories: 450);
class AnalyticsService {
  AnalyticsService._();

  static final FirebaseAnalytics instance = FirebaseAnalytics.instance;

  // ── Food logging ───────────────────────────────────────────────────────────

  static Future<void> foodLogged({
    required String mealType,
    required int calories,
    required String source, // 'search' | 'restaurant' | 'create' | 'ai' | 'scan'
  }) =>
      _log('food_logged', {
        'meal_type': mealType,
        'calories': calories,
        'source': source,
      });

  static Future<void> foodDeleted({required String mealType}) =>
      _log('food_deleted', {'meal_type': mealType});

  // ── AI Meal Logger ─────────────────────────────────────────────────────────

  static Future<void> aiMealLoggerOpened({required String mealType}) =>
      _log('ai_meal_logger_opened', {'meal_type': mealType});

  static Future<void> aiMealParsed({
    required String confidence, // 'high' | 'medium' | 'low'
    required int itemCount,
    required int totalCalories,
    required bool usedImage,
  }) =>
      _log('ai_meal_parsed', {
        'confidence': confidence,
        'item_count': itemCount,
        'total_calories': totalCalories,
        'used_image': usedImage,
      });

  static Future<void> aiMealLogged({
    required String mealType,
    required int calories,
  }) =>
      _log('ai_meal_logged', {
        'meal_type': mealType,
        'calories': calories,
      });

  // ── Food Scan ──────────────────────────────────────────────────────────────

  static Future<void> foodScanOpened() => _log('food_scan_opened', {});

  static Future<void> foodScanCompleted({
    required int itemsFound,
    required int totalCalories,
  }) =>
      _log('food_scan_completed', {
        'items_found': itemsFound,
        'total_calories': totalCalories,
      });

  // ── Exercise ───────────────────────────────────────────────────────────────

  static Future<void> exerciseLogged({
    required String exerciseName,
    required int caloriesBurned,
    required int durationMinutes,
  }) =>
      _log('exercise_logged', {
        'exercise_name': exerciseName,
        'calories_burned': caloriesBurned,
        'duration_minutes': durationMinutes,
      });

  static Future<void> exerciseDeleted() => _log('exercise_deleted', {});

  // ── Meal Plan ──────────────────────────────────────────────────────────────

  static Future<void> mealPlanViewed() => _log('meal_plan_viewed', {});

  static Future<void> mealPlanGenerated() => _log('meal_plan_generated', {});

  // ── Subscription ───────────────────────────────────────────────────────────

  static Future<void> subscriptionViewed({required bool isReminder}) =>
      _log('subscription_viewed', {'is_reminder': isReminder});

  static Future<void> subscriptionPurchased({required String plan}) =>
      _log('subscription_purchased', {'plan': plan});

  // ── Water ──────────────────────────────────────────────────────────────────

  static Future<void> waterUpdated({required int totalMl}) =>
      _log('water_updated', {'total_ml': totalMl});

  // ── Auth ───────────────────────────────────────────────────────────────────

  static Future<void> userSignedIn({required String method}) =>
      _log('user_signed_in', {'method': method}); // 'email' | 'google' | 'apple'

  static Future<void> userSignedOut() => _log('user_signed_out', {});

  // ── App open ───────────────────────────────────────────────────────────────

  static Future<void> appOpened() => _log('app_opened', {});

  // ── Helper ─────────────────────────────────────────────────────────────────

  static Future<void> _log(
    String name,
    Map<String, Object> parameters,
  ) async {
    try {
      await instance.logEvent(
        name: name,
        parameters: parameters.isEmpty ? null : parameters,
      );
    } catch (_) {
      // Never let analytics crash the app
    }
  }
}
