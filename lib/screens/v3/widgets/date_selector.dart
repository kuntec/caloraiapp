import 'package:flutter/material.dart';
import 'dashboard_style.dart';

class V3DateSelector extends StatelessWidget {
  const V3DateSelector({
    super.key,
    required this.today,
    required this.selected,
    required this.onSelect,
  });
  final DateTime today, selected;
  final ValueChanged<DateTime> onSelect;

  static const _days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

  @override
  Widget build(BuildContext context) => Row(
    children: List.generate(7, (index) {
      // today is the rightmost slot; go back 6 days on the left
      final date = DateTime(
        today.year,
        today.month,
        today.day - (6 - index),
      );
      final isSelected = date.year == selected.year &&
          date.month == selected.month &&
          date.day == selected.day;
      final isToday = date.year == today.year &&
          date.month == today.month &&
          date.day == today.day;
      final localizations = MaterialLocalizations.of(context);

      return Expanded(
        child: Semantics(
          label: localizations.formatFullDate(date),
          selected: isSelected,
          button: true,
          excludeSemantics: true,
          child: InkWell(
            onTap: () => onSelect(date),
            borderRadius: BorderRadius.circular(11),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                color: isSelected ? v3Orange : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isToday ? 'TODAY' : _days[date.weekday - 1],
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                        color: isSelected ? Colors.white : v3Navy,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? Colors.white : v3Ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }),
  );
}
