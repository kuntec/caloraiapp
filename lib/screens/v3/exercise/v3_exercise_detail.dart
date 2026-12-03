import 'package:calorai/screens/v3/exercise/v3_add_burned_calories.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';

// ─────────────────────────────────────────────────────────────────────────────
// V3 color tokens
// ─────────────────────────────────────────────────────────────────────────────
const _green  = Color(0xFF00834A);
const _muted  = Color(0xFF62708E);
const _ink    = Color(0xFF101116);
const _bg     = Color(0xFFF6F8F3);
const _white  = Color(0xFFFFFFFF);
const _border = Color(0xFFDDE3D5);

// ─────────────────────────────────────────────────────────────────────────────
// Calorie estimates per minute at [low, medium, high] intensity (~70 kg adult)
// ─────────────────────────────────────────────────────────────────────────────
const Map<String, List<int>> _kcalPerMin = {
  'run':            [4,  8, 14],
  'walk':           [2,  4,  6],
  'cycling':        [4,  7, 11],
  'weight_lifting': [3,  5,  7],
  'yoga':           [2,  3,  4],
  'swimming':       [5,  8, 12],
  'manual':         [0,  0,  0],
};

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────
class V3ExerciseDetail extends StatefulWidget {
  final String exerciseId;
  final String title;
  final IconData icon;

  const V3ExerciseDetail({
    super.key,
    required this.exerciseId,
    required this.title,
    required this.icon,
  });

  @override
  State<V3ExerciseDetail> createState() => _V3ExerciseDetailState();
}

class _V3ExerciseDetailState extends State<V3ExerciseDetail> {
  // 0 = Low, 1 = Medium, 2 = High
  int intensityIndex = 1;

  final List<int> presetMins = const [15, 30, 60, 90];
  int selectedMins = 30;
  late final TextEditingController _minsCtrl =
      TextEditingController(text: selectedMins.toString());

  bool get _isManual => widget.exerciseId == 'manual';

  @override
  void dispose() {
    _minsCtrl.dispose();
    super.dispose();
  }

  void _selectPreset(int mins) {
    setState(() {
      selectedMins = mins;
      _minsCtrl.text = mins.toString();
      _minsCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _minsCtrl.text.length),
      );
    });
  }

  void _onMinsChanged(String v) {
    final parsed = int.tryParse(v);
    if (parsed != null) setState(() => selectedMins = parsed);
  }

  void _continue() {
    const labels = ['low', 'medium', 'high'];
    final intensity = labels[intensityIndex];
    final rates = _kcalPerMin[widget.exerciseId] ?? [4, 6, 10];
    final estimated = _isManual ? 0 : rates[intensityIndex] * selectedMins;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => V3AddBurnedCalories(
          type: widget.exerciseId,
          name: widget.title,
          intensity: intensity,
          durationMinutes: selectedMins,
          caloriesBurned: estimated,
        ),
      ),
    );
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
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(widget.icon, size: 18, color: _green),
            const SizedBox(width: 8),
            Text(
              widget.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Intensity (hide for Manual) ──────────────────
                    if (!_isManual) ...[
                      _SectionHeader(
                        icon: Icons.wb_sunny_outlined,
                        label: 'Set intensity',
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: _white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _border),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _IntensityLine(
                                    title: 'High',
                                    subtitle: _highSubtitle,
                                    dim: intensityIndex != 2,
                                    emphasize: intensityIndex == 2,
                                  ),
                                  const SizedBox(height: 14),
                                  _IntensityLine(
                                    title: 'Medium',
                                    subtitle: _medSubtitle,
                                    dim: intensityIndex != 1,
                                    emphasize: intensityIndex == 1,
                                  ),
                                  const SizedBox(height: 14),
                                  _IntensityLine(
                                    title: 'Low',
                                    subtitle: _lowSubtitle,
                                    dim: intensityIndex != 0,
                                    emphasize: intensityIndex == 0,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 48,
                              height: 170,
                              child: RotatedBox(
                                quarterTurns: 3,
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 6,
                                    activeTrackColor: _green,
                                    inactiveTrackColor: const Color(0xFFDDE3D5),
                                    thumbColor: _green,
                                    overlayColor:
                                        const Color(0x2200834A),
                                    thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 10),
                                    overlayShape: const RoundSliderOverlayShape(
                                        overlayRadius: 18),
                                  ),
                                  child: Slider(
                                    min: 0,
                                    max: 2,
                                    divisions: 2,
                                    value: intensityIndex.toDouble(),
                                    onChanged: (v) => setState(
                                        () => intensityIndex = v.round()),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),
                    ],

                    // ── Duration ──────────────────────────────────────
                    _SectionHeader(
                      icon: Icons.timer_outlined,
                      label: 'Duration',
                    ),
                    const SizedBox(height: 14),

                    // Preset pills
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: presetMins.map((m) {
                        final selected = m == selectedMins;
                        return GestureDetector(
                          onTap: () => _selectPreset(m),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 10),
                            decoration: BoxDecoration(
                              color: selected ? _green : _white,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: selected ? _green : _border,
                              ),
                            ),
                            child: Text(
                              '$m mins',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: selected ? _white : _muted,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 14),

                    // Manual minutes input
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECEFE8),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _minsCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: _onMinsChanged,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: _ink,
                              ),
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                hintText: '30',
                                hintStyle: TextStyle(color: _muted),
                              ),
                            ),
                          ),
                          const Text(
                            'min',
                            style: TextStyle(color: _muted, fontSize: 14),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),

            // ── Bottom CTA ───────────────────────────────────────────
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
                  onPressed: _continue,
                  child: const Text(
                    'Continue',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _highSubtitle {
    switch (widget.exerciseId) {
      case 'run':      return 'Sprinting – 14 mph (4 min miles)';
      case 'cycling':  return 'Racing pace, all-out effort';
      case 'swimming': return 'Competitive laps, full effort';
      default:         return 'Training to failure, breathing heavily';
    }
  }

  String get _medSubtitle {
    switch (widget.exerciseId) {
      case 'run':      return 'Jogging – 6 mph (10 min miles)';
      case 'cycling':  return 'Moderate pace, breaking a sweat';
      case 'swimming': return 'Steady laps, comfortable pace';
      default:         return 'Breaking a sweat, many reps';
    }
  }

  String get _lowSubtitle {
    switch (widget.exerciseId) {
      case 'run':      return 'Chill walk – 3 mph (20 min miles)';
      case 'cycling':  return 'Leisure ride, easy effort';
      case 'swimming': return 'Casual swim, easy effort';
      default:         return 'Not breaking a sweat, light effort';
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Local widgets
// ─────────────────────────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String label;

  const _SectionHeader({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: _green),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
      ],
    );
  }
}

class _IntensityLine extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool dim;
  final bool emphasize;

  const _IntensityLine({
    required this.title,
    required this.subtitle,
    required this.dim,
    required this.emphasize,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: dim ? 0.4 : 1.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: emphasize ? 26 : 15,
              fontWeight: emphasize ? FontWeight.w800 : FontWeight.w700,
              color: emphasize ? _green : _ink,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: _muted,
            ),
          ),
        ],
      ),
    );
  }
}
