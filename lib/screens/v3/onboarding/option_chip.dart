import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Pill-shaped single-select option with a small pop when it becomes selected.
class OptionChip extends StatefulWidget {
  const OptionChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<OptionChip> createState() => _OptionChipState();
}

final TweenSequence<double> _chipPop = TweenSequence<double>([
  TweenSequenceItem(tween: Tween<double>(begin: 1, end: 1.06), weight: 50),
  TweenSequenceItem(tween: Tween<double>(begin: 1.06, end: 1), weight: 50),
]);

class _OptionChipState extends State<OptionChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );

  @override
  void didUpdateWidget(covariant OptionChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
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
      child: AnimatedBuilder(
        animation: _pop,
        child: GestureDetector(
          excludeFromSemantics: true,
          onTap: handleTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: sel ? const Color(0xFFEAF6F0) : v3White,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: sel ? v3Green : const Color(0xFFE3E8DC),
                width: sel ? 1.6 : 1,
              ),
              boxShadow: sel
                  ? const [
                      BoxShadow(
                        color: Color(0x2600834A),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ]
                  : const [],
            ),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: sel ? v3Green : v3Ink,
              ),
              child: Text(widget.label),
            ),
          ),
        ),
        builder: (context, child) => Transform.scale(
          scale: _chipPop.transform(_pop.value),
          child: child,
        ),
      ),
    );
  }
}

/// "+" pill that opens the add-custom-allergy sheet. Same look as [OptionChip].
class AddChip extends StatelessWidget {
  const AddChip({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add custom option',
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: v3White,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFE3E8DC)),
          ),
          child: const Icon(Icons.add_rounded, size: 20, color: v3Ink),
        ),
      ),
    );
  }
}
