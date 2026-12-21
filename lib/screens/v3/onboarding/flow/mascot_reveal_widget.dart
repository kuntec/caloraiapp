import 'dart:async';
import 'dart:math' as math;

import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:flutter/material.dart';

/// Original grocery-basket drawn with Flutter shapes (the basket only, never the
/// character), inside a square stage of side [size].
///
/// On [open]: the lid squashes, then slides off to the left, tilts and fades;
/// sparkles burst; Kalo's `welcome` clip plays inside the basket opening with a
/// pop-scale entrance (0.4 -> 1) and stops above the rim, then settles into the
/// idle loop. [onRevealed] fires once the welcome clip completes, or after
/// [fallback] if that is earlier. Reduced motion shows the idle pose at once.
class MascotRevealWidget extends StatefulWidget {
  const MascotRevealWidget({
    super.key,
    required this.open,
    this.onRevealed,
    this.size = 240,
    this.fallback = const Duration(seconds: 2),
  });

  final bool open;
  final VoidCallback? onRevealed;

  /// Side of the square stage. Callers scale this to the available space.
  final double size;

  /// Longest wait before [onRevealed] fires, even if welcome is still playing.
  final Duration fallback;

  static const Duration duration = Duration(milliseconds: 1100);

  /// Layout fractions (of [size]). The rim is the top of the basket body.
  static const double basketHeight = 0.30;
  static const double basketInset = 0.12;
  static const double rimTop = 1 - basketHeight; // 0.70 from the top
  static const double mascotSize = 0.64;
  static const double lidHeight = 0.12;

  @override
  State<MascotRevealWidget> createState() => _MascotRevealWidgetState();
}

class _MascotRevealWidgetState extends State<MascotRevealWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: MascotRevealWidget.duration,
    value: widget.open ? 1 : 0,
  );
  bool _reduce = false;
  bool _showMascot = false;
  KaloClip _mascotClip = KaloClip.idle;
  bool _revealed = false;
  Timer? _fallbackTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = reduceMotion(context);
    if (widget.open && !_showMascot) _showMascot = true;
  }

  @override
  void didUpdateWidget(covariant MascotRevealWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open && !oldWidget.open) {
      setState(() {
        _showMascot = true;
        _mascotClip = _reduce ? KaloClip.idle : KaloClip.welcome;
      });
      if (_reduce) {
        _c.value = 1;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _reveal();
        });
      } else {
        _c.forward(from: 0);
        _fallbackTimer?.cancel();
        _fallbackTimer = Timer(widget.fallback, _reveal);
      }
    } else if (!widget.open && oldWidget.open) {
      _fallbackTimer?.cancel();
      _c.value = 0;
      setState(() {
        _showMascot = false;
        _mascotClip = KaloClip.idle;
      });
      _revealed = false;
    }
  }

  void _reveal() {
    if (_revealed || !mounted) return;
    _revealed = true;
    _fallbackTimer?.cancel();
    widget.onRevealed?.call();
  }

  void _onWelcomeDone() {
    if (!mounted) return;
    setState(() => _mascotClip = KaloClip.idle);
    _reveal();
  }

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    _c.dispose();
    super.dispose();
  }

  static double _iv(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final mascotS = s * MascotRevealWidget.mascotSize;
    return SizedBox(
      width: s,
      height: s,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final squash = Curves.easeOut.transform(_iv(t, 0, 0.14));
          final lift = Curves.easeInOutCubic.transform(_iv(t, 0.14, 0.55));
          final popT = Curves.easeOutBack.transform(_iv(t, 0.3, 0.75));
          final sparkT = _iv(t, 0.35, 0.95);

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _SparklePainter(sparkT)),
              ),
              // Basket body (back layer).
              Positioned(
                left: s * MascotRevealWidget.basketInset,
                right: s * MascotRevealWidget.basketInset,
                bottom: 0,
                height: s * MascotRevealWidget.basketHeight,
                child: CustomPaint(painter: const _BasketBodyPainter()),
              ),
              // Lid: squashes, then slides left, tilts and fades away.
              Positioned(
                left: s * 0.08,
                right: s * 0.08,
                bottom: s * MascotRevealWidget.basketHeight,
                height: s * MascotRevealWidget.lidHeight,
                child: Transform(
                  alignment: Alignment.bottomLeft,
                  transform: Matrix4.identity()
                    ..translateByDouble(-s * 0.55 * lift, -s * 0.05 * lift, 0.0, 1.0)
                    ..rotateZ(-0.45 * lift)
                    ..scaleByDouble(1.0, 1 - 0.08 * squash * (1 - lift), 1.0, 1.0),
                  child: Opacity(
                    opacity: (1 - lift).clamp(0.0, 1.0),
                    child: CustomPaint(painter: const _LidPainter()),
                  ),
                ),
              ),
              // Kalo (front layer, above the lid), rising to the rim. The
              // pop-scale entrance is a transform only: no Opacity around Lottie.
              if (_showMascot)
                Positioned(
                  left: (s - mascotS) / 2,
                  top: s * MascotRevealWidget.rimTop - mascotS,
                  width: mascotS,
                  height: mascotS,
                  child: Transform.scale(
                    scale: 0.4 + 0.6 * popT,
                    alignment: Alignment.bottomCenter,
                    child: KaloLottie(
                      clip: _mascotClip,
                      width: mascotS,
                      height: mascotS,
                      repeat: _mascotClip == KaloClip.idle ? true : null,
                      onCompleted:
                          _mascotClip == KaloClip.welcome ? _onWelcomeDone : null,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _BasketBodyPainter extends CustomPainter {
  const _BasketBodyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w * 0.86, h - 8)
      ..quadraticBezierTo(w * 0.85, h, w * 0.78, h)
      ..lineTo(w * 0.22, h)
      ..quadraticBezierTo(w * 0.15, h, w * 0.14, h - 8)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFD9A066));

    final weave = Paint()
      ..color = const Color(0xFFB9824C)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    for (var i = 1; i <= 3; i++) {
      final y = h * i / 4;
      final inset = (w * 0.02) + (w * 0.12) * (y / h);
      canvas.drawLine(Offset(inset, y), Offset(w - inset, y), weave);
    }
    for (var i = 1; i <= 3; i++) {
      final x = w * i / 4;
      canvas.drawLine(Offset(x, 4), Offset(w * 0.5 + (x - w * 0.5) * 0.8, h), weave);
    }
  }

  @override
  bool shouldRepaint(covariant _BasketBodyPainter oldDelegate) => false;
}

class _LidPainter extends CustomPainter {
  const _LidPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(size.height * 0.45),
    );
    canvas.drawRRect(r, Paint()..color = const Color(0xFFC4894F));
    final knob = Paint()..color = const Color(0xFF8E5B2E);
    canvas.drawCircle(Offset(size.width / 2, size.height * 0.35), size.height * 0.12, knob);
  }

  @override
  bool shouldRepaint(covariant _LidPainter oldDelegate) => false;
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final center = Offset(size.width / 2, size.height * 0.62);
    final alpha = (1 - t).clamp(0.0, 1.0);
    final paint = Paint()..color = v3Green.withValues(alpha: alpha);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final dist = size.width * (0.25 + 0.3 * t);
      final p = center + Offset(math.cos(a), math.sin(a)) * dist;
      canvas.drawCircle(p, 4 * (1 - t) + 1.5, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SparklePainter oldDelegate) => oldDelegate.t != t;
}
