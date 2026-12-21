import 'dart:convert';

import 'package:calorai/api/api_resources.dart';
import 'package:calorai/constants/subscription_guard.dart';
import 'package:calorai/screens/v3/widgets/pro_lock.dart';
import 'package:calorai/services/analytics_service.dart';
import 'package:calorai/models/RecentActivityData.dart';
import 'package:calorai/screens/v3/exercise/v3_exercise_detail.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

// ─────────────────────────────────────────────────────────────────────────────
// Exercise data model
// ─────────────────────────────────────────────────────────────────────────────
class _ExerciseItem {
  final String id;
  final String name;
  final String subtitle;
  final IconData icon;
  final String category; // 'cardio' | 'strength' | 'sports' | 'other'

  const _ExerciseItem({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.category,
  });
}

const _exercises = [
  _ExerciseItem(
    id: 'run',
    name: 'Run',
    subtitle: 'Running, jogging, sprinting, etc.',
    icon: Icons.directions_run_rounded,
    category: 'cardio',
  ),
  _ExerciseItem(
    id: 'walk',
    name: 'Walk',
    subtitle: 'Walking, hiking, etc.',
    icon: Icons.directions_walk_rounded,
    category: 'cardio',
  ),
  _ExerciseItem(
    id: 'cycling',
    name: 'Cycling',
    subtitle: 'Outdoor or indoor cycling',
    icon: Icons.directions_bike_rounded,
    category: 'cardio',
  ),
  _ExerciseItem(
    id: 'weight_lifting',
    name: 'Weight Lifting',
    subtitle: 'Machines, free weights, etc.',
    icon: Icons.fitness_center_rounded,
    category: 'strength',
  ),
  _ExerciseItem(
    id: 'yoga',
    name: 'Yoga',
    subtitle: 'Yoga, stretching, meditation, etc.',
    icon: Icons.self_improvement_rounded,
    category: 'other',
  ),
  _ExerciseItem(
    id: 'swimming',
    name: 'Swimming',
    subtitle: 'Pool or open water',
    icon: Icons.pool_rounded,
    category: 'sports',
  ),
  _ExerciseItem(
    id: 'manual',
    name: 'Manual Entry',
    subtitle: 'Enter calories and duration manually',
    icon: Icons.edit_note_rounded,
    category: 'other',
  ),
];

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────
class V3LogExercise extends StatefulWidget {
  const V3LogExercise({super.key});

  @override
  State<V3LogExercise> createState() => _V3LogExerciseState();
}

class _V3LogExerciseState extends State<V3LogExercise> {
  final _searchCtrl = TextEditingController();
  String _category = 'all';
  String _query = '';

  List<Activities> _recentActivity = [];
  bool _loadingRecent = true;

