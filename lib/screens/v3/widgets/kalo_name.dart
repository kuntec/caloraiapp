import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The name the user gave their companion in onboarding (default "Kalo").
/// Every screen that mentions the companion reads it from here, so the app
/// never says "Kalo" to someone who named theirs something else.
class KaloName {
  KaloName._();

  static const String fallback = 'Kalo';
  static const String prefsKey = 'ob_companion_name';

  /// Listen to this to rebuild when the name changes.
  static final ValueNotifier<String> notifier = ValueNotifier<String>(fallback);

  static String get value => notifier.value;

  /// Sets the name (blank falls back to "Kalo").
  static void set(String name) {
    final t = name.trim();
    notifier.value = t.isEmpty ? fallback : t;
  }

  /// Reads the saved name. Safe to call more than once.
  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      set(prefs.getString(prefsKey) ?? fallback);
    } catch (_) {}
  }
}
