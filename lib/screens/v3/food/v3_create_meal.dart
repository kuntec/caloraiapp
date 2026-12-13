import 'dart:convert';
import 'package:intl/intl.dart';
import 'dart:io';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/models/v3_food_models.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calorai/services/challenge_tracker.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Create Custom Meal Screen
// ─────────────────────────────────────────────────────────────────────────────
class V3CreateMealScreen extends StatefulWidget {
  final String mealType;
  final String date;
  final VoidCallback? onLogged;

  const V3CreateMealScreen({
    super.key,
    required this.mealType,
    required this.date,
    this.onLogged,
  });

  @override
  State<V3CreateMealScreen> createState() => _V3CreateMealScreenState();
}

class _V3CreateMealScreenState extends State<V3CreateMealScreen> {
  final _nameCtrl   = TextEditingController();
  final _searchCtrl = TextEditingController();

  File? _image;
  String? _uploadedImageUrl;
  bool _uploadingImage = false;

  List<V3Ingredient> _searchResults = [];
  bool _searching = false;
  int _searchToken = 0;

  final List<SelectedIngredient> _selected = [];

  bool _saving = false;

  // ── Totals ──────────────────────────────────────────────────────────────────
  double get _totalCalories => _selected.fold(0, (s, i) => s + i.calories);
  double get _totalProtein  => _selected.fold(0, (s, i) => s + i.protein);
  double get _totalCarbs    => _selected.fold(0, (s, i) => s + i.carbs);
  double get _totalFats     => _selected.fold(0, (s, i) => s + i.fats);

