import 'dart:convert';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calorai/services/challenge_tracker.dart';

// ─── Entry point ─────────────────────────────────────────────────────────────
class V3WorkoutGeneratorScreen extends StatefulWidget {
  const V3WorkoutGeneratorScreen({super.key});

  @override
  State<V3WorkoutGeneratorScreen> createState() => _V3WorkoutGeneratorScreenState();
}

class _V3WorkoutGeneratorScreenState extends State<V3WorkoutGeneratorScreen> {
  // ── State ──
  bool _loadingExisting = true;
  bool _generating = false;
  _WorkoutPlan? _plan;

  // ── Prefs form ──
  String _goal = 'Weight Loss';
  String _level = 'Beginner';
  int _daysPerWeek = 3;
  final Set<String> _equipment = {'No Equipment'};

  static const _goals = ['Weight Loss', 'Muscle Gain', 'Endurance', 'Stay Active'];
  static const _levels = ['Beginner', 'Intermediate', 'Advanced'];
  static const _equipmentOptions = [
    'No Equipment', 'Dumbbells', 'Barbell', 'Gym Machines', 'Resistance Bands',
  ];

  @override
  void initState() {
    super.initState();
    _fetchExistingPlan();
  }

  Future<String> _token() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('token') ?? '';
  }

  Future<void> _fetchExistingPlan() async {
    setState(() => _loadingExisting = true);
    try {
      final res = await http.get(
        Uri.parse(APIResource.WORKOUT_GENERATOR_MY_PLAN),
        headers: {'Authorization': 'Bearer ${await _token()}'},
      ).timeout(const Duration(seconds: 15));

      if (!mounted) return;
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final raw = body['plan'];
        if (raw != null) {
          setState(() => _plan = _WorkoutPlan.fromJson(raw as Map<String, dynamic>));
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingExisting = false);
  }

  Future<void> _generate() async {
    setState(() { _generating = true; _plan = null; });
    try {
      final res = await http.post(
        Uri.parse(APIResource.WORKOUT_GENERATOR_GENERATE),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${await _token()}',
        },
        body: jsonEncode({
          'goal': _goal,
          'level': _level,
          'daysPerWeek': _daysPerWeek,
          'equipment': _equipment.toList(),
        }),
      ).timeout(const Duration(seconds: 60));

      if (!mounted) return;
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        setState(() => _plan = _WorkoutPlan.fromJson(body['plan'] as Map<String, dynamic>));
      } else {
        final body = jsonDecode(res.body) as Map<String, dynamic>?;
        _showError(body?['error'] as String? ?? 'Generation failed');
      }
    } catch (e) {
      _showError('Could not connect to server. Please try again.');
    }
    if (mounted) setState(() => _generating = false);
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: v3Red,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: v3Bg,
      appBar: AppBar(
        backgroundColor: v3Bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: v3Ink, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Workout Generator',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: v3Ink)),
        actions: [
          if (_plan != null && !_generating)
            TextButton.icon(
              onPressed: () => setState(() => _plan = null),
              icon: const Icon(Icons.tune_rounded, size: 16, color: v3Green),
              label: const Text('Edit', style: TextStyle(color: v3Green, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
      body: _loadingExisting
          ? const Center(child: CircularProgressIndicator(color: v3Green))
          : _generating
              ? _GeneratingView()
              : _plan != null
                  ? _PlanView(plan: _plan!, onRegenerate: _generate, onWorkoutDone: () {
                    ChallengeTracker.onWorkoutCompleted();
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: const Text('Workout logged! Great job 💪'),
                      backgroundColor: v3Green,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ));
                  })
                  : _PreferencesForm(
                      goal: _goal,
                      level: _level,
                      daysPerWeek: _daysPerWeek,
                      equipment: _equipment,
                      goals: _goals,
                      levels: _levels,
                      equipmentOptions: _equipmentOptions,
                      onGoalChanged: (v) => setState(() => _goal = v),
                      onLevelChanged: (v) => setState(() => _level = v),
                      onDaysChanged: (v) => setState(() => _daysPerWeek = v),
                      onEquipmentChanged: (item, selected) {
                        setState(() {
                          if (selected) {
                            if (item == 'No Equipment') _equipment.clear();
                            else _equipment.remove('No Equipment');
                            _equipment.add(item);
                          } else {
                            _equipment.remove(item);
                            if (_equipment.isEmpty) _equipment.add('No Equipment');
                          }
                        });
                      },
                      onGenerate: _generate,
                    ),
    );
  }
}

// ─── Preferences form ─────────────────────────────────────────────────────────
class _PreferencesForm extends StatelessWidget {
  final String goal, level;
  final int daysPerWeek;
  final Set<String> equipment;
  final List<String> goals, levels, equipmentOptions;
  final ValueChanged<String> onGoalChanged, onLevelChanged;
  final ValueChanged<int> onDaysChanged;
  final void Function(String, bool) onEquipmentChanged;
  final VoidCallback onGenerate;

