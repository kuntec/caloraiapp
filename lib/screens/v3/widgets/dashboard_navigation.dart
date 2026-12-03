import 'package:flutter/material.dart';
import 'dashboard_style.dart';

class V3Navigation extends StatelessWidget {
  const V3Navigation({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.onScan,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        elevation: 2,
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    _dest(0, 'Home', Icons.home_rounded),
                    _dest(1, 'Food', Icons.restaurant_rounded),
                    Expanded(
                      child: Center(
                        heightFactor: 1,
                        child: IconButton(
                          tooltip: 'Scan',
                          onPressed: onScan,
                          style: IconButton.styleFrom(
                            backgroundColor: v3Green,
                            foregroundColor: Colors.white,
                            fixedSize: const Size.square(58),
                          ),
                          icon:
                              const Icon(Icons.photo_camera_outlined, size: 25),
                        ),
                      ),
                    ),
                    _dest(2, 'Exercise', Icons.directions_run_rounded),
                    _dest(3, 'Challenges', Icons.emoji_events_outlined),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _dest(int index, String label, IconData icon) {
    final active = index == selectedIndex;
    final color = active ? v3Green : v3Navy;
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        child: InkWell(
          onTap: () => onSelect(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 25, color: color),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
