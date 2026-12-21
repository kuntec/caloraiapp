import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Full-width dark pill CTA used at the bottom of onboarding steps.
class OnboardingCta extends StatefulWidget {
  const OnboardingCta({
    super.key,
    required this.label,
    required this.enabled,
    required this.onPressed,
    this.loading = false,
    this.showArrow = true,
    this.leadingIcon,
  });

  final String label;
  final bool enabled;
  final VoidCallback? onPressed;
  final bool loading;
  final bool showArrow;

  /// Optional icon shown before the label.
  final IconData? leadingIcon;

  @override
  State<OnboardingCta> createState() => _OnboardingCtaState();
}

class _OnboardingCtaState extends State<OnboardingCta>
    with SingleTickerProviderStateMixin {
  static const Color _disabledBg = Color(0xFFE6E9E1);
  static const Color _disabledText = Color(0xFFA3ABA0);

  static final TweenSequence<double> _pulseSeq = TweenSequence<double>([
    TweenSequenceItem(tween: Tween<double>(begin: 1, end: 1.035), weight: 50),
    TweenSequenceItem(tween: Tween<double>(begin: 1.035, end: 1), weight: 50),
  ]);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  bool _pressed = false;

  bool get _active => widget.enabled && !widget.loading && widget.onPressed != null;

  @override
  void didUpdateWidget(covariant OnboardingCta oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasActive = oldWidget.enabled && oldWidget.onPressed != null;
    if (!wasActive && _active) _pulse.forward(from: 0);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = (widget.enabled || widget.loading) ? v3Ink : _disabledBg;
    final fgColor = (widget.enabled || widget.loading) ? v3White : _disabledText;

    return Semantics(
      button: true,
      enabled: _active,
      label: widget.label,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) =>
              Transform.scale(scale: _pulseSeq.transform(_pulse.value), child: child),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: _active ? (_) => setState(() => _pressed = true) : null,
            onTapUp: _active ? (_) => setState(() => _pressed = false) : null,
            onTapCancel: _active ? () => setState(() => _pressed = false) : null,
            onTap: _active
                ? () {
                    HapticFeedback.lightImpact();
                    widget.onPressed!();
                  }
                : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 58,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(29),
              ),
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: fgColor),
                duration: const Duration(milliseconds: 250),
                builder: (context, color, _) {
                  final c = color ?? fgColor;
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: AnimatedBuilder(
                        animation: anim,
                        builder: (context, child) => Transform.translate(
                          offset: Offset(0, (1 - anim.value) * 8),
                          child: child,
                        ),
                        child: child,
                      ),
                    ),
                    child: widget.loading
                        ? const SizedBox(
                            key: ValueKey('cta-loading'),
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              valueColor: AlwaysStoppedAnimation<Color>(v3White),
                            ),
                          )
                        : Row(
                            key: ValueKey(widget.label),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.leadingIcon != null) ...[
                                Icon(widget.leadingIcon, size: 18, color: c),
                                const SizedBox(width: 8),
                              ],
                              Flexible(
                                child: Text(
                                  widget.label,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: c,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (widget.showArrow) ...[
                                const SizedBox(width: 8),
                                Icon(Icons.arrow_forward_rounded,
                                    size: 18, color: c),
                              ],
                            ],
                          ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
