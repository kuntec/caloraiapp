import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Vertical wheel picker with a highlighted centre row and distance-based
/// size/opacity interpolation while scrolling.
class WheelPicker extends StatefulWidget {
  const WheelPicker({
    super.key,
    required this.items,
    required this.initialIndex,
    required this.onChanged,
    this.unit,
    this.width = 100,
    this.height = 230,
    this.itemExtent = 54,
  });

  final List<String> items;
  final int initialIndex;
  final ValueChanged<int> onChanged;
  final String? unit;
  final double width;
  final double height;
  final double itemExtent;

  @override
  State<WheelPicker> createState() => WheelPickerState();
}

class WheelPickerState extends State<WheelPicker> {
  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: widget.initialIndex);
  late int _index = widget.initialIndex;

  /// Scrolls the wheel to [index] (clamped to the item range).
  void animateToIndex(int index) {
    if (!_controller.hasClients || widget.items.isEmpty) return;
    _controller.animateToItem(
      index.clamp(0, widget.items.length - 1),
      duration: kMed,
      curve: Curves.easeOutCubic,
    );
  }

  void _onSelected(int i) {
    if (i == _index) return;
    _index = i;
    HapticFeedback.selectionClick();
    widget.onChanged(i);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final extent = widget.itemExtent;
    final fadeHeight = (widget.height - extent) / 2;

    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: Stack(
        children: [
          Center(
            child: Container(
              width: widget.width - 8,
              height: extent,
              decoration: BoxDecoration(
                color: const Color(0xFFEEF3EA),
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          ListWheelScrollView.useDelegate(
            controller: _controller,
            itemExtent: extent,
            diameterRatio: 2.2,
            perspective: 0.003,
            physics: const FixedExtentScrollPhysics(),
            onSelectedItemChanged: _onSelected,
            childDelegate: ListWheelChildBuilderDelegate(
              childCount: widget.items.length,
              builder: (context, i) => _WheelItem(
                controller: _controller,
                index: i,
                label: widget.items[i],
                unit: widget.unit,
                itemExtent: extent,
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: fadeHeight,
            child: _Fade(top: true, height: fadeHeight),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: fadeHeight,
            child: _Fade(top: false, height: fadeHeight),
          ),
        ],
      ),
    );
  }
}

class _Fade extends StatelessWidget {
  const _Fade({required this.top, required this.height});
  final bool top;
  final double height;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: top ? Alignment.topCenter : Alignment.bottomCenter,
            end: top ? Alignment.bottomCenter : Alignment.topCenter,
            colors: const [v3Bg, Color(0x00F6F8F3)],
          ),
        ),
      ),
    );
  }
}

class _WheelItem extends StatelessWidget {
  const _WheelItem({
    required this.controller,
    required this.index,
    required this.label,
    required this.unit,
    required this.itemExtent,
  });

  final FixedExtentScrollController controller;
  final int index;
  final String label;
  final String? unit;
  final double itemExtent;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final pos =
            controller.hasClients ? controller.offset / itemExtent : 0.0;
        final dist = (pos - index).abs().clamp(0.0, 2.0);

        final double fontSize = dist <= 1 ? 26 - 8 * dist : 18;
        final double opacity = dist <= 1
            ? 1 - 0.55 * dist
            : (0.45 - 0.25 * (dist - 1)).clamp(0.2, 0.45);
        final double unitOpacity = (1 - 2 * dist).clamp(0.0, 1.0);

        return Center(
          child: Opacity(
            opacity: opacity,
            // scaleDown keeps large text scales from overflowing the wheel.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w800,
                      color: v3Ink,
                    ),
                  ),
                  if (unit != null)
                    Opacity(
                      opacity: unitOpacity,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          unit!,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: v3Muted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
