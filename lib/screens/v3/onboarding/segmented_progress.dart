import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:flutter/material.dart';

/// Segmented progress bar. [value] is 0..segments and may be fractional.
class SegmentedProgress extends StatelessWidget {
  const SegmentedProgress({
    super.key,
    required this.segments,
    required this.value,
  });

  final int segments;
  final double value;

  static const Color _track = Color(0xFFE2E7DA);

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: value, end: value),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOutCubic,
      builder: (context, v, _) {
        return SizedBox(
          height: 6,
          child: Row(
            children: List.generate(segments, (i) {
              final fraction = (v - i).clamp(0.0, 1.0);
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                  child: Stack(
                    children: [
                      Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: _track,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: fraction,
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: v3Green,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
