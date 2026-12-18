import 'package:calorai/screens/v3/onboarding/flow/plan_sync.dart';
import 'package:calorai/screens/v3/onboarding/flow/profile_mapping.dart';
import 'dart:convert';

import 'package:calorai/api/api_call.dart';
import 'package:calorai/models/DailyMetricsData.dart';
import 'package:calorai/models/RecentActivityData.dart';
import 'package:calorai/services/steps_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calorai/services/challenge_tracker.dart';

class V3HomeController extends ChangeNotifier {
  // ── Date ──────────────────────────────────────────────────────────────────
  final DateTime today = DateTime.now();
  DateTime selectedDate = DateTime.now();

  bool get isToday =>
      selectedDate.year == today.year &&
      selectedDate.month == today.month &&
      selectedDate.day == today.day;

  // ── Loading / error ───────────────────────────────────────────────────────
  bool isLoading = false;
  String? error;

  // ── Metrics ───────────────────────────────────────────────────────────────
  int caloriesConsumed = 0;
  int caloriesBurned = 0;
  int calorieGoal = 2000;
  int stepsCount = 0;
  int stepsGoal = 10000;
  int waterMl = 0;
  int waterGoalMl = 2000;

  // ── Recent activity ───────────────────────────────────────────────────────
  List<Activities> activities = [];

  // ── Internals ─────────────────────────────────────────────────────────────
  final _api = ApiCall();
  final _steps = StepsService();

  // ── Cache keys ────────────────────────────────────────────────────────────
  /// The account's daily calorie target, cached (also read by the Kalo chat).
  static const calorieGoalCacheKey = 'cache_calorie_goal';
  static const _kCalorieGoal    = calorieGoalCacheKey;
  static const _kMetricsPrefix  = 'cache_metrics_';
  static const _kActivityPrefix = 'cache_activity_';

  V3HomeController() {
    _init();
  }

  Future<void> _init() async {
    // 1. Load cached data for today — if found, show UI immediately (no spinner)
    final hadCache = await _loadCache(_fmt(today));
    if (!hadCache) {
      isLoading = true;
      notifyListeners();
    }

    if (hadCache) {
      // Cache hit: refresh all data silently in the background — UI is already visible
      _fetchMetrics(_fmt(today));
      _fetchActivity(_fmt(today));
      _loadCalorieGoal();
      _fetchStepsForDate(today);
    } else {
      // No cache (first launch or cleared): wait for initial load so we show something
      await Future.wait([
        _fetchMetrics(_fmt(today)),
        _fetchActivity(_fmt(today)),
        _loadCalorieGoal(),
      ]);
      await _fetchStepsForDate(today);
      isLoading = false;
      notifyListeners();
    }

    // Always backfill missed steps in the background — never blocks UI
    _backfillMissedSteps();
  }

  // ── Cache helpers ──────────────────────────────────────────────────────────

