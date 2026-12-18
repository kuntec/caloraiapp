import 'dart:math' as math;

import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_decor.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_transition.dart';
import 'package:calorai/screens/v3/onboarding/flow/plan_calculator.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:calorai/screens/v3/onboarding/wheel_picker.dart';
import 'package:calorai/screens/v3/widgets/confetti_burst.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Ages offered by the age wheel.
final List<int> ageOptions = [for (var a = 13; a <= 90; a++) a];

/// Heights (cm) and weights (kg) offered by the body wheels.
final List<int> heightOptions = [for (var h = 100; h <= 250; h++) h];
final List<int> weightOptions = [for (var w = 30; w <= 200; w++) w];

/// Imperial summary: feet/inches and pounds, e.g. 170 cm, 70 kg -> 5′7″ · 154 lb.
/// Same formula as the profile setup screen.
String imperialSummary(int cm, int kg) {
  final totalInches = (cm / 2.54).round();
  final feet = totalInches ~/ 12;
  final inches = totalInches - feet * 12;
  final lb = (kg * 2.20462).round();
  return "$feet′$inches″ · $lb lb";
}

/// Screen 22: almost-there intro with a count-up and small confetti shapes.
class ProfileIntroStep extends OnboardingStep {
  const ProfileIntroStep();

  @override
  String get id => 'profile_intro';

  @override
  bool get isHero => true;

  @override
  StepKind get kind => StepKind.hero;

  @override
  int? get section => 2;

  @override
  List<KaloClip> get clips => const [KaloClip.dancing];

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) {
    final reduce = reduceMotion(context);
    final duration = Duration(milliseconds: reduce ? 0 : 900);
    return FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const KaloLottie(clip: KaloClip.dancing, width: 220),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 3),
            duration: duration,
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => Text(
              '${v.round()} quick details',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: v3Green),
            ),
          ),
          const SizedBox(height: 6),
          const _ConfettiShapes(),
          const SizedBox(height: 14),
          Text(
            'Almost there, ${ctx.state.greetingName}!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: v3Ink),
          ),
          const SizedBox(height: 8),
          const Text(
            'A few details help me personalise your plan.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, height: 1.4, color: v3Muted),
          ),
        ],
      ),
    );
  }
}

/// Six small rotated shapes that pop in once.
class _ConfettiShapes extends StatelessWidget {
  const _ConfettiShapes();

