import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ─────────────────────────────────────────────────────────────────────────────
// V3 color tokens
// ─────────────────────────────────────────────────────────────────────────────
const _green = Color(0xFF00834A);
const _navy = Color(0xFF243C85);
const _muted = Color(0xFF62708E);
const _ink = Color(0xFF101116);
const _bg = Color(0xFFF6F8F3);
const _white = Color(0xFFFFFFFF);
const _border = Color(0xFFDDE3D5);

class V3BmiScreen extends StatefulWidget {
  final double? initialHeightCm;
  final double? initialWeightKg;
  final int? initialAge;
  final String? initialGender; // 'male' or 'female'

  const V3BmiScreen({
    super.key,
    this.initialHeightCm,
    this.initialWeightKg,
    this.initialAge,
    this.initialGender,
  });

  @override
  State<V3BmiScreen> createState() => _V3BmiScreenState();
}

class _V3BmiScreenState extends State<V3BmiScreen> {
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  String _gender = 'male';

  double? _bmi;
  double? _sleepCalPerHour;
  double? _idealWeightMin;
  double? _idealWeightMax;

  @override
  void initState() {
    super.initState();
    if (widget.initialHeightCm != null) {
      _heightCtrl.text = widget.initialHeightCm!.toStringAsFixed(0);
    }
    if (widget.initialWeightKg != null) {
      _weightCtrl.text = widget.initialWeightKg!.toStringAsFixed(0);
    }
    if (widget.initialAge != null) {
      _ageCtrl.text = widget.initialAge!.toString();
    }
    if (widget.initialGender != null) {
      final g = widget.initialGender!.toLowerCase();
      _gender = (g == 'female' || g == 'f') ? 'female' : 'male';
    }
    _calculate();
    _heightCtrl.addListener(_calculate);
    _weightCtrl.addListener(_calculate);
    _ageCtrl.addListener(_calculate);
  }

  void _calculate() {
    final h = double.tryParse(_heightCtrl.text);
    final w = double.tryParse(_weightCtrl.text);
    final a = int.tryParse(_ageCtrl.text) ?? 25;

    if (h == null || h <= 0 || w == null || w <= 0) {
      if (_bmi != null) setState(() { _bmi = null; _sleepCalPerHour = null; });
      return;
    }

    final hM = h / 100.0;
    final bmi = w / (hM * hM);

    final double bmr = _gender == 'male'
        ? 88.362 + (13.397 * w) + (4.799 * h) - (5.677 * a)
        : 447.593 + (9.247 * w) + (3.098 * h) - (4.330 * a);

    // Ideal weight for BMI 18.5–24.9
    final minW = 18.5 * hM * hM;
    final maxW = 24.9 * hM * hM;

    setState(() {
      _bmi = bmi;
      _sleepCalPerHour = bmr / 24.0;
      _idealWeightMin = minW;
      _idealWeightMax = maxW;
    });
  }

  @override
  void dispose() {
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _ageCtrl.dispose();
    super.dispose();
  }

  String _bmiCategory(double bmi) {
    if (bmi < 18.5) return 'Underweight';
    if (bmi < 25.0) return 'Normal Weight';
    if (bmi < 30.0) return 'Overweight';
    return 'Obese';
  }

