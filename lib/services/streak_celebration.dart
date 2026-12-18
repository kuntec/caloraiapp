import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Streak lengths (days) that get a bigger celebration.
const List<int> kStreakMilestones = [3, 7, 14, 30, 60, 100, 365];

const String kLastSeenStreak = 'last_seen_streak';

/// What to celebrate when the streak goes from [seen] to [current] days.
class StreakCelebration {
  const StreakCelebration(this.message, this.clip, {this.milestone = false});

  final String message;
  final KaloClip clip;

  /// A big one (3, 7, 14... days): gets confetti.
  final bool milestone;
}

/// Null when there is nothing new: the streak did not grow, or is 0.
StreakCelebration? celebrationFor({required int seen, required int current}) {
  if (current <= 0 || current <= seen) return null;
  if (kStreakMilestones.contains(current)) {
    return StreakCelebration('$current-day streak! That is a real habit now.', KaloClip.dancing,
        milestone: true);
  }
  if (current == 1) {
    return const StreakCelebration('Streak started! Log again tomorrow to keep it.', KaloClip.happy);
  }
  return StreakCelebration('$current days in a row. Keep it going!', KaloClip.happy);
}

/// Compares [current] with the last streak shown to the user, remembers it,
/// and returns what to celebrate (or null). A shorter streak (it broke) is
/// remembered silently so the next one counts as new.
Future<StreakCelebration?> takeStreakCelebration(int current) async {
  final prefs = await SharedPreferences.getInstance();
  final seen = prefs.getInt(kLastSeenStreak) ?? 0;
  if (current != seen) await prefs.setInt(kLastSeenStreak, current);
  return celebrationFor(seen: seen, current: current);
}
