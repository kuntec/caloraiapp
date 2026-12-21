import 'dart:async';

import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:flutter/material.dart';

/// How the page area changes between two steps.
enum TransitionKind {
  /// Incoming page slides in from the side, outgoing parallaxes away.
  push,

  /// Same chat page stays mounted; only the answers swap.
  inPlace,

  /// Two heroes in a row: outgoing fades out, then incoming fades in. No slide.
  fadeThrough;

  /// Hero to hero: fade-through. Chat to chat: in place. Anything else: push
  /// (a hero on either side fades out or in during the push).
  static TransitionKind choose(OnboardingStep? previous, OnboardingStep next) {
    if (previous != null && previous.isHero && next.isHero) {
      return TransitionKind.fadeThrough;
    }
    final prevIsChat = previous?.kind == StepKind.chat;
    final nextIsChat = next.kind == StepKind.chat;
    return prevIsChat && nextIsChat ? TransitionKind.inPlace : TransitionKind.push;
  }
}

double _clamp01(double v) => v.clamp(0.0, 1.0).toDouble();

/// Host for the step page area. Owns one controller and draws the outgoing and
/// incoming pages itself (no AnimatedSwitcher), so the timings are exact.
///
/// - push: the incoming page slides in (ease-out) and the outgoing parallaxes
///   away. A hero on one side fades out (outgoing, first 40%) or in (incoming,
///   from 40%), so two mascots are never visible together.
/// - fadeThrough (hero to hero, 360 ms): outgoing fades out over the first 35%,
///   incoming fades in over the rest. No slide.
/// - inPlace (chat to chat): the page keeps its key; no transition.
/// - Reduced motion: a plain 120 ms fade.
///
/// The outgoing page is wrapped in a disabled [TickerMode], so its Lottie stops.
class OnboardingTransition extends StatefulWidget {
  const OnboardingTransition({
    super.key,
    required this.page,
    required this.pageKey,
    required this.forward,
    required this.kind,
    required this.reduceMotion,
    this.outgoingHero = false,
    this.incomingHero = false,
  });

  /// Builds the current page. Called once per build.
  final Widget page;

  /// Key identifying the page (`chat-page` for chat steps, step id otherwise).
  final String pageKey;
  final bool forward;
  final TransitionKind kind;
  final bool reduceMotion;

  /// Whether the outgoing / incoming step is a hero.
  final bool outgoingHero;
  final bool incomingHero;

  static const Duration pushDuration = Duration(milliseconds: 280);
  static const Duration fadeThroughDuration = Duration(milliseconds: 360);
  static const Duration reducedDuration = Duration(milliseconds: 120);

  @override
  State<OnboardingTransition> createState() => _OnboardingTransitionState();
}

class _OnboardingTransitionState extends State<OnboardingTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _outgoing = null);
      }
    });

  /// The page being replaced (null when no transition runs).
  Widget? _outgoing;
  bool _outgoingHero = false;
  bool _outgoingForward = true;

  Duration get _duration {
    if (widget.reduceMotion) return OnboardingTransition.reducedDuration;
    return widget.kind == TransitionKind.fadeThrough
        ? OnboardingTransition.fadeThroughDuration
        : OnboardingTransition.pushDuration;
  }

  @override
  void didUpdateWidget(covariant OnboardingTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageKey != widget.pageKey && widget.kind != TransitionKind.inPlace) {
      _outgoing = oldWidget.page;
      _outgoingHero = widget.outgoingHero;
      _outgoingForward = widget.forward;
      _c.duration = _duration;
      _c.forward(from: 0);
    } else if (oldWidget.pageKey != widget.pageKey) {
      _outgoing = null;
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _incoming(double v) {
    // Same wrapper structure in and out of a transition, so the page element
    // is never remounted (its Lottie and focus survive).
    final child = KeyedSubtree(
      key: ValueKey<String>('page-${widget.pageKey}'),
      child: widget.page,
    );
    if (_outgoing == null) return _fade(1, Offset.zero, child);
    final dir = widget.forward ? 1.0 : -1.0;
    double opacity = 1;
    Offset translation = Offset.zero;
    if (widget.reduceMotion) {
      opacity = v;
    } else if (widget.kind == TransitionKind.fadeThrough) {
      opacity = _clamp01((v - 0.35) / 0.65);
    } else {
      if (widget.incomingHero) opacity = _clamp01((v - 0.4) / 0.6);
      translation = Offset(dir * (1 - kEnterCurve.transform(v)), 0);
    }
    return _fade(opacity, translation, child);
  }

  Widget _outgoingWidget(double v) {
    final dir = _outgoingForward ? 1.0 : -1.0;
    double opacity = 1;
    Offset translation = Offset.zero;
    if (widget.reduceMotion) {
      opacity = 1 - v;
    } else if (widget.kind == TransitionKind.fadeThrough) {
      opacity = _clamp01(1 - v / 0.35);
    } else {
      if (_outgoingHero) opacity = _clamp01(1 - v / 0.4);
      translation = Offset(-0.3 * dir * kEnterCurve.transform(v), 0);
    }
    // Stop the outgoing page's animations while it leaves.
    return KeyedSubtree(
      key: const ValueKey<String>('outgoing'),
      child: TickerMode(
        enabled: false,
        child: _fade(opacity, translation, KeyedSubtree(
          key: const ValueKey<String>('outgoing-page'),
          child: _outgoing!,
        )),
      ),
    );
  }

  Widget _fade(double opacity, Offset translation, Widget child) {
    return Opacity(
      opacity: opacity,
      child: FractionalTranslation(translation: translation, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _c.value;
          return Stack(
            fit: StackFit.expand,
            children: [
              if (_outgoing != null) _outgoingWidget(v),
              _incoming(_outgoing == null ? 1 : v),
            ],
          );
        },
      ),
    );
  }
}

/// Fades and slides a child up (14 px) once [active] turns true, after
/// `baseDelay + index * step`. Starts already visible when reduce-motion is on.
class StaggerFadeIn extends StatefulWidget {
  const StaggerFadeIn({
    super.key,
    required this.active,
    this.index = 0,
    required this.child,
    this.baseDelay = const Duration(milliseconds: 100),
    this.step = const Duration(milliseconds: 32),
  });

  final bool active;
  final int index;
  final Widget child;
  final Duration baseDelay;
  final Duration step;

  @override
  State<StaggerFadeIn> createState() => _StaggerFadeInState();
}

class _StaggerFadeInState extends State<StaggerFadeIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  Timer? _timer;
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = reduceMotion(context);
    if (reduce != _reduce) {
      _reduce = reduce;
      _c.value = (_reduce || widget.active) ? 1 : 0;
      if (widget.active && !_reduce) _schedule();
    }
  }

  @override
  void initState() {
    super.initState();
    _c.value = widget.active ? 1 : 0;
    if (widget.active) _schedule();
  }

  @override
  void didUpdateWidget(covariant StaggerFadeIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      if (_reduce) {
        _c.value = 1;
      } else {
        _schedule();
      }
    } else if (!widget.active && oldWidget.active) {
      _timer?.cancel();
      _c.value = 0;
    }
  }

  void _schedule() {
    _timer?.cancel();
    final delay = widget.baseDelay + widget.step * widget.index;
    _timer = Timer(delay, () {
      if (mounted) _c.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = kEnterCurve.transform(_c.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 14),
            child: child,
          ),
        );
      },
    );
  }
}
