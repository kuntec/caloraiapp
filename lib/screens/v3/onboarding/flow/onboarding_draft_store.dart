import 'dart:async';
import 'dart:convert';

import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A saved, unfinished onboarding run.
class OnboardingDraft {
  const OnboardingDraft({required this.stepId, required this.state});
  final String stepId;
  final OnboardingState state;
}

/// Persists the in-progress onboarding answers as one JSON blob so an
/// interrupted run resumes at the same step. Keyed per account.
class OnboardingDraftStore {
  OnboardingDraftStore(this.accountKey);

  /// Account identifier (e.g. email). Storage key is `ob_draft_v2_<accountKey>`.
  final String accountKey;

  static const String _prefix = 'ob_draft_v2_';
  static const Duration debounce = Duration(milliseconds: 300);

  String get storageKey => '$_prefix$accountKey';

  Timer? _debounce;
  String? _pendingStep;
  OnboardingState? _pendingState;

  Future<OnboardingDraft?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return OnboardingDraft(
        stepId: map['stepId'] as String,
        state: OnboardingState.fromJson(
            (map['state'] as Map).cast<String, dynamic>()),
      );
    } catch (_) {
      // Corrupt draft: drop it and start clean.
      await prefs.remove(storageKey);
      return null;
    }
  }

  /// Writes immediately (used on step changes).
  Future<void> save(String stepId, OnboardingState state) async {
    _debounce?.cancel();
    _pendingStep = null;
    _pendingState = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      storageKey,
      jsonEncode({'stepId': stepId, 'state': state.toJson()}),
    );
  }

  /// Coalesces rapid state edits (typing, wheel scrolling) into one write.
  void scheduleSave(String stepId, OnboardingState state) {
    _pendingStep = stepId;
    _pendingState = state;
    _debounce?.cancel();
    _debounce = Timer(debounce, () {
      final s = _pendingStep;
      final st = _pendingState;
      if (s != null && st != null) unawaited(save(s, st));
    });
  }

  Future<void> clear() async {
    _debounce?.cancel();
    _pendingStep = null;
    _pendingState = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }

  void dispose() {
    _debounce?.cancel();
  }
}
