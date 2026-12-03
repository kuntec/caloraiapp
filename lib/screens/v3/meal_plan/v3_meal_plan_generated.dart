import 'package:calorai/screens/meal_plan/models/meal_plan_model.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';

// ── V3 color tokens ───────────────────────────────────────────────────────────
const _green  = Color(0xFF00834A);
const _ink    = Color(0xFF101116);
const _muted  = Color(0xFF62708E);
const _bg     = Color(0xFFF6F8F3);
const _white  = Color(0xFFFFFFFF);
const _fill   = Color(0xFFECEFE8);
const _border = Color(0xFFDDE3D5);

// ── Meal type config ──────────────────────────────────────────────────────────
const _mealMeta = {
  'breakfast': {'icon': Icons.wb_sunny_rounded,  'color': Color(0xFFFF9900), 'label': 'Breakfast'},
  'lunch':     {'icon': Icons.lunch_dining,       'color': Color(0xFF00834A), 'label': 'Lunch'},
  'dinner':    {'icon': Icons.nights_stay_rounded,'color': Color(0xFF3B5BDB), 'label': 'Dinner'},
  'snack':     {'icon': Icons.cookie_rounded,     'color': Color(0xFFE65100), 'label': 'Snack'},
};

class V3MealPlanGenerated extends StatefulWidget {
  final MealPlanModel plan;
  const V3MealPlanGenerated({super.key, required this.plan});

  @override
  State<V3MealPlanGenerated> createState() => _V3MealPlanGeneratedState();
}

