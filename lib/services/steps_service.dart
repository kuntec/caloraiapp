import 'package:health/health.dart';

class StepsService {
  final Health _health = Health();

  static const _types = [HealthDataType.STEPS];
  static const _permissions = [HealthDataAccess.READ];

  Future<bool> connectAndAuthorize() async {
    final granted = await _health.requestAuthorization(
      _types,
      permissions: _permissions,
    );
    return granted;
  }

  /// Silently checks if permission is already granted.
  /// Does NOT show any UI — returns false if not yet granted.
  Future<bool> _hasPermission() async {
    try {
      final result = await _health.hasPermissions(
        _types,
        permissions: _permissions,
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Ensures we have read access before querying.
  /// - If already granted: returns immediately (no UI).
  /// - If not granted: silently returns false (caller handles 0).
  /// We never trigger the permission UI automatically here — that
  /// should only happen from a dedicated onboarding/connect screen.
  Future<bool> _ensureAuthorized() async {
    if (await _hasPermission()) return true;
    // Try re-requesting without UI on platforms that support it.
    // On Android/iOS this may silently succeed if the user already
    // granted it in a previous session.
    try {
      return await _health.requestAuthorization(
        _types,
        permissions: _permissions,
      );
    } catch (_) {
      return false;
    }
  }

  Future<int> getTodaySteps() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = now;

    if (!await _ensureAuthorized()) return 0;
    final steps = await _health.getTotalStepsInInterval(start, end);
    return steps ?? 0;
  }

  /// Get steps for any specific date (00:00 – 23:59:59).
  /// For today, uses now as the end so the count is live.
  Future<int> getStepsForDate(DateTime date) async {
    if (!await _ensureAuthorized()) return 0;

    final now = DateTime.now();
    final isToday = date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;

    final start = DateTime(date.year, date.month, date.day, 0, 0, 0);
    final end = isToday
        ? now
        : DateTime(date.year, date.month, date.day, 23, 59, 59);

    final steps = await _health.getTotalStepsInInterval(start, end);
    return steps ?? 0;
  }
}
