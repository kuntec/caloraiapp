import 'dart:async';

import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Full-width dark CTA. Disabled is light grey. Enabling pulses once, the
/// label cross-fades when it changes, [loading] shows a spinner, and a press
/// is ignored for 350 ms after the previous one (double-tap guard).
class OnboardingContinueButton extends StatefulWidget {
  const OnboardingContinueButton({
    super.key,
    required this.label,
    required this.enabled,
    required this.onPressed,
    this.loading = false,
    this.showArrow = true,
  });

  final String label;
  final bool enabled;
  final VoidCallback? onPressed;
  final bool loading;
  final bool showArrow;

  static const Duration guard = Duration(milliseconds: 350);

  @override
  State<OnboardingContinueButton> createState() =>
      _OnboardingContinueButtonState();
}

class _OnboardingContinueButtonState extends State<OnboardingContinueButton>
    with SingleTickerProviderStateMixin {
  static const Color _disabledBg = Color(0xFFE6E9E1);
  static const Color _disabledText = Color(0xFFA3ABA0);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  Timer? _guard;
  bool _pressed = false;
  bool _reduce = false;

  bool get _active =>
      widget.enabled && !widget.loading && widget.onPressed != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.of(context).disableAnimations;
  }

  @override
  void didUpdateWidget(covariant OnboardingContinueButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasActive =
        oldWidget.enabled && !oldWidget.loading && oldWidget.onPressed != null;
    if (!wasActive && _active && !_reduce) _pulse.forward(from: 0);
  }

  @override
  void dispose() {
    _guard?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  void _press() {
    if (!_active || (_guard?.isActive ?? false)) return;
    HapticFeedback.lightImpact();
    _guard = Timer(OnboardingContinueButton.guard, () {});
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final live = widget.enabled || widget.loading;
    final bgColor = live ? v3Ink : _disabledBg;
    final fgColor = live ? v3White : _disabledText;

    return Semantics(
      button: true,
      enabled: _active,
      label: widget.label,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 90),
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) {
            final t = _pulse.value;
            final scale = 1 + 0.035 * (t < 0.5 ? t * 2 : (1 - t) * 2);
            return Transform.scale(scale: scale, child: child);
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: _active ? (_) => setState(() => _pressed = true) : null,
            onTapUp: _active ? (_) => setState(() => _pressed = false) : null,
            onTapCancel:
                _active ? () => setState(() => _pressed = false) : null,
            onTap: _active ? _press : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 58,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(29),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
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
                        key: ValueKey('cta-${widget.label}'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 250),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: fgColor,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                              child: Text(widget.label),
                            ),
                          ),
                          if (widget.showArrow) ...[
                            const SizedBox(width: 8),
                            Icon(Icons.arrow_forward_rounded,
                                size: 18, color: fgColor),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