  @override
  void initState() {
    super.initState();
    _fetchRecentActivity();
    _searchCtrl.addListener(() {
      setState(() => _query = _searchCtrl.text.toLowerCase().trim());
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchRecentActivity() async {
    setState(() => _loadingRecent = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      if (token.isEmpty) return;

      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final res = await http.get(
        Uri.parse(APIResource.RECENT_ACTIVITY + today),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 8));

      if (!mounted) return;
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final rawList = (body['activities'] as List?) ?? const [];
        // Explicit loop — no functional-chain type-inference issues
        final List<Activities> exercises = [];
        for (final item in rawList) {
          final act = Activities.fromJson(item as Map<String, dynamic>);
          if (act.isExercise) exercises.add(act);
        }
        setState(() => _recentActivity = exercises);
      }
    } catch (_) {
      // silently fail — recent activity is non-critical
    } finally {
      if (mounted) setState(() => _loadingRecent = false);
    }
  }

  List<_ExerciseItem> get _filtered {
    return _exercises.where((e) {
      final matchesCategory = _category == 'all' || e.category == _category;
      final matchesQuery = _query.isEmpty ||
          e.name.toLowerCase().contains(_query) ||
          e.subtitle.toLowerCase().contains(_query);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  Future<void> _openExercise(_ExerciseItem e) async {
    // ── Subscription gate ──────────────────────────────────────────────────
    if (!await SubscriptionGuard.checkAndGate(context)) return;
    if (!mounted) return;
    // ───────────────────────────────────────────────────────────────────────
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => V3ExerciseDetail(
          exerciseId: e.id,
          title: e.name,
          icon: e.icon,
        ),
      ),
    );
  }

  Future<void> _deleteExercise(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      await http.delete(
        Uri.parse(APIResource.DELETE_EXERCISE_LOG + id),
        headers: {'Authorization': 'Bearer $token'},
      );
      setState(
          () => _recentActivity.removeWhere((a) => a.id?.toString() == id));
      AnalyticsService.exerciseDeleted();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          AppLocalizations.of(context).logExercise,
          style: TextStyle(
            color: _ink,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        foregroundColor: _ink,
      ),
      body: Column(
        children: [
          // ── Search bar ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0xFFECEFE8),
                borderRadius: BorderRadius.circular(14),
              ),
              child: TextField(
                controller: _searchCtrl,
                style: const TextStyle(fontSize: 14, color: _ink),
                decoration: InputDecoration(
                  hintText: AppLocalizations.of(context).searchExercises,
                  hintStyle: TextStyle(color: _muted, fontSize: 14),
                  prefixIcon:
                      Icon(Icons.search_rounded, color: _muted, size: 20),
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                ),
              ),
            ),
          ),

          // ── Category chips ──────────────────────────────────────
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _chip('all', AppLocalizations.of(context).all),
                _chip('cardio', AppLocalizations.of(context).cardio),
                _chip('strength', AppLocalizations.of(context).strength),
                _chip('sports', AppLocalizations.of(context).sports),
                _chip('other', AppLocalizations.of(context).others),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // ── Exercise list + recent ──────────────────────────────
          Expanded(
            child: RefreshIndicator(
              color: _green,
              onRefresh: _fetchRecentActivity,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  // Exercise rows
                  Container(
                    decoration: BoxDecoration(
                      color: _white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _border),
                    ),
                    child: Column(
                      children: [
                        for (int i = 0; i < _filtered.length; i++) ...[
                          ProLockOverlay(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 40),
                            child: _ExerciseRow(
                              item: _filtered[i],
                              onTap: () => _openExercise(_filtered[i]),
                            ),
                          ),
                          if (i < _filtered.length - 1)
                            const Divider(
                              height: 1,
                              indent: 60,
                              endIndent: 16,
                              color: _border,
                            ),
                        ],
                        if (_filtered.isEmpty)
                          Padding(
                            padding: EdgeInsets.symmetric(vertical: 32),
                            child: Center(
                              child: Text(
                                AppLocalizations.of(context).noExercisesFound,
                                style: TextStyle(color: _muted, fontSize: 14),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Recent Activity
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppLocalizations.of(context).recentActivity,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (_loadingRecent)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Image.asset(
                          'assets/images/Running.gif',
                          height: 100,
                          fit: BoxFit.contain,
                        ),
                      ),
                    )
                  else if (_recentActivity.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: _white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _border),
                      ),
                      child: const Center(
                        child: Text(
                          'No recent activity. Start logging!',
                          style: TextStyle(color: _muted, fontSize: 13),
                        ),
                      ),
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: _white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _border),
                      ),
                      child: Column(
                        children: [
                          for (int i = 0; i < _recentActivity.length; i++) ...[
                            _RecentRow(
                                data: _recentActivity[i],
                                onDelete: _deleteExercise),
                            if (i < _recentActivity.length - 1)
                              const Divider(
                                height: 1,
                                indent: 60,
                                endIndent: 16,
                                color: _border,
                              ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String value, String label) {
    final selected = _category == value;
    return GestureDetector(
      onTap: () => setState(() => _category = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? _green : _white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? _green : _border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? _white : _muted,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Exercise row
// ─────────────────────────────────────────────────────────────────────────────
class _ExerciseRow extends StatelessWidget {
  final _ExerciseItem item;
  final VoidCallback onTap;

  const _ExerciseRow({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFE6F4EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(item.icon, color: _green, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.subtitle,
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: _muted, size: 20),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Recent activity row
// ─────────────────────────────────────────────────────────────────────────────
class _RecentRow extends StatelessWidget {
  final Activities data;
  final void Function(String id) onDelete;

  const _RecentRow({required this.data, required this.onDelete});

  IconData _iconFor(String? type) {
    switch ((type ?? '').toLowerCase()) {
      case 'run':
        return Icons.directions_run_rounded;
      case 'walk':
        return Icons.directions_walk_rounded;
      case 'cycling':
        return Icons.directions_bike_rounded;
      case 'weight_lifting':
        return Icons.fitness_center_rounded;
      case 'yoga':
        return Icons.self_improvement_rounded;
      case 'swimming':
        return Icons.pool_rounded;
      default:
        return Icons.local_fire_department_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = data.title?.toString() ?? 'Exercise';
    final type = data.exerciseType?.toString() ?? '';
    final duration = data.durationMin ?? 0;
    final calories = data.calories ?? 0;
    final timeStr = data.time?.toString() ?? '';

    final id = data.id?.toString() ?? '';
    return Dismissible(
      key: Key(id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEBEE),
          borderRadius: BorderRadius.circular(14),
        ),
        child:
            const Icon(Icons.delete_outline_rounded, color: Color(0xFFE53935)),
      ),
      onDismissed: (_) => onDelete(id),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFE6F4EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(_iconFor(type), color: _green, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    timeStr,
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$duration min',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _navy,
                  ),
                ),
                Text(
                  '$calories kcal',
                  style: const TextStyle(
                    fontSize: 12,
                    color: _muted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ), // Padding
    ); // Dismissible
  }
}
