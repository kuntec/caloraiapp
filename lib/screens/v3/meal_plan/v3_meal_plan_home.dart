import 'package:calorai/services/free_generations.dart';
import 'package:calorai/screens/v3/widgets/free_tries_badge.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/widgets/kalo_moment.dart';
import 'package:calorai/screens/meal_plan/models/meal_plan_model.dart';
import 'package:calorai/screens/v3/meal_plan/v3_nutrition_profile.dart';
import 'package:calorai/screens/meal_plan/services/meal_plan_service.dart';
import 'package:calorai/screens/v3/meal_plan/v3_meal_plan_generated.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── V3 color tokens ───────────────────────────────────────────────────────────
const _green = Color(0xFF00834A);
const _ink = Color(0xFF101116);
const _muted = Color(0xFF62708E);
const _bg = Color(0xFFF6F8F3);
const _white = Color(0xFFFFFFFF);
const _border = Color(0xFFDDE3D5);

class V3MealPlanHome extends StatefulWidget {
  const V3MealPlanHome({super.key});

  @override
  State<V3MealPlanHome> createState() => _V3MealPlanHomeState();
}

class _V3MealPlanHomeState extends State<V3MealPlanHome> {
  final _service = MealPlanService();
  int _selectedDays = 1;
  List<MealPlanModel> _plans = [];
  bool _loading = true;
  String _userId = '';

  static const _durations = [
    {'label': '1 Day', 'days': 1},
    {'label': '3 Days', 'days': 3},
    {'label': '7 Days', 'days': 7},
  ];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _userId = prefs.getString('id') ?? '';
    await _fetchPlans();
  }

  Future<void> _fetchPlans() async {
    if (_userId.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    try {
      final plans = await _service.getMealPlans(_userId);
      if (mounted)
        setState(() {
          _plans = plans;
          _loading = false;
        });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openGenerate() async {
    // ── 3 free plans, then the paywall (the server keeps the count) ────────
    if (!await FreeGenerations.checkAndGate(context, FreeGenerations.mealPlan)) return;
    if (!mounted) return;
    // ───────────────────────────────────────────────────────────────────────
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => V3NutritionProfile(
          userId: _userId,
          selectedDays: _selectedDays,
        ),
      ),
    ).then((_) => _fetchPlans());
  }

  void _openPlan(MealPlanModel plan) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => V3MealPlanGenerated(plan: plan)),
    );
  }

  String _durationLabel(MealPlanModel p) {
    if (p.durationType == '3day') return '3-Day Plan';
    if (p.durationType == '7day') return '7-Day Plan';
    return '1-Day Plan';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: RefreshIndicator(
        color: _green,
        onRefresh: _fetchPlans,
        child: CustomScrollView(
          slivers: [
            // ── Hero app bar ─────────────────────────────────────────────
            SliverAppBar(
              expandedHeight: 220,
              pinned: true,
              backgroundColor: _bg,
              surfaceTintColor: Colors.transparent,
              foregroundColor: _white,
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=800&q=80',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          Container(color: const Color(0xFF004D2C)),
                    ),
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x44000000), Color(0xDD001F12)],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 24,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(AppLocalizations.of(context).aiMealPlan,
                              style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  color: _white,
                                  height: 1.1)),
                          SizedBox(height: 4),
                          Text(
                              AppLocalizations.of(context)
                                  .personalizedNutrition,
                              style: TextStyle(
                                  fontSize: 14, color: Color(0xCCFFFFFF))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Generate card ────────────────────────────────────
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: _white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x0F0F172A),
                              blurRadius: 12,
                              offset: Offset(0, 3))
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE6F4EE),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(AppLocalizations.of(context).newPlan,
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _green,
                                    letterSpacing: 0.6)),
                          ),
                          const SizedBox(height: 12),
                          Text(AppLocalizations.of(context).generateAPlan,
                              style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: _ink)),
                          const SizedBox(height: 4),
                          const Text(
                              'Choose duration and we\'ll build a plan around your diet, goals and preferences.',
                              style: TextStyle(fontSize: 13, color: _muted)),
                          const SizedBox(height: 16),

                          // Duration selector
                          Text(AppLocalizations.of(context).planDuration,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _muted)),
                          const SizedBox(height: 10),
                          Row(
                            children: _durations.map((opt) {
                              final days = opt['days'] as int;
                              final label = opt['label'] as String;
                              final sel = _selectedDays == days;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _selectedDays = days),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 150),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 18, vertical: 9),
                                    decoration: BoxDecoration(
                                      color: sel ? _green : _bg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                          color: sel ? _green : _border),
                                    ),
                                    child: Text(label,
                                        style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: sel ? _white : _muted)),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 18),

                          FreeTriesOverlay(
                            feature: FreeGenerations.mealPlan,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 12),
                            child: SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _green,
                                  foregroundColor: _white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14)),
                                  elevation: 0,
                                ),
                                onPressed: _openGenerate,
                                icon: const Icon(Icons.auto_awesome_rounded,
                                    size: 18),
                                label: Text(
                                    AppLocalizations.of(context).generatePlan,
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // ── Past plans header ─────────────────────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(AppLocalizations.of(context).pastPlans,
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: _ink)),
                        Text('${_plans.length} total',
                            style:
                                const TextStyle(fontSize: 13, color: _muted)),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),

            // ── Past plans list ───────────────────────────────────────────
            if (_loading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child:
                      Center(child: CircularProgressIndicator(color: _green)),
                ),
              )
            else if (_plans.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  child: Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: _white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _border),
                    ),
                    child: KaloMoment(
                      card: false,
                      vertical: true,
                      size: 96,
                      clip: KaloClip.thinking,
                      title: AppLocalizations.of(context).noPlansYet,
                      message: AppLocalizations.of(context).generateFirstPlan,
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => _PlanCard(
                      plan: _plans[i],
                      index: i,
                      durationLabel: _durationLabel(_plans[i]),
                      onTap: () => _openPlan(_plans[i]),
                    ),
                    childCount: _plans.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Past plan card ────────────────────────────────────────────────────────────
class _PlanCard extends StatelessWidget {
  final MealPlanModel plan;
  final int index;
  final String durationLabel;
  final VoidCallback onTap;

  const _PlanCard({
    required this.plan,
    required this.index,
    required this.durationLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
                color: Color(0x0A0F172A), blurRadius: 10, offset: Offset(0, 2))
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFE6F4EE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.restaurant_menu_rounded,
                  color: _green, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$durationLabel — Plan ${index + 1}',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _ink)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, children: [
                    _MacroChip(
                        label: '${plan.totalCalories.round()} kcal',
                        color: const Color(0xFFE6F4EE),
                        textColor: _green),
                    _MacroChip(
                        label: 'P ${plan.totalProtein.round()}g',
                        color: const Color(0xFFEEF2FF),
                        textColor: const Color(0xFF3B5BDB)),
                    _MacroChip(
                        label: 'C ${plan.totalCarbs.round()}g',
                        color: const Color(0xFFFFF3E0),
                        textColor: const Color(0xFFE65100)),
                  ]),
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

class _MacroChip extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;
  const _MacroChip(
      {required this.label, required this.color, required this.textColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: textColor)),
    );
  }
}