  static const List<Color> _colors = [
    Color(0xFF00834A),
    Color(0xFFFF7100),
    Color(0xFFFFB400),
    Color(0xFF007BFF),
    Color(0xFFFF6F91),
    Color(0xFF9B7BFF),
  ];

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotion(context);
    return SizedBox(
      height: 44,
      width: 240,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (var i = 0; i < _colors.length; i++)
            Align(
              alignment: Alignment(-0.9 + 0.36 * i, math.sin(i * 1.7) * 0.8),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: Duration(milliseconds: reduce ? 0 : 600 + 60 * i),
                curve: Curves.elasticOut,
                builder: (context, s, child) => Transform.scale(
                  scale: s,
                  child: Transform.rotate(angle: i * 0.7, child: child),
                ),
                child: Container(
                  width: i.isEven ? 8 : 6,
                  height: i.isEven ? 14 : 10,
                  decoration: BoxDecoration(
                    color: _colors[i],
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Screen 24: age on the existing WheelPicker, default 25.
class AgeStep extends ChatStep {
  const AgeStep();

  @override
  String get id => 'age';

  @override
  bool get supportsCompanion => true;

  @override
  int? get section => 2;

  @override
  String bubble(OnboardingState s) => 'How old are you?';

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) => bubbleTyped(ctx);

  @override
  Widget buildAnswers(BuildContext context, OnboardingStepContext ctx, bool ready) {
    final age = ctx.state.age.clamp(ageOptions.first, ageOptions.last);
    return FillScroll(
      child: StaggerFadeIn(
        active: ready,
        child: Center(
          child: WheelPicker(
            items: [for (final a in ageOptions) '$a'],
            initialIndex: age - ageOptions.first,
            unit: 'years',
            width: 180,
            height: 230,
            onChanged: (i) => ctx.update((s) => s.copyWith(age: ageOptions[i])),
          ),
        ),
      ),
    );
  }
}

/// Screen 25: height and weight on two wheels, with a live imperial chip.
class BodyStep extends ChatStep {
  const BodyStep();

  @override
  String get id => 'body';

  @override
  bool get topAlignedAnswers => true;

  @override
  Set<String> get requiredInteractions => const {'height', 'weight'};

  @override
  bool get supportsCompanion => true;

  @override
  int? get section => 2;

  @override
  String bubble(OnboardingState s) => 'How tall are you, and what do you weigh?';

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) => bubbleTyped(ctx);

  @override
  Widget buildAnswers(BuildContext context, OnboardingStepContext ctx, bool ready) {
    final s = ctx.state;
    final h = s.heightCm.clamp(heightOptions.first, heightOptions.last);
    final w = s.weightKg.clamp(weightOptions.first, weightOptions.last);
    return FillScroll(
      child: StaggerFadeIn(
        active: ready,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                WheelPicker(
                  items: [for (final v in heightOptions) '$v'],
                  initialIndex: h - heightOptions.first,
                  unit: 'cm',
                  width: 140,
                  height: 220,
                  onChanged: (i) {
                    ctx.touch('height');
                    ctx.update((st) => st.copyWith(heightCm: heightOptions[i]));
                  },
                ),
                WheelPicker(
                  items: [for (final v in weightOptions) '$v'],
                  initialIndex: w - weightOptions.first,
                  unit: 'kg',
                  width: 140,
                  height: 220,
                  onChanged: (i) {
                    ctx.touch('weight');
                    ctx.update((st) => st.copyWith(weightKg: weightOptions[i]));
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            // A plain container: switching between two summaries that can repeat
            // (scrolling a wheel back to a value) made AnimatedSwitcher hold two
            // children with the same key.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF6F0),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                imperialSummary(h, w),
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: v3Green),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Screen 26: goal weight on one wheel. Lose needs a target under the current
/// weight, gain over it; maintain keeps the current weight.
class TargetWeightStep extends ChatStep {
  const TargetWeightStep();

  @override
  String get id => 'target_weight';

  @override
  bool get topAlignedAnswers => true;

  @override
  int? get section => 2;

  @override
  List<String> get reserveTexts => const [
        "What's your goal weight?",
        'What weight do you want to keep?',
        'What weight do you want to reach?',
      ];

  @override
  String bubble(OnboardingState s) {
    switch (s.goal) {
      case 'lose':
        return "What's your goal weight?";
      case 'gain':
        return 'What weight do you want to reach?';
      default:
        return 'What weight do you want to keep?';
    }
  }

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) {
    if (!bubbleTyped(ctx)) return false;
    return validTarget(s);
  }

  /// A lose target must be under the current weight and not under a healthy
  /// BMI of 18.5; a gain target must be over the current weight.
  static bool validTarget(OnboardingState s) {
    final t = s.effectiveTargetKg;
    switch (s.goal) {
      case 'lose':
        return t < s.weightKg && t >= minHealthyWeightKg(s.heightCm);
      case 'gain':
        return t > s.weightKg;
      default:
        return true;
    }
  }

  @override
  Widget buildAnswers(BuildContext context, OnboardingStepContext ctx, bool ready) {
    final s = ctx.state;
    final target = s.effectiveTargetKg.clamp(weightOptions.first, weightOptions.last);
    final diff = target - s.weightKg;
    final valid = validTarget(s);
    final String chip;
    if (!valid) {
      final minKg = minHealthyWeightKg(s.heightCm);
      if (s.goal == 'lose') {
        chip = s.weightKg <= minKg
            ? 'You are already near a healthy minimum. Go back and pick Maintain.'
            : 'Pick between $minKg and ${s.weightKg - 1} kg';
      } else {
        chip = 'Pick a weight over ${s.weightKg} kg';
      }
    } else if (diff == 0) {
      chip = 'Stay at ${s.weightKg} kg';
    } else {
      chip = '${diff > 0 ? '+' : '−'}${diff.abs()} kg · now ${s.weightKg} kg';
    }
    return FillScroll(
      child: StaggerFadeIn(
        active: ready,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            WheelPicker(
              items: [for (final v in weightOptions) '$v'],
              initialIndex: target - weightOptions.first,
              unit: 'kg',
              width: 180,
              height: 220,
              onChanged: (i) =>
                  ctx.update((st) => st.copyWith(targetWeightKg: weightOptions[i])),
            ),
            const SizedBox(height: 14),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: valid ? const Color(0xFFEAF6F0) : const Color(0xFFFFEDEA),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                chip,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: valid ? v3Green : const Color(0xFFD64545),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Screen 28: final summary. A plan-building bar runs for 1.2 s, then the CTA
/// "Create my plan" becomes enabled. The CTA calls onFinished (through the
/// flow; the owner shows the spinner via the saving notifier).
class FinalStep extends OnboardingStep {
  const FinalStep();

  static const String planReadyFlag = 'planReady';

  @override
  String get id => 'final';

  @override
  bool get isHero => true;

  @override
  StepKind get kind => StepKind.hero;

  @override
  int? get section => 2;

  @override
  bool get isFinal => true;

  @override
  List<KaloClip> get clips => const [KaloClip.processing, KaloClip.success];

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) => ctx.flag(planReadyFlag);

  @override
  String ctaLabel(OnboardingState s, OnboardingStepContext ctx) => 'Create my plan';

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) {
    final s = ctx.state;
    final ready = ctx.flag(FinalStep.planReadyFlag);
    final plan = buildPlan(s);

    final page = FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _FinalMascot(ready: ready, size: 150),
          const SizedBox(height: 8),
          Text(
            "You're all set, ${s.greetingName}!",
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: v3Ink),
          ),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: ready
                ? PlanCard(key: const ValueKey('plan-card'), plan: plan)
                : _PlanProgress(
                    key: const ValueKey('plan-progress'),
                    onDone: () => ctx.setFlag(planReadyFlag),
                  ),
          ),
        ],
      ),
    );
    // Confetti once the plan is revealed.
    return Stack(
      children: [
        page,
        if (ready)
          const Positioned.fill(child: ConfettiBurst(key: ValueKey('plan-confetti'))),
      ],
    );
  }
}

/// 0.5, 0.43 ... (at most two decimals, no trailing zeros).
String _kgPerWeek(double kg) {
  final v = (kg.abs() * 100).round() / 100;
  return v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

/// The reveal: daily calories counting up, macro bars and the goal date.
class PlanCard extends StatelessWidget {
  const PlanCard({super.key, required this.plan});

  final NutritionPlan plan;

  void _showHow(BuildContext context) {
    HapticFeedback.selectionClick();
    final change = plan.adjustKcal;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
        key: const ValueKey('plan-how-sheet'),
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('How we got your numbers',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: v3Ink)),
            const SizedBox(height: 14),
            _HowRow('Resting energy', '${plan.bmr} kcal',
                'What your body burns at rest (Mifflin-St Jeor).'),
            _HowRow('With your activity', '${plan.tdee} kcal',
                'Resting energy times your activity level.'),
            _HowRow(
              plan.isMaintain
                  ? 'Goal adjustment'
                  : (change < 0 ? 'To lose weight' : 'To gain weight'),
              change == 0 ? 'none' : '${change > 0 ? '+' : '−'}${change.abs()} kcal',
              plan.isMaintain
                  ? 'You keep your weight, so no change.'
                  : 'About ${_kgPerWeek(plan.weeklyKg)} kg a week'
                      '${plan.floorApplied ? ', limited by the daily minimum.' : ', a safe and steady pace.'}',
            ),
            const Divider(height: 24),
            _HowRow('Your daily target', '${plan.calories} kcal',
                plan.floorApplied
                    ? 'Raised to the daily minimum (1200 kcal, 1500 for men), so the change is slower.'
                    : 'Never below 1200 kcal (1500 for men).'),
          ],
        ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotion(context);
    final duration = Duration(milliseconds: reduce ? 0 : 1100);
    final String headline;
    if (plan.isMaintain) {
      headline = 'Stay at ${plan.targetKg} kg';
    } else if (plan.goal == 'lose') {
      headline = 'Lose ${plan.deltaKg} kg by ${formatPlanDate(plan.reachDate)}';
    } else {
      headline = 'Gain ${plan.deltaKg} kg by ${formatPlanDate(plan.reachDate)}';
    }
    final macroTotal = (plan.proteinG * 4 + plan.carbsG * 4 + plan.fatG * 9).clamp(1, 100000);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Column(
        children: [
          Text(
            headline,
            textAlign: TextAlign.center,
            key: const ValueKey('plan-headline'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: v3Green),
          ),
          if (!plan.isMaintain) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 64,
              width: double.infinity,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: Duration(milliseconds: reduce ? 0 : 1300),
                curve: Curves.easeOutCubic,
                builder: (context, t, _) => CustomPaint(
                  key: const ValueKey('plan-graph'),
                  painter: _TrendPainter(
                    startKg: plan.startKg,
                    targetKg: plan.targetKg,
                    progress: t,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: plan.calories.toDouble()),
            duration: duration,
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => Text(
              '${v.round()}',
              key: const ValueKey('plan-calories'),
              style: const TextStyle(fontSize: 46, height: 1, fontWeight: FontWeight.w900, color: v3Ink),
            ),
          ),
          const Text(
            'calories a day',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: v3Muted),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _MacroBar(label: 'Protein', grams: plan.proteinG, share: plan.proteinG * 4 / macroTotal,
                  color: const Color(0xFF00834A), duration: duration),
              const SizedBox(width: 10),
              _MacroBar(label: 'Carbs', grams: plan.carbsG, share: plan.carbsG * 4 / macroTotal,
                  color: const Color(0xFFFF7100), duration: duration),
              const SizedBox(width: 10),
              _MacroBar(label: 'Fat', grams: plan.fatG, share: plan.fatG * 9 / macroTotal,
                  color: const Color(0xFF007BFF), duration: duration),
            ],
          ),
          const SizedBox(height: 10),
          TextButton(
            key: const ValueKey('plan-how'),
            onPressed: () => _showHow(context),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text(
              'How did we get this?',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: v3Green),
            ),
          ),
        ],
      ),
    );
  }
}

