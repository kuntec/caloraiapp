import 'dart:async';
import 'dart:convert';

import 'package:calorai/api/api_resources.dart';
import 'package:calorai/constants/subscription_guard.dart';
import 'package:calorai/screens/v3/subscription_page.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Thrown by a service when the server says the free tries of a feature are used up.
class FreeLimitReached implements Exception {
  FreeLimitReached(this.feature);
  final String feature;
  @override
  String toString() => 'FreeLimitReached($feature)';
}

/// The free tries left in each AI feature. Everybody who is not Premium gets
/// [defaultLimit] tries per feature (the 7-day trial does not add more); then
/// the paywall opens. The server keeps the real count, this only shows it and
/// opens the paywall early.
class FreeGenerations {
  FreeGenerations._();

  static const String foodScan = 'food_scan';
  static const String mealPlan = 'meal_plan';
  static const String aiMealLogger = 'ai_meal_logger';
  static const String barcode = 'barcode';
  static const String weeklyReport = 'weekly_report';
  static const String challenge = 'challenge';
  static const String chat = 'chat';

  static const int defaultLimit = 3;

  static final Map<String, int> _remaining = {};
  static bool _premium = false;
  static bool _loaded = false;
  static bool _premiumFromPurchase = false; // the purchase says so (saved by the app)
  static String? _loadedFor; // the token the numbers belong to
  static DateTime? _loadedAt;

  /// For tests.
  static http.Client? client;

  static void reset() {
    _remaining.clear();
    _premium = false;
    _premiumFromPurchase = false;
    _loaded = false;
    _loadedFor = null;
    _loadedAt = null;
  }

  /// True for a subscriber (the server says so, or the purchase saved by the app does).
  static bool get isPremium => _premium || _premiumFromPurchase;

  /// Free tries left in [feature]; null until the first answer from the server.
  static int? remaining(String feature) => _loaded ? (_remaining[feature] ?? defaultLimit) : null;

  static Future<void> refresh() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      if (token.isEmpty) return;
      final res = await (client ?? http.Client())
          .get(Uri.parse('${APIResource.BASE_URL}usage/free-generations'), headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return;
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      _premium = body['isPremium'] == true;
      final features = (body['features'] as Map?) ?? {};
      _remaining
        ..clear()
        ..addAll({
          for (final e in features.entries) e.key as String: ((e.value as Map)['remaining'] as num?)?.toInt() ?? 0,
        });
      _loaded = true;
      _loadedFor = token;
      _loadedAt = DateTime.now();
      SubscriptionGuard.changes.value++; // lock badges re-check
    } catch (_) {
      // offline: keep what we have; the server still enforces the limit
    }
  }

  /// True when [feature] may be used now: Premium, or free tries left.
  /// If the server cannot be reached the answer is yes; the server decides.
  static Future<bool> hasAccess(String feature) async {
    final prefs = await SharedPreferences.getInstance();
    _premiumFromPurchase = prefs.getBool('isPremium') == true;
    if (_premiumFromPurchase) return true;
    final token = prefs.getString('token') ?? '';
    final stale = _loadedAt == null || DateTime.now().difference(_loadedAt!) > const Duration(seconds: 30);
    if (!_loaded || _loadedFor != token || stale) await refresh();
    if (!_loaded) return true;
    return _premium || (_remaining[feature] ?? defaultLimit) > 0;
  }

  /// Lets the user in, or opens the paywall when the free tries are used up.
  static Future<bool> checkAndGate(BuildContext context, String feature) async {
    if (await hasAccess(feature)) return true;
    if (!context.mounted) return false;
    await showPaywall(context);
    return hasAccess(feature);
  }

  static Future<void> showPaywall(BuildContext context) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const SubscriptionPage(showSkip: false, isReminder: false)),
    );
    await refresh();
    SubscriptionGuard.changes.value++;
  }

  /// One generation was made: show one try less at once, then ask the server.
  static void markUsed(String feature) {
    if (_loaded && !_premium) {
      _remaining[feature] = ((_remaining[feature] ?? defaultLimit) - 1).clamp(0, defaultLimit);
      SubscriptionGuard.changes.value++;
    }
    unawaited(refresh());
  }

  /// True for the server's "free tries used up" answer.
  static bool isLimitResponse(http.Response r) {
    if (r.statusCode != 403) return false;
    try {
      return (jsonDecode(r.body) as Map)['limitReached'] == true;
    } catch (_) {
      return false;
    }
  }
}
