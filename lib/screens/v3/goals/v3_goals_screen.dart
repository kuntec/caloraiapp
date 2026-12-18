import 'package:calorai/models/daily_status_model.dart';
import 'package:calorai/screens/v3/widgets/kalo_toast.dart';
import 'package:calorai/services/streak_celebration.dart';
import 'package:calorai/services/streak_service.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── V3 color tokens ───────────────────────────────────────────────────────────
const _green = Color(0xFF00834A);
const _ink = Color(0xFF101116);
const _muted = Color(0xFF62708E);
const _bg = Color(0xFFF6F8F3);
const _white = Color(0xFFFFFFFF);
const _fill = Color(0xFFECEFE8);
const _border = Color(0xFFDDE3D5);

// ── Badge definitions (kept from original) ────────────────────────────────────
class _BadgeDef {
  final String name;
  final int days;
  final IconData icon;
  final Color unlockColor;
  const _BadgeDef({
    required this.name,
    required this.days,
    required this.icon,
    required this.unlockColor,
  });
}

const _badges = [
  _BadgeDef(
      name: 'EMBER',
      days: 3,
      icon: Icons.local_fire_department,
      unlockColor: Color(0xFFFF6B35)),
  _BadgeDef(
      name: 'SPARTAN',
      days: 7,
      icon: Icons.shield_rounded,
      unlockColor: Color(0xFF5C6BC0)),
  _BadgeDef(
      name: 'TITAN',
      days: 15,
      icon: Icons.fitness_center_rounded,
      unlockColor: Color(0xFF00897B)),
  _BadgeDef(
      name: 'GLADIATOR',
      days: 30,
      icon: Icons.military_tech_rounded,
      unlockColor: Color(0xFFF9A825)),
  _BadgeDef(
      name: 'OLYMPIAN',
      days: 90,
      icon: Icons.emoji_events_rounded,
      unlockColor: Color(0xFF7B1FA2)),
  _BadgeDef(
      name: 'IMMORTAL',
      days: 180,
      icon: Icons.auto_awesome_rounded,
      unlockColor: Color(0xFF37474F)),
];

