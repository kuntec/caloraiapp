import 'dart:convert';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/services/free_generations.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/meal_plan_model.dart';
import '../models/nutrition_profile_model.dart';

class MealPlanService {
  /// The signed-in user's token: the backend uses it to know whose plans these
  /// are (the userId fields must match it).
  Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    return {
      "Content-Type": "application/json",
      if (token.isNotEmpty) "Authorization": "Bearer $token",
    };
  }

  Future<void> saveProfile(NutritionProfile profile) async {
    // print(APIResource.ADD_MEAL_PROFILE);
    final response = await http.post(
      Uri.parse(APIResource.ADD_MEAL_PROFILE),
      headers: await _headers(),
      body: jsonEncode(profile.toJson()),
    );
    // print(jsonEncode(profile.toJson()));
    // print(response.body);
    final data = jsonDecode(response.body);

    if (response.statusCode != 200 || data["success"] != true) {
      // print("FAILED TO SAVE PROFILE");
      throw Exception(data["message"] ?? "Failed to save profile");
    }
  }

  Future<MealPlanModel> generateMealPlan(String userId,
      {int numberOfDays = 1}) async {
    String durationType;
    if (numberOfDays == 3) {
      durationType = "3day";
    } else if (numberOfDays == 7) {
      durationType = "7day";
    } else {
      durationType = "daily";
    }

    final response = await http.post(
      Uri.parse(APIResource.GENERATE_MEAL_PLAN),
      headers: await _headers(),
      body: jsonEncode({
        "userId": userId,
        "durationType": durationType,
        "numberOfDays": numberOfDays,
      }),
    );

    if (FreeGenerations.isLimitResponse(response)) {
      throw FreeLimitReached(FreeGenerations.mealPlan);
    }
    final data = jsonDecode(response.body);

    if (response.statusCode != 200 || data["success"] != true) {
      throw Exception(data["message"] ?? "Failed to generate meal plan");
    }

    FreeGenerations.markUsed(FreeGenerations.mealPlan);
    return MealPlanModel.fromJson(data["data"]["mealPlan"]);
  }

  Future<List<MealPlanModel>> getMealPlans(String userId) async {
    // print(APIResource.ALL_MEAL_PLANS + "/$userId");
    final response = await http.get(
      Uri.parse(APIResource.ALL_MEAL_PLANS + "/$userId"),
      headers: await _headers(),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode != 200 || data["success"] != true) {
      throw Exception(data["message"] ?? "Failed to fetch meal plans");
    }

    return (data["data"] as List<dynamic>)
        .map((e) => MealPlanModel.fromJson(e))
        .toList();
  }
}
