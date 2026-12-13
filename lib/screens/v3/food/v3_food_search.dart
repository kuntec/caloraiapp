import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/models/v3_food_models.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calorai/screens/v3/food/v3_manual_food_entry.dart';
import 'package:calorai/services/challenge_tracker.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Food Search Screen
// ─────────────────────────────────────────────────────────────────────────────
class V3FoodSearchScreen extends StatefulWidget {
  final String mealType;
  final String date;       // yyyy-MM-dd
  final VoidCallback? onLogged;

  const V3FoodSearchScreen({
    super.key,
    required this.mealType,
    required this.date,
    this.onLogged,
  });

  @override
  State<V3FoodSearchScreen> createState() => _V3FoodSearchScreenState();
}

class _V3FoodSearchScreenState extends State<V3FoodSearchScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  final _searchCtrl = TextEditingController();
  final _focus = FocusNode();

  List<V3Food> _allFoods = [];
  List<V3Food> _myFoods  = [];
  bool _loadingAll = false;
  bool _loadingMy  = false;
  int _searchToken = 0;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(() { if (!_tabs.indexIsChanging) _search(''); });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focus.requestFocus();
      _search('');
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _searchCtrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    _searchToken++;
    final tok = _searchToken;
    if (q.isNotEmpty) await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted || tok != _searchToken) return;

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';

    final isMyTab = _tabs.index == 1;

    if (isMyTab) {
      setState(() => _loadingMy = true);
      try {
        final url = APIResource.SEARCH_MY_FOOD + Uri.encodeComponent(q);
        final res = await http.get(Uri.parse(url), headers: {'Authorization': 'Bearer $token'})
            .timeout(const Duration(seconds: 8));
        if (!mounted || tok != _searchToken) return;
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          final raw = (body['foods'] as List?) ?? [];
          final list = <V3Food>[];
          for (final item in raw) list.add(V3Food.fromJson(item as Map<String, dynamic>));
          setState(() => _myFoods = list);
        }
      } catch (_) {}
      finally { if (mounted) setState(() => _loadingMy = false); }
    } else {
      setState(() => _loadingAll = true);
      try {
        final url = APIResource.SEARCH_FOOD + Uri.encodeComponent(q);
        final res = await http.get(Uri.parse(url), headers: {'Authorization': 'Bearer $token'})
            .timeout(const Duration(seconds: 8));
        if (!mounted || tok != _searchToken) return;
        if (res.statusCode == 200) {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          final raw = (body['foods'] as List?) ?? [];
          final list = <V3Food>[];
          for (final item in raw) list.add(V3Food.fromJson(item as Map<String, dynamic>));
          setState(() => _allFoods = list);
        }
      } catch (_) {}
      finally { if (mounted) setState(() => _loadingAll = false); }
    }
  }

  void _openDetail(V3Food food) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FoodDetailSheet(
        food: food,
        mealType: widget.mealType,
        date: widget.date,
        onLogged: () {
          Navigator.pop(context);
          widget.onLogged?.call();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${food.name} logged!'), backgroundColor: v3Green),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: v3Bg,
      appBar: AppBar(
        backgroundColor: v3Bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(AppLocalizations.of(context).searchFood, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: v3Ink)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(104),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              children: [
                // Search bar
                Container(
                  height: 50,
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
                          focusNode: _focus,
                          onChanged: _search,
                          style: const TextStyle(fontSize: 15, color: v3Ink),
                          decoration: InputDecoration(
                            hintText: AppLocalizations.of(context).searchFoods,
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (_searchCtrl.text.isNotEmpty)
                        GestureDetector(
                          onTap: () { _searchCtrl.clear(); _search(''); },
                          child: const Padding(
                            padding: EdgeInsets.all(10),
                            child: Icon(Icons.close_rounded, color: v3Muted, size: 18),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // Tabs
                TabBar(
                  controller: _tabs,
                  labelColor: v3Green,
                  unselectedLabelColor: v3Muted,
                  indicatorColor: v3Green,
                  indicatorWeight: 2.5,
                  labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  tabs: [Tab(text: AppLocalizations.of(context).allFoods), Tab(text: AppLocalizations.of(context).myFoods)],
                ),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _FoodList(foods: _allFoods, loading: _loadingAll, onTap: _openDetail),
          _FoodList(foods: _myFoods,  loading: _loadingMy,  onTap: _openDetail),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => V3ManualFoodEntryScreen(
              mealType: widget.mealType,
              date: widget.date,
              onLogged: () {
                widget.onLogged?.call();
              },
            ),
          ),
        ),
        backgroundColor: v3Green,
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
      ),
    );
  }
}

// ─── Food list ───────────────────────────────────────────────────────────────
class _FoodList extends StatelessWidget {
  final List<V3Food> foods;
  final bool loading;
  final void Function(V3Food) onTap;
  const _FoodList({required this.foods, required this.loading, required this.onTap});

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator(color: v3Green));
    if (foods.isEmpty) return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded, size: 56, color: v3Muted.withValues(alpha: 0.4)),
          const SizedBox(height: 12),
          Text(AppLocalizations.of(context).noFoodsFound, style: TextStyle(color: v3Muted, fontSize: 15)),
        ],
      ),
    );
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: foods.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) => _FoodTile(food: foods[i], onTap: () => onTap(foods[i])),
    );
  }
}

