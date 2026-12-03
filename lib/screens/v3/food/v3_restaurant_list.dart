import 'dart:convert';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/food/v3_restaurant_menu.dart';
import 'package:calorai/screens/v3/models/v3_food_models.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class V3RestaurantListScreen extends StatefulWidget {
  final String mealType;
  final String date;
  final VoidCallback? onLogged;

  const V3RestaurantListScreen({
    super.key,
    required this.mealType,
    required this.date,
    this.onLogged,
  });

  @override
  State<V3RestaurantListScreen> createState() => _V3RestaurantListScreenState();
}

class _V3RestaurantListScreenState extends State<V3RestaurantListScreen> {
  List<V3Restaurant> _restaurants = [];
  bool _loading = false;
  final _searchCtrl = TextEditingController();
  int _searchToken = 0;

  @override
  void initState() {
    super.initState();
    _fetch('');
  }

  Future<void> _fetch(String q) async {
    _searchToken++;
    final tok = _searchToken;
    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final url = q.isEmpty
          ? APIResource.GET_RESTAURANTS
          : '${APIResource.SEARCH_RESTAURANTS}${Uri.encodeComponent(q)}';
      final res = await http.get(Uri.parse(url), headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 10));
      if (!mounted || tok != _searchToken) return;
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final raw = (body['restaurants'] as List?) ?? (body['data'] as List?) ?? [];
        final list = <V3Restaurant>[];
        for (final item in raw) list.add(V3Restaurant.fromJson(item as Map<String, dynamic>));
        setState(() => _restaurants = list);
      }
    } catch (_) {}
    finally { if (mounted) setState(() => _loading = false); }
  }

  void _onSearch(String q) async {
    _searchToken++;
    final tok = _searchToken;
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted || tok != _searchToken) return;
    _fetch(q);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: v3Bg,
      appBar: AppBar(
        backgroundColor: v3Bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(AppLocalizations.of(context).restaurants, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: v3Ink)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              height: 48,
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
                      onChanged: _onSearch,
                      style: const TextStyle(fontSize: 15, color: v3Ink),
                      decoration: const InputDecoration(
                        hintText: 'Search restaurants…',
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: v3Green))
          : _restaurants.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.store_mall_directory_outlined, size: 60, color: v3Muted.withValues(alpha: 0.3)),
                      const SizedBox(height: 12),
                      Text(AppLocalizations.of(context).noRestaurantsFound, style: TextStyle(color: v3Muted, fontSize: 15)),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  itemCount: _restaurants.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _RestaurantCard(
                    restaurant: _restaurants[i],
                    onTap: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => V3RestaurantMenuScreen(
                        restaurant: _restaurants[i],
                        mealType: widget.mealType,
                        date: widget.date,
                        onLogged: widget.onLogged,
                      ),
                    )),
                  ),
                ),
    );
  }
}

class _RestaurantCard extends StatelessWidget {
  final V3Restaurant restaurant;
  final VoidCallback onTap;
  const _RestaurantCard({required this.restaurant, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Pick the best image: coverImage first, then logo
    final imgUrl = restaurant.coverImage.isNotEmpty
        ? restaurant.coverImage
        : restaurant.logo;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0D000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Left: square image ──────────────────────────────────────
            ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                bottomLeft: Radius.circular(16),
              ),
              child: SizedBox(
                width: 110,
                height: 110,
                child: imgUrl.isNotEmpty
                    ? Image.network(
                        imgUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _placeholder(),
                      )
                    : _placeholder(),
              ),
            ),

            // ── Right: details ──────────────────────────────────────────
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Name
                    Text(
                      restaurant.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF101116),
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),

                    // Category
                    if (restaurant.category.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        restaurant.category,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF62708E),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],

                    // Description
                    if (restaurant.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        restaurant.description,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF8A95A8),
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],

                    const SizedBox(height: 8),

                    // Status badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: restaurant.isActive
                            ? const Color(0xFFE6F4EE)
                            : const Color(0xFFF5F5F5),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        restaurant.isActive ? 'Open' : 'Closed',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: restaurant.isActive
                              ? v3Green
                              : const Color(0xFF9E9E9E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Chevron ─────────────────────────────────────────────────
            const Padding(
              padding: EdgeInsets.only(top: 44, right: 10),
              child: Icon(Icons.chevron_right_rounded,
                  color: Color(0xFFCCD0D8), size: 22),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => Container(
        color: const Color(0xFFECF4EE),
        child: const Center(
          child: Icon(Icons.restaurant_rounded,
              color: Color(0xFF00834A), size: 32),
        ),
      );
}