  const _PreferencesForm({
    required this.goal, required this.level, required this.daysPerWeek,
    required this.equipment, required this.goals, required this.levels,
    required this.equipmentOptions, required this.onGoalChanged,
    required this.onLevelChanged, required this.onDaysChanged,
    required this.onEquipmentChanged, required this.onGenerate,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        // Header illustration
        Container(
          padding: const EdgeInsets.all(24),
          decoration: v3CardDecoration(radius: 20),
          child: Row(
            children: [
              Container(
                width: 56, height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.fitness_center_rounded, color: Color(0xFF6366F1), size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('AI Workout Plan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: v3Ink)),
                    Text('Personalized to your goal & fitness level',
                        style: TextStyle(fontSize: 13, color: v3Ink.withValues(alpha: 0.5), height: 1.4)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        _SectionLabel('Your Goal'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10, runSpacing: 10,
          children: goals.map((g) => _SelectChip(
            label: g, selected: goal == g,
            color: const Color(0xFF6366F1),
            onTap: () => onGoalChanged(g),
          )).toList(),
        ),
        const SizedBox(height: 20),

        _SectionLabel('Fitness Level'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10, runSpacing: 10,
          children: levels.map((l) => _SelectChip(
            label: l, selected: level == l,
            color: v3Green,
            onTap: () => onLevelChanged(l),
          )).toList(),
        ),
        const SizedBox(height: 20),

        _SectionLabel('Days Per Week'),
        const SizedBox(height: 10),
        _DaysStepper(value: daysPerWeek, onChanged: onDaysChanged),
        const SizedBox(height: 20),

        _SectionLabel('Available Equipment'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10, runSpacing: 10,
          children: equipmentOptions.map((e) => _SelectChip(
            label: e, selected: equipment.contains(e),
            color: const Color(0xFFE67E22),
            onTap: () => onEquipmentChanged(e, !equipment.contains(e)),
          )).toList(),
        ),
        const SizedBox(height: 32),

        GestureDetector(
          onTap: onGenerate,
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(color: const Color(0xFF6366F1).withValues(alpha: 0.35), blurRadius: 20, offset: const Offset(0, 6)),
              ],
            ),
            child: const Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
                  SizedBox(width: 10),
                  Text('Generate My Plan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Generating view ──────────────────────────────────────────────────────────
class _GeneratingView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80, height: 80,
            decoration: BoxDecoration(
              color: const Color(0xFF6366F1).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: Color(0xFF6366F1), strokeWidth: 3),
            ),
          ),
          const SizedBox(height: 24),
          const Text('Building your plan…', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: v3Ink)),
          const SizedBox(height: 8),
          Text('AI is creating a personalized workout\ntailored to your goals',
              style: TextStyle(fontSize: 14, color: v3Ink.withValues(alpha: 0.5), height: 1.5),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

// ─── Plan view ────────────────────────────────────────────────────────────────
class _PlanView extends StatelessWidget {
  final _WorkoutPlan plan;
  final VoidCallback onRegenerate;
  final VoidCallback? onWorkoutDone;

  const _PlanView({required this.plan, required this.onRegenerate, this.onWorkoutDone});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        // Plan header card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
              begin: Alignment.topLeft, end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.fitness_center_rounded, color: Colors.white, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(plan.planName,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8, runSpacing: 8,
                children: [
                  _PlanBadge(plan.goal),
                  _PlanBadge(plan.level),
                  _PlanBadge('${plan.daysPerWeek} days/week'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Day cards
        ...plan.days.map((day) => _WorkoutDayCard(day: day)),
        const SizedBox(height: 8),

        // Mark workout done button
        GestureDetector(
          onTap: onWorkoutDone,
          child: Container(
            height: 50,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: v3Green,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Text('Mark Workout Done ✓', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                ],
              ),
            ),
          ),
        ),

        // Regenerate button
        GestureDetector(
          onTap: onRegenerate,
          child: Container(
            height: 50,
            decoration: BoxDecoration(
              color: const Color(0xFF6366F1).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.3)),
            ),
            child: const Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.refresh_rounded, color: Color(0xFF6366F1), size: 18),
                  SizedBox(width: 8),
                  Text('Regenerate Plan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF6366F1))),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PlanBadge extends StatelessWidget {
  final String text;
  const _PlanBadge(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
    );
  }
}

// ─── Workout day card ─────────────────────────────────────────────────────────
class _WorkoutDayCard extends StatefulWidget {
  final _WorkoutDay day;
  const _WorkoutDayCard({required this.day});

  @override
  State<_WorkoutDayCard> createState() => _WorkoutDayCardState();
}

class _WorkoutDayCardState extends State<_WorkoutDayCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: () => setState(() => _expanded = !_expanded),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: v3CardDecoration(radius: 16),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Row(
                  children: [
                    Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          widget.day.day.substring(0, 3).toUpperCase(),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF6366F1)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.day.day, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: v3Ink)),
                          Text(widget.day.focus, style: const TextStyle(fontSize: 12, color: v3Muted)),
                        ],
                      ),
                    ),
                    Text('${widget.day.exercises.length} exercises',
                        style: const TextStyle(fontSize: 12, color: v3Muted)),
                    const SizedBox(width: 8),
                    Icon(
                      _expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                      color: v3Muted, size: 20,
                    ),
                  ],
                ),
              ),
              if (_expanded) ...[
                const Divider(height: 1, color: Color(0xFFF0F2F5)),
                ...widget.day.exercises.map((ex) => _ExerciseTile(exercise: ex)),
                const SizedBox(height: 4),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  final _Exercise exercise;
  const _ExerciseTile({required this.exercise});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 6, height: 6,
            margin: const EdgeInsets.only(top: 6),
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF6366F1)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(exercise.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: v3Ink)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _MetaChip(Icons.repeat_rounded, '${exercise.sets} sets × ${exercise.reps}'),
                    const SizedBox(width: 8),
                    _MetaChip(Icons.timer_outlined, exercise.rest),
                  ],
                ),
                if (exercise.tip.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('💡 ${exercise.tip}',
                      style: TextStyle(fontSize: 11, color: v3Ink.withValues(alpha: 0.45), fontStyle: FontStyle.italic)),
                ],
                const SizedBox(height: 10),
                const Divider(height: 1, color: Color(0xFFF0F2F5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String text;
  const _MetaChip(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: v3Muted),
        const SizedBox(width: 3),
        Text(text, style: const TextStyle(fontSize: 11, color: v3Muted)),
      ],
    );
  }
}