class _FoodTile extends StatelessWidget {
  final V3Food food;
  final VoidCallback onTap;
  const _FoodTile({required this.food, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: v3CardDecoration(radius: 16),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: food.imageUrl.isNotEmpty
                  ? Image.network(food.imageUrl, width: 52, height: 52, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _imgPlaceholder())
                  : _imgPlaceholder(),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(food.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: v3Ink),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (food.brand.isNotEmpty)
                    Text(food.brand, style: const TextStyle(fontSize: 12, color: v3Muted)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      _MacroBadge('P ${food.proteinG.toStringAsFixed(0)}g', const Color(0xFF4CAF50)),
                      const SizedBox(width: 6),
                      _MacroBadge('C ${food.carbsG.toStringAsFixed(0)}g', const Color(0xFFFF9800)),
                      const SizedBox(width: 6),
                      _MacroBadge('F ${food.fatsG.toStringAsFixed(0)}g', const Color(0xFFE91E63)),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${food.calories}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: v3Ink)),
                const Text('kcal', style: TextStyle(fontSize: 11, color: v3Muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _imgPlaceholder() => Container(
    width: 52, height: 52,
    decoration: BoxDecoration(color: const Color(0xFFF0F5F0), borderRadius: BorderRadius.circular(10)),
    child: const Icon(Icons.restaurant_rounded, color: v3Green, size: 24),
  );
}

class _MacroBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _MacroBadge(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color)),
    );
  }
}

// ─── Food detail bottom sheet ─────────────────────────────────────────────────
class _FoodDetailSheet extends StatefulWidget {
  final V3Food food;
  final String mealType;
  final String date;
  final VoidCallback onLogged;
  const _FoodDetailSheet({required this.food, required this.mealType, required this.date, required this.onLogged});

  @override
  State<_FoodDetailSheet> createState() => _FoodDetailSheetState();
}

class _FoodDetailSheetState extends State<_FoodDetailSheet> {
  double _servings = 1.0;
  bool _logging = false;

  int get _calories => (widget.food.calories * _servings).round();
  double get _protein => widget.food.proteinG * _servings;
  double get _carbs   => widget.food.carbsG   * _servings;
  double get _fats    => widget.food.fatsG    * _servings;

  Future<void> _log() async {
    setState(() => _logging = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final now  = DateTime.now();
      final body = jsonEncode({
        'foodId':   widget.food.id,
        'mealType': widget.mealType,
        'servings': _servings == _servings.roundToDouble() ? _servings.toInt() : _servings,
        'date':     widget.date,
        'time':     DateFormat('hh:mm a').format(now),
        'source':   'manual',
      });
      final res = await http.post(
        Uri.parse(APIResource.ADD_FOOD_LOG),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
        body: body,
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 201 || res.statusCode == 200) {
        ChallengeTracker.onFoodLogged();
        widget.onLogged();
      } else {
        String errMsg = '${res.statusCode}: ${res.body}';
        try {
          final errJson = jsonDecode(res.body) as Map<String, dynamic>;
          final msg = errJson['message'] ?? errJson['error'] ?? '';
          if (msg.toString().isNotEmpty) errMsg = '${res.statusCode}: $msg';
        } catch (_) {}
        if (mounted) Navigator.pop(context);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errMsg), backgroundColor: v3Red, duration: const Duration(seconds: 6)),
        );
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: v3Red),
      );
    } finally {
      if (mounted) setState(() => _logging = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final food = widget.food;
    return Container(
      decoration: const BoxDecoration(
        color: v3White,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 24, right: 24, top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 32,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFFE0E0E0), borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: food.imageUrl.isNotEmpty
                    ? Image.network(food.imageUrl, width: 72, height: 72, fit: BoxFit.cover)
                    : Container(width: 72, height: 72, color: const Color(0xFFF0F5F0),
                        child: const Icon(Icons.restaurant_rounded, color: v3Green, size: 32)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(food.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: v3Ink)),
                    if (food.brand.isNotEmpty)
                      Text(food.brand, style: const TextStyle(fontSize: 13, color: v3Muted)),
                    Text('per ${food.servingSize.toStringAsFixed(0)} ${food.servingUnit}',
                        style: const TextStyle(fontSize: 12, color: v3Muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Macro row
          Row(
            children: [
              _MacroCircle('$_calories\nkcal', v3Orange),
              const SizedBox(width: 8),
              Expanded(child: _MacroBar('Protein', _protein, const Color(0xFF4CAF50))),
              const SizedBox(width: 8),
              Expanded(child: _MacroBar('Carbs', _carbs, const Color(0xFFFF9800))),
              const SizedBox(width: 8),
              Expanded(child: _MacroBar('Fat', _fats, const Color(0xFFE91E63))),
            ],
          ),
          const SizedBox(height: 24),
          // Servings picker
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(AppLocalizations.of(context).servings, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: v3Muted)),
              const Spacer(),
              _StepBtn(icon: Icons.remove, onTap: () { if (_servings > 0.5) setState(() => _servings = (_servings - 0.5).clamp(0.5, 20)); }),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(_servings % 1 == 0 ? _servings.toInt().toString() : _servings.toStringAsFixed(1),
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: v3Ink)),
              ),
              _StepBtn(icon: Icons.add, onTap: () { if (_servings < 20) setState(() => _servings = (_servings + 0.5).clamp(0.5, 20)); }),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _logging ? null : _log,
              child: _logging
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                  : Text('Log to ${_mealLabel(widget.mealType)}'),
            ),
          ),
        ],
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

class _MacroCircle extends StatelessWidget {
  final String label;
  final Color color;
  const _MacroCircle(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72, height: 72,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.1),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 2),
      ),
      child: Center(
        child: Text(label, textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color, height: 1.2)),
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _MacroBar(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('${value.toStringAsFixed(1)}g',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
        Text(label, style: const TextStyle(fontSize: 11, color: v3Muted)),
      ],
    );
  }
}

class _StepBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _StepBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: v3Green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: v3Green, size: 20),
      ),
    );
  }
}
