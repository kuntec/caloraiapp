import 'package:calorai/constants/subscription_guard.dart';
import 'package:flutter/material.dart';

/// Small "PRO" pill with a lock. Shown on features that need a subscription.
class ProLockBadge extends StatelessWidget {
  const ProLockBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1E0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFFC98A)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_rounded, size: 11, color: Color(0xFFE5700A)),
          SizedBox(width: 3),
          Text(
            'PRO',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: Color(0xFFE5700A),
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Rebuilds with whether the user is locked out. [accessCheck] says what that
/// means (default: no subscription and no running trial; AI features pass
/// their free-tries check). Re-checks whenever the paywall closes or the free
/// tries change.
class ProLockBuilder extends StatefulWidget {
  const ProLockBuilder({
    super.key,
    required this.builder,
    this.accessCheck,
  });

  final Widget Function(BuildContext context, bool locked) builder;
  final Future<bool> Function()? accessCheck;

  @override
  State<ProLockBuilder> createState() => _ProLockBuilderState();
}

class _ProLockBuilderState extends State<ProLockBuilder> {
  bool _locked = false;

  @override
  void initState() {
    super.initState();
    SubscriptionGuard.changes.addListener(_refresh);
    _refresh();
  }

  @override
  void dispose() {
    SubscriptionGuard.changes.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    final access = await (widget.accessCheck ?? SubscriptionGuard.hasAccess)();
    if (!mounted || _locked == !access) return;
    setState(() => _locked = !access);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _locked);
}

/// Puts a [ProLockBadge] over [child] while the user has no access. It never
/// takes touches: the tap still reaches [child], whose handler goes through
/// `SubscriptionGuard`.
class ProLockOverlay extends StatelessWidget {
  const ProLockOverlay({
    super.key,
    required this.child,
    this.alignment = Alignment.topRight,
    this.padding = const EdgeInsets.all(6),
    this.accessCheck,
  });

  final Widget child;
  final Alignment alignment;
  final EdgeInsets padding;
  final Future<bool> Function()? accessCheck;

  @override
  Widget build(BuildContext context) {
    return ProLockBuilder(
      accessCheck: accessCheck,
      builder: (context, locked) {
        if (!locked) return child;
        return Stack(
          children: [
            child,
            Positioned.fill(
              child: IgnorePointer(
                child: Align(
                  alignment: alignment,
                  child: Padding(padding: padding, child: const ProLockBadge()),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The badge on its own, in a row. Nothing while the user has access.
class ProLockInline extends StatelessWidget {
  const ProLockInline({super.key, this.accessCheck});

  final Future<bool> Function()? accessCheck;

  @override
  Widget build(BuildContext context) => ProLockBuilder(
        accessCheck: accessCheck,
        builder: (context, locked) => locked
            ? const Padding(
                padding: EdgeInsets.only(right: 8),
                child: ProLockBadge(),
              )
            : const SizedBox.shrink(),
      );
}
