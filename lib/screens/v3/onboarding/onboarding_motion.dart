import 'dart:async';

import 'package:flutter/material.dart';

const Duration kFast = Duration(milliseconds: 140);
const Duration kMed = Duration(milliseconds: 280);
const Duration kSlow = Duration(milliseconds: 420);

const Curve kEnterCurve = Curves.easeOutCubic;
const Curve kExitCurve = Curves.easeInCubic;
const Curve kPopCurve = Curves.elasticOut;

/// True when the platform asks for reduced motion (accessibility setting).
bool reduceMotion(BuildContext c) => MediaQuery.of(c).disableAnimations;

/// Fades and slides a child up after `index * step + baseDelay`.
/// Shows the child immediately when reduce-motion is enabled.
class Stagger extends StatefulWidget {
  const Stagger({
    super.key,
    required this.index,
    required this.child,
    this.baseDelay = const Duration(milliseconds: 80),
    this.step = const Duration(milliseconds: 70),
  });

  final int index;
  final Widget child;
  final Duration baseDelay;
  final Duration step;

  @override
  State<Stagger> createState() => _StaggerState();
}

class _StaggerState extends State<Stagger> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  Timer? _timer;
  bool _started = false;
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduce = reduceMotion(context);
    if (_reduce) {
      _controller.value = 1;
      return;
    }
    final delay = widget.baseDelay + widget.step * widget.index;
    if (delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduce) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = kEnterCurve.transform(_controller.value).clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 18),
            child: child,
          ),
        );
      },
    );
  }
}
