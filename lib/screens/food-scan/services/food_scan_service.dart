import 'dart:convert';
import 'dart:io';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/services/free_generations.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/food_scan_model.dart';

class FoodScanService {
  static const String baseUrl = "${APIResource.BASE_URL}food-scan";

  /// The signed-in user's token: the backend uses it to know whose scans these
  /// are (the userId fields below must match it).
  Future<Map<String, String>> _headers({bool json = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    return {
      if (json) "Content-Type": "application/json",
      if (token.isNotEmpty) "Authorization": "Bearer $token",
    };
  }

  Future<FoodScanModel> analyzeFood({
    required String userId,
    required File imageFile,
  }) async {
    final request = http.MultipartRequest(
      "POST",
      Uri.parse("$baseUrl/analyze"),
    );

    request.headers.addAll(await _headers(json: false));
    request.fields["userId"] = userId;
    request.files.add(
      await http.MultipartFile.fromPath("image", imageFile.path),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    if (FreeGenerations.isLimitResponse(response)) {
      throw FreeLimitReached(FreeGenerations.foodScan);
    }
    final data = jsonDecode(response.body);

    if (response.statusCode != 200 || data["success"] != true) {
      throw Exception(data["message"] ?? "Failed to analyze food image");
    }

    FreeGenerations.markUsed(FreeGenerations.foodScan);
    return FoodScanModel.fromJson(data["data"]);
  }

  Future<List<FoodScanModel>> getHistory(String userId) async {
    final response = await http.get(
      Uri.parse("$baseUrl/history/$userId"),
      headers: await _headers(),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode != 200 || data["success"] != true) {
      throw Exception(data["message"] ?? "Failed to load food scan history");
    }

    return (data["data"] as List<dynamic>)
        .map((e) => FoodScanModel.fromJson(e))
        .toList();
  }

  Future<FoodScanModel> getSingleScan({
    required String scanId,
    required String userId,
  }) async {
    final response = await http.get(
      Uri.parse("$baseUrl/$scanId?userId=$userId"),
      headers: await _headers(),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode != 200 || data["success"] != true) {
      throw Exception(data["message"] ?? "Failed to fetch scan");
    }

    return FoodScanModel.fromJson(data["data"]);
  }

  Future<FoodScanModel> confirmScan({
    required String scanId,
    required String userId,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/$scanId/confirm"),
      headers: await _headers(),
      body: jsonEncode({"userId": userId}),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode != 200 || data["success"] != true) {
      throw Exception(data["message"] ?? "Failed to confirm scan");
    }

    return FoodScanModel.fromJson(data["data"]);
  }

  Future<void> addToLog({
    required String scanId,
    required String userId,
  }) async {
    final response = await http.post(
      Uri.parse("$baseUrl/$scanId/add-to-log"),
      headers: await _headers(),
      body: jsonEncode({"userId": userId}),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode != 200 || data["success"] != true) {
      throw Exception(data["message"] ?? "Failed to add to food log");
    }
  }

  Future<void> deleteScan({
    required String scanId,
    required String userId,
  }) async {
    final response = await http.delete(
      Uri.parse("$baseUrl/$scanId"),
      headers: await _headers(),
      body: jsonEncode({"userId": userId}),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode != 200 || data["success"] != true) {
      throw Exception(data["message"] ?? "Failed to delete scan");
    }
  }
}