class _HowRow extends StatelessWidget {
  const _HowRow(this.title, this.value, this.note);

  final String title;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800, color: v3Ink)),
                Text(note, style: const TextStyle(fontSize: 12.5, color: v3Muted)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(value,
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w900, color: v3Green)),
        ],
      ),
    );
  }
}

/// Weight line from the start to the goal, drawn left to right with a dot.
class _TrendPainter extends CustomPainter {
  _TrendPainter({required this.startKg, required this.targetKg, required this.progress});

  final int startKg;
  final int targetKg;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 10.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    final high = math.max(startKg, targetKg).toDouble();
    final low = math.min(startKg, targetKg).toDouble();
    final span = math.max(high - low, 1.0);
    double y(double kg) => pad + (high - kg) / span * h;

    // Eased curve: a quick start that flattens towards the goal.
    final path = Path();
    const steps = 40;
    Offset? last;
    for (var i = 0; i <= steps; i++) {
      final f = i / steps;
      if (f > progress) break;
      final kg = startKg + (targetKg - startKg) * Curves.easeOutQuad.transform(f);
      final p = Offset(pad + w * f, y(kg));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
      last = p;
    }
    final base = Paint()
      ..color = const Color(0xFFE2E7DA)
      ..strokeWidth = 2;
    canvas.drawLine(Offset(pad, y(targetKg.toDouble())),
        Offset(pad + w, y(targetKg.toDouble())), base);
    final line = Paint()
      ..color = v3Green
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, line);
    if (last != null) {
      canvas.drawCircle(last, 6, Paint()..color = Colors.white);
      canvas.drawCircle(last, 4.5, Paint()..color = v3Green);
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.progress != progress || old.startKg != startKg || old.targetKg != targetKg;
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({
    required this.label,
    required this.grams,
    required this.share,
    required this.color,
    required this.duration,
  });

  final String label;
  final int grams;
  final double share;
  final Color color;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text('${grams}g',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: v3Ink)),
          const SizedBox(height: 4),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: share.clamp(0.0, 1.0)),
            duration: duration,
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: v,
                minHeight: 6,
                color: color,
                backgroundColor: const Color(0xFFE9EDE4),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: v3Muted)),
        ],
      ),
    );
  }
}

