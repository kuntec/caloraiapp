import 'package:calorai/screens/v3/widgets/free_tries_badge.dart';
import 'package:calorai/services/free_generations.dart';
import 'dart:convert';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:calorai/api/api_resources.dart';

// ─── Color tokens ─────────────────────────────────────────────────────────────
const _bg    = Color(0xFFF6F8F3);
const _ink   = Color(0xFF101116);
const _muted = Color(0xFF62708E);
const _green = Color(0xFF00834A);
const _white = Color(0xFFFFFFFF);
const _card  = Color(0xFFFFFFFF);
const _amber = Color(0xFFF59E0B);

// ─── Data models ──────────────────────────────────────────────────────────────
class _DayData {
  final String dayName;
  final double calories;
  final bool logged;
  _DayData({required this.dayName, required this.calories, required this.logged});
}

class _WeeklyReport {
  final String weekStart;
  final String weekEnd;
  final int daysLogged;
  final int avgCalories;
  final int totalProtein;
  final int totalCarbs;
  final int totalFat;
  final List<_DayData> dailyData;
  final List<String> topFoods;
  final String aiAnalysis;
  final List<String> recommendations;

  _WeeklyReport({
    required this.weekStart,
    required this.weekEnd,
    required this.daysLogged,
    required this.avgCalories,
    required this.totalProtein,
    required this.totalCarbs,
    required this.totalFat,
    required this.dailyData,
    required this.topFoods,
    required this.aiAnalysis,
    required this.recommendations,
  });

  factory _WeeklyReport.fromJson(Map<String, dynamic> j) {
    final macros = j['totalMacros'] as Map<String, dynamic>? ?? {};
    final daily  = (j['dailyData'] as List? ?? []).map((d) => _DayData(
      dayName:  (d['dayName'] as String? ?? '').substring(0, 3),
      calories: ((d['calories'] as num?) ?? 0).toDouble(),
      logged:   d['logged'] == true,
    )).toList();
    final foods = (j['topFoods'] as List? ?? [])
        .map((f) => f['name'] as String? ?? '')
        .where((n) => n.isNotEmpty)
        .toList();
    return _WeeklyReport(
      weekStart:       j['weekStart'] ?? '',
      weekEnd:         j['weekEnd']   ?? '',
      daysLogged:      (j['daysLogged'] as num? ?? 0).toInt(),
      avgCalories:     (j['avgCalories'] as num? ?? 0).toInt(),
      totalProtein:    (macros['protein'] as num? ?? 0).toInt(),
      totalCarbs:      (macros['carbs']   as num? ?? 0).toInt(),
      totalFat:        (macros['fat']     as num? ?? 0).toInt(),
      dailyData:       daily,
      topFoods:        foods,
      aiAnalysis:      j['aiAnalysis'] ?? '',
      recommendations: List<String>.from(j['recommendations'] ?? []),
    );
  }
}

// ─── Screen ───────────────────────────────────────────────────────────────────
class V3WeeklyReportScreen extends StatefulWidget {
  const V3WeeklyReportScreen({super.key});

  @override
  State<V3WeeklyReportScreen> createState() => _V3WeeklyReportScreenState();
}

