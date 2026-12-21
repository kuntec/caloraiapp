import 'package:calorai/constants/subscription_guard.dart';
import 'package:calorai/screens/v3/widgets/pro_lock.dart';
import 'package:calorai/services/free_generations.dart';
import 'package:flutter/material.dart';

/// How many free tries are left in an AI feature: a green "2 free left" pill,
/// the PRO lock when none are left, and nothing for a subscriber (or until the
/// first answer from the server). Updates by itself after every try.
class FreeTriesBadge extends StatefulWidget {
  const FreeTriesBadge({super.key, required this.feature, this.compact = false, this.onTap});

  final String feature;

  /// Where a tap goes. Default: the paywall, so a person who wants to subscribe
  /// while free tries are left can do it from the badge itself.
  final VoidCallback? onTap;

  /// Shorter text ("2 free") for tight places such as the scan button.
  final bool compact;

  @override
  State<FreeTriesBadge> createState() => _FreeTriesBadgeState();
}

class _FreeTriesBadgeState extends State<FreeTriesBadge> {
  @override
  void initState() {
    super.initState();
    SubscriptionGuard.changes.addListener(_changed);
    // Asks the server once if the numbers are not known yet; the answer bumps `changes`.
    FreeGenerations.hasAccess(widget.feature).then((_) => _changed());
  }

  @override
  void dispose() {
    SubscriptionGuard.changes.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (FreeGenerations.isPremium) return const SizedBox.shrink();
    final left = FreeGenerations.remaining(widget.feature);
    if (left == null) return const SizedBox.shrink();
    return GestureDetector(
      key: const ValueKey('free-tries-tap'),
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap ?? () => FreeGenerations.showPaywall(context),
      child: left <= 0 ? const ProLockBadge() : _pill(left),
    );
  }

  Widget _pill(int left) {
    return Container(
      key: const ValueKey('free-tries-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F5EC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF9AD6B3)),
      ),
      child: Text(
        widget.compact ? '$left free' : '$left free left',
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w900,
          color: Color(0xFF00834A),
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

/// A [FreeTriesBadge] laid over [child]. It never takes touches.
class FreeTriesOverlay extends StatelessWidget {
  const FreeTriesOverlay({
    super.key,
    required this.feature,
    required this.child,
    this.compact = false,
    this.alignment = Alignment.topRight,
    this.padding = const EdgeInsets.all(6),
  });

  final String feature;
  final Widget child;
  final bool compact;
  final Alignment alignment;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: Align(
              alignment: alignment,
              child: Padding(padding: padding, child: FreeTriesBadge(feature: feature, compact: compact)),
            ),
          ),
        ),
      ],
    );
  }
}

/// A small "Upgrade" pill that opens the paywall. Shown to everybody who is not
/// Premium, never to a subscriber (and not before the app knows which it is,
/// so a subscriber does not see it flash).
class UpgradeButton extends StatefulWidget {
  const UpgradeButton({super.key, this.onTap});

  /// Where a tap goes. Default: the paywall.
  final VoidCallback? onTap;

  @override
  State<UpgradeButton> createState() => _UpgradeButtonState();
}

class _UpgradeButtonState extends State<UpgradeButton> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    SubscriptionGuard.changes.addListener(_changed);
    FreeGenerations.hasAccess(FreeGenerations.foodScan).then((_) {
      if (mounted) setState(() => _checked = true);
    });
  }

  @override
  void dispose() {
    SubscriptionGuard.changes.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked || FreeGenerations.isPremium) return const SizedBox.shrink();
    return GestureDetector(
      key: const ValueKey('upgrade-button'),
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap ?? () => FreeGenerations.showPaywall(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF1E0),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFC98A)),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.workspace_premium_rounded, size: 15, color: Color(0xFFE5700A)),
            SizedBox(width: 4),
            Text(
              'Upgrade',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFE5700A)),
            ),
          ],
        ),
      ),
    );
  }
}
