import 'dart:math';

import 'package:calorai/api/api_call.dart';
//import 'package:calorai/api/api_resource.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Data model
// ─────────────────────────────────────────────────────────────────────────────

class _DayData {
  final DateTime date;
  final double calories;
  const _DayData({required this.date, required this.calories});
}

// ─────────────────────────────────────────────────────────────────────────────
// Full screen
// ─────────────────────────────────────────────────────────────────────────────

class V3WeeklyProgressScreen extends StatefulWidget {
  final int calorieGoal;
  const V3WeeklyProgressScreen({super.key, required this.calorieGoal});

  @override
  State<V3WeeklyProgressScreen> createState() => _V3WeeklyProgressScreenState();
}

class _V3WeeklyProgressScreenState extends State<V3WeeklyProgressScreen> {
  final _api = ApiCall();
  List<_DayData> _days = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Current week Mon–Sun
  ({String start, String end, DateTime monday}) _weekRange() {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    return (
      start: DateFormat('yyyy-MM-dd').format(monday),
      end: DateFormat('yyyy-MM-dd').format(sunday),
      monday: monday,
    );
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final range = _weekRange();

      final raw = await _api.getWeeklyMetrics(range.start, range.end, token);

      // Build a full 7-day list (fill missing days with 0)
      final Map<String, double> byDate = {};
      for (final m in raw) {
        final dateStr = (m['date'] as String? ?? '').substring(0, 10);
        final nutrients = m['nutrientsConsumed'] as Map<String, dynamic>? ?? {};
        final cal = (nutrients['calories'] as num?)?.toDouble() ?? 0;
        byDate[dateStr] = cal;
      }

      final days = List.generate(7, (i) {
        final d = range.monday.add(Duration(days: i));
        final key = DateFormat('yyyy-MM-dd').format(d);
        return _DayData(date: d, calories: byDate[key] ?? 0);
      });

      if (mounted) setState(() => _days = days);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  // ── Stats ────────────────────────────────────────────────────────────────

  double get _avgCalories {
    final active = _days.where((d) => d.calories > 0).toList();
    if (active.isEmpty) return 0;
    return active.map((d) => d.calories).reduce((a, b) => a + b) /
        active.length;
  }

  double get _totalCalories => _days.fold(0, (sum, d) => sum + d.calories);

  int get _daysOnTarget {
    if (widget.calorieGoal <= 0) return 0;
    return _days
        .where((d) => d.calories > 0 && d.calories <= widget.calorieGoal * 1.05)
        .length;
  }

  // ── Build ────────────────────────────────────────────────────────────────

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
        title: const Text('Weekly Progress',
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.w800, color: v3Ink)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: v3Green))
          : RefreshIndicator(
              color: v3Green,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  _weekLabel(),
                  const SizedBox(height: 14),
                  _chartCard(),
                  const SizedBox(height: 16),
                  _statsRow(),
                ],
              ),
            ),
    );
  }

  Widget _weekLabel() {
    final range = _weekRange();
    final start = DateFormat('MMM d').format(range.monday);
    final end =
        DateFormat('MMM d').format(range.monday.add(const Duration(days: 6)));
    return Text('$start – $end',
        style: const TextStyle(
            fontSize: 14, color: v3Muted, fontWeight: FontWeight.w500));
  }

  // ── Chart card ───────────────────────────────────────────────────────────

  Widget _chartCard() {
    final maxCal = _days.map((d) => d.calories).fold<double>(0, max);
    final goalY = widget.calorieGoal.toDouble();
    final chartMax = max(maxCal, goalY) * 1.15;

    return Container(
      decoration: v3CardDecoration(),
      padding: const EdgeInsets.fromLTRB(12, 20, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Row(
              children: [
                const Icon(Icons.bar_chart_rounded, size: 18, color: v3Orange),
                const SizedBox(width: 6),
                const Text('Calories Consumed',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: v3Ink)),
                const Spacer(),
                if (widget.calorieGoal > 0) ...[
                  Container(
                    width: 14,
                    height: 2,
                    decoration: BoxDecoration(
                      color: v3Orange.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text('Goal',
                      style: TextStyle(
                          fontSize: 11,
                          color: v3Orange.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w500)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                maxY: chartMax == 0 ? 2500 : chartMax,
                minY: 0,
                barGroups: _buildBarGroups(),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: chartMax > 0 ? chartMax / 4 : 500,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: const Color(0xFFEEF0EC),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 36,
                      interval: chartMax > 0 ? chartMax / 4 : 500,
                      getTitlesWidget: (val, _) => Text(
                        val == 0
                            ? ''
                            : val >= 1000
                                ? '${(val / 1000).toStringAsFixed(1)}k'
                                : val.round().toString(),
                        style: const TextStyle(fontSize: 10, color: v3Muted),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      getTitlesWidget: (val, _) {
                        final idx = val.round();
                        if (idx < 0 || idx >= _days.length) {
                          return const SizedBox.shrink();
                        }
                        final dayName = DateFormat('E')
                            .format(_days[idx].date)
                            .substring(0, 2);
                        final isToday = _isToday(_days[idx].date);
                        return Text(
                          dayName,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                isToday ? FontWeight.w700 : FontWeight.w500,
                            color: isToday ? v3Green : v3Muted,
                          ),
                        );
                      },
                    ),
                  ),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),
                extraLinesData: widget.calorieGoal > 0
                    ? ExtraLinesData(
                        horizontalLines: [
                          HorizontalLine(
                            y: goalY,
                            color: v3Orange.withValues(alpha: 0.65),
                            strokeWidth: 1.5,
                            dashArray: [6, 4],
                          ),
                        ],
                      )
                    : null,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => v3Ink.withValues(alpha: 0.85),
                    getTooltipItem: (group, _, rod, __) {
                      final cal = rod.toY.round();
                      return BarTooltipItem(
                        '$cal kcal',
                        const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<BarChartGroupData> _buildBarGroups() {
    return List.generate(_days.length, (i) {
      final day = _days[i];
      final isToday = _isToday(day.date);
      final isFuture = day.date.isAfter(DateTime.now());
      final color = isFuture
          ? const Color(0xFFD8E8DC)
          : isToday
              ? v3Green
              : const Color(0xFF6BBD90);

      return BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            toY: day.calories > 0 ? day.calories : (isFuture ? 0 : 0),
            color: color,
            width: 24,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
            backDrawRodData: BackgroundBarChartRodData(
              show: true,
              toY: 0,
              color: Colors.transparent,
            ),
          ),
        ],
      );
    });
  }

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  // ── Stats row ─────────────────────────────────────────────────────────────

  Widget _statsRow() => Row(
        children: [
          Expanded(
              child: _statTile('Avg / Day', '${_avgCalories.round()} kcal',
                  Icons.show_chart_rounded, v3Green)),
          const SizedBox(width: 10),
          Expanded(
              child: _statTile('Week Total', '${_totalCalories.round()} kcal',
                  Icons.local_fire_department_rounded, v3Orange)),
          if (widget.calorieGoal > 0) ...[
            const SizedBox(width: 10),
            Expanded(
                child: _statTile('On Target', '$_daysOnTarget / 7',
                    Icons.flag_rounded, v3Navy)),
          ],
        ],
      );

  Widget _statTile(
          String label, String value, IconData icon, Color iconColor) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: v3CardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(height: 8),
            Text(value,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700, color: v3Ink)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 11, color: v3Muted)),
          ],
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Mini chart widget (used on home screen)
// ─────────────────────────────────────────────────────────────────────────────

class V3MiniWeeklyChart extends StatefulWidget {
  final int calorieGoal;
  final VoidCallback? onTap;
  const V3MiniWeeklyChart({super.key, required this.calorieGoal, this.onTap});

  @override
  State<V3MiniWeeklyChart> createState() => _V3MiniWeeklyChartState();
}

class _V3MiniWeeklyChartState extends State<V3MiniWeeklyChart> {
  final _api = ApiCall();
  List<_DayData> _days = [];
  bool _loading = true;

  ({String start, String end, DateTime monday}) _weekRange() {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    return (
      start: DateFormat('yyyy-MM-dd').format(monday),
      end: DateFormat('yyyy-MM-dd').format(sunday),
      monday: monday,
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final range = _weekRange();
      final raw = await _api.getWeeklyMetrics(range.start, range.end, token);

      final Map<String, double> byDate = {};
      for (final m in raw) {
        final dateStr = (m['date'] as String? ?? '').substring(0, 10);
        final nutrients = m['nutrientsConsumed'] as Map<String, dynamic>? ?? {};
        final cal = (nutrients['calories'] as num?)?.toDouble() ?? 0;
        byDate[dateStr] = cal;
      }

      final days = List.generate(7, (i) {
        final d = range.monday.add(Duration(days: i));
        final key = DateFormat('yyyy-MM-dd').format(d);
        return _DayData(date: d, calories: byDate[key] ?? 0);
      });

      if (mounted)
        setState(() {
          _days = days;
          _loading = false;
        });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        decoration: v3CardDecoration(),
        padding: const EdgeInsets.fromLTRB(12, 14, 14, 10),
        child: _loading
            ? const SizedBox(
                height: 110,
                child: Center(
                    child: CircularProgressIndicator(
                        color: v3Green, strokeWidth: 2)))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'This week',
                        style: const TextStyle(
                            fontSize: 12,
                            color: v3Muted,
                            fontWeight: FontWeight.w500),
                      ),
                      const Spacer(),
                      const Icon(Icons.chevron_right_rounded,
                          size: 18, color: v3Muted),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 90,
                    child: _days.isEmpty
                        ? Center(
                            child: Text('No data yet',
                                style: TextStyle(
                                    color: v3Muted.withValues(alpha: 0.5),
                                    fontSize: 12)))
                        : BarChart(_buildMiniChart()),
                  ),
                ],
              ),
      ),
    );
  }

  BarChartData _buildMiniChart() {
    final maxCal = _days.map((d) => d.calories).fold<double>(0, max);
    final goalY = widget.calorieGoal.toDouble();
    final chartMax = max(maxCal, goalY) * 1.2;

    return BarChartData(
      maxY: chartMax == 0 ? 2500 : chartMax,
      minY: 0,
      barGroups: List.generate(_days.length, (i) {
        final day = _days[i];
        final isToday = _isToday(day.date);
        final isFuture = day.date.isAfter(DateTime.now());
        final color = isFuture
            ? const Color(0xFFD8E8DC)
            : isToday
                ? v3Green
                : const Color(0xFF6BBD90);
        return BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: day.calories,
              color: color,
              width: 16,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ],
        );
      }),
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 16,
            getTitlesWidget: (val, _) {
              final idx = val.round();
              if (idx < 0 || idx >= _days.length) {
                return const SizedBox.shrink();
              }
              final dayName =
                  DateFormat('E').format(_days[idx].date).substring(0, 1);
              final isToday = _isToday(_days[idx].date);
              return Text(
                dayName,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                  color: isToday ? v3Green : v3Muted,
                ),
              );
            },
          ),
        ),
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      ),
      extraLinesData: widget.calorieGoal > 0
          ? ExtraLinesData(
              horizontalLines: [
                HorizontalLine(
                  y: goalY,
                  color: v3Orange.withValues(alpha: 0.6),
                  strokeWidth: 1.2,
                  dashArray: [5, 4],
                ),
              ],
            )
          : null,
      barTouchData: BarTouchData(enabled: false),
    );
  }
}
