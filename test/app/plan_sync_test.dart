import 'package:calorai/models/UserRegisterData.dart';
import 'package:calorai/screens/v3/onboarding/flow/plan_sync.dart';
import 'package:flutter_test/flutter_test.dart';

DailyTargets _t(num kcal, num p, num c, num f) =>
    DailyTargets(targetCalories: kcal, targetProteinG: p, targetCarbsG: c, targetFatsG: f);

void main() {
  test('the server default is recognised', () {
    expect(hasServerDefaultTargets(_t(2000, 100, 250, 70)), isTrue);
    expect(hasServerDefaultTargets(_t(1500, 120, 150, 50)), isFalse);
    expect(hasServerDefaultTargets(_t(2000, 126, 239, 60)), isFalse, reason: 'worked out, only equal by chance');
    expect(hasServerDefaultTargets(null), isFalse);
  });

  test('the plan is pushed only when the server kept its default and the plan differs', () {
    expect(shouldPushPlanTargets(_t(2000, 100, 250, 70), 1500), isTrue);
    expect(shouldPushPlanTargets(_t(1500, 120, 150, 50), 1500), isFalse, reason: 'server already worked it out');
    expect(shouldPushPlanTargets(_t(2000, 100, 250, 70), 2000), isFalse, reason: 'same number already');
    expect(shouldPushPlanTargets(_t(2000, 100, 250, 70), null), isFalse);
    expect(shouldPushPlanTargets(null, 1500), isFalse);
  });
}
