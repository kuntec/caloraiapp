import 'dart:async';

import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:flutter/material.dart';

/// Chat bubble that types its [text] out character by character.
/// The full text is laid out invisibly so the bubble never resizes while typing.
class KaloBubble extends StatefulWidget {
  const KaloBubble({
    super.key,
    required this.text,
    this.animate = true,
    this.onTypingDone,
  });

  final String text;
  final bool animate;
  final VoidCallback? onTypingDone;

  @override
  State<KaloBubble> createState() => _KaloBubbleState();
}

class _KaloBubbleState extends State<KaloBubble>
    with SingleTickerProviderStateMixin {
  static const Duration _startDelay = Duration(milliseconds: 280);
  static const Duration _charDelay = Duration(milliseconds: 22);
  static const Duration _punctPause = Duration(milliseconds: 120);
  static const TextStyle _style = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: v3Ink,
    height: 1.35,
  );

  late final AnimationController _caret = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );
  Timer? _timer;
  int _shown = 0;
  bool _done = false;
  bool _notified = false;
  bool _reduce = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = reduceMotion(context);
    if (!_started) {
      _started = true;
      _begin();
    }
  }

  @override
  void didUpdateWidget(covariant KaloBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.animate != widget.animate) {
      _begin();
    }
  }

  void _begin() {
    _timer?.cancel();
    _notified = false;
    if (!widget.animate || _reduce) {
      _shown = widget.text.length;
      _done = true;
      _caret.stop();
      WidgetsBinding.instance.addPostFrameCallback((_) => _notify());
      return;
    }
    _shown = 0;
    _done = false;
    _caret.repeat(reverse: true);
    _timer = Timer(_startDelay, _tick);
  }

  bool _isPunct(String ch) => '.,!?;:'.contains(ch);

  void _tick() {
    if (!mounted) return;
    final len = widget.text.length;
    if (_shown >= len) {
      _finishTyping();
      return;
    }
    setState(() => _shown++);
    if (_shown >= len) {
      _finishTyping();
      return;
    }
    final pause =
        _isPunct(widget.text[_shown - 1]) ? _punctPause : Duration.zero;
    _timer = Timer(_charDelay + pause, _tick);
  }

  void _finishTyping() {
    _timer?.cancel();
    if (!_done) {
      setState(() {
        _shown = widget.text.length;
        _done = true;
      });
    }
    _caret.stop();
    _notify();
  }

  void _notify() {
    if (!mounted || _notified) return;
    _notified = true;
    widget.onTypingDone?.call();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _caret.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final full = widget.text;
    final shown = _shown.clamp(0, full.length);

    final caret = WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: FadeTransition(
        opacity: _caret,
        child: Container(
          width: 2,
          height: 18,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: v3Green,
            borderRadius: BorderRadius.circular(1),
          ),
        ),
      ),
    );

    return Semantics(
      label: full,
      excludeSemantics: true,
      child: Align(
        alignment: Alignment.topLeft,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _done ? null : _finishTyping,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                key: const ValueKey('kalo-bubble-surface'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                decoration: BoxDecoration(
                  color: const Color(0xFFECEFE8),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Stack(
                  children: [
                    // Invisible full text keeps the bubble size constant.
                    Opacity(
                      opacity: 0,
                      child: Text(full, style: _style),
                    ),
                    Text.rich(
                      TextSpan(
                        style: _style,
                        children: [
                          TextSpan(text: full.substring(0, shown)),
                          if (!_done) caret,
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Positioned(
                left: -7,
                top: 18,
                child: CustomPaint(
                  size: Size(8, 14),
                  painter: _TailPainter(Color(0xFFECEFE8)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TailPainter extends CustomPainter {
  const _TailPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width, 0)
      ..lineTo(0, size.height / 2)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TailPainter oldDelegate) =>
      oldDelegate.color != color;
}
