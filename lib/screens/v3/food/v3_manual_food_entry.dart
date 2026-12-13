import 'dart:convert';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calorai/services/challenge_tracker.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Manual Food Entry Screen  (Mode A — log directly)
// ─────────────────────────────────────────────────────────────────────────────
class V3ManualFoodEntryScreen extends StatefulWidget {
  final String mealType;
  final String date; // yyyy-MM-dd
  final VoidCallback? onLogged;

  const V3ManualFoodEntryScreen({
    super.key,
    required this.mealType,
    required this.date,
    this.onLogged,
  });

  @override
  State<V3ManualFoodEntryScreen> createState() =>
      _V3ManualFoodEntryScreenState();
}

class _V3ManualFoodEntryScreenState extends State<V3ManualFoodEntryScreen> {
  final _formKey = GlobalKey<FormState>();

  // ── Controllers ────────────────────────────────────────────────────────────
  final _nameCtrl     = TextEditingController();
  final _caloriesCtrl = TextEditingController();
  final _proteinCtrl  = TextEditingController();
  final _carbsCtrl    = TextEditingController();
  final _fatCtrl      = TextEditingController();
  final _servingSizeCtrl = TextEditingController(text: '1');

  String _servingUnit = 'serving';
  bool _saving = false;

  static const _units = ['serving', 'g', 'ml', 'oz', 'cup', 'tbsp', 'piece'];

  // ── Live preview values ─────────────────────────────────────────────────────
  int    get _cal     => int.tryParse(_caloriesCtrl.text) ?? 0;
  double get _protein => double.tryParse(_proteinCtrl.text) ?? 0;
  double get _carbs   => double.tryParse(_carbsCtrl.text) ?? 0;
  double get _fat     => double.tryParse(_fatCtrl.text) ?? 0;

