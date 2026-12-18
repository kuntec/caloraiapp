import 'dart:async';

import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Types [text] out one character at a time. Starts after [startDelay], then
/// one character every [charDelay]. Tap finishes immediately. The timer is
/// cancelled on dispose and whenever [text] changes (the new text restarts).
class TypewriterText extends StatefulWidget {
  const TypewriterText({
    super.key,
    required this.text,
    this.style,
    this.onDone,
    this.charDelay = const Duration(milliseconds: 30),
    this.startDelay = const Duration(milliseconds: 120),
    this.enabled = true,
    this.textAlign,
    this.reserveTexts = const [],
    this.minLines = 1,
  });

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// Other texts this bubble may show. All are laid out invisibly so the
  /// bubble keeps the height of the longest one.
  final List<String> reserveTexts;

  /// Minimum number of lines the bubble reserves.
  final int minLines;

  /// Called once per text when typing completes (or is skipped).
  final ValueChanged<String>? onDone;
  final Duration charDelay;
  final Duration startDelay;

  /// When false the full text shows immediately (reduced motion).
  final bool enabled;

  @override
  State<TypewriterText> createState() => _TypewriterTextState();
}

class _TypewriterTextState extends State<TypewriterText> {
  Timer? _timer;
  int _shown = 0;
  bool _done = false;
  bool _reduce = false;
  bool _started = false;

  /// Text whose completion has been reported. Prevents double callbacks.
  String? _notifiedFor;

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
  void didUpdateWidget(covariant TypewriterText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.enabled != widget.enabled) {
      _begin();
    }
  }

  void _begin() {
    _timer?.cancel();
    _timer = null;
    if (!widget.enabled || _reduce) {
      _shown = widget.text.length;
      _done = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _notify());
      if (mounted) setState(() {});
      return;
    }
    _shown = 0;
    _done = false;
    _timer = Timer(widget.startDelay, _tick);
    if (mounted) setState(() {});
  }

  void _tick() {
    if (!mounted) return;
    if (_shown >= widget.text.length) {
      _finish();
      return;
    }
    setState(() => _shown++);
    if (_shown >= widget.text.length) {
      _finish();
      return;
    }
    _timer = Timer(widget.charDelay, _tick);
  }

  void _finish() {
    _timer?.cancel();
    _timer = null;
    if (!_done && mounted) {
      setState(() {
        _shown = widget.text.length;
        _done = true;
      });
    }
    _notify();
  }

  void _notify() {
    if (!mounted || _notifiedFor == widget.text) return;
    _notifiedFor = widget.text;
    widget.onDone?.call(widget.text);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final full = widget.text;
    final shown = _shown.clamp(0, full.length);
    final style = widget.style ?? DefaultTextStyle.of(context).style;
    return Semantics(
      label: full,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _done
            ? null
            : () {
                HapticFeedback.selectionClick();
                _finish();
              },
        child: Stack(
          children: [
            // Invisible copies reserve the final height (longest text, minimum
            // line count). They are never painted.
            for (final t in {full, ...widget.reserveTexts})
              Opacity(
                opacity: 0,
                child: Text(t, style: style, textAlign: widget.textAlign),
              ),
            if (widget.minLines > 1)
              Opacity(
                opacity: 0,
                child: Text(
                  List.filled(widget.minLines, '\u00A0').join('\n'),
                  style: style,
                  textAlign: widget.textAlign,
                ),
              ),
            Text(full.substring(0, shown),
                style: style, textAlign: widget.textAlign),
          ],
        ),
      ),
    );
  }
}

/// Full-width rounded speech bubble with a small left tail. The bubble
/// stretches to the width it is given and reserves its final height while
/// typing, so the layout never jumps.
class AnimatedSpeechBubble extends StatelessWidget {
  const AnimatedSpeechBubble({
    super.key,
    required this.text,
    this.onDone,
    this.enabled = true,
    this.reserveTexts = const [],
    this.minLines = 1,
  });

  final String text;
  final ValueChanged<String>? onDone;
  final bool enabled;
  final List<String> reserveTexts;
  final int minLines;

  static const Color bubbleColor = Color(0xFFECEFE8);
  static const TextStyle textStyle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: v3Ink,
    height: 1.35,
  );

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          key: const ValueKey('speech-bubble-surface'),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.circular(20),
          ),
          child: TypewriterText(
            text: text,
            style: textStyle,
            onDone: onDone,
            enabled: enabled,
            reserveTexts: reserveTexts,
            minLines: minLines,
          ),
        ),
        const Positioned(
          left: -7,
          top: 18,
          child: CustomPaint(
            size: Size(8, 14),
            painter: _TailPainter(bubbleColor),
          ),
        ),
      ],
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