// ── Predefined challenges ─────────────────────────────────────────────────────
class _ChallengeDef {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  const _ChallengeDef({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}

List<_ChallengeDef> _buildChallenges(BuildContext context) => [
  _ChallengeDef(
    title: AppLocalizations.of(context).sevenDayLogStreak,
    subtitle: AppLocalizations.of(context).logFoodEveryDay,
    icon: Icons.restaurant_menu_rounded,
    color: Color(0xFF00834A),
  ),
  _ChallengeDef(
    title: AppLocalizations.of(context).hydrationHero,
    subtitle: AppLocalizations.of(context).hitWaterGoal,
    icon: Icons.water_drop_rounded,
    color: Color(0xFF0288D1),
  ),
  _ChallengeDef(
    title: AppLocalizations.of(context).moveIt,
    subtitle: AppLocalizations.of(context).completeExerciseLogs,
    icon: Icons.directions_run_rounded,
    color: Color(0xFF7B1FA2),
  ),
];

// ── Screen ────────────────────────────────────────────────────────────────────
class V3GoalsScreen extends StatefulWidget {
  const V3GoalsScreen({super.key});

  @override
  State<V3GoalsScreen> createState() => _V3GoalsScreenState();
}

class _V3GoalsScreenState extends State<V3GoalsScreen> {
  int _streak = 0;
  DailyStatus? _status;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      if (token.isEmpty) {
        setState(() => _loading = false);
        return;
      }
      final res = await StreakService.getSummary(token);
      final data = res['data'];
      setState(() {
        _streak = data['streaks']?['daily_healthy']?['current'] ?? 0;
        _status = DailyStatus.fromJson(data['today'] ?? {});
        _loading = false;
      });
      _celebrateStreak();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Kalo congratulates a streak that grew since the user last saw it.
  Future<void> _celebrateStreak() async {
    try {
      final c = await takeStreakCelebration(_streak);
      if (c == null || !mounted) return;
      showKaloToast(context,
          message: c.message, clip: c.clip, confetti: c.milestone);
    } catch (_) {}
  }

  String _streakMotivation() {
    if (_streak == 0) return AppLocalizations.of(context).startYourStreak;
    if (_streak < 3) return 'Keep going! You\'re doing great.';
    if (_streak < 7) return 'On fire! Don\'t break the chain.';
    if (_streak < 30) return AppLocalizations.of(context).incredibleConsistency;
    return 'Legendary! You\'re unstoppable.';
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
        automaticallyImplyLeading: false,
        title: Text(
          AppLocalizations.of(context).challenges,
          style:
              TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _ink),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _green))
          : RefreshIndicator(
              color: _green,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  // ── Streak card ──────────────────────────────────────
                  _StreakCard(streak: _streak, motivation: _streakMotivation()),
                  const SizedBox(height: 20),

                  // ── Today's progress ─────────────────────────────────
                  _SectionHeader(
                      title: AppLocalizations.of(context).todaysProgress),
                  const SizedBox(height: 10),
                  _TodayCard(status: _status),
                  const SizedBox(height: 24),

                  // ── Active challenges ────────────────────────────────
                  _SectionHeader(
                    title: AppLocalizations.of(context).activeChallenges,
                    subtitle: AppLocalizations.of(context).completeDailyGoals,
                  ),
                  const SizedBox(height: 10),
                  ..._buildChallenges(context).map((c) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ChallengeCard(
                          challenge: c,
                          streak: _streak,
                        ),
                      )),
                  const SizedBox(height: 14),

                  // ── Badges ────────────────────────────────────────────
                  _SectionHeader(
                    title: AppLocalizations.of(context).yourBadges,
                    subtitle: AppLocalizations.of(context).earnBadges,
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 0.85,
                    children: _badges
                        .map(
                            (b) => _BadgeCard(badge: b, currentStreak: _streak))
                        .toList(),
                  ),
                  const SizedBox(height: 20),

                  // ── Motivational footer ───────────────────────────────
                  _MotivationBanner(),
                ],
              ),
            ),
    );
  }
}

// ── Streak hero card ──────────────────────────────────────────────────────────
class _StreakCard extends StatelessWidget {
  final int streak;
  final String motivation;
  const _StreakCard({required this.streak, required this.motivation});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFD9B5)),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFFFEDD5),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.local_fire_department,
                color: Color(0xFFFF6B35), size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$streak Day${streak == 1 ? '' : 's'} Streak',
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                      height: 1.1),
                ),
                const SizedBox(height: 3),
                Text(
                  motivation,
                  style: const TextStyle(
                      fontSize: 13, color: _green, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: _muted, size: 22),
        ],
      ),
    );
  }
}

// ── Today's progress card ─────────────────────────────────────────────────────
class _TodayCard extends StatelessWidget {
  final DailyStatus? status;
  const _TodayCard({required this.status});

  @override
  Widget build(BuildContext context) {
    final s = status;
    return Container(
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0A0F172A), blurRadius: 10, offset: Offset(0, 2))
        ],
      ),
      child: Column(
        children: [
          _ProgressRow(
            icon: Icons.restaurant_menu_rounded,
            iconColor: _green,
            label: AppLocalizations.of(context).foodLogged,
            done: s?.hasFoodLog ?? false,
            showCheck: true,
          ),
          _Divider(),
          _ProgressRow(
            icon: Icons.directions_run_rounded,
            iconColor: const Color(0xFF7B1FA2),
            label: AppLocalizations.of(context).exerciseCompleted,
            done: s?.hasExerciseLog ?? false,
            showCheck: true,
          ),
          _Divider(),
          _ProgressRow(
            icon: Icons.water_drop_rounded,
            iconColor: const Color(0xFF0288D1),
            label: AppLocalizations.of(context).waterGoal,
            done: s?.waterGoalMet ?? false,
            showCheck: false,
          ),
          _Divider(),
          _ProgressRow(
            icon: Icons.directions_walk_rounded,
            iconColor: const Color(0xFFFF9800),
            label: AppLocalizations.of(context).stepsGoal,
            done: s?.stepsGoalMet ?? false,
            showCheck: false,
            isLast: true,
          ),
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final bool done;
  final bool showCheck;
  final bool isLast;

  const _ProgressRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.done,
    required this.showCheck,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, isLast ? 10 : 10, 16, isLast ? 14 : 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _ink)),
                if (!showCheck) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: done ? 1.0 : 0.0,
                      minHeight: 6,
                      backgroundColor: _fill,
                      color: _green,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (showCheck)
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: done ? _green : _fill,
                shape: BoxShape.circle,
              ),
              child: Icon(
                done ? Icons.check_rounded : Icons.remove_rounded,
                color: done ? _white : _muted,
                size: 16,
              ),
            )
          else
            Text(
              done
                  ? AppLocalizations.of(context).done
                  : AppLocalizations.of(context).pending,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: done ? _green : _muted,
              ),
            ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Divider(
      height: 1, indent: 16, endIndent: 16, color: Color(0xFFEEF0EB));
}