  Color _bmiColor(double bmi) {
    if (bmi < 18.5) return const Color(0xFF2196F3);
    if (bmi < 25.0) return _green;
    if (bmi < 30.0) return const Color(0xFFFF9800);
    return const Color(0xFFE53935);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: _ink,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'BMI Calculator',
          style: TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        iconTheme: const IconThemeData(color: _ink),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Input Card ─────────────────────────────────────────────
              _BmiCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Gender
                    const _BmiLabel('Gender'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _GenderChip(
                            label: 'Male',
                            icon: Icons.male_rounded,
                            selected: _gender == 'male',
                            onTap: () {
                              setState(() => _gender = 'male');
                              _calculate();
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _GenderChip(
                            label: 'Female',
                            icon: Icons.female_rounded,
                            selected: _gender == 'female',
                            onTap: () {
                              setState(() => _gender = 'female');
                              _calculate();
                            },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Height + Weight
                    Row(
                      children: [
                        Expanded(
                          child: _BmiField(
                            controller: _heightCtrl,
                            label: 'Height',
                            unit: 'cm',
                            icon: Icons.height_rounded,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _BmiField(
                            controller: _weightCtrl,
                            label: 'Weight',
                            unit: 'kg',
                            icon: Icons.monitor_weight_outlined,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Age
                    _BmiField(
                      controller: _ageCtrl,
                      label: 'Age',
                      unit: 'years',
                      icon: Icons.cake_outlined,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ── BMI Result Card ────────────────────────────────────────
              if (_bmi != null) ...[
                _BmiCard(
                  child: Column(
                    children: [
                      // Large BMI number
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _bmi!.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 56,
                              fontWeight: FontWeight.w900,
                              color: _bmiColor(_bmi!),
                              height: 1.0,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              ' BMI',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: _bmiColor(_bmi!),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 8),

                      // Category badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        decoration: BoxDecoration(
                          color: _bmiColor(_bmi!).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _bmiCategory(_bmi!),
                          style: TextStyle(
                            color: _bmiColor(_bmi!),
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // BMI scale bar
                      _BmiScaleBar(bmi: _bmi!),

                      const SizedBox(height: 16),

                      // Category legend row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: const [
                          _LegendItem(
                              color: Color(0xFF2196F3), label: 'Under'),
                          _LegendItem(color: _green, label: 'Normal'),
                          _LegendItem(
                              color: Color(0xFFFF9800), label: 'Over'),
                          _LegendItem(
                              color: Color(0xFFE53935), label: 'Obese'),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ── Insights Card ──────────────────────────────────────
                _BmiCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'YOUR INSIGHTS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _muted,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Sleep calories
                      _InsightRow(
                        icon: Icons.bedtime_outlined,
                        iconColor: _navy,
                        title: 'Calories burned sleeping',
                        value:
                            '${_sleepCalPerHour!.round()} kcal/hr  ·  ${(_sleepCalPerHour! * 8).round()} kcal / 8-hr sleep',
                      ),

                      const SizedBox(height: 12),
                      const Divider(color: _border, height: 1),
                      const SizedBox(height: 12),

                      // Ideal weight
                      if (_idealWeightMin != null && _idealWeightMax != null)
                        _InsightRow(
                          icon: Icons.flag_outlined,
                          iconColor: _green,
                          title: 'Ideal weight for your height',
                          value:
                              '${_idealWeightMin!.toStringAsFixed(1)} – ${_idealWeightMax!.toStringAsFixed(1)} kg  (BMI 18.5–24.9)',
                        ),
                    ],
                  ),
                ),
              ],

              if (_bmi == null) ...[
                const SizedBox(height: 32),
                Center(
                  child: Text(
                    'Enter your details above\nto see your BMI and insights.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _muted,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Local widgets
// ─────────────────────────────────────────────────────────────────────────────

class _BmiCard extends StatelessWidget {
  const _BmiCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              blurRadius: 16,
              offset: Offset(0, 4),
              color: Color(0x0A000000),
            ),
          ],
        ),
        child: child,
      );
}

class _BmiLabel extends StatelessWidget {
  const _BmiLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: _muted,
          letterSpacing: 0.6,
        ),
      );
}

class _BmiField extends StatelessWidget {
  const _BmiField({
    required this.controller,
    required this.label,
    required this.unit,
    required this.icon,
  });

  final TextEditingController controller;
  final String label;
  final String unit;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _BmiLabel(label),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFFECEFE8),
            hintText: '0',
            hintStyle: const TextStyle(color: _muted, fontSize: 14),
            prefixIcon: Icon(icon, color: _green, size: 18),
            suffix: Text(
              unit,
              style: const TextStyle(
                color: _muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _green, width: 1.5),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          ),
        ),
      ],
    );
  }
}

class _GenderChip extends StatelessWidget {
  const _GenderChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 48,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE6F4EE) : const Color(0xFFECEFE8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? _green : _border,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: selected ? _green : _muted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: selected ? _green : _muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BmiScaleBar extends StatelessWidget {
  const _BmiScaleBar({required this.bmi});
  final double bmi;

  Color _markerColor(double pct) {
    if (pct < 0.28) return const Color(0xFF2196F3);
    if (pct < 0.50) return const Color(0xFF00834A);
    if (pct < 0.67) return const Color(0xFFFF9800);
    return const Color(0xFFE53935);
  }

  @override
  Widget build(BuildContext context) {
    // Map BMI 10–40 → 0–1
    final pct = ((bmi - 10.0) / 30.0).clamp(0.0, 1.0);

    return Column(
      children: [
        SizedBox(
          height: 20,
          child: LayoutBuilder(
            builder: (ctx, constraints) {
              final w = constraints.maxWidth;
              final markerX = (pct * w).clamp(0.0, w);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // Gradient bar
                  Positioned(
                    top: 5,
                    left: 0,
                    right: 0,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        height: 10,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFF2196F3),
                              Color(0xFF4CAF50),
                              Color(0xFFFF9800),
                              Color(0xFFE53935),
                            ],
                            stops: [0.28, 0.50, 0.67, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Marker dot
                  Positioned(
                    left: markerX - 8,
                    top: 2,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: _white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _markerColor(pct),
                          width: 2.5,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: const [
            Text('10', style: TextStyle(fontSize: 10, color: _muted)),
            Text('18.5', style: TextStyle(fontSize: 10, color: _muted)),
            Text('25', style: TextStyle(fontSize: 10, color: _muted)),
            Text('30', style: TextStyle(fontSize: 10, color: _muted)),
            Text('40', style: TextStyle(fontSize: 10, color: _muted)),
          ],
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _muted,
            ),
          ),
        ],
      );
}

class _InsightRow extends StatelessWidget {
  const _InsightRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 12,
                    color: _muted,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}
