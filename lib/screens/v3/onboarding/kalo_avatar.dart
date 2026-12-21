import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:flutter/material.dart';

/// Kalo the avocado mascot. Breathes while [talking], hops on [reactionTick] changes.
class KaloAvatar extends StatefulWidget {
  const KaloAvatar({
    super.key,
    this.size = 68,
    this.talking = false,
    this.reactionTick = 0,
  });

  final double size;
  final bool talking;
  final int reactionTick;

  @override
  State<KaloAvatar> createState() => _KaloAvatarState();
}

final TweenSequence<double> _hopDy = TweenSequence<double>([
  TweenSequenceItem(
    tween: Tween<double>(begin: 0, end: -12)
        .chain(CurveTween(curve: Curves.easeOut)),
    weight: 40,
  ),
  TweenSequenceItem(
    tween: Tween<double>(begin: -12, end: 0)
        .chain(CurveTween(curve: Curves.easeOutBack)),
    weight: 60,
  ),
]);

final TweenSequence<double> _hopRotate = TweenSequence<double>([
  TweenSequenceItem(
    tween: Tween<double>(begin: 0, end: -0.07)
        .chain(CurveTween(curve: Curves.easeInOut)),
    weight: 25,
  ),
  TweenSequenceItem(
    tween: Tween<double>(begin: -0.07, end: 0.07)
        .chain(CurveTween(curve: Curves.easeInOut)),
    weight: 50,
  ),
  TweenSequenceItem(
    tween: Tween<double>(begin: 0.07, end: 0)
        .chain(CurveTween(curve: Curves.easeInOut)),
    weight: 25,
  ),
]);

final Animatable<double> _hopScale = Tween<double>(begin: 1.08, end: 1)
    .chain(CurveTween(curve: Curves.easeOut));

class _KaloAvatarState extends State<KaloAvatar>
    with TickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  // Value 1 means "idle": every hop curve evaluates to its rest pose at t=1.
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
    value: 1,
  );
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = reduceMotion(context);
    _syncBreath();
  }

  @override
  void didUpdateWidget(covariant KaloAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.talking != widget.talking) _syncBreath();
    if (oldWidget.reactionTick != widget.reactionTick && !_reduce) {
      _hop.forward(from: 0);
    }
  }

  void _syncBreath() {
    if (!_reduce && widget.talking) {
      if (!_breath.isAnimating) _breath.repeat(reverse: true);
    } else {
      _breath.stop();
      _breath.animateTo(0, duration: kFast);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final gif = Image.asset(
      'assets/images/Capture.gif',
      width: size,
      height: size,
      fit: BoxFit.contain,
      cacheWidth: (size * dpr).round(),
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );

    return SizedBox(
      width: size,
      height: size,
      child: AnimatedBuilder(
        animation: Listenable.merge([_breath, _hop]),
        builder: (context, _) {
          final breath = _reduce
              ? 1.0
              : 1 + 0.035 * Curves.easeInOut.transform(_breath.value);
          final dy = _reduce ? 0.0 : _hopDy.transform(_hop.value);
          final rot = _reduce ? 0.0 : _hopRotate.transform(_hop.value);
          final hopScale = _reduce ? 1.0 : _hopScale.transform(_hop.value);

          return Transform.translate(
            offset: Offset(0, dy),
            child: Transform.rotate(
              angle: rot,
              child: Transform.scale(
                scale: breath * hopScale,
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: size,
                      height: size,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFE8F5EE),
                      ),
                    ),
                    Transform.scale(scale: 1.12, child: gif),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
