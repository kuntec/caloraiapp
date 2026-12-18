import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_decor.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_transition.dart';
import 'package:calorai/screens/v3/onboarding/wheel_picker.dart';
import 'package:flutter/material.dart';

/// Start options: 5:00 am to 11:00 am in 30-minute steps (minutes since midnight).
final List<int> eatStartOptions = [for (var m = 300; m <= 660; m += 30) m];

/// Finish options: 12:00 pm to 11:00 pm in 30-minute steps.
final List<int> eatEndOptions = [for (var m = 720; m <= 1380; m += 30) m];

/// "8:00 am", "6:00 pm" for minutes since midnight.
String formatClock(int minutes) {
  final m = ((minutes % 1440) + 1440) % 1440;
  final h24 = m ~/ 60;
  final mm = (m % 60).toString().padLeft(2, '0');
  final suffix = h24 < 12 ? 'am' : 'pm';
  final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
  return '$h12:$mm $suffix';
}

/// Length of the eating window in hours. An end earlier than the start is an
/// overnight window and wraps past midnight. Equal times are invalid (0).
double eatingWindowHours(int startMinutes, int endMinutes) {
  if (startMinutes == endMinutes) return 0;
  var d = endMinutes - startMinutes;
  if (d < 0) d += 1440;
  return d / 60;
}

/// "10h" or "10.5h".
String formatWindowHours(double hours) {
  if (hours == hours.roundToDouble()) return '${hours.toInt()}h';
  return '${hours.toStringAsFixed(1)}h';
}

int _indexOf(List<int> options, int minutes) {
  final i = options.indexOf(minutes);
  return i < 0 ? 0 : i;
}

/// Screen 14: eating window with two wheels and an animated summary.
class EatingScheduleStep extends ChatStep {
  const EatingScheduleStep();

  @override
  String get id => 'eating_schedule';

  @override
  bool get topAlignedAnswers => true;

  @override
  Set<String> get requiredInteractions => const {'start', 'finish'};

  @override
  bool get supportsCompanion => true;

  @override
  int? get section => 1;

  @override
  String bubble(OnboardingState s) => 'Between what hours do you usually eat?';

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) =>
      bubbleTyped(ctx) && eatingWindowHours(s.eatStart, s.eatEnd) > 0;

  @override
  Widget buildAnswers(BuildContext context, OnboardingStepContext ctx, bool ready) {
    final s = ctx.state;
    final hours = eatingWindowHours(s.eatStart, s.eatEnd);
    return FillScroll(
      child: StaggerFadeIn(
        active: ready,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _WheelColumn(
                  label: 'Start',
                  items: eatStartOptions,
                  initialIndex: _indexOf(eatStartOptions, s.eatStart),
                  onChanged: (i) {
                    ctx.touch('start');
                    ctx.update((st) => st.copyWith(eatStart: eatStartOptions[i]));
                  },
                ),
                _WheelColumn(
                  label: 'Finish',
                  items: eatEndOptions,
                  initialIndex: _indexOf(eatEndOptions, s.eatEnd),
                  onChanged: (i) {
                    ctx.touch('finish');
                    ctx.update((st) => st.copyWith(eatEnd: eatEndOptions[i]));
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            _WindowCard(hours: hours),
            if (hours <= 0) ...[
              const SizedBox(height: 10),
              const Text(
                'Pick a finish time that is different from the start.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: v3Muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WheelColumn extends StatelessWidget {
  const _WheelColumn({
    required this.label,
    required this.items,
    required this.initialIndex,
    required this.onChanged,
  });

  final String label;
  final List<int> items;
  final int initialIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: v3Muted)),
        const SizedBox(height: 6),
        WheelPicker(
          items: [for (final m in items) formatClock(m)],
          initialIndex: initialIndex,
          onChanged: onChanged,
          width: 130,
          height: 200,
        ),
      ],
    );
  }
}

/// "Eating window: Nh" with the number animating between values.
class _WindowCard extends StatelessWidget {
  const _WindowCard({required this.hours});

  final double hours;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF6F0),
        borderRadius: BorderRadius.circular(18),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: hours, end: hours),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Text(
          'Eating window: ${formatWindowHours(v)}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: v3Green),
        ),
      ),
    );
  }
}
