import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/models/v3_food_models.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calorai/services/challenge_tracker.dart';

class V3RestaurantMenuScreen extends StatefulWidget {
  final V3Restaurant restaurant;
  final String mealType;
  final String date;
  final VoidCallback? onLogged;

  const V3RestaurantMenuScreen({
    super.key,
    required this.restaurant,
    required this.mealType,
    required this.date,
    this.onLogged,
  });

  @override
  State<V3RestaurantMenuScreen> createState() => _V3RestaurantMenuScreenState();
}

class _V3RestaurantMenuScreenState extends State<V3RestaurantMenuScreen> {
  Map<String, List<V3MenuItem>> _menuByCategory = {};
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _fetchMenu();
  }

  Future<void> _fetchMenu() async {
    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final res = await http.get(
        Uri.parse('${APIResource.GET_RESTAURANT_DETAIL}${widget.restaurant.id}'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        // Response: { restaurant, menu: [{ category, items: [...] }] }
        final menuRaw = (body['menu'] as List?) ?? [];
        final grouped = <String, List<V3MenuItem>>{};
        for (final cat in menuRaw) {
          // backend returns category as { _id, name } object
          final catObj = cat['category'];
          final catName = catObj is Map
              ? (catObj['name'] as String? ?? 'Other')
              : (catObj as String? ?? 'Other');
          final items = (cat['items'] as List? ?? [])
              .map((i) => V3MenuItem.fromJson(i as Map<String, dynamic>))
              .toList();
          if (items.isNotEmpty) grouped[catName] = items;
        }
        setState(() => _menuByCategory = grouped);
      }
    } catch (_) {}
    finally { if (mounted) setState(() => _loading = false); }
  }

  void _openItem(V3MenuItem item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MenuItemSheet(
        item: item,
        mealType: widget.mealType,
        date: widget.date,
        onLogged: () {
          Navigator.pop(context);
          widget.onLogged?.call();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${item.name} logged!'), backgroundColor: v3Green),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: v3Bg,
      body: CustomScrollView(
        slivers: [
          // Cover image app bar
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            backgroundColor: v3Bg,
            foregroundColor: v3Ink,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(widget.restaurant.name,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white,
                      shadows: [Shadow(blurRadius: 6, color: Colors.black54)])),
              background: widget.restaurant.coverImage.isNotEmpty
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(widget.restaurant.coverImage, fit: BoxFit.cover),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.65),
                              ],
                              stops: const [0.35, 1.0],
                            ),
                          ),
                        ),
                      ],
                    )
                  : Container(color: v3Green.withValues(alpha: 0.15)),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: v3Green)))
          else if (_menuByCategory.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.menu_book_outlined, size: 60, color: v3Muted.withValues(alpha: 0.3)),
                    const SizedBox(height: 12),
                    Text(AppLocalizations.of(context).menuNotAvailable, style: TextStyle(color: v3Muted)),
                  ],
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) {
                  final categories = _menuByCategory.keys.toList();
                  final cat = categories[i];
                  final items = _menuByCategory[cat]!;
                  return _CategorySection(
                    category: cat,
                    items: items,
                    onTap: _openItem,
                  );
                },
                childCount: _menuByCategory.length,
              ),
            ),
        ],
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  final String category;
  final List<V3MenuItem> items;
  final void Function(V3MenuItem) onTap;
  const _CategorySection({required this.category, required this.items, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(category, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: v3Ink)),
          const SizedBox(height: 10),
          ...items.map((item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _MenuItemCard(item: item, onTap: () => onTap(item)),
          )),
        ],
      ),
    );
  }
}

class _MenuItemCard extends StatelessWidget {
  final V3MenuItem item;
  final VoidCallback onTap;
  const _MenuItemCard({required this.item, required this.onTap});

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
              borderRadius: BorderRadius.circular(12),
              child: item.image.isNotEmpty
                  ? Image.network(item.image, width: 68, height: 68, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _placeholder())
                  : _placeholder(),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: v3Ink),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (item.description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(item.description, style: const TextStyle(fontSize: 12, color: v3Muted),
                          maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                  const SizedBox(height: 6),
                  Text('${item.defaultCalories} kcal',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: v3Orange)),
                  if (item.portions.length > 1)
                    Text('${item.portions.length} portions available',
                        style: const TextStyle(fontSize: 11, color: v3Muted)),
                ],
              ),
            ),
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(color: v3Green, borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.add, color: Colors.white, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => Container(
    width: 68, height: 68,
    decoration: BoxDecoration(color: const Color(0xFFF0F5F0), borderRadius: BorderRadius.circular(12)),
    child: const Icon(Icons.fastfood_rounded, color: v3Green, size: 28),
  );
}

