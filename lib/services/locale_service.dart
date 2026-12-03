import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Global locale notifier — listen to this to rebuild the app when
/// the user picks a different language in Settings.
final localeNotifier = ValueNotifier<Locale?>(null);

const _kLocaleKey = 'app_locale';

/// Call once at startup (before runApp) to restore the saved locale.
Future<void> loadSavedLocale() async {
  final prefs = await SharedPreferences.getInstance();
  final code  = prefs.getString(_kLocaleKey);
  if (code != null && code.isNotEmpty) {
    localeNotifier.value = Locale(code);
  }
}

/// Persist the chosen locale and update the notifier.
Future<void> setLocale(Locale locale) async {
  localeNotifier.value = locale;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_kLocaleKey, locale.languageCode);
}

/// Reset to device locale.
Future<void> clearLocale() async {
  localeNotifier.value = null;
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(_kLocaleKey);
}

/// All languages the app supports, in display order.
const supportedLocales = <Locale>[
  Locale('en'),
  Locale('de'),
  Locale('fr'),
  Locale('it'),
  Locale('nl'),
  Locale('ru'),
  Locale('es'),
];

/// Human-readable names shown in the picker.
const localeLabels = <String, String>{
  'en': '🇬🇧  English',
  'de': '🇩🇪  Deutsch',
  'fr': '🇫🇷  Français',
  'it': '🇮🇹  Italiano',
  'nl': '🇳🇱  Nederlands',
  'ru': '🇷🇺  Русский',
  'es': '🇪🇸  Español',
};
