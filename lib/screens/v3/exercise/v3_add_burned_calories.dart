import 'dart:math';

import 'package:calorai/api/api_call.dart';
import 'package:calorai/screens/v3/navigation/v3_shell.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
// V3 color tokens
// ─────────────────────────────────────────────────────────────────────────────
const _green = Color(0xFF00834A);
const _muted = Color(0xFF62708E);
const _ink = Color(0xFF101116);
const _bg = Color(0xFFF6F8F3);
const _white = Color(0xFFFFFFFF);
const _border = Color(0xFFDDE3D5);

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────
class V3AddBurnedCalories extends StatefulWidget {
  final String type;
  final String name;
  final String intensity;
  final int durationMinutes;
  final int caloriesBurned;

  const V3AddBurnedCalories({
    super.key,
    required this.type,
    required this.name,
    required this.intensity,
    required this.durationMinutes,
    required this.caloriesBurned,
  });

  @override
  State<V3AddBurnedCalories> createState() => _V3AddBurnedCaloriesState();
}

class _V3AddBurnedCaloriesState extends State<V3AddBurnedCalories> {
  late int calories;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    calories = widget.caloriesBurned;
    // Auto-open edit for Manual (starts at 0)
    if (calories == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _editCalories());
    }
  }

  Future<void> _editCalories() async {
    final ctrl =
        TextEditingController(text: calories > 0 ? calories.toString() : '');

    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Edit Calories',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            hintText: AppLocalizations.of(context).enterCaloriesBurned,
            suffixText: 'kcal',
            filled: true,
            fillColor: const Color(0xFFECEFE8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _green, width: 1.5),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(context).cancel,
                style: TextStyle(color: _muted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _green,
              foregroundColor: _white,
              shape: const StadiumBorder(),
              elevation: 0,
            ),
            onPressed: () {
              final v = int.tryParse(ctrl.text);
              if (v != null) Navigator.pop(ctx, v);
            },
            child: Text(AppLocalizations.of(context).save),
          ),
        ],
      ),
    );

    if (result != null && mounted) {
      setState(() => calories = result);
    }
  }

  Future<void> _log() async {
    if (calories <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.of(context).pleaseEnterCalories)),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final now = DateTime.now();
      final date = DateFormat('yyyy-MM-dd').format(now);
      final time = DateFormat('hh:mm a').format(now);

      print('🏋️ [ExerciseLog] token=${token.isEmpty ? "⚠️ EMPTY TOKEN!" : "ok (${token.length} chars)"}');
      print('🏋️ [ExerciseLog] date=$date  time=$time  calories=$calories');

      await ApiCall().addExerciseLog(
        date,
        time,
        widget.type,
        widget.name,
        widget.intensity,
        widget.durationMinutes,
        calories,
        'manual',
        token,
      );

      print('✅ [ExerciseLog] Logged successfully!');
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const V3Shell()),
        (_) => false,
      );
    } catch (e) {
      print('❌ [ExerciseLog] Failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: _ink,
        centerTitle: true,
        title: const Text(
          'Confirm Workout',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/images/Running.gif',
                      height: 160,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Logging your workout...',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Great job! 💪',
                      style: TextStyle(fontSize: 13, color: _muted),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  const Spacer(),

                  // ── Ring ────────────────────────────────────────────
                  SizedBox(
                    width: 150,
                    height: 150,
                    child: CustomPaint(
                      painter: _GreenRingPainter(progress: 0.65),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.local_fire_department_rounded,
                              size: 28,
                              color: _green,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$calories',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: _ink,
                              ),
                            ),
                            const Text(
                              'kcal',
                              style: TextStyle(
                                fontSize: 11,
                                color: _muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  const Text(
                    'Your workout burned',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── Calorie + edit ───────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$calories kcal',
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: _green,
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: _editCalories,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6F4EE),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.edit_rounded,
                              size: 16, color: _green),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // ── Summary chips ────────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _SummaryChip(
                          icon: Icons.timer_outlined,
                          label: '${widget.durationMinutes} min'),
                      const SizedBox(width: 10),
                      _SummaryChip(
                          icon: Icons.speed_rounded,
                          label: widget.intensity[0].toUpperCase() +
                              widget.intensity.substring(1)),
                    ],
                  ),

                  const Spacer(),

                  // ── Log button ───────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
                    child: SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _green,
                          foregroundColor: _white,
                          shape: const StadiumBorder(),
                          elevation: 0,
                        ),
                        onPressed: _log,
                        child: Text(
                          AppLocalizations.of(context).logExercise,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Summary chip
// ─────────────────────────────────────────────────────────────────────────────
class _SummaryChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _SummaryChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: _green),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Green ring painter (replaces the orange CalorieRing import)
// ─────────────────────────────────────────────────────────────────────────────
class _GreenRingPainter extends CustomPainter {
  final double progress;

  const _GreenRingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - stroke) / 2;

    final bgPaint = Paint()
      ..color = const Color(0xFFDDE3D5)
      ..strokeWidth = stroke
      ..style = PaintingStyle.stroke;

    final fgPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF00834A), Color(0xFF00B464)],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(center, radius, bgPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress,
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
