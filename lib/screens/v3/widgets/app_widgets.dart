import 'package:flutter/material.dart';
import '../models/food_item.dart';
import 'dashboard_style.dart';

// ─── AppProgressBar ───────────────────────────────────────────────────────────
class V3ProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  const V3ProgressBar(this.value, {super.key, this.color = v3Green});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: LinearProgressIndicator(
      value: value.clamp(0.0, 1.0),
      minHeight: 7,
      color: color,
      backgroundColor: color.withValues(alpha: 0.12),
    ),
  );
}

// ─── Food image placeholder ────────────────────────────────────────────────────
class V3FoodImage extends StatelessWidget {
  final double size;
  const V3FoodImage({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: const Color(0xFFF0EBDC),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(
      Icons.restaurant_rounded,
      color: v3Green,
      size: size * 0.45,
    ),
  );
}

// ─── Food list tile ───────────────────────────────────────────────────────────
class V3FoodTile extends StatelessWidget {
  final V3FoodItem food;
  final VoidCallback onTap;
  const V3FoodTile({super.key, required this.food, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            const V3FoodImage(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    food.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: v3Ink,
                    ),
                  ),
                  Text(
                    '${food.category} · ${food.time}',
                    style: const TextStyle(color: v3Muted, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${food.nutrition.calories}\nkcal',
              textAlign: TextAlign.end,
              style: const TextStyle(color: v3Navy, fontSize: 14),
            ),
          ],
        ),
      ),
    ),
  );
}
