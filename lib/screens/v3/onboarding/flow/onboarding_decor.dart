import 'dart:math' as math;

import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/companion_scope.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:flutter/material.dart';

/// Decorative food shapes that bob gently around [child]. Drawn with Flutter
/// icons and shapes. Static when reduce-motion is on.
class FloatingFoodIcons extends StatefulWidget {
  const FloatingFoodIcons({super.key, this.child});

  final Widget? child;

  @override
  State<FloatingFoodIcons> createState() => _FloatingFoodIconsState();
}

class _FloatingFoodIconsState extends State<FloatingFoodIcons>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  bool _reduce = false;

  /// Edge placements only, so the centred heading stays uncovered.
  static const List<_Decor> _items = [
    _Decor(Alignment(-0.88, -0.8), _DecorKind.apple, 0.0, 1.25),
    _Decor(Alignment(0.86, -0.84), _DecorKind.leaf, 0.2, 1.2),
    _Decor(Alignment(0.92, 0.5), _DecorKind.drop, 0.45, 1.3),
    _Decor(Alignment(-0.92, 0.18), _DecorKind.carrot, 0.7, 1.2),
    _Decor(Alignment(-0.72, 0.88), _DecorKind.drop, 0.15, 1.1),
    _Decor(Alignment(0.8, 0.86), _DecorKind.apple, 0.6, 1.15),
    _Decor(Alignment(0.0, -0.98), _DecorKind.leaf, 0.85, 1.0),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = reduceMotion(context);
    if (_reduce) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => Stack(
                children: [
                  for (final d in _items)
                    Align(
                      alignment: d.alignment,
                      child: Transform.translate(
                        offset: Offset(
                          0,
                          _reduce
                              ? 0
                              : math.sin(2 * math.pi * (_c.value + d.phase)) * 10,
                        ),
                        child: Transform.rotate(
                          angle: _reduce
                              ? 0
                              : math.sin(2 * math.pi * (_c.value + d.phase)) * 0.12,
                          child: Transform.scale(
                            scale: d.scale,
                            child: _DecorShape(kind: d.kind),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (widget.child != null) widget.child!,
      ],
    );
  }
}

/// Hearts and sparkles rising around the mascot, looping. Separate widgets
/// drawn with Flutter icons (the mascot GIF has no hearts pose).
class HeartsSparkles extends StatefulWidget {
  const HeartsSparkles({super.key, this.count = 6});

  final int count;

  @override
  State<HeartsSparkles> createState() => _HeartsSparklesState();
}

class _HeartsSparklesState extends State<HeartsSparkles>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = reduceMotion(context);
    if (_reduce) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => LayoutBuilder(
          builder: (context, box) {
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < widget.count; i++)
                  _particle(i, box.biggest),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _particle(int i, Size size) {
    final phase = (_c.value + i / widget.count) % 1.0;
    final x = size.width * (0.15 + 0.7 * ((i * 37) % 100) / 100);
    final y = size.height * (0.9 - 0.8 * phase);
    final opacity = _reduce ? 0.0 : (phase < 0.8 ? phase / 0.2 : (1 - phase) / 0.2).clamp(0.0, 1.0);
    final isHeart = i.isEven;
    return Positioned(
      left: x,
      top: y,
      child: Opacity(
        opacity: opacity,
        child: Icon(
          isHeart ? Icons.favorite_rounded : Icons.auto_awesome_rounded,
          size: isHeart ? 18 : 16,
          color: isHeart ? const Color(0xFFFF6F91) : const Color(0xFFFFB400),
        ),
      ),
    );
  }
}

enum _DecorKind { apple, leaf, drop, carrot }

class _Decor {
  const _Decor(this.alignment, this.kind, this.phase, this.scale);
  final Alignment alignment;
  final _DecorKind kind;
  final double phase;
  final double scale;
}

class _DecorShape extends StatelessWidget {
  const _DecorShape({required this.kind});
  final _DecorKind kind;

  @override
  Widget build(BuildContext context) {
    switch (kind) {
      case _DecorKind.apple:
        return CustomPaint(size: const Size(36, 36), painter: _ApplePainter());
      case _DecorKind.carrot:
        return CustomPaint(size: const Size(30, 36), painter: _CarrotPainter());
      case _DecorKind.leaf:
        return const Icon(Icons.eco_rounded, size: 30, color: v3Green);
      case _DecorKind.drop:
        return const Icon(Icons.water_drop_rounded, size: 28, color: v3Blue);
    }
  }
}

class _ApplePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawOval(
      Rect.fromLTWH(0, size.height * 0.18, size.width, size.height * 0.8),
      Paint()..color = const Color(0xFFEF5350),
    );
    canvas.drawOval(
      Rect.fromLTWH(size.width * 0.52, 0, size.width * 0.36, size.height * 0.28),
      Paint()..color = v3Green,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CarrotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..moveTo(size.width * 0.1, size.height * 0.25)
      ..lineTo(size.width * 0.9, size.height * 0.25)
      ..lineTo(size.width * 0.5, size.height)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFFF8A3D));
    canvas.drawOval(
      Rect.fromLTWH(size.width * 0.3, 0, size.width * 0.4, size.height * 0.3),
      Paint()..color = v3Green,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Scrollable body that still fills the available height, so content centres
/// vertically on tall screens and scrolls on short ones (360x640, large text).
///
/// On a companion step (see [CompanionScope]) the content is top-aligned and
/// its natural size is measured, so the companion has a free band below it.
/// Otherwise it is centred in the available height, as before.
class FillScroll extends StatelessWidget {
  const FillScroll({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = CompanionScope.maybeOf(context);
    final content = scope == null
        ? child
        : CompanionContentProbe(
            controller: scope.controller,
            stepId: scope.stepId,
            child: child,
          );
    return LayoutBuilder(
      builder: (context, box) {
        if (scope != null && scope.topAlign) {
          return SingleChildScrollView(child: content);
        }
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Align(alignment: Alignment.center, child: content),
          ),
        );
      },
    );
  }
}
