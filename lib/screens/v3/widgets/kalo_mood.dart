import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';

/// What the companion shows and says about today so far.
class KaloMood {
  const KaloMood(this.clip, this.message);

  final KaloClip clip;
  final String message;
}

/// Picks Kalo's clip and one line from today's calories and water. Pure.
KaloMood kaloMoodFor({
  required int consumed,
  required int goal,
  required int water,
  required int waterGoal,
}) {
  final waterDone = waterGoal > 0 && water >= waterGoal;
  if (goal <= 0 || consumed <= 0) {
    return KaloMood(
      waterDone ? KaloClip.drinking : KaloClip.waving,
      waterDone
          ? 'Water goal done! Nothing logged yet: what is for breakfast?'
          : 'Nothing logged yet today. Start with a meal and I will keep count.',
    );
  }
  final ratio = consumed / goal;
  if (ratio > 1.1) {
    return const KaloMood(KaloClip.thinking,
        'A bit over today. A lighter dinner and a walk balance it out.');
  }
  if (ratio >= 0.85) {
    return KaloMood(
      waterDone ? KaloClip.dancing : KaloClip.happy,
      waterDone
          ? 'Right on target and well hydrated. Perfect day!'
          : 'Almost at your goal. Nicely done!',
    );
  }
  if (waterDone) {
    return const KaloMood(KaloClip.drinking, 'Water goal done! Keep logging your meals.');
  }
  final left = goal - consumed;
  return KaloMood(KaloClip.happy, "You're on track: $left kcal left today.");
}
