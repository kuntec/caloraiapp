import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calorai/api/api_resources.dart';

/// Auto-tracks challenge progress for all challenge types.
///
/// Challenge types and what triggers progress:
///   food_logging → one meal logged per day counts as 1 day of progress
///   hydration    → reaching 2000 ml in a day counts as 1 day of progress
///   steps        → reaching 10 000 steps in a day counts as 1 day of progress
///   workout      → each completed workout counts as 1 unit of progress
///
/// All methods are fire-and-forget — call them without awaiting.
class ChallengeTracker {
  static const int _stepsGoal = 10000;
  static const int _waterGoalMl = 2000; // 8 × 250 ml glasses

  // ── Helpers ───────────────────────────────────────────────────────────────

  static String _todayStr() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  static Future<String?> _token() async {
    final p = await SharedPreferences.getInstance();
    final t = p.getString('token') ?? '';
    return t.isEmpty ? null : t;
  }

  /// Returns list of active (non-completed) participations from the backend.
  static Future<List<_Part>> _activeParticipations() async {
    try {
      final tok = await _token();
      if (tok == null) return [];

      final res = await http
          .get(
            Uri.parse(APIResource.CHALLENGES_MY),
            headers: {'Authorization': 'Bearer $tok'},
          )
          .timeout(const Duration(seconds: 6));

      if (res.statusCode != 200) return [];
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final list = body['participations'] as List? ?? [];

      return list
          .map((p) {
            final c = p['challengeId'];
            if (c == null) return null;
            final completed = p['completed'] as bool? ?? false;
            if (completed) return null; // skip finished challenges
            return _Part(
              id: p['_id'] as String,
              challengeId: (c as Map<String, dynamic>)['_id'] as String,
              type: c['type'] as String,
            );
          })
          .whereType<_Part>()
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Sends PATCH /:challengeId/progress with { increment: N }.
  static Future<void> _inc(String challengeId, int amount, String tok) async {
    try {
      await http
          .patch(
            Uri.parse('${APIResource.CHALLENGES_PROGRESS}/$challengeId/progress'),
            headers: {
              'Authorization': 'Bearer $tok',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'increment': amount}),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Call after any successful food log entry (any screen / method).
  /// Counts at most 1 progress unit per day per food_logging challenge.
  static Future<void> onFoodLogged() async {
    try {
      final tok = await _token();
      if (tok == null) return;
      final prefs = await SharedPreferences.getInstance();
      final today = _todayStr();

      for (final p in await _activeParticipations()) {
        if (p.type != 'food_logging') continue;
        final key = '_ct_food_${p.id}';
        if (prefs.getString(key) == today) continue; // already counted today
        await _inc(p.challengeId, 1, tok);
        await prefs.setString(key, today);
      }
    } catch (_) {}
  }

  /// Call when the user's daily water total changes, passing the new value in ml.
  /// Counts 1 progress unit the first time the daily total reaches ≥ 2000 ml.
  static Future<void> onWaterChanged(int newTotalMl) async {
    if (newTotalMl < _waterGoalMl) return;
    try {
      final tok = await _token();
      if (tok == null) return;
      final prefs = await SharedPreferences.getInstance();
      final today = _todayStr();

      for (final p in await _activeParticipations()) {
        if (p.type != 'hydration') continue;
        final key = '_ct_water_${p.id}';
        if (prefs.getString(key) == today) continue;
        await _inc(p.challengeId, 1, tok);
        await prefs.setString(key, today);
      }
    } catch (_) {}
  }

  /// Call after each daily step sync, passing today's total step count.
  /// Counts 1 progress unit the first time daily steps reach ≥ 10 000.
  static Future<void> onStepsSynced(int todaySteps) async {
    if (todaySteps < _stepsGoal) return;
    try {
      final tok = await _token();
      if (tok == null) return;
      final prefs = await SharedPreferences.getInstance();
      final today = _todayStr();

      for (final p in await _activeParticipations()) {
        if (p.type != 'steps') continue;
        final key = '_ct_steps_${p.id}';
        if (prefs.getString(key) == today) continue;
        await _inc(p.challengeId, 1, tok);
        await prefs.setString(key, today);
      }
    } catch (_) {}
  }

  /// Call when the user marks a workout as completed.
  /// Each workout counts as 1 unit (no daily limit).
  static Future<void> onWorkoutCompleted() async {
    try {
      final tok = await _token();
      if (tok == null) return;

      for (final p in await _activeParticipations()) {
        if (p.type != 'workout') continue;
        await _inc(p.challengeId, 1, tok!);
      }
    } catch (_) {}
  }
}

class _Part {
  final String id;
  final String challengeId;
  final String type;
  const _Part({required this.id, required this.challengeId, required this.type});
}