  /// Load cached metrics + activity for [dateKey].
  /// Returns true if at least metrics cache existed.
  Future<bool> _loadCache(String dateKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final metricsJson = prefs.getString('$_kMetricsPrefix$dateKey');
      if (metricsJson == null) return false;

      final m = jsonDecode(metricsJson) as Map<String, dynamic>;
      caloriesConsumed = (m['calories'] as num?)?.round() ?? 0;
      caloriesBurned   = (m['burned']   as num?)?.round() ?? 0;
      waterMl          = (m['water']    as num?)?.round() ?? 0;
      waterGoalMl      = (m['waterGoal'] as num?)?.round() ?? 2000;
      stepsCount       = (m['steps']    as num?)?.round() ?? 0;
      stepsGoal        = (m['stepsGoal'] as num?)?.round() ?? 10000;
      calorieGoal      = prefs.getInt(_kCalorieGoal) ?? 2000;

      final actJson = prefs.getString('$_kActivityPrefix$dateKey');
      if (actJson != null) {
        final list = jsonDecode(actJson) as List;
        activities = list
            .map((e) => Activities.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _saveMetricsCache(String dateKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_kMetricsPrefix$dateKey', jsonEncode({
        'calories':  caloriesConsumed,
        'burned':    caloriesBurned,
        'water':     waterMl,
        'waterGoal': waterGoalMl,
        'steps':     stepsCount,
        'stepsGoal': stepsGoal,
      }));
    } catch (_) {}
  }

  Future<void> _saveActivityCache(String dateKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_kActivityPrefix$dateKey',
        jsonEncode(activities.map((a) => a.toJson()).toList()),
      );
    } catch (_) {}
  }

  // ── Public ─────────────────────────────────────────────────────────────────
  void selectDate(DateTime date) {
    selectedDate = date;
    notifyListeners();
    _fetchMetrics(_fmt(date)).then((_) => _fetchStepsForDate(date));
    _fetchActivity(_fmt(date));
  }

  Future<void> refresh() async {
    await Future.wait([
      _fetchMetrics(_fmt(selectedDate)),
      _fetchActivity(_fmt(selectedDate)),
    ]);
    await _fetchStepsForDate(selectedDate); // Health overrides after backend
  }

  Future<void> changeWater(int delta) async {
    final newVal = (waterMl + delta).clamp(0, waterGoalMl * 2);
    waterMl = newVal;
    notifyListeners();
    if (delta > 0) ChallengeTracker.onWaterChanged(newVal);
    try {
      final token = await _token();
      await _api.updateWaterIntake(newVal, token, _fmt(selectedDate));
    } catch (_) {}
  }

  // ── Private ────────────────────────────────────────────────────────────────
  Future<void> _fetchMetrics(String date) async {
    try {
      final token = await _token();
      final data = await _api.getDailyMetricsDate(date, token);
      final m = data.metrics;
      if (m != null) {
        caloriesConsumed = (m.nutrientsConsumed?.calories ?? 0).round();
        caloriesBurned  = (m.caloriesBurned ?? 0).round();
        waterMl = (m.waterIntake?.totalMl ?? 0).round();
        waterGoalMl = (m.waterIntake?.goalMl ?? 2000).round();
        stepsGoal = (m.steps?.goal ?? 10000).round();
        // Always set steps from backend first as the fallback/cached value.
        // _fetchStepsForDate runs AFTER this and will override with live
        // Health/Health-Connect data if it returns > 0.
        stepsCount = (m.steps?.count ?? 0).round();
      }
      notifyListeners();
      _saveMetricsCache(date); // persist fresh data for next launch
    } catch (_) {}
  }

  Future<void> _fetchSteps() async {
    await _fetchStepsForDate(today);
  }

  /// Fetch steps from Health for any date and sync to backend if Health has data.
  /// - Today: sync always (live count), update last-sync marker.
  /// - Past date: sync only if backend has 0 (avoid overwriting a good stored value).
  /// This covers the case where the app was closed for 2–3 days and the backend
  /// has 0 for those dates — the next time that date is viewed or the backfill
  /// runs, Health data is saved to the backend.
  Future<void> _fetchStepsForDate(DateTime date) async {
    try {
      // Capture the backend-stored value BEFORE Health overrides it.
      // _fetchMetrics runs first (sequential), so stepsCount is the backend value here.
      final backendSteps = stepsCount;

      final s = await _steps.getStepsForDate(date);
      if (s > 0) {
        stepsCount = s;
        notifyListeners();
        if (date.year == today.year && date.month == today.month && date.day == today.day) ChallengeTracker.onStepsSynced(s);
      }

      final isDateToday = date.year == today.year &&
          date.month == today.month &&
          date.day == today.day;

      if (s > 0) {
        final token = await _token();
        if (isDateToday) {
          // Today: always sync the latest live count to backend
          await _api.syncSteps(s, token, _fmt(date));
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('last_steps_sync_date', _fmt(today));
        } else if (backendSteps == 0) {
          // Past date: backend had 0 (app was closed, steps never saved).
          // Sync now so this date is filled in permanently.
          await _api.syncSteps(s, token, _fmt(date));
        }
        // If backendSteps > 0 for a past date, the backend already has good data —
        // no need to overwrite it.
      }
    } catch (_) {}
  }

  /// On launch, fill in steps for any days the app was closed.
  /// Reads up to 7 days back so HealthKit doesn't get hammered.
  Future<void> _backfillMissedSteps() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastSyncStr = prefs.getString('last_steps_sync_date');

      // Figure out the first date we still need to sync
      DateTime startFrom;
      if (lastSyncStr == null) {
        // First ever sync — go back 7 days at most
        startFrom = today.subtract(const Duration(days: 7));
      } else {
        final lastSync = DateTime.parse(lastSyncStr);
        startFrom = lastSync.add(const Duration(days: 1));
      }

      final yesterday = today.subtract(const Duration(days: 1));

      // Build the list of missed dates (yesterday and earlier only —
      // today is handled by _fetchStepsForDate above)
      final missedDates = <DateTime>[];
      var d = startFrom;
      while (!d.isAfter(yesterday)) {
        missedDates.add(d);
        d = d.add(const Duration(days: 1));
      }

      if (missedDates.isEmpty) return;

      final token = await _token();
      for (final date in missedDates) {
        try {
          final steps = await _steps.getStepsForDate(date);
          if (steps > 0) {
            await _api.syncSteps(steps, token, _fmt(date));
          }
        } catch (_) {
          // Skip individual failures — don't abort the whole backfill
        }
      }

      // Mark today as fully synced (yesterday and before are now covered)
      await prefs.setString('last_steps_sync_date', _fmt(today));
    } catch (_) {}
  }

  Future<void> _fetchActivity(String date) async {
    try {
      final token = await _token();
      final data = await _api.recentActivity(date, token);
      activities = data.activities ?? [];
      notifyListeners();
      _saveActivityCache(date); // persist fresh data for next launch
    } catch (_) {}
  }

  Future<void> _loadCalorieGoal() async {
    try {
      final token = await _token();
      final userData = await _api.getMe(token);
      var target = userData.user?.dailyTargets?.targetCalories;
      // An account that still has the server's fixed default, but a plan was
      // worked out at sign-up on this phone: send the plan, so the dashboard
      // and the plan the user saw agree (also fixes accounts made earlier).
      final prefsForPlan = await SharedPreferences.getInstance();
      final planKcal = prefsForPlan.getInt(kPlanCalories);
      if (shouldPushPlanTargets(userData.user?.dailyTargets, planKcal)) {
        final ok = await _api.updateDailyTargets(
          token: token,
          calories: planKcal!,
          proteinG: prefsForPlan.getInt(kPlanProtein) ?? 100,
          carbsG: prefsForPlan.getInt(kPlanCarbs) ?? 250,
          fatsG: prefsForPlan.getInt(kPlanFat) ?? 70,
        );
        if (ok) target = planKcal;
      }
      if (target != null) {
        calorieGoal = (target as num).round();
        // Cache the goal so it's available immediately on next launch
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_kCalorieGoal, calorieGoal);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<String> _token() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token') ?? '';
  }

  String _fmt(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
}