class _V3MealPlanGeneratedState extends State<V3MealPlanGenerated>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedDay = 0;

  @override
  void initState() {
    super.initState();
    final dayCount = widget.plan.isMultiDay ? widget.plan.days.length : 1;
    _tabController = TabController(length: dayCount, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() => _selectedDay = _tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<MealItem> get _currentMeals {
    if (!widget.plan.isMultiDay) return widget.plan.meals;
    if (_selectedDay < widget.plan.days.length) {
      return widget.plan.days[_selectedDay].meals;
    }
    return [];
  }

  // Per-day macro totals (from actual meals in that day)
  _Macros get _currentMacros {
    final meals = _currentMeals;
    return _Macros(
      cal:  meals.fold(0.0, (s, m) => s + m.calories),
      prot: meals.fold(0.0, (s, m) => s + m.protein),
      carb: meals.fold(0.0, (s, m) => s + m.carbs),
      fat:  meals.fold(0.0, (s, m) => s + m.fats),
    );
  }

  // Group meals by type preserving order: breakfast, lunch, dinner, snack
  Map<String, List<MealItem>> get _groupedMeals {
    final order = ['breakfast', 'lunch', 'dinner', 'snack'];
    final Map<String, List<MealItem>> groups = {};
    for (final key in order) {
      final items = _currentMeals.where((m) => m.type.toLowerCase() == key).toList();
      if (items.isNotEmpty) groups[key] = items;
    }
    // any other type
    for (final m in _currentMeals) {
      final t = m.type.toLowerCase();
      if (!order.contains(t)) {
        groups.putIfAbsent(t, () => []).add(m);
      }
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final dayCount = plan.isMultiDay ? plan.days.length : 1;

    return Scaffold(
      backgroundColor: _bg,
      body: NestedScrollView(
        headerSliverBuilder: (ctx, innerBoxScrolled) => [
          SliverAppBar(
            pinned: true,
            backgroundColor: _white,
            surfaceTintColor: Colors.transparent,
            foregroundColor: _ink,
            elevation: 0,
            title: Text(AppLocalizations.of(context).mealPlan,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800,
                    color: _ink)),
            bottom: dayCount > 1
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(44),
                    child: _DayTabBar(
                      controller: _tabController,
                      count: dayCount,
                    ),
                  )
                : null,
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: List.generate(dayCount, (dayIdx) {
            return _DayView(
              plan: plan,
              dayIndex: dayIdx,
              macros: _currentMacros,
              groupedMeals: _groupedMeals,
              targetCalories: plan.targetCalories,
            );
          }),
        ),
      ),
    );
  }
}

// ── Day tab bar ───────────────────────────────────────────────────────────────
class _DayTabBar extends StatelessWidget {
  final TabController controller;
  final int count;
  const _DayTabBar({required this.controller, required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      color: _white,
      child: TabBar(
        controller: controller,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        indicator: BoxDecoration(
          color: _green,
          borderRadius: BorderRadius.circular(8),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorPadding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
        labelColor: _white,
        unselectedLabelColor: _muted,
        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        dividerColor: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        tabs: List.generate(count, (i) => Tab(text: 'Day ${i + 1}')),
      ),
    );
  }
}

// ── Per-day scrollable view ───────────────────────────────────────────────────
class _DayView extends StatelessWidget {
  final MealPlanModel plan;
  final int dayIndex;
  final _Macros macros;
  final Map<String, List<MealItem>> groupedMeals;
  final double targetCalories;

  const _DayView({
    required this.plan,
    required this.dayIndex,
    required this.macros,
    required this.groupedMeals,
    required this.targetCalories,
  });

  List<MealItem> get _meals {
    if (!plan.isMultiDay) return plan.meals;
    if (dayIndex < plan.days.length) return plan.days[dayIndex].meals;
    return [];
  }

  _Macros get _dayMacros {
    final m = _meals;
    return _Macros(
      cal:  m.fold(0.0, (s, x) => s + x.calories),
      prot: m.fold(0.0, (s, x) => s + x.protein),
      carb: m.fold(0.0, (s, x) => s + x.carbs),
      fat:  m.fold(0.0, (s, x) => s + x.fats),
    );
  }

  Map<String, List<MealItem>> get _groupedMeals {
    final order = ['breakfast', 'lunch', 'dinner', 'snack'];
    final Map<String, List<MealItem>> groups = {};
    for (final key in order) {
      final items = _meals.where((m) => m.type.toLowerCase() == key).toList();
      if (items.isNotEmpty) groups[key] = items;
    }
    for (final m in _meals) {
      final t = m.type.toLowerCase();
      if (!order.contains(t)) {
        groups.putIfAbsent(t, () => []).add(m);
      }
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final dm = _dayMacros;
    final gm = _groupedMeals;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        // ── Macro summary card ────────────────────────────────────────────
        _MacroSummaryCard(macros: dm, targetCalories: targetCalories),
        const SizedBox(height: 20),

        // ── Meal sections ─────────────────────────────────────────────────
        ...gm.entries.map((entry) => _MealSection(
              type: entry.key,
              items: entry.value,
            )),
      ],
    );
  }
}

// ── Macro summary card ────────────────────────────────────────────────────────
class _MacroSummaryCard extends StatelessWidget {
  final _Macros macros;
  final double targetCalories;
  const _MacroSummaryCard(
      {required this.macros, required this.targetCalories});

  @override
  Widget build(BuildContext context) {
    final pct = targetCalories > 0
        ? (macros.cal / targetCalories).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x0A0F172A),
              blurRadius: 10, offset: Offset(0, 2))
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Ring
              SizedBox(
                width: 72, height: 72,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 72, height: 72,
                      child: CircularProgressIndicator(
                        value: pct,
                        strokeWidth: 7,
                        backgroundColor: _fill,
                        valueColor: const AlwaysStoppedAnimation(_green),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${macros.cal.round()}',
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w900,
                                color: _ink)),
                        const Text('kcal',
                            style: TextStyle(
                                fontSize: 10, fontWeight: FontWeight.w500,
                                color: _muted)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),

              // P / C / F chips
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (targetCalories > 0)
                      Text('${(pct * 100).round()}% of ${targetCalories.round()} kcal target',
                          style: const TextStyle(
                              fontSize: 11, color: _muted,
                              fontWeight: FontWeight.w500)),
                    const SizedBox(height: 10),
                    Row(children: [
                      _MacroBar(label: 'Protein',  value: macros.prot, color: const Color(0xFF3B5BDB)),
                      const SizedBox(width: 10),
                      _MacroBar(label: 'Carbs',    value: macros.carb, color: const Color(0xFFFF9900)),
                      const SizedBox(width: 10),
                      _MacroBar(label: 'Fats',     value: macros.fat,  color: const Color(0xFFE65100)),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _MacroBar(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${value.round()}g',
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: color)),
        Text(label,
            style: const TextStyle(fontSize: 10, color: _muted,
                fontWeight: FontWeight.w500)),
      ],
    );
  }
}