// ── Challenge card ────────────────────────────────────────────────────────────
class _ChallengeCard extends StatelessWidget {
  final _ChallengeDef challenge;
  final int streak;
  const _ChallengeCard({required this.challenge, required this.streak});

  @override
  Widget build(BuildContext context) {
    // Simple progress: clamp streak to challenge's target (derived from days logic)
    // For display purposes, show streak progress capped at 7
    final target = 7;
    final progress = (streak / target).clamp(0.0, 1.0);

    return Container(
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
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: challenge.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(challenge.icon, color: challenge.color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(challenge.title,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _ink)),
                const SizedBox(height: 2),
                Text(challenge.subtitle,
                    style: const TextStyle(fontSize: 12, color: _muted)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: _fill,
                    color: challenge.color,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${streak >= target ? target : streak}/$target',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: streak >= target ? _green : _muted,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Badge card ────────────────────────────────────────────────────────────────
class _BadgeCard extends StatelessWidget {
  final _BadgeDef badge;
  final int currentStreak;
  const _BadgeCard({required this.badge, required this.currentStreak});

  @override
  Widget build(BuildContext context) {
    final unlocked = currentStreak >= badge.days;
    final daysLabel = badge.days >= 30
        ? '${badge.days >= 180 ? '6 MONTHS' : badge.days >= 90 ? '3 MONTHS' : '${badge.days} DAYS'}'
        : '${badge.days} DAYS';
    final daysNeeded = badge.days - currentStreak;

    return Container(
      decoration: BoxDecoration(
        color: unlocked
            ? badge.unlockColor.withValues(alpha: 0.12)
            : const Color(0xFFF0F2EE),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: unlocked ? badge.unlockColor.withValues(alpha: 0.3) : _border,
        ),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: unlocked
                        ? badge.unlockColor.withValues(alpha: 0.15)
                        : const Color(0xFFE0E3DD),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    badge.icon,
                    color: unlocked ? badge.unlockColor : _muted,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  badge.name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: unlocked ? badge.unlockColor : _muted,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  unlocked ? daysLabel : '$daysNeeded more',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: unlocked
                        ? badge.unlockColor.withValues(alpha: 0.8)
                        : _muted,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 7,
            right: 7,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: unlocked
                    ? badge.unlockColor.withValues(alpha: 0.15)
                    : const Color(0xFFE0E3DD),
                shape: BoxShape.circle,
              ),
              child: Icon(
                unlocked ? Icons.check_rounded : Icons.lock_rounded,
                color: unlocked ? badge.unlockColor : _muted,
                size: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Motivational banner ───────────────────────────────────────────────────────
class _MotivationBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E8),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.emoji_events_rounded,
                color: Color(0xFFFF6B35), size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).keepYourStreak,
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800, color: _ink),
                ),
                SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context).completeGoalsUnlock,
                  style: TextStyle(fontSize: 12, color: _muted, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  const _SectionHeader({required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.w800, color: _ink)),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(subtitle!, style: const TextStyle(fontSize: 13, color: _muted)),
        ],
      ],
    );
  }
}