class _V3WeeklyReportScreenState extends State<V3WeeklyReportScreen> {
  _WeeklyReport? _report;
  bool _loading = true;
  bool _generating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchReport();
  }

  Future<String?> _token() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('token');
  }

  Future<void> _fetchReport() async {
    setState(() { _loading = true; _error = null; });
    try {
      final tok = await _token();
      final res = await http.get(
        Uri.parse(APIResource.WEEKLY_REPORT_THIS_WEEK),
        headers: {'Authorization': 'Bearer $tok'},
      );
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && body['success'] == true && body['report'] != null) {
        setState(() { _report = _WeeklyReport.fromJson(body['report']); });
      } else {
        setState(() { _report = null; });
      }
    } catch (e) {
      setState(() { _error = e.toString(); });
    } finally {
      setState(() { _loading = false; });
    }
  }

  Future<void> _generateReport() async {
    // 3 free reports, then the paywall (the server keeps the count).
    if (!await FreeGenerations.checkAndGate(context, FreeGenerations.weeklyReport)) return;
    if (!mounted) return;
    setState(() { _generating = true; _error = null; });
    try {
      final tok = await _token();
      final res = await http.post(
        Uri.parse(APIResource.WEEKLY_REPORT_GENERATE),
        headers: {'Authorization': 'Bearer $tok'},
      );
      if (FreeGenerations.isLimitResponse(res)) {
        if (mounted) await FreeGenerations.showPaywall(context);
        return;
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && body['success'] == true) {
        FreeGenerations.markUsed(FreeGenerations.weeklyReport);
        setState(() { _report = _WeeklyReport.fromJson(body['report']); });
      } else {
        setState(() { _error = body['message'] ?? 'Failed to generate report'; });
      }
    } catch (e) {
      setState(() { _error = e.toString(); });
    } finally {
      setState(() { _generating = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _ink, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Weekly Report',
          style: TextStyle(color: _ink, fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          // How many free reports are left (the PRO lock when none), also before the first one.
          const Center(child: FreeTriesBadge(feature: FreeGenerations.weeklyReport)),
          if (_report != null && !_generating) ...[
            TextButton(
              onPressed: _generateReport,
              child: const Text('Regenerate', style: TextStyle(color: _green, fontWeight: FontWeight.w600)),
            ),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _green))
          : _report == null
              ? _EmptyState(generating: _generating, onGenerate: _generateReport, error: _error)
              : _ReportView(report: _report!, generating: _generating),
    );
  }
}

// ─── Empty state ──────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final bool generating;
  final VoidCallback onGenerate;
  final String? error;

  const _EmptyState({required this.generating, required this.onGenerate, this.error});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80, height: 80,
              decoration: BoxDecoration(
                color: _green.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.bar_chart_rounded, color: _green, size: 40),
            ),
            const SizedBox(height: 20),
            const Text(
              'Your Weekly Report',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _ink),
            ),
            const SizedBox(height: 10),
            const Text(
              'Get a personalized AI analysis of your nutrition this week — calories, macros, patterns, and tips for next week.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: _muted, height: 1.5),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error!, style: const TextStyle(color: Colors.red, fontSize: 13), textAlign: TextAlign.center),
            ],
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: generating ? null : onGenerate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: _white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                child: generating
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: _white, strokeWidth: 2.5))
                    : const Text('Generate My Report', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Full report view ─────────────────────────────────────────────────────────
class _ReportView extends StatelessWidget {
  final _WeeklyReport report;
  final bool generating;

  const _ReportView({required this.report, required this.generating});

  String _fmt(String date) {
    if (date.length < 10) return date;
    final parts = date.split('-');
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    final m = int.tryParse(parts[1]) ?? 1;
    return '${parts[2]} ${months[m - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            _HeaderCard(report: report, fmt: _fmt),
            const SizedBox(height: 14),
            const _SectionTitle(title: 'Daily Calories'),
            const SizedBox(height: 8),
            _CalorieChart(daily: report.dailyData),
            const SizedBox(height: 14),
            const _SectionTitle(title: 'Weekly Macros'),
            const SizedBox(height: 8),
            _MacroRow(report: report),
            const SizedBox(height: 14),
            if (report.topFoods.isNotEmpty) ...[
              const _SectionTitle(title: 'Top Foods This Week'),
              const SizedBox(height: 8),
              _TopFoodsCard(foods: report.topFoods),
              const SizedBox(height: 14),
            ],
            const _SectionTitle(title: 'AI Analysis'),
            const SizedBox(height: 8),
            _AnalysisCard(text: report.aiAnalysis),
            const SizedBox(height: 14),
            if (report.recommendations.isNotEmpty) ...[
              const _SectionTitle(title: 'Tips for Next Week'),
              const SizedBox(height: 8),
              _RecommendationsCard(tips: report.recommendations),
            ],
          ],
        ),
        if (generating)
          Container(
            color: Colors.black26,
            child: const Center(child: CircularProgressIndicator(color: _green)),
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) => Text(
    title,
    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _ink),
  );
}

// ─── Header card ──────────────────────────────────────────────────────────────
class _HeaderCard extends StatelessWidget {
  final _WeeklyReport report;
  final String Function(String) fmt;

  const _HeaderCard({required this.report, required this.fmt});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF004D2C), Color(0xFF00834A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.auto_awesome_rounded, color: _white, size: 18),
            const SizedBox(width: 6),
            const Text('AI Weekly Report', style: TextStyle(color: _white, fontWeight: FontWeight.w600, fontSize: 13)),
          ]),
          const SizedBox(height: 6),
          Text(
            '${fmt(report.weekStart)} – ${fmt(report.weekEnd)}',
            style: const TextStyle(color: _white, fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          Row(children: [
            _StatBadge(label: 'Avg/day', value: '${report.avgCalories} kcal'),
            const SizedBox(width: 10),
            _StatBadge(label: 'Days logged', value: '${report.daysLogged}/7'),
          ]),
        ],
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  final String label;
  final String value;
  const _StatBadge({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      const SizedBox(height: 2),
      Text(value, style: const TextStyle(color: _white, fontSize: 15, fontWeight: FontWeight.w700)),
    ]),
  );
}