// ─── Helper widgets ───────────────────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: v3Ink));
  }
}

class _SelectChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  const _SelectChip({required this.label, required this.selected, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? color : color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? color : color.withValues(alpha: 0.2)),
        ),
        child: Text(label, style: TextStyle(
          fontSize: 13, fontWeight: FontWeight.w600,
          color: selected ? Colors.white : color,
        )),
      ),
    );
  }
}

class _DaysStepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _DaysStepper({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: v3CardDecoration(radius: 14),
      child: Row(
        children: [
          const Icon(Icons.calendar_month_rounded, color: v3Green, size: 20),
          const SizedBox(width: 12),
          Text('$value days per week', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: v3Ink)),
          const Spacer(),
          _StepBtn(icon: Icons.remove, onTap: value > 2 ? () => onChanged(value - 1) : null),
          const SizedBox(width: 10),
          _StepBtn(icon: Icons.add, onTap: value < 6 ? () => onChanged(value + 1) : null),
        ],
      ),
    );
  }
}

class _StepBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _StepBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: onTap != null ? v3Green.withValues(alpha: 0.1) : const Color(0xFFF0F0F0),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: onTap != null ? v3Green : v3Muted),
      ),
    );
  }
}

// ─── Data models ──────────────────────────────────────────────────────────────
class _WorkoutPlan {
  final String planName, goal, level;
  final int daysPerWeek;
  final List<String> equipment;
  final List<_WorkoutDay> days;

  const _WorkoutPlan({
    required this.planName, required this.goal, required this.level,
    required this.daysPerWeek, required this.equipment, required this.days,
  });

  factory _WorkoutPlan.fromJson(Map<String, dynamic> j) => _WorkoutPlan(
    planName:    j['planName'] as String? ?? 'My Plan',
    goal:        j['goal'] as String? ?? '',
    level:       j['level'] as String? ?? '',
    daysPerWeek: (j['daysPerWeek'] as num?)?.toInt() ?? 3,
    equipment:   List<String>.from(j['equipment'] as List? ?? []),
    days:        ((j['days'] as List?) ?? []).map((d) => _WorkoutDay.fromJson(d as Map<String, dynamic>)).toList(),
  );
}

class _WorkoutDay {
  final String day, focus;
  final List<_Exercise> exercises;
  const _WorkoutDay({required this.day, required this.focus, required this.exercises});

  factory _WorkoutDay.fromJson(Map<String, dynamic> j) => _WorkoutDay(
    day:       j['day'] as String? ?? '',
    focus:     j['focus'] as String? ?? '',
    exercises: ((j['exercises'] as List?) ?? []).map((e) => _Exercise.fromJson(e as Map<String, dynamic>)).toList(),
  );
}

class _Exercise {
  final String name, reps, rest, tip;
  final int sets;
  const _Exercise({required this.name, required this.sets, required this.reps, required this.rest, required this.tip});

  factory _Exercise.fromJson(Map<String, dynamic> j) => _Exercise(
    name: j['name'] as String? ?? '',
    sets: (j['sets'] as num?)?.toInt() ?? 3,
    reps: j['reps'] as String? ?? '10',
    rest: j['rest'] as String? ?? '60s',
    tip:  j['tip'] as String? ?? '',
  );
}
