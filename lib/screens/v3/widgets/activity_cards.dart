import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'app_widgets.dart';
import 'dashboard_style.dart';

// ─── Steps Card ───────────────────────────────────────────────────────────────
class V3StepsCard extends StatelessWidget {
  const V3StepsCard({
    super.key,
    required this.steps,
    required this.goal,
  });
  final int steps;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final pct = goal > 0 ? (steps / goal).clamp(0.0, 1.0) : 0.0;
    final pctLabel = '${(pct * 100).toStringAsFixed(1)}%';
    final estBurned = (steps * 0.04).round();
    final stepsLabel =
        steps >= 1000 ? '${(steps / 1000).toStringAsFixed(1)}k' : '$steps';
    final goalLabel =
        goal >= 1000 ? '${(goal / 1000).round()}k' : '$goal';

    return V3Card(
      child: Column(
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 19,
                backgroundColor: v3Green,
                foregroundColor: Colors.white,
                child: Icon(Icons.directions_run_rounded),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppLocalizations.of(context).steps,
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: v3Ink)),
                    V3Metric(stepsLabel, '$goalLabel steps'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: V3ProgressBar(pct, color: v3Green)),
              const SizedBox(width: 12),
              Text(pctLabel,
                  style: const TextStyle(fontSize: 17, color: v3Navy)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.local_fire_department,
                  color: v3Orange, size: 24),
              const SizedBox(width: 9),
              Flexible(
                child: Text('Est. $estBurned kcal burned',
                    style: const TextStyle(fontSize: 16, color: v3Ink)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Water Card ───────────────────────────────────────────────────────────────
class V3WaterCard extends StatelessWidget {
  const V3WaterCard({
    super.key,
    required this.amount,
    required this.goal,
    required this.onChange,
  });
  final int amount;
  final int goal;
  final ValueChanged<int> onChange;

  String get _formatted => amount < 1000
      ? '$amount'
      : '${amount ~/ 1000},${(amount % 1000).toString().padLeft(3, '0')}';

  @override
  Widget build(BuildContext context) => V3Card(
        child: Row(
          children: [
            WaterGlass(fraction: goal <= 0 ? 0 : amount / goal),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppLocalizations.of(context).water,
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: v3Ink)),
                  V3Metric(_formatted, '$goal ml', size: 24),
                ],
              ),
            ),
            const SizedBox(width: 4),
            _btn('Remove 250 ml', Icons.remove, const Color(0xFFEFEFEF),
                v3Ink, amount > 0 ? () => onChange(-250) : null),
            const SizedBox(width: 8),
            _btn('Add 250 ml', Icons.add, const Color(0xFF007BFF),
                Colors.white, amount < goal * 2 ? () => onChange(250) : null),
          ],
        ),
      );

  Widget _btn(String label, IconData icon, Color bg, Color fg,
          VoidCallback? onPressed) =>
      IconButton(
        tooltip: label,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          minimumSize: const Size.square(44),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        ),
        icon: Icon(icon),
      );
}

/// A glass that fills with water as the daily goal is approached. The level
/// animates when [fraction] changes, and a full glass gets a tick.
class WaterGlass extends StatelessWidget {
  const WaterGlass({super.key, required this.fraction});

  /// 0 = empty, 1 = goal reached (clamped).
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final f = fraction.clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: f),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, level, _) => SizedBox(
        key: const ValueKey('water-glass'),
        width: 34,
        height: 44,
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(5),
            topRight: Radius.circular(5),
            bottomLeft: Radius.circular(11),
            bottomRight: Radius.circular(11),
          ),
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Container(color: const Color(0xFFE6F1FF)),
              FractionallySizedBox(
                heightFactor: level,
                widthFactor: 1,
                child: Container(color: const Color(0xFF3D9BFF)),
              ),
              if (f >= 1)
                const Align(
                  alignment: Alignment.center,
                  child: Icon(Icons.check_rounded, color: Colors.white, size: 22),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
