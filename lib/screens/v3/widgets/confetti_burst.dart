import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A short burst of confetti falling from the top of its box. It plays once
/// when built, never takes touches and paints nothing with reduced motion.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({
    super.key,
    this.count = 46,
    this.duration = const Duration(milliseconds: 1800),
    this.seed = 7,
    this.onDone,
  });

  final int count;
  final Duration duration;
  final int seed;
  final VoidCallback? onDone;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration);
  late final List<_Piece> _pieces = _Piece.make(widget.count, widget.seed);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onDone?.call();
      return;
    }
    _c.forward().whenComplete(() => widget.onDone?.call());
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
        builder: (context, _) => CustomPaint(
          key: const ValueKey('confetti'),
          size: Size.infinite,
          painter: _ConfettiPainter(_pieces, _c.value),
        ),
      ),
    );
  }
}

class _Piece {
  _Piece(this.x, this.delay, this.speed, this.drift, this.size, this.spin, this.color);

  final double x; // 0..1 of the width
  final double delay; // 0..0.35 of the timeline
  final double speed; // fall distance, in box heights
  final double drift; // sideways travel, in box widths
  final double size;
  final double spin;
  final Color color;

  static const List<Color> _colors = [
    Color(0xFF00834A), Color(0xFFFF7100), Color(0xFFFFB400),
    Color(0xFF007BFF), Color(0xFFFF6F91), Color(0xFF9B7BFF),
  ];

  static List<_Piece> make(int n, int seed) {
    final r = math.Random(seed);
    return [
      for (var i = 0; i < n; i++)
        _Piece(
          r.nextDouble(),
          r.nextDouble() * 0.35,
          0.7 + r.nextDouble() * 0.5,
          (r.nextDouble() - 0.5) * 0.25,
          5 + r.nextDouble() * 6,
          (r.nextDouble() - 0.5) * 12,
          _colors[i % _colors.length],
        ),
    ];
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pieces) {
      final local = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final eased = Curves.easeIn.transform(local);
      final dx = (p.x + p.drift * local) * size.width;
      final dy = -p.size + eased * p.speed * size.height;
      final opacity = local < 0.8 ? 1.0 : (1 - local) / 0.2;
      final paint = Paint()..color = p.color.withValues(alpha: opacity);
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(p.spin * local);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 1.6),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
