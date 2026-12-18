import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calorai/screens/v3/subscription_page.dart';

/// Central gate for subscription-only features.
///
/// Usage:
///   if (!await SubscriptionGuard.checkAndGate(context)) return;
///   if (!mounted) return;
///
/// [hasAccess]      – returns true if user is premium OR within 7-day trial.
/// [checkAndGate]   – checks access; if denied, pushes the paywall and
///                    re-checks after it closes. Returns true if access is
///                    granted (immediately or after subscribing).
class SubscriptionGuard {
  SubscriptionGuard._();

  /// Bumped whenever the paywall closes, so lock badges re-check access.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static Future<bool> hasAccess() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Premium subscriber
      if (prefs.getBool('isPremium') == true) return true;
      // Active 7-day trial
      final trialStr = prefs.getString('trialStartDate') ?? '';
      if (trialStr.isEmpty) return false;
      final trialStart = DateTime.tryParse(trialStr);
      if (trialStart == null) return false;
      return DateTime.now()
          .isBefore(trialStart.add(const Duration(days: 7)));
    } catch (_) {
      return false;
    }
  }

  static Future<bool> checkAndGate(BuildContext context) async {
    if (await hasAccess()) return true;
    if (!context.mounted) return false;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const SubscriptionPage(showSkip: false, isReminder: false),
      ),
    );
    // Re-check after paywall closes (user may have subscribed)
    changes.value++;
    return hasAccess();
  }
}
