import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'dashboard_style.dart';

class V3CalorieCard extends StatelessWidget {
  const V3CalorieCard({
    super.key,
    required this.consumed,
    required this.goal,
    this.burned = 0,
  });
  final int consumed;
  final int goal;
  final int burned;

  @override
  Widget build(BuildContext context) {
    final net       = (consumed - burned).clamp(0, consumed + 1);
    final remaining = (goal - net).clamp(0, goal + burned);
    final pct       = goal > 0 ? (net / goal).clamp(0.0, 1.0) : 0.0;
    final pctLabel  = '${(pct * 100).round()}%';
    final hasBurned = burned > 0;

    return V3Card(
      child: Row(
        children: [
          // ── Left icon ───────────────────────────────────────────────────
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFE6F4EE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.local_fire_department_rounded,
                size: 26, color: v3Green),
          ),
          const SizedBox(width: 12),

          // ── Text column ─────────────────────────────────────────────────
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // consumed / goal
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$consumed',
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: v3Ink),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '/ $goal kcal',
                      style: const TextStyle(fontSize: 13, color: v3Muted),
                    ),
                  ],
                ),

                // burned row (only when > 0)
                if (hasBurned) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(Icons.directions_run_rounded,
                          size: 13, color: v3Green),
                      const SizedBox(width: 3),
                      Text(
                        '−${burned} ${AppLocalizations.of(context).kCalBurned}',
                        style: const TextStyle(
                            fontSize: 12,
                            color: v3Green,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 2),

                // remaining
                Text(
                  hasBurned
                      ? '${remaining} ${AppLocalizations.of(context).kCalRemainingNet}'
                      : '${remaining} ${AppLocalizations.of(context).kCalRemaining}',
                  style: const TextStyle(fontSize: 12, color: v3Muted),
                ),
              ],
            ),
          ),

          const SizedBox(width: 6),

          // ── Ring ────────────────────────────────────────────────────────
          SizedBox.square(
            dimension: 72,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CircularProgressIndicator(
                    value: pct,
                    strokeWidth: 8,
                    color: v3Green,
                    backgroundColor: const Color(0xFFDDE3D5),
                  ),
                ),
                Text(pctLabel,
                    style: const TextStyle(
                        fontSize: 15,
                        color: v3Ink,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
