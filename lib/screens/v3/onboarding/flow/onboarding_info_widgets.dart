import 'dart:math' as math;

import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:flutter/material.dart';

/// Rotation (radians) and scale for the tilt-in entrance at progress [t] (0..1).
/// Starts at -10 degrees and scale 0.9; settles at 0 degrees and scale 1.
({double angle, double scale}) tiltInTransform(double t) {
  final e = Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
  return (
    angle: -10 * math.pi / 180 * (1 - e),
    scale: 0.9 + 0.1 * e,
  );
}

/// Illustration card that enters rotated -10 degrees and scaled 0.9, settling
/// to 0 degrees and scale 1 over 600 ms (easeOutBack).
class TiltInCard extends StatefulWidget {
  const TiltInCard({super.key, required this.child});

  final Widget child;

  static const Duration duration = Duration(milliseconds: 600);

  @override
  State<TiltInCard> createState() => _TiltInCardState();
}

class _TiltInCardState extends State<TiltInCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: TiltInCard.duration,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final v = tiltInTransform(_c.value);
        return Transform.scale(
          scale: v.scale,
          child: Transform.rotate(angle: v.angle, child: child),
        );
      },
    );
  }
}

/// Card with a line chart that draws itself once. No numbers on the chart.
class ProgressIllustrationCard extends StatefulWidget {
  const ProgressIllustrationCard({super.key});

  @override
  State<ProgressIllustrationCard> createState() => _ProgressIllustrationCardState();
}

class _ProgressIllustrationCardState extends State<ProgressIllustrationCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 200,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: v3White,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [v3CardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your progress',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: v3Muted),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => CustomPaint(
                size: Size.infinite,
                painter: LineChartPainter(
                  progress: Curves.easeInOut.transform(_c.value),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Gently rising line, drawn from left to right up to [progress] (0..1).
class LineChartPainter extends CustomPainter {
  const LineChartPainter({required this.progress});

  final double progress;

  static const List<double> _points = [0.85, 0.7, 0.75, 0.5, 0.55, 0.32, 0.22];

  @override
  void paint(Canvas canvas, Size size) {
    final guide = Paint()
      ..color = const Color(0xFFE3E8DC)
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guide);
    }

    final path = Path();
    for (var i = 0; i < _points.length; i++) {
      final x = size.width * i / (_points.length - 1);
      final y = size.height * _points[i];
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final stroke = Paint()
      ..color = v3Green
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final metric in path.computeMetrics()) {
      final partial = metric.extractPath(0, metric.length * progress.clamp(0.0, 1.0));
      canvas.drawPath(partial, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant LineChartPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Small green information pill.
class GreenInfoPill extends StatelessWidget {
  const GreenInfoPill({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF6F0),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: v3Green),
      ),
    );
  }
}

/// Soft, slowly moving coloured blobs behind a hero illustration. Static when
/// reduce-motion is on.
class BlobBackground extends StatefulWidget {
  const BlobBackground({super.key, this.height = 300});

  final double height;

  @override
  State<BlobBackground> createState() => _BlobBackgroundState();
}

class _BlobBackgroundState extends State<BlobBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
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
    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _BlobPainter(_reduce ? 0 : _c.value),
        ),
      ),
    );
  }
}

class _BlobPainter extends CustomPainter {
  const _BlobPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final a = 2 * math.pi * t;
    final blobs = [
      (const Color(0xFFBFE8D2), Offset(0.32 + 0.06 * math.sin(a), 0.4), 0.42),
      (const Color(0xFFFFD9B0), Offset(0.7 + 0.05 * math.cos(a), 0.55), 0.36),
      (const Color(0xFFD7DBFF), Offset(0.5 + 0.08 * math.sin(a + 1), 0.8), 0.3),
    ];
    for (final (color, center, radius) in blobs) {
      canvas.drawCircle(
        Offset(size.width * center.dx, size.height * center.dy),
        size.shortestSide * radius,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BlobPainter oldDelegate) => oldDelegate.t != t;
}

/// Mock notification card that slides down into place once on entry.
class SlideDownCard extends StatefulWidget {
  const SlideDownCard({super.key, required this.child});

  final Widget child;

  @override
  State<SlideDownCard> createState() => _SlideDownCardState();
}

class _SlideDownCardState extends State<SlideDownCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeOutBack.transform(_c.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: _c.value.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, (t - 1) * 60), child: child),
        );
      },
    );
  }
}
