import 'package:calorai/screens/v3/widgets/free_tries_badge.dart';
import 'package:calorai/services/free_generations.dart';
import 'package:calorai/models/RecentActivityData.dart';
import 'package:calorai/screens/v3/report/v3_weekly_report_screen.dart';
import 'package:calorai/screens/v3/challenges/v3_challenges_screen.dart';
import 'package:calorai/screens/v3/chat/kalo_chat_screen.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/widgets/kalo_moment.dart';
import 'package:calorai/screens/v3/widgets/kalo_mood.dart';
import 'package:calorai/screens/v3/widgets/kalo_name.dart';
import 'package:calorai/screens/v3/widgets/kalo_toast.dart';
import 'package:calorai/screens/v3/v3_all_activities_screen.dart';
import 'package:calorai/screens/v3/v3_weekly_progress_screen.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:calorai/l10n/app_localizations.dart';

import 'state/v3_home_controller.dart';
import 'widgets/activity_cards.dart';
import 'widgets/app_widgets.dart';
import 'widgets/calorie_card.dart';
import 'widgets/dashboard_style.dart';
import 'widgets/date_selector.dart';

class V3HomeScreen extends StatefulWidget {
  const V3HomeScreen({super.key, required this.onNavigate});
  final ValueChanged<String> onNavigate;
  @override
  State<V3HomeScreen> createState() => V3HomeScreenState();
}

class V3HomeScreenState extends State<V3HomeScreen> {
  final _ctrl = V3HomeController();

  /// The day the water-goal toast was last shown for.
  String? _waterToastDay;

