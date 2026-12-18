import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:flutter/material.dart';

/// Direction-aware slide + fade between onboarding steps.
class StepTransition extends StatelessWidget {
  const StepTransition({
    super.key,
    required this.stepIndex,
    required this.forward,
    required this.child,
  });

  final int stepIndex;
  final bool forward;
  final Widget child;

  static const Duration _duration = Duration(milliseconds: 340);
  static const Duration _exitDuration = Duration(milliseconds: 200);

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotion(context);
    final dir = forward ? 1.0 : -1.0;

    return AnimatedSwitcher(
      duration: reduce ? kFast : _duration,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topCenter,
        children: [...previousChildren, if (currentChild != null) currentChild],
      ),
      transitionBuilder: (child, animation) {
        final isIncoming = child.key == ValueKey<int>(stepIndex);

        if (reduce) {
          return FadeTransition(opacity: animation, child: child);
        }

        if (isIncoming) {
          return AnimatedBuilder(
            animation: animation,
            child: child,
            builder: (context, child) {
              final t = kEnterCurve.transform(animation.value);
              return Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: FractionalTranslation(
                  translation: Offset(dir * 0.10 * (1 - t), 0),
                  child: child,
                ),
              );
            },
          );
        }

        // Exiting child: fade out over the first 200 ms of the 340 ms switch.
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final elapsed = (1 - animation.value) *
                _duration.inMilliseconds /
                _exitDuration.inMilliseconds;
            final p = kExitCurve.transform(elapsed.clamp(0.0, 1.0));
            return Opacity(
              opacity: 1 - p,
              child: FractionalTranslation(
                translation: Offset(-dir * 0.06 * p, 0),
                child: child,
              ),
            );
          },
        );
      },
      child: KeyedSubtree(
        key: ValueKey<int>(stepIndex),
        child: child,
      ),
    );
  }
}
