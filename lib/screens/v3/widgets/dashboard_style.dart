import 'package:flutter/material.dart';

// ─── Colour tokens ────────────────────────────────────────────────────────────
const v3Green  = Color(0xFF00834A);
const v3Orange = Color(0xFFFF7100);
const v3Navy   = Color(0xFF243C85);
const v3Muted  = Color(0xFF62708E);
const v3Ink    = Color(0xFF101116);
const v3Bg     = Color(0xFFF6F8F3);

// ─── DashboardCard ────────────────────────────────────────────────────────────
class V3Card extends StatelessWidget {
  const V3Card({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      boxShadow: const [
        BoxShadow(
          color: Color(0x110F172A),
          blurRadius: 12,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: child,
  );
}

// ─── DashboardMetric (value / goal) ──────────────────────────────────────────
class V3Metric extends StatelessWidget {
  const V3Metric(this.value, this.goal, {super.key, this.size = 30});
  final String value, goal;
  final double size;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 5,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        value,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w800,
          height: 1.1,
          color: v3Ink,
        ),
      ),
      Text(
        '/ $goal',
        style: const TextStyle(color: v3Navy, fontSize: 17),
      ),
    ],
  );
}
