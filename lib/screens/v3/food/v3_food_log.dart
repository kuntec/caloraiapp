import 'package:calorai/services/free_generations.dart';
import 'package:calorai/screens/v3/widgets/free_tries_badge.dart';
import 'dart:convert';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/constants/subscription_guard.dart';
import 'package:calorai/screens/v3/widgets/pro_lock.dart';
import 'package:calorai/services/analytics_service.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/food/v3_food_search.dart';
import 'package:calorai/screens/v3/food/v3_restaurant_list.dart';
import 'package:calorai/screens/v3/food/v3_create_meal.dart';
import 'package:calorai/screens/v3/food/v3_ai_meal_logger.dart';
import 'package:calorai/screens/v3/food/v3_barcode_scan_screen.dart';
import 'package:calorai/screens/v3/food/v3_voice_log_screen.dart';
import 'package:calorai/screens/v3/models/v3_food_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─── Meal type config ────────────────────────────────────────────────────────
class _MealMeta {
  final String key;
  final String label;
  final IconData icon;
  final Color color;
  const _MealMeta(this.key, this.label, this.icon, this.color);
}

List<_MealMeta> _buildMeals(BuildContext context) => [
  _MealMeta('breakfast', AppLocalizations.of(context).breakfast, Icons.wb_sunny_rounded,     Color(0xFFFF9800)),
  _MealMeta('lunch',     AppLocalizations.of(context).lunch,     Icons.restaurant_rounded,   Color(0xFF00834A)),
  _MealMeta('dinner',    AppLocalizations.of(context).dinner,    Icons.nights_stay_rounded,  Color(0xFF243C85)),
  _MealMeta('snack',     AppLocalizations.of(context).snacks,    Icons.cookie_rounded,       Color(0xFFE91E63)),
];

// ─────────────────────────────────────────────────────────────────────────────
class V3FoodLogScreen extends StatefulWidget {
  /// Called whenever a food item is successfully logged, so the home screen
  /// can refresh its calorie card immediately (without waiting for a tab switch).
  final VoidCallback? onFoodLogged;
  const V3FoodLogScreen({super.key, this.onFoodLogged});

  @override
  State<V3FoodLogScreen> createState() => _V3FoodLogScreenState();
}

class _V3FoodLogScreenState extends State<V3FoodLogScreen> {
  List<V3FoodLog> _logs = [];
  bool _loading = false;
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    _fetchLogs();
  }

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  Future<void> _fetchLogs() async {
    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final dateStr = DateFormat('yyyy-MM-dd').format(_date);
      final res = await http.get(
        Uri.parse(APIResource.GET_FOOD_LOGS + dateStr),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final raw = (body['foodLogs'] as List?) ?? [];
        final logs = <V3FoodLog>[];
        for (final item in raw) {
          logs.add(V3FoodLog.fromJson(item as Map<String, dynamic>));
        }
        setState(() => _logs = logs);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _deleteLog(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';
    await http.delete(
      Uri.parse(APIResource.DELETE_FOOD_LOG + id),
      headers: {'Authorization': 'Bearer $token'},
    );
    AnalyticsService.foodDeleted(mealType: 'unknown');
    _fetchLogs();
  }

  List<V3FoodLog> _logsFor(String mealType) =>
      _logs.where((l) => l.mealType == mealType).toList();

  int _totalCalories() => _logs.fold(0, (s, l) => s + l.calories);

  int _mealCalories(String meal) =>
      _logsFor(meal).fold(0, (s, l) => s + l.calories);

  Future<void> _openAddSheet(String mealType) async {
    // The sheet opens for everybody; each option checks its own access
    // (the AI ones: 3 free tries, the rest: Premium or the trial).
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddFoodSheet(
        mealType: mealType,
        date: _date,
        onLogged: () {
          _fetchLogs();
          widget.onFoodLogged?.call(); // also refresh home screen calorie card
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(context).foodLog, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: v3Ink)),
            Text(
              _isToday(_date)
                  ? 'Today'
                  : DateFormat('EEE, MMM d').format(_date),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: v3Ink.withValues(alpha: 0.5)),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today_rounded, color: v3Ink, size: 20),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime.now().subtract(const Duration(days: 365)),
                lastDate: DateTime.now(),
              );
              if (picked != null && picked != _date) {
                setState(() { _date = picked; _logs = []; });
                _fetchLogs();
              }
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: v3Green,
        onRefresh: _fetchLogs,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
          children: [
            _CalorieSummaryCard(total: _totalCalories()),
            const SizedBox(height: 20),
            if (_loading)
              const Center(child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator(color: v3Green),
              ))
            else
              ...(_buildMeals(context).map((m) => _MealSection(
                meta: m,
                logs: _logsFor(m.key),
                mealCalories: _mealCalories(m.key),
                onAdd: () => _openAddSheet(m.key),
                onDelete: _deleteLog,
              ))),
          ],
        ),
      ),
    );
  }
}

