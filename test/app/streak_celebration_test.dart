import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/services/streak_celebration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('celebrationFor', () {
    test('nothing when the streak did not grow or is zero', () {
      expect(celebrationFor(seen: 5, current: 5), isNull);
      expect(celebrationFor(seen: 5, current: 2), isNull);
      expect(celebrationFor(seen: 0, current: 0), isNull);
    });
    test('first day, ordinary day and milestone', () {
      expect(celebrationFor(seen: 0, current: 1)!.message, contains('Streak started'));
      expect(celebrationFor(seen: 3, current: 4)!.message, contains('4 days in a row'));
      final m = celebrationFor(seen: 6, current: 7)!;
      expect(m.message, contains('7-day streak'));
      expect(m.clip, KaloClip.dancing);
    });
  });

  group('takeStreakCelebration', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('celebrates once, then stays quiet until it grows again', () async {
      expect((await takeStreakCelebration(3))!.message, contains('3-day'));
      expect(await takeStreakCelebration(3), isNull, reason: 'already shown');
      expect((await takeStreakCelebration(4))!.message, contains('4 days'));
    });

    test('a broken streak is remembered silently, the next one counts', () async {
      await takeStreakCelebration(5);
      expect(await takeStreakCelebration(0), isNull);
      expect((await takeStreakCelebration(1))!.message, contains('Streak started'));
    });
  });
}
