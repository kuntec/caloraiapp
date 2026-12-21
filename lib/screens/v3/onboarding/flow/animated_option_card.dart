import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_transition.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One option in a grid or list. [clip] shows a Kalo animation tile (grid cards).
class OptionSpec {
  const OptionSpec({
    required this.id,
    required this.label,
    this.icon,
    this.clip,
    this.emoji,
  });

  final String id;
  final String label;
  final IconData? icon;
  final KaloClip? clip;

  /// Emoji tile (diet and similar lists). Shown in place of [icon].
  final String? emoji;
}

/// Selectable card. Selected: green border, soft green tint, animated check
/// (circle for single choice, rounded square for multi). A GIF tile is frozen
/// unless the card is selected.
class AnimatedOptionCard extends StatefulWidget {
  const AnimatedOptionCard({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.clip,
    this.emoji,
    this.subtitle,
    this.multi = false,
    this.tall = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final KaloClip? clip;
  final String? emoji;
  final String? subtitle;
  final bool multi;

  /// Vertical layout with the GIF on top (grid cards).
  final bool tall;

  @override
  State<AnimatedOptionCard> createState() => _AnimatedOptionCardState();
}

class _AnimatedOptionCardState extends State<AnimatedOptionCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _check = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    value: widget.selected ? 1 : 0,
  );
  bool _pressed = false;

  @override
  void didUpdateWidget(covariant AnimatedOptionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) {
      _check.forward(from: 0);
    } else if (!widget.selected && oldWidget.selected) {
      _check.value = 0;
    }
  }

  @override
  void dispose() {
    _check.dispose();
    super.dispose();
  }

  /// Kalo for a tall card: the animated clip when selected, otherwise its
  /// poster frame (frozen, no ticking).
  Widget _mascot(double size) {
    final clip = widget.clip;
    if (clip == null || size <= 0) return const SizedBox.shrink();
    return KaloLottie(
      clip: clip,
      width: size,
      frozen: !widget.selected,
      repeat: true,
    );
  }

  Widget _tile(bool sel) {
    if (widget.clip != null) {
      return SizedBox(width: 46, height: 46, child: _mascot(46));
    }
    if (widget.emoji != null) {
      return Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: sel ? const Color(0xFFDDF1E6) : const Color(0xFFF0F3EC),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(widget.emoji!, style: const TextStyle(fontSize: 24)),
      );
    }
    if (widget.icon == null) return const SizedBox.shrink();
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: sel ? v3Green : const Color(0xFFF0F3EC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(widget.icon, size: 24, color: sel ? v3White : v3Muted),
    );
  }

  void _handleTap() {
    HapticFeedback.selectionClick();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    const border = Color(0xFFE3E8DC);

    final leading = widget.tall ? const SizedBox.shrink() : _tile(sel);

    final checkMark = AnimatedBuilder(
      animation: _check,
      builder: (context, _) {
        final p = kPopCurve.transform(_check.value.clamp(0.0, 1.0));
        final box = AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: sel ? v3Green : v3White,
            borderRadius: BorderRadius.circular(widget.multi ? 7 : 12),
            border: Border.all(
              color: sel ? v3Green : const Color(0xFFB9C0B2),
              width: 2,
            ),
          ),
          child: sel
              ? Transform.scale(
                  scale: p.clamp(0.0, 1.2),
                  child: const Icon(Icons.check_rounded,
                      size: 16, color: v3White),
                )
              : null,
        );
        return box;
      },
    );

    final text = Column(
      crossAxisAlignment: widget.tall
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 200),
          textAlign: widget.tall ? TextAlign.center : TextAlign.start,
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
            style: const TextStyle(fontSize: 12.5, color: v3Muted),
          ),
        ],
      ],
    );

    final body = widget.tall
        ? (widget.clip == null
            ? Center(child: text)
            : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                flex: 3,
                child: LayoutBuilder(
                  builder: (context, box) => Center(
                    child: _mascot(box.biggest.shortestSide),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              text,
            ],
          ))
        : Row(
            children: [
              leading,
              const SizedBox(width: 14),
              Expanded(child: text),
              const SizedBox(width: 10),
              checkMark,
            ],
          );

    return Semantics(
      button: true,
      selected: sel,
      label: widget.label,
      onTap: _handleTap,
      excludeSemantics: true,
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: _handleTap,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1,
          duration: const Duration(milliseconds: 90),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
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
            child: widget.tall
                ? Stack(
                    children: [
                      Positioned.fill(child: body),
                      Positioned(top: 0, right: 0, child: checkMark),
                    ],
                  )
                : body,
          ),
        ),
      ),
    );
  }
}

/// Two-column grid of [AnimatedOptionCard]s. Each card fades in with a small
/// stagger once [ready] is true. Only the selected GIF animates.
class AnimatedOptionGrid extends StatelessWidget {
  const AnimatedOptionGrid({
    super.key,
    required this.options,
    required this.selected,
    required this.onTap,
    required this.ready,
    this.multi = false,
    this.columns = 2,
    this.cardHeight = 176,
  });

  final List<OptionSpec> options;
  final Set<String> selected;
  final ValueChanged<String> onTap;
  final bool ready;
  final bool multi;
  final int columns;
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < options.length; i += columns) {
      final rowChildren = <Widget>[];
      for (var c = 0; c < columns; c++) {
        final idx = i + c;
        if (c > 0) rowChildren.add(const SizedBox(width: 12));
        rowChildren.add(Expanded(
          child: idx < options.length
              ? StaggerFadeIn(
                  active: ready,
                  index: idx,
                  child: SizedBox(
                    height: cardHeight,
                    child: _card(options[idx]),
                  ),
                )
              : const SizedBox.shrink(),
        ));
      }
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 12));
      rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: rowChildren));
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }

  Widget _card(OptionSpec o) => AnimatedOptionCard(
        key: ValueKey('option-${o.id}'),
        label: o.label,
        icon: o.icon,
        clip: o.clip,
        emoji: o.emoji,
        tall: true,
        multi: multi,
        selected: selected.contains(o.id),
        onTap: () => onTap(o.id),
      );
}
