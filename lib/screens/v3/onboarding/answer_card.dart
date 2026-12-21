import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

/// Large selectable answer card used by the onboarding questions.
class AnswerCard extends StatefulWidget {
  const AnswerCard({
    super.key,
    required this.label,
    this.subtitle,
    this.icon,
    this.emoji,
    required this.selected,
    required this.onTap,
    this.multi = false,
  });

  final String label;
  final String? subtitle;
  final IconData? icon;

  /// Emoji shown in the leading tile. When set, it replaces [icon].
  final String? emoji;
  final bool selected;
  final VoidCallback onTap;
  final bool multi;

  @override
  State<AnswerCard> createState() => _AnswerCardState();
}

class _AnswerCardState extends State<AnswerCard>
    with SingleTickerProviderStateMixin {
  // Drives the icon pop and the check-in animation. Value 1 = settled selected.
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    value: widget.selected ? 1 : 0,
  );
  bool _pressed = false;

  @override
  void didUpdateWidget(covariant AnswerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) {
      _pop.forward(from: 0);
    } else if (!widget.selected) {
      _pop.value = 0;
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  void _setPressed(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    const border = Color(0xFFE3E8DC);

    void handleTap() {
      HapticFeedback.selectionClick();
      widget.onTap();
    }

    return Semantics(
      button: true,
      selected: sel,
      label: widget.label,
      onTap: handleTap,
      excludeSemantics: true,
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: handleTap,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: sel ? const Color(0xFFEAF6F0) : v3White,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: sel ? v3Green : border,
                width: sel ? 1.6 : 1,
              ),
              boxShadow: sel
                  ? const [
                      BoxShadow(
                        color: Color(0x2600834A),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ]
                  : const [],
            ),
            child: AnimatedBuilder(
              animation: _pop,
              builder: (context, _) {
                final p = kPopCurve.transform(_pop.value.clamp(0.0, 1.0));
                return Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: widget.emoji != null
                            ? (sel
                                ? const Color(0xFFDDF1E6)
                                : const Color(0xFFF0F3EC))
                            : (sel ? v3Green : const Color(0xFFF0F3EC)),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: widget.emoji != null
                          ? Transform.scale(
                              scale: sel ? 0.8 + 0.2 * p : 1,
                              child: Text(
                                widget.emoji!,
                                style: const TextStyle(fontSize: 24),
                              ),
                            )
                          : widget.icon == null
                              ? null
                              : Transform.scale(
                                  scale: sel ? 0.8 + 0.2 * p : 1,
                                  child: Icon(
                                    widget.icon,
                                    size: 24,
                                    color: sel ? v3White : v3Muted,
                                  ),
                                ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 200),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: sel ? v3Green : v3Ink,
                            ),
                            child: Text(widget.label),
                          ),
                          if (widget.subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              widget.subtitle!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: v3Muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    widget.multi
                        ? AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: sel ? v3Green : v3White,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: sel ? v3Green : const Color(0xFFB9C0B2),
                                width: 2,
                              ),
                            ),
                            child: sel
                                ? const Icon(Icons.check_rounded,
                                    size: 16, color: v3White)
                                : null,
                          )
                        : AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: sel ? v3Green : v3White,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: sel ? v3Green : const Color(0xFFB9C0B2),
                                width: 2,
                              ),
                            ),
                            child: sel
                                ? Transform.scale(
                                    scale: p,
                                    child: const Icon(Icons.check_rounded,
                                        size: 16, color: v3White),
                                  )
                                : null,
                          ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