// ─── Calorie bar chart ────────────────────────────────────────────────────────
class _CalorieChart extends StatelessWidget {
  final List<_DayData> daily;
  const _CalorieChart({required this.daily});

  @override
  Widget build(BuildContext context) {
    final maxCal = daily.isEmpty ? 2000.0
        : daily.map((d) => d.calories).reduce((a, b) => a > b ? a : b);
    final chartMax = maxCal < 100 ? 2000.0 : (maxCal * 1.3).ceilToDouble();

    return Container(
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16)),
      padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
      height: 180,
      child: BarChart(
        BarChartData(
          maxY: chartMax,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, _, rod, __) {
                final d = daily[group.x];
                return BarTooltipItem(
                  d.logged ? '${rod.toY.round()} kcal' : 'Not logged',
                  const TextStyle(color: _white, fontSize: 11, fontWeight: FontWeight.w600),
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (val, _) {
                  final idx = val.toInt();
                  if (idx < 0 || idx >= daily.length) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(daily[idx].dayName, style: const TextStyle(fontSize: 10, color: _muted)),
                  );
                },
              ),
            ),
          ),
          gridData: FlGridData(
            show: true,
            horizontalInterval: chartMax / 4,
            getDrawingHorizontalLine: (_) => const FlLine(color: Color(0xFFEEEEEE), strokeWidth: 1),
            drawVerticalLine: false,
          ),
          borderData: FlBorderData(show: false),
          barGroups: List.generate(daily.length, (i) {
            final d = daily[i];
            return BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: d.calories,
                color: d.logged ? _green : const Color(0xFFE0E0E0),
                width: 22,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
              ),
            ]);
          }),
        ),
      ),
    );
  }
}

// ─── Macro row ────────────────────────────────────────────────────────────────
class _MacroRow extends StatelessWidget {
  final _WeeklyReport report;
  const _MacroRow({required this.report});

  @override
  Widget build(BuildContext context) => Row(children: [
    _MacroTile(label: 'Protein', value: '${report.totalProtein}g', color: const Color(0xFF3B82F6)),
    const SizedBox(width: 8),
    _MacroTile(label: 'Carbs',   value: '${report.totalCarbs}g',   color: _amber),
    const SizedBox(width: 8),
    _MacroTile(label: 'Fat',     value: '${report.totalFat}g',     color: const Color(0xFFEC4899)),
  ]);
}

class _MacroTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MacroTile({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(children: [
        Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 18)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
      ]),
    ),
  );
}

// ─── Top foods ────────────────────────────────────────────────────────────────
class _TopFoodsCard extends StatelessWidget {
  final List<String> foods;
  const _TopFoodsCard({required this.foods});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16)),
    padding: const EdgeInsets.all(16),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: foods.map((f) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: _green.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _green.withValues(alpha: 0.2)),
        ),
        child: Text(f, style: const TextStyle(color: _green, fontWeight: FontWeight.w600, fontSize: 13)),
      )).toList(),
    ),
  );
}

// ─── AI Analysis card ─────────────────────────────────────────────────────────
class _AnalysisCard extends StatelessWidget {
  final String text;
  const _AnalysisCard({required this.text});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFEEEEEE)),
    ),
    padding: const EdgeInsets.all(16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: _green.withValues(alpha: 0.1), shape: BoxShape.circle),
          child: const Icon(Icons.auto_awesome_rounded, color: _green, size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text.isNotEmpty ? text : 'No analysis available.',
            style: const TextStyle(color: _ink, fontSize: 14, height: 1.6),
          ),
        ),
      ],
    ),
  );
}

// ─── Recommendations card ─────────────────────────────────────────────────────
class _RecommendationsCard extends StatelessWidget {
  final List<String> tips;
  const _RecommendationsCard({required this.tips});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(16)),
    padding: const EdgeInsets.all(16),
    child: Column(
      children: List.generate(tips.length, (i) => Padding(
        padding: EdgeInsets.only(bottom: i < tips.length - 1 ? 12 : 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 26, height: 26,
              decoration: const BoxDecoration(color: _green, shape: BoxShape.circle),
              child: Center(
                child: Text('${i + 1}', style: const TextStyle(color: _white, fontWeight: FontWeight.w700, fontSize: 12)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(tips[i], style: const TextStyle(color: _ink, fontSize: 14, height: 1.5))),
          ],
        ),
      )),
    ),
  );
}