// ─── Menu item detail + portion picker sheet ─────────────────────────────────
class _MenuItemSheet extends StatefulWidget {
  final V3MenuItem item;
  final String mealType;
  final String date;
  final VoidCallback onLogged;
  const _MenuItemSheet({required this.item, required this.mealType, required this.date, required this.onLogged});

  @override
  State<_MenuItemSheet> createState() => _MenuItemSheetState();
}

class _MenuItemSheetState extends State<_MenuItemSheet> {
  int _portionIndex = 0;
  bool _logging = false;

  V3Portion get _portion => widget.item.portions.isNotEmpty
      ? widget.item.portions[_portionIndex]
      : const V3Portion(label: 'Regular', calories: 0);

  Future<void> _log() async {
    setState(() => _logging = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      // Log as a food entry — backend needs foodId.
      // For restaurant items we store menuItemId + portionLabel in the food log.
      // We POST to food-logs with source=restaurant and menuItemId.
      final now  = DateTime.now();
      final body = jsonEncode({
        'menuItemId':   widget.item.id,
        'portionLabel': _portion.label,
        'mealType':     widget.mealType,
        'date':         widget.date,
        'time':         DateFormat('hh:mm a').format(now),
        'source':       'restaurant',
        'foodNameSnapshot': '${widget.item.name} (${_portion.label})',
        if (widget.item.image.isNotEmpty) 'imageUrl': widget.item.image,
        'nutrients': {
          'calories':  _portion.calories,
          'protein_g': _portion.proteinG,
          'carbs_g':   _portion.carbsG,
          'fats_g':    _portion.fatsG,
        },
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
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).failedToLog), backgroundColor: v3Red),
        );
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).networkError), backgroundColor: v3Red),
      );
    } finally {
      if (mounted) setState(() => _logging = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFFE0E0E0), borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 16),
          if (item.image.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(item.image, width: double.infinity, height: 160, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            ),
          if (item.image.isNotEmpty) const SizedBox(height: 14),
          Text(item.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: v3Ink)),
          if (item.description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(item.description, style: const TextStyle(fontSize: 13, color: v3Muted)),
            ),
          if (item.portions.length > 1) ...[
            const SizedBox(height: 20),
            Text(AppLocalizations.of(context).choosePortion, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: v3Ink)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(item.portions.length, (i) {
                final p = item.portions[i];
                final selected = i == _portionIndex;
                return GestureDetector(
                  onTap: () => setState(() => _portionIndex = i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: selected ? v3Green : v3Green.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: selected ? v3Green : const Color(0xFFDDE3D5)),
                    ),
                    child: Column(
                      children: [
                        Text(p.label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : v3Ink)),
                        Text('${p.calories} kcal', style: TextStyle(fontSize: 11,
                            color: selected ? Colors.white70 : v3Muted)),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ],
          const SizedBox(height: 20),
          // Macro summary for selected portion
          Row(
            children: [
              _MiniMacro('${_portion.calories}', 'kcal', v3Orange),
              const SizedBox(width: 10),
              _MiniMacro('${_portion.proteinG.toStringAsFixed(0)}g', 'Protein', const Color(0xFF4CAF50)),
              const SizedBox(width: 10),
              _MiniMacro('${_portion.carbsG.toStringAsFixed(0)}g', 'Carbs', const Color(0xFFFF9800)),
              const SizedBox(width: 10),
              _MiniMacro('${_portion.fatsG.toStringAsFixed(0)}g', 'Fat', const Color(0xFFE91E63)),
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
                  : Text(AppLocalizations.of(context).logFood),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMacro extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _MiniMacro(this.value, this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color)),
            Text(label, style: const TextStyle(fontSize: 10, color: v3Muted)),
          ],
        ),
      ),
    );
  }
}