  // ── Image pick ───────────────────────────────────────────────────────────────
  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (xfile == null || !mounted) return;
    setState(() { _image = File(xfile.path); _uploadedImageUrl = null; });
    await _uploadImage(File(xfile.path));
  }

  Future<void> _uploadImage(File file) async {
    setState(() => _uploadingImage = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final req = http.MultipartRequest('POST', Uri.parse(APIResource.UPLOAD_FOOD_IMAGE))
        ..headers['Authorization'] = 'Bearer $token'
        ..files.add(await http.MultipartFile.fromPath('image', file.path,
            contentType: MediaType('image', 'jpeg')));
      final streamed = await req.send().timeout(const Duration(seconds: 20));
      final res = await http.Response.fromStream(streamed);
      if (!mounted) return;
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        setState(() => _uploadedImageUrl = body['url'] as String?);
      }
    } catch (_) {}
    finally { if (mounted) setState(() => _uploadingImage = false); }
  }

  // ── Ingredient search ────────────────────────────────────────────────────────
  Future<void> _searchIngredients(String q) async {
    if (q.isEmpty) { setState(() => _searchResults = []); return; }
    _searchToken++;
    final tok = _searchToken;
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted || tok != _searchToken) return;

    setState(() => _searching = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final res = await http.get(
        Uri.parse('${APIResource.SEARCH_INGREDIENTS}${Uri.encodeComponent(q)}'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));
      if (!mounted || tok != _searchToken) return;
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final raw = (body['data'] as List?) ?? [];
        final list = <V3Ingredient>[];
        for (final item in raw) list.add(V3Ingredient.fromJson(item as Map<String, dynamic>));
        setState(() => _searchResults = list);
      }
    } catch (_) {}
    finally { if (mounted) setState(() => _searching = false); }
  }

  void _addIngredient(V3Ingredient ing) {
    // If already added, just bump quantity
    final existing = _selected.where((s) => s.ingredient.id == ing.id).toList();
    if (existing.isNotEmpty) {
      setState(() => existing.first.quantityG += 50);
      return;
    }
    setState(() {
      _selected.add(SelectedIngredient(ingredient: ing, quantityG: 100));
      _searchCtrl.clear();
      _searchResults = [];
    });
  }

  void _removeIngredient(int index) => setState(() => _selected.removeAt(index));

  void _updateQty(int index, double qty) =>
      setState(() => _selected[index].quantityG = qty.clamp(1, 5000));

  // ── Save & log ───────────────────────────────────────────────────────────────
  Future<void> _saveAndLog() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).pleaseEnterMealName), backgroundColor: v3Red),
      );
      return;
    }
    if (_selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).addAtLeastOneIngredient), backgroundColor: v3Red),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      // 1. Save as a custom food
      final foodBody = jsonEncode({
        'name': name,
        'source': 'user',
        'imageUrl': _uploadedImageUrl ?? '',
        'servingSize': 1,
        'servingUnit': 'serving',
        'nutrients': {
          'calories':  _totalCalories.round(),
          'protein_g': double.parse(_totalProtein.toStringAsFixed(1)),
          'carbs_g':   double.parse(_totalCarbs.toStringAsFixed(1)),
          'fats_g':    double.parse(_totalFats.toStringAsFixed(1)),
        },
        'ingredients': _selected.map((s) => {
          'ingredientId': s.ingredient.id,
          'quantityG':    s.quantityG.round(),
        }).toList(),
      });
      final foodRes = await http.post(
        Uri.parse(APIResource.ADD_FOOD),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
        body: foodBody,
      ).timeout(const Duration(seconds: 12));

      if (foodRes.statusCode != 201 && foodRes.statusCode != 200) {
        throw Exception('Failed to save food');
      }
      final foodJson = jsonDecode(foodRes.body) as Map<String, dynamic>;
      final foodId = (foodJson['food'] ?? foodJson)['_id'] as String? ?? '';

      // 2. Log it
      final now2  = DateTime.now();
      final logBody = jsonEncode({
        'foodId':   foodId,
        'mealType': widget.mealType,
        'servings': 1,
        'date':     widget.date,
        'time':     DateFormat('hh:mm a').format(now2),
        'source':   'custom_meal',
      });
      final logRes = await http.post(
        Uri.parse(APIResource.ADD_FOOD_LOG),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
        body: logBody,
      ).timeout(const Duration(seconds: 10));

      if (logRes.statusCode == 201 || logRes.statusCode == 200) {
        ChallengeTracker.onFoodLogged();
        widget.onLogged?.call();
        if (mounted) Navigator.pop(context);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$name logged!'), backgroundColor: v3Green),
        );
      } else {
        throw Exception(AppLocalizations.of(context).failedToLogFood);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: v3Red),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: v3Bg,
      appBar: AppBar(
        backgroundColor: v3Bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(AppLocalizations.of(context).createMealTitle, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: v3Ink)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          // ── Image picker ──────────────────────────────────────────────────
          GestureDetector(
            onTap: _pickImage,
            child: Container(
              height: 160,
              decoration: BoxDecoration(
                color: const Color(0xFFECEFE8),
                borderRadius: BorderRadius.circular(18),
              ),
              clipBehavior: Clip.hardEdge,
              child: _image != null
                  ? Stack(fit: StackFit.expand, children: [
                      Image.file(_image!, fit: BoxFit.cover),
                      if (_uploadingImage)
                        Container(color: Colors.black38,
                            child: const Center(child: CircularProgressIndicator(color: Colors.white))),
                    ])
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 52, height: 52,
                          decoration: BoxDecoration(color: v3Green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
                          child: const Icon(Icons.add_a_photo_rounded, color: v3Green, size: 26),
                        ),
                        const SizedBox(height: 10),
                        Text(AppLocalizations.of(context).addMealPhoto, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: v3Green)),
                        Text(AppLocalizations.of(context).optional, style: TextStyle(fontSize: 12, color: v3Muted)),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),

          // ── Meal name ─────────────────────────────────────────────────────
          TextField(
            controller: _nameCtrl,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: v3Ink),
            decoration: InputDecoration(
              hintText: 'Meal name (e.g. Chicken Rice Bowl)',
              filled: true,
              fillColor: const Color(0xFFECEFE8),
              prefixIcon: const Icon(Icons.edit_note_rounded, color: v3Muted),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: v3Green, width: 1.5)),
            ),
          ),
          const SizedBox(height: 20),

          // ── Calorie summary ───────────────────────────────────────────────
          if (_selected.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [v3Green.withValues(alpha: 0.08), v3Green.withValues(alpha: 0.03)]),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: v3Green.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  _SumTile('${_totalCalories.round()}', 'kcal', v3Orange),
                  _SumTile('${_totalProtein.toStringAsFixed(1)}g', 'Protein', const Color(0xFF4CAF50)),
                  _SumTile('${_totalCarbs.toStringAsFixed(1)}g', 'Carbs', const Color(0xFFFF9800)),
                  _SumTile('${_totalFats.toStringAsFixed(1)}g', 'Fat', const Color(0xFFE91E63)),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // ── Ingredient search ─────────────────────────────────────────────
          Text(AppLocalizations.of(context).addIngredients, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: v3Ink)),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFECEFE8),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const SizedBox(width: 14),
                const Icon(Icons.search_rounded, color: v3Muted, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _searchIngredients,
                    style: const TextStyle(fontSize: 15),
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context).searchIngredients,
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                if (_searching) const Padding(
                  padding: EdgeInsets.only(right: 12),
                  child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: v3Green)),
                ),
              ],
            ),
          ),
          if (_searchResults.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              decoration: v3CardDecoration(radius: 14),
              child: Column(
                children: _searchResults.take(6).map((ing) => _IngredientSearchTile(
                  ingredient: ing,
                  onAdd: () => _addIngredient(ing),
                )).toList(),
              ),
            ),
          ],
          const SizedBox(height: 20),

          // ── Selected ingredients ──────────────────────────────────────────
          if (_selected.isNotEmpty) ...[
            Text(AppLocalizations.of(context).ingredients, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: v3Ink)),
            const SizedBox(height: 10),
            ..._selected.asMap().entries.map((e) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SelectedIngredientTile(
                item: e.value,
                onRemove: () => _removeIngredient(e.key),
                onQtyChanged: (q) => _updateQty(e.key, q),
              ),
            )),
          ],
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        decoration: BoxDecoration(
          color: v3White,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, -4))],
        ),
        child: ElevatedButton(
          onPressed: _saving ? null : _saveAndLog,
          child: _saving
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
              : Text(AppLocalizations.of(context).saveAndLogMeal),
        ),
      ),
    );
  }
}