  /// Called by V3Shell when the user switches back to the Home tab.
  void refresh() => _ctrl.refresh();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _ctrl,
        builder: (context, _) => RefreshIndicator(
          color: v3Green,
          onRefresh: _ctrl.refresh,
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: v3Ink),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
              children: [
                _header(),
                const SizedBox(height: 9),
                V3DateSelector(
                  today: _ctrl.today,
                  selected: _ctrl.selectedDate,
                  onSelect: _ctrl.selectDate,
                ),
                const SizedBox(height: 10),
                if (_ctrl.isLoading)
                  const Center(
                      child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(color: v3Green),
                  ))
                else ...[
                  V3CalorieCard(
                    consumed: _ctrl.caloriesConsumed,
                    burned: _ctrl.caloriesBurned,
                    goal: _ctrl.calorieGoal,
                  ),
                  const SizedBox(height: 8),
                  _askKaloCard(),
                  const SizedBox(height: 8),
                  V3StepsCard(
                    steps: _ctrl.stepsCount,
                    goal: _ctrl.stepsGoal,
                  ),
                  const SizedBox(height: 8),
                  V3WaterCard(
                    amount: _ctrl.waterMl,
                    goal: _ctrl.waterGoalMl,
                    onChange: _changeWater,
                  ),
                  const SizedBox(height: 10),
                  _mealPlanBanner(),
                  const SizedBox(height: 8),
                  _weeklyReportBanner(),
                  const SizedBox(height: 8),
                  _challengesBanner(),
                  const SizedBox(height: 7),
                  _sectionHeader(
                      AppLocalizations.of(context).weeklyProgress,
                      AppLocalizations.of(context).viewAll,
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => V3WeeklyProgressScreen(
                                  calorieGoal: _ctrl.calorieGoal))),
                      icon: Icons.bar_chart_rounded),
                  const SizedBox(height: 6),
                  V3MiniWeeklyChart(
                    calorieGoal: _ctrl.calorieGoal,
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => V3WeeklyProgressScreen(
                                calorieGoal: _ctrl.calorieGoal))),
                  ),
                  const SizedBox(height: 10),
                  _sectionHeader(
                      AppLocalizations.of(context).recentlyLogged,
                      AppLocalizations.of(context).seeAll,
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => V3AllActivitiesScreen(
                                  date: DateFormat('yyyy-MM-dd')
                                      .format(_ctrl.selectedDate))))),
                  const SizedBox(height: 6),
                  V3Card(
                    child: _ctrl.activities.isEmpty
                        ? KaloMoment(
                            card: false,
                            size: 64,
                            clip: KaloClip.eating,
                            message: AppLocalizations.of(context).noMealsLogged,
                          )
                        : Column(
                            children: _ctrl.activities
                                .take(3)
                                .map(_activityTile)
                                .toList(),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );

  // ── Header ─────────────────────────────────────────────────────────────────
  Widget _header() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Image.asset(
                        'assets/images/logo-new.png',
                        width: 46,
                        height: 46,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          AppLocalizations.of(context).appTitle,
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            color: v3Ink,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    AppLocalizations.of(context).stayOnTrack,
                    style: TextStyle(color: v3Muted, fontSize: 15),
                  ),
                ],
              ),
            ),
            const UpgradeButton(),
            IconButton(
              tooltip: AppLocalizations.of(context).profile,
              onPressed: () => widget.onNavigate('/profile'),
              icon: const CircleAvatar(
                radius: 22,
                backgroundColor: Color(0xFFEAEAEA),
                foregroundColor: v3Navy,
                child: Icon(Icons.person_outline),
              ),
            ),
          ],
        ),
      );

  /// Adds water and celebrates the moment today's goal is reached.
  void _changeWater(int delta) {
    final before = _ctrl.waterMl;
    HapticFeedback.selectionClick();
    _ctrl.changeWater(delta);
    final goal = _ctrl.waterGoalMl;
    final day = DateFormat('yyyy-MM-dd').format(_ctrl.selectedDate);
    final isToday = day == DateFormat('yyyy-MM-dd').format(_ctrl.today);
    // Once per day: going under the goal and back over it stays quiet.
    if (delta > 0 &&
        before < goal &&
        _ctrl.waterMl >= goal &&
        mounted &&
        isToday &&
        _waterToastDay != day) {
      _waterToastDay = day;
      showKaloToast(
        context,
        message: 'Water goal reached! Great job staying hydrated.',
        clip: KaloClip.drinking,
        confetti: true,
      );
    }
  }

  // ── Ask the companion ──────────────────────────────────────────────────────
  Widget _askKaloCard() => ValueListenableBuilder<String>(
        valueListenable: KaloName.notifier,
        builder: (context, name, _) {
          final mood = kaloMoodFor(
            consumed: _ctrl.caloriesConsumed,
            goal: _ctrl.calorieGoal,
            water: _ctrl.waterMl,
            waterGoal: _ctrl.waterGoalMl,
          );
          return GestureDetector(
            key: const ValueKey('ask-kalo'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const KaloChatScreen()),
            ),
            child: KaloMoment(
              clip: mood.clip,
              title: 'Ask $name',
              message: mood.message,
              action: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: v3Green,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Chat with $name',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white),
                ),
              ),
            ),
          );
        },
      );

  // ── Meal plan banner ───────────────────────────────────────────────────────
  Widget _mealPlanBanner() => GestureDetector(
        onTap: () => widget.onNavigate('/meal-plan'),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: SizedBox(
            height: 130,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // ── Background image ───────────────────────────────────
                Image.network(
                  'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?w=800&q=80',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xFF004D2C),
                  ),
                ),

                // ── Dark gradient overlay ──────────────────────────────
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerRight,
                      end: Alignment.centerLeft,
                      colors: [
                        Color(0x00000000),
                        Color(0xCC00341E),
                      ],
                    ),
                  ),
                ),

                // ── Content ───────────────────────────────────────────
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Row(
                    children: [
                      // Text side
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: v3Green,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                AppLocalizations.of(context).aiPowered,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              AppLocalizations.of(context).yourMealPlan,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppLocalizations.of(context)
                                  .personalizedForYourGoals,
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xCCFFFFFF),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // CTA button
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: v3Green,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AppLocalizations.of(context).viewPlan,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(Icons.arrow_forward_rounded,
                                size: 14, color: Colors.white),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  // ── Weekly Report Banner ──────────────────────────────────────────────────
  Widget _weeklyReportBanner() => GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const V3WeeklyReportScreen())),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF004D2C), Color(0xFF006B3D)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.bar_chart_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('AI Weekly Report', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                    SizedBox(height: 2),
                    Text('See your nutrition insights', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: FreeTriesBadge(feature: FreeGenerations.weeklyReport, compact: true),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white70, size: 14),
            ],
          ),
        ),
      );


  // ── Challenges Banner ──────────────────────────────────────────────────────
  Widget _challengesBanner() => GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const V3ChallengesScreen())),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1E3A5F), Color(0xFF1E4976)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Social Challenges', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                    SizedBox(height: 2),
                    Text('Compete with friends on steps, workouts & more', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: FreeTriesBadge(feature: FreeGenerations.challenge, compact: true),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white54, size: 14),
            ],
          ),
        ),
      );

  // ── Section header ─────────────────────────────────────────────────────────
  Widget _sectionHeader(String title, String action, VoidCallback? onAction,
          {IconData? icon}) =>
      Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: v3Orange),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, color: v3Ink)),
          ),
          if (onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(action,
                  style: const TextStyle(
                      color: v3Orange,
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
            ),
        ],
      );

  // ── Activity tile ──────────────────────────────────────────────────────────
  Widget _activityTile(Activities item) {
    final isFood = item.type == 'food';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 44,
              height: 44,
              child: (isFood && (item.imageUrl ?? '').isNotEmpty)
                  ? Image.network(
                      item.imageUrl!,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _activityIcon(isFood),
                    )
                  : _activityIcon(isFood),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title ?? '',
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: v3Ink),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(item.subtitle ?? item.time ?? '',
                    style: const TextStyle(fontSize: 13, color: v3Muted)),
              ],
            ),
          ),
          Text('${item.calories ?? 0} kcal',
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: v3Orange)),
        ],
      ),
    );
  }

  Widget _activityIcon(bool isFood) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isFood ? const Color(0xFFE6F4EE) : const Color(0xFFE8F5E9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          isFood ? Icons.restaurant_menu_rounded : Icons.directions_run_rounded,
          color: v3Green,
          size: 22,
        ),
      );

  void _openAllMeals() => widget.onNavigate('/food');
}
