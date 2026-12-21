import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/segmented_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Back button plus segmented progress bar shown at the top of each step.
class OnboardingHeader extends StatelessWidget {
  const OnboardingHeader({
    super.key,
    required this.onBack,
    required this.segments,
    required this.progress,
  });

  final VoidCallback? onBack;
  final int segments;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final enabled = onBack != null;
    return Row(
      children: [
        Opacity(
          opacity: enabled ? 1 : 0,
          child: IgnorePointer(
            ignoring: !enabled,
            child: Semantics(
              button: true,
              label: 'Back',
              child: GestureDetector(
                key: const ValueKey('onboarding-back'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.lightImpact();
                  onBack?.call();
                },
                child: Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: v3White,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFE3E8DC)),
                  ),
                  child: const Icon(
                    Icons.chevron_left_rounded,
                    size: 24,
                    color: v3Ink,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: SegmentedProgress(segments: segments, value: progress),
        ),
      ],
    );
  }
}
