import 'dart:convert';
import 'package:calorai/api/api_resources.dart';
import 'package:http/http.dart' as http;

class StreakService {
  static Future<Map<String, dynamic>> getSummary(String token) async {
    final response = await http
        .get(
          Uri.parse(APIResource.STREAK_SUMMARY),
          headers: {
            'Authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('Streak API returned ${response.statusCode}');
    }

    return jsonDecode(response.body) as Map<String, dynamic>;
  }
}
