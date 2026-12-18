import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:flutter/material.dart';

/// Three-segment progress bar. [value] is 0..segments, may be fractional. The
/// fill animates 600 ms easeInOut whenever [value] changes.
class OnboardingProgressBar extends StatelessWidget {
  const OnboardingProgressBar({
    super.key,
    required this.value,
    this.segments = 3,
  });

  final double value;
  final int segments;

  static const Duration fillDuration = Duration(milliseconds: 600);
  static const Color _track = Color(0xFFE2E7DA);

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: value, end: value),
      duration: fillDuration,
      curve: Curves.easeInOut,
      builder: (context, v, _) {
        return Semantics(
          label: 'Progress',
          value: '${(v / segments * 100).round()} percent',
          child: SizedBox(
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
          ),
        );
      },
    );
  }
}