// ── Meal section ──────────────────────────────────────────────────────────────
class _MealSection extends StatelessWidget {
  final String type;
  final List<MealItem> items;
  const _MealSection({required this.type, required this.items});

  @override
  Widget build(BuildContext context) {
    final meta = _mealMeta[type.toLowerCase()] ??
        {'icon': Icons.restaurant_rounded, 'color': _green, 'label': type};
    final icon  = meta['icon']  as IconData;
    final color = meta['color'] as Color;
    final label = meta['label'] as String;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 10),
            Text(label,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: _ink)),
            const SizedBox(width: 8),
            Text('${items.length} item${items.length > 1 ? 's' : ''}',
                style: const TextStyle(fontSize: 12, color: _muted)),
          ]),
        ),

        // Food cards
        ...items.map((item) => _FoodCard(item: item, accentColor: color)),
        const SizedBox(height: 20),
      ],
    );
  }
}

// ── Food item card ────────────────────────────────────────────────────────────
class _FoodCard extends StatefulWidget {
  final MealItem item;
  final Color accentColor;
  const _FoodCard({required this.item, required this.accentColor});

  @override
  State<_FoodCard> createState() => _FoodCardState();
}

class _FoodCardState extends State<_FoodCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700,
                            color: _ink)),
                    if (item.servingSize.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(item.servingSize,
                          style: const TextStyle(
                              fontSize: 12, color: _muted)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: widget.accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('${item.calories.round()} kcal',
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700,
                        color: widget.accentColor)),
              ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: _expanded ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(Icons.keyboard_arrow_down_rounded,
                    color: _muted, size: 20),
              ),
            ]),

            // ── Macro row ─────────────────────────────────────────────────
            const SizedBox(height: 8),
            Row(children: [
              _MiniMacro(
                  label: 'P', value: item.protein,
                  color: const Color(0xFF3B5BDB)),
              const SizedBox(width: 12),
              _MiniMacro(
                  label: 'C', value: item.carbs,
                  color: const Color(0xFFFF9900)),
              const SizedBox(width: 12),
              _MiniMacro(
                  label: 'F', value: item.fats,
                  color: const Color(0xFFE65100)),
            ]),

            // ── Expanded details ──────────────────────────────────────────
            AnimatedCrossFade(
              firstChild: const SizedBox.shrink(),
              secondChild: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.ingredients.isNotEmpty) ...[
                      const Divider(color: _border, height: 1),
                      const SizedBox(height: 10),
                      Text(AppLocalizations.of(context).ingredients,
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700,
                              color: _muted)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6, runSpacing: 6,
                        children: item.ingredients
                            .map((ing) => Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _fill,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(ing,
                                      style: const TextStyle(
                                          fontSize: 11, color: _ink)),
                                ))
                            .toList(),
                      ),
                    ],
                    if (item.notes.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(AppLocalizations.of(context).notes,
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700,
                              color: _muted)),
                      const SizedBox(height: 4),
                      Text(item.notes,
                          style: const TextStyle(
                              fontSize: 12, color: _ink, height: 1.4)),
                    ],
                  ],
                ),
              ),
              crossFadeState: _expanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 200),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniMacro extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _MiniMacro(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 16, height: 16,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Center(
            child: Text(label,
                style: TextStyle(
                    fontSize: 9, fontWeight: FontWeight.w900,
                    color: color))),
      ),
      const SizedBox(width: 4),
      Text('${value.round()}g',
          style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600, color: _muted)),
    ]);
  }
}

// ── Data class ────────────────────────────────────────────────────────────────
class _Macros {
  final double cal;
  final double prot;
  final double carb;
  final double fat;
  const _Macros({
    required this.cal,
    required this.prot,
    required this.carb,
    required this.fat,
  });
}
