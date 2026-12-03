import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calorai/api/api_call.dart';

/// Silently refreshes the backend token using Firebase identity.
/// Call this whenever a 401 is received from the backend.
/// Returns the new token, or null if refresh failed.
class TokenService {
  static Future<String?> refreshToken() async {
    try {
      final firebaseUser = FirebaseAuth.instance.currentUser;
      if (firebaseUser == null) return null;

      final email = firebaseUser.email ?? '';
      final uid = firebaseUser.uid;

      if (email.isEmpty) return null;

      // Re-authenticate with backend using Firebase UID
      final result = await ApiCall().socialLogin(uid, email);
      final newToken = result.token?.toString() ?? '';

      if (newToken.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', newToken);
        return newToken;
      }
    } catch (_) {}
    return null;
  }

  /// Gets the current token, refreshing it silently if needed.
  /// Pass [force] = true to always refresh.
  static Future<String> getToken({bool force = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!force) {
      final existing = prefs.getString('token') ?? '';
      if (existing.isNotEmpty) return existing;
    }
    return await refreshToken() ?? '';
  }
}