  @override
  void initState() {
    super.initState();
    for (final c in [_nameCtrl, _caloriesCtrl, _proteinCtrl, _carbsCtrl, _fatCtrl]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _caloriesCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    _servingSizeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final servingSize =
          double.tryParse(_servingSizeCtrl.text) ?? 1.0;

      // 1 ── Create food in library
      final foodBody = jsonEncode({
        'name':        _nameCtrl.text.trim(),
        'source':      'user',
        'servingSize': servingSize,
        'servingUnit': _servingUnit,
        'nutrients': {
          'calories':  _cal,
          'protein_g': double.parse(_protein.toStringAsFixed(1)),
          'carbs_g':   double.parse(_carbs.toStringAsFixed(1)),
          'fats_g':    double.parse(_fat.toStringAsFixed(1)),
        },
      });

      final foodRes = await http.post(
        Uri.parse(APIResource.ADD_FOOD),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: foodBody,
      ).timeout(const Duration(seconds: 12));

      if (foodRes.statusCode != 201 && foodRes.statusCode != 200) {
        throw Exception('Failed to save food (${foodRes.statusCode})');
      }

      final foodJson = jsonDecode(foodRes.body) as Map<String, dynamic>;
      final foodId =
          ((foodJson['food'] ?? foodJson) as Map<String, dynamic>)['_id']
              as String? ??
          '';

      // 2 ── Log it for the meal
      final logBody = jsonEncode({
        'foodId':   foodId,
        'mealType': widget.mealType,
        'servings': 1,
        'date':     widget.date,
        'time':     DateFormat('hh:mm a').format(DateTime.now()),
        'source':   'manual',
      });

      final logRes = await http.post(
        Uri.parse(APIResource.ADD_FOOD_LOG),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: logBody,
      ).timeout(const Duration(seconds: 10));

      if (logRes.statusCode == 201 || logRes.statusCode == 200) {
        ChallengeTracker.onFoodLogged();
        widget.onLogged?.call();
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${_nameCtrl.text.trim()} logged!'),
              backgroundColor: v3Green,
            ),
          );
        }
      } else {
        throw Exception('Failed to log food');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: v3Red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 20, color: v3Ink),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Add Custom Food',
          style: TextStyle(
              fontSize: 20, fontWeight: FontWeight.w800, color: v3Ink),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          children: [
            // ── Live preview card ─────────────────────────────────────
            _PreviewCard(
              name:    _nameCtrl.text.trim(),
              cal:     _cal,
              protein: _protein,
              carbs:   _carbs,
              fat:     _fat,
            ),
            const SizedBox(height: 20),

            // ── Food name ─────────────────────────────────────────────
            _SectionLabel('Food Name'),
            const SizedBox(height: 6),
            _Field(
              controller: _nameCtrl,
              hint: 'e.g. Homemade Dal, Protein Bar',
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            const SizedBox(height: 18),

            // ── Serving ───────────────────────────────────────────────
            _SectionLabel('Serving'),
            const SizedBox(height: 6),
            Row(
              children: [
                SizedBox(
                  width: 90,
                  child: _Field(
                    controller: _servingSizeCtrl,
                    hint: '1',
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d*')),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _UnitDropdown(
                    value: _servingUnit,
                    units: _units,
                    onChanged: (v) => setState(() => _servingUnit = v!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // ── Calories ──────────────────────────────────────────────
            _SectionLabel('Calories'),
            const SizedBox(height: 6),
            _Field(
              controller: _caloriesCtrl,
              hint: '0',
              suffix: 'kcal',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 18),

            // ── Macros row ────────────────────────────────────────────
            _SectionLabel('Macros (optional)'),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _Field(
                    controller: _proteinCtrl,
                    hint: '0',
                    suffix: 'g',
                    label: 'Protein',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d*')),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Field(
                    controller: _carbsCtrl,
                    hint: '0',
                    suffix: 'g',
                    label: 'Carbs',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d*')),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Field(
                    controller: _fatCtrl,
                    hint: '0',
                    suffix: 'g',
                    label: 'Fat',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d*')),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),

      // ── Bottom save button ──────────────────────────────────────────
      bottomNavigationBar: Container(
        color: v3Bg,
        padding: EdgeInsets.fromLTRB(
          16, 12, 16, MediaQuery.of(context).padding.bottom + 16),
        child: SizedBox(
          height: 52,
          child: ElevatedButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2.5),
                  )
                : Text('Log to ${_mealLabel(widget.mealType)}'),
          ),
        ),
      ),
    );
  }

  String _mealLabel(String key) {
    switch (key) {
      case 'breakfast': return 'Breakfast';
      case 'lunch':     return 'Lunch';
      case 'dinner':    return 'Dinner';
      default:          return 'Snacks';
    }
  }
}

// ── Live preview card ─────────────────────────────────────────────────────────
class _PreviewCard extends StatelessWidget {
  final String name;
  final int    cal;
  final double protein;
  final double carbs;
  final double fat;

  const _PreviewCard({
    required this.name,
    required this.cal,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Color(0x0D000000), blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        children: [
          // Food icon placeholder
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFFE6F4EE),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.restaurant_rounded, color: v3Green, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? 'Food Name' : name,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: name.isEmpty ? v3Muted : v3Ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _MiniMacro('$cal kcal', v3Orange),
                    const SizedBox(width: 6),
                    _MiniMacro('P ${protein.toStringAsFixed(0)}g', const Color(0xFF4CAF50)),
                    const SizedBox(width: 6),
                    _MiniMacro('C ${carbs.toStringAsFixed(0)}g', const Color(0xFFFF9800)),
                    const SizedBox(width: 6),
                    _MiniMacro('F ${fat.toStringAsFixed(0)}g', const Color(0xFFE91E63)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMacro extends StatelessWidget {
  final String label;
  final Color color;
  const _MiniMacro(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
            fontSize: 10, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);
  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.w700, color: v3Muted,
            letterSpacing: 0.3),
      );
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String? suffix;
  final String? label;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;

  const _Field({
    required this.controller,
    required this.hint,
    this.suffix,
    this.label,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(label!,
              style: const TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w600, color: v3Muted)),
          const SizedBox(height: 4),
        ],
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          validator: validator,
          style: const TextStyle(fontSize: 15, color: v3Ink, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFFBDC4CE), fontWeight: FontWeight.w400),
            suffixText: suffix,
            suffixStyle: const TextStyle(color: v3Muted, fontSize: 13),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE5EAE0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE5EAE0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: v3Green, width: 1.8),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: v3Red),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: v3Red, width: 1.8),
            ),
          ),
        ),
      ],
    );
  }
}

class _UnitDropdown extends StatelessWidget {
  final String value;
  final List<String> units;
  final ValueChanged<String?> onChanged;

  const _UnitDropdown({
    required this.value,
    required this.units,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5EAE0)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded,
              color: v3Muted, size: 20),
          style: const TextStyle(
              fontSize: 15, fontWeight: FontWeight.w600, color: v3Ink),
          items: units
              .map((u) => DropdownMenuItem(value: u, child: Text(u)))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