/// Kalo bobs gently. While the plan builds it processes; once ready it plays
/// `success` once and holds the last frame. Still when reduce-motion is on.
class _FinalMascot extends StatefulWidget {
  const _FinalMascot({required this.ready, required this.size});

  final bool ready;
  final double size;

  @override
  State<_FinalMascot> createState() => _FinalMascotState();
}

class _FinalMascotState extends State<_FinalMascot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = reduceMotion(context);
    if (_reduce) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, _reduce ? 0 : -8 * Curves.easeInOut.transform(_c.value)),
        child: child,
      ),
      child: KaloLottie(
        clip: widget.ready ? KaloClip.success : KaloClip.processing,
        width: widget.size,
        repeat: widget.ready ? false : null,
      ),
    );
  }
}

/// "Building your plan…" bar. Fills over 1.2 s, then calls [onDone] once.
class _PlanProgress extends StatefulWidget {
  const _PlanProgress({super.key, required this.onDone});

  final VoidCallback onDone;

  static const Duration duration = Duration(milliseconds: 1200);

  @override
  State<_PlanProgress> createState() => _PlanProgressState();
}

class _PlanProgressState extends State<_PlanProgress> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: _PlanProgress.duration,
  );
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _c.value = 1;
      });
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final done = _c.isCompleted;
        return Column(
          children: [
            Text(
              done ? 'Your plan is ready' : 'Building your plan…',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: v3Muted),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: Curves.easeInOut.transform(_c.value),
                minHeight: 8,
                color: v3Green,
                backgroundColor: const Color(0xFFE2E7DA),
              ),
            ),
          ],
        );
      },
    );
  }
}