// ─── Calorie summary card ────────────────────────────────────────────────────
class _CalorieSummaryCard extends StatelessWidget {
  final int total;
  const _CalorieSummaryCard({required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: v3CardDecoration(radius: 20),
      child: Row(
        children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              color: v3Green.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.local_fire_department_rounded, color: v3Green, size: 26),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppLocalizations.of(context).todaysCalories, style: TextStyle(fontSize: 13, color: v3Muted, fontWeight: FontWeight.w500)),
              Text('$total kcal', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: v3Ink)),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Meal section ────────────────────────────────────────────────────────────
class _MealSection extends StatelessWidget {
  final _MealMeta meta;
  final List<V3FoodLog> logs;
  final int mealCalories;
  final VoidCallback onAdd;
  final void Function(String id) onDelete;

  const _MealSection({
    required this.meta,
    required this.logs,
    required this.mealCalories,
    required this.onAdd,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        decoration: v3CardDecoration(radius: 18),
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Row(
                children: [
                  Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: meta.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(meta.icon, color: meta.color, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(meta.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: v3Ink)),
                      Text('$mealCalories kcal', style: const TextStyle(fontSize: 12, color: v3Muted)),
                    ],
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: onAdd,
                    child: Container(
                      width: 32, height: 32,
                      decoration: BoxDecoration(
                        color: v3Green,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.add, color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),
            if (logs.isNotEmpty) ...[
              const Divider(height: 1, color: Color(0xFFF0F2F5)),
              ...logs.map((log) => _FoodLogTile(log: log, onDelete: onDelete)),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Single food log tile ────────────────────────────────────────────────────
class _FoodLogTile extends StatelessWidget {
  final V3FoodLog log;
  final void Function(String) onDelete;
  const _FoodLogTile({required this.log, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(log.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: v3Red.withValues(alpha: 0.1),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_outline_rounded, color: v3Red),
      ),
      onDismissed: (_) {
        HapticFeedback.mediumImpact();
        onDelete(log.id);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            // Image or placeholder
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: log.imageUrl.isNotEmpty
                  ? Image.network(log.imageUrl, width: 44, height: 44, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _placeholder())
                  : _placeholder(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(log.foodName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: v3Ink),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('${log.servings}x serving', style: const TextStyle(fontSize: 12, color: v3Muted)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${log.calories}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: v3Ink)),
                const Text('kcal', style: TextStyle(fontSize: 11, color: v3Muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => Container(
    width: 44, height: 44,
    decoration: BoxDecoration(color: const Color(0xFFF0F5F0), borderRadius: BorderRadius.circular(10)),
    child: const Icon(Icons.restaurant_rounded, color: v3Green, size: 20),
  );
}

// ─── Add Food bottom sheet ───────────────────────────────────────────────────
class _AddFoodSheet extends StatelessWidget {
  final String mealType;
  final DateTime date;
  final VoidCallback onLogged;
  const _AddFoodSheet({required this.mealType, required this.date, required this.onLogged});

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    return Container(
      decoration: const BoxDecoration(
        color: v3White,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFFE0E0E0), borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          Text('Add to ${_mealLabel(context, mealType)}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: v3Ink)),
          const SizedBox(height: 24),
          _SheetOption(
            feature: FreeGenerations.aiMealLogger,
            icon: Icons.auto_awesome_rounded,
            color: const Color(0xFF7C3AED),
            title: 'AI Meal Logger',
            subtitle: 'Describe or photo your meal — AI calculates calories',
            onTap: () async {
              if (!await FreeGenerations.checkAndGate(context, FreeGenerations.aiMealLogger)) return;
              if (!context.mounted) return;
              Navigator.pop(context);
              AnalyticsService.aiMealLoggerOpened(mealType: mealType);
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => V3AiMealLoggerScreen(mealType: mealType, date: dateStr, onLogged: onLogged),
              ));
            },
          ),
          const SizedBox(height: 12),
          _SheetOption(
            accessCheck: SubscriptionGuard.hasAccess,
            icon: Icons.mic_rounded,
            color: const Color(0xFF0EA5E9),
            title: 'Voice Log',
            subtitle: 'Say what you ate — AI detects calories instantly',
            onTap: () async {
              if (!await SubscriptionGuard.checkAndGate(context)) return;
              if (!context.mounted) return;
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => V3VoiceLogScreen(mealType: mealType, date: dateStr, onLogged: onLogged),
              ));
            },
          ),
          const SizedBox(height: 12),
          _SheetOption(
            accessCheck: SubscriptionGuard.hasAccess,
            icon: Icons.store_rounded,
            color: const Color(0xFF243C85),
            title: AppLocalizations.of(context).restaurant,
            subtitle: AppLocalizations.of(context).browseRestaurants,
            onTap: () async {
              if (!await SubscriptionGuard.checkAndGate(context)) return;
              if (!context.mounted) return;
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => V3RestaurantListScreen(mealType: mealType, date: dateStr, onLogged: onLogged),
              ));
            },
          ),
          const SizedBox(height: 12),
          _SheetOption(
            accessCheck: SubscriptionGuard.hasAccess,
            icon: Icons.search_rounded,
            color: v3Green,
            title: AppLocalizations.of(context).searchFood,
            subtitle: AppLocalizations.of(context).findFromAdmin,
            onTap: () async {
              if (!await SubscriptionGuard.checkAndGate(context)) return;
              if (!context.mounted) return;
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => V3FoodSearchScreen(mealType: mealType, date: dateStr, onLogged: onLogged),
              ));
            },
          ),
          const SizedBox(height: 12),
          _SheetOption(
            feature: FreeGenerations.barcode,
            icon: Icons.qr_code_scanner_rounded,
            color: const Color(0xFFE67E22),
            title: 'Barcode Scanner',
            subtitle: 'Scan a product barcode to log nutrition instantly',
            onTap: () async {
              if (!await FreeGenerations.checkAndGate(context, FreeGenerations.barcode)) return;
              if (!context.mounted) return;
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => V3BarcodeScanScreen(mealType: mealType, date: dateStr, onLogged: onLogged),
              ));
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  String _mealLabel(BuildContext context, String key) {
    switch (key) {
      case 'breakfast': return AppLocalizations.of(context).breakfast;
      case 'lunch':     return AppLocalizations.of(context).lunch;
      case 'dinner':    return AppLocalizations.of(context).dinner;
      default:          return AppLocalizations.of(context).snacks;
    }
  }
}

class _SheetOption extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Future<bool> Function()? accessCheck;

  /// An AI feature with free tries: shows how many are left.
  final String? feature;
  const _SheetOption({required this.icon, required this.color, required this.title, required this.subtitle, required this.onTap, this.accessCheck, this.feature});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.15)),
        ),
        child: Row(
          children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: v3Muted)),
                ],
              ),
            ),
            if (feature != null)
              Padding(padding: const EdgeInsets.only(right: 8), child: FreeTriesBadge(feature: feature!))
            else if (accessCheck != null)
              ProLockInline(accessCheck: accessCheck),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
          ],
        ),
      ),
    );
  }
}