// ─── Summary tile ─────────────────────────────────────────────────────────────
class _SumTile extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _SumTile(this.value, this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: const TextStyle(fontSize: 11, color: v3Muted)),
        ],
      ),
    );
  }
}

// ─── Ingredient search result tile ───────────────────────────────────────────
class _IngredientSearchTile extends StatelessWidget {
  final V3Ingredient ingredient;
  final VoidCallback onAdd;
  const _IngredientSearchTile({required this.ingredient, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onAdd,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ingredient.imageUrl.isNotEmpty
                  ? Image.network(ingredient.imageUrl, width: 36, height: 36, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _ph())
                  : _ph(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ingredient.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: v3Ink)),
                  Text('${ingredient.caloriesPer100g.toStringAsFixed(0)} kcal / 100g',
                      style: const TextStyle(fontSize: 12, color: v3Muted)),
                ],
              ),
            ),
            Container(
              width: 28, height: 28,
              decoration: BoxDecoration(color: v3Green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.add, color: v3Green, size: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ph() => Container(
    width: 36, height: 36,
    decoration: BoxDecoration(color: const Color(0xFFF0F5F0), borderRadius: BorderRadius.circular(8)),
    child: const Icon(Icons.grass_rounded, color: v3Green, size: 18),
  );
}

// ─── Selected ingredient tile (with quantity) ─────────────────────────────────
class _SelectedIngredientTile extends StatelessWidget {
  final SelectedIngredient item;
  final VoidCallback onRemove;
  final void Function(double) onQtyChanged;
  const _SelectedIngredientTile({required this.item, required this.onRemove, required this.onQtyChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: v3CardDecoration(radius: 14),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: item.ingredient.imageUrl.isNotEmpty
                ? Image.network(item.ingredient.imageUrl, width: 40, height: 40, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _ph())
                : _ph(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.ingredient.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: v3Ink),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${item.calories.toStringAsFixed(0)} kcal',
                    style: const TextStyle(fontSize: 12, color: v3Muted)),
              ],
            ),
          ),
          // Qty stepper
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _QtyBtn(Icons.remove, () => onQtyChanged(item.quantityG - 10)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('${item.quantityG.round()}g',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: v3Ink)),
              ),
              _QtyBtn(Icons.add, () => onQtyChanged(item.quantityG + 10)),
            ],
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onRemove,
            child: const Icon(Icons.close_rounded, color: v3Muted, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _ph() => Container(
    width: 40, height: 40,
    decoration: BoxDecoration(color: const Color(0xFFF0F5F0), borderRadius: BorderRadius.circular(8)),
    child: const Icon(Icons.grass_rounded, color: v3Green, size: 18),
  );
}

class _QtyBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _QtyBtn(this.icon, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 26, height: 26,
        decoration: BoxDecoration(color: v3Green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(7)),
        child: Icon(icon, color: v3Green, size: 14),
      ),
    );
  }
}
