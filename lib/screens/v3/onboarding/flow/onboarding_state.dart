/// Answers collected by the onboarding flow. Plain immutable value object.
class OnboardingState {
  const OnboardingState({
    this.companionName = 'Kalo',
    this.userName = '',
    this.coachStyle = '',
    this.goal = '',
    this.triedTracking = '',
    this.reminderPref = '',
    this.mealsPerDay = 0,
    this.eatStart = 480,
    this.eatEnd = 1080,
    this.knowsFasting = '',
    this.eatingPlaces = const {},
    this.dietType = '',
    this.allergies = const {},
    this.waterHabit = '',
    this.disclaimerAck = false,
    this.challenges = const {},
    this.gender = '',
    this.age = 25,
    this.heightCm = 170,
    this.weightKg = 70,
    this.targetWeightKg = 0,
    this.activity = '',
  });

  /// Companion display name (screen 4). Max 14 chars.
  final String companionName;

  /// User's first name / display name (screen 5).
  final String userName;

  /// cheerleader | gentle | straight | mindful (screen 7).
  final String coachStyle;

  /// lose | maintain | gain (screen 8).
  final String goal;

  /// yes | a_little | no (screen 10).
  final String triedTracking;

  /// morning | meals | personalized | later (screen 12).
  final String reminderPref;

  final int mealsPerDay;

  /// Minutes since midnight.
  final int eatStart;
  final int eatEnd;

  /// yes | no | skip (screen 15).
  final String knowsFasting;
  final Set<String> eatingPlaces;
  final String dietType;
  final Set<String> allergies;

  /// yes | no | not_sure (screen 19).
  final String waterHabit;
  final bool disclaimerAck;
  final Set<String> challenges;

  /// male | female | other.
  final String gender;
  final int age;
  final int heightCm;
  final int weightKg;

  /// Goal weight in kg. 0 means not chosen yet: see [effectiveTargetKg].
  final int targetWeightKg;

  /// Existing activity ids.
  final String activity;

  OnboardingState copyWith({
    String? companionName,
    String? userName,
    String? coachStyle,
    String? goal,
    String? triedTracking,
    String? reminderPref,
    int? mealsPerDay,
    int? eatStart,
    int? eatEnd,
    String? knowsFasting,
    Set<String>? eatingPlaces,
    String? dietType,
    Set<String>? allergies,
    String? waterHabit,
    bool? disclaimerAck,
    Set<String>? challenges,
    String? gender,
    int? age,
    int? heightCm,
    int? weightKg,
    int? targetWeightKg,
    String? activity,
  }) {
    return OnboardingState(
      companionName: companionName ?? this.companionName,
      userName: userName ?? this.userName,
      coachStyle: coachStyle ?? this.coachStyle,
      goal: goal ?? this.goal,
      triedTracking: triedTracking ?? this.triedTracking,
      reminderPref: reminderPref ?? this.reminderPref,
      mealsPerDay: mealsPerDay ?? this.mealsPerDay,
      eatStart: eatStart ?? this.eatStart,
      eatEnd: eatEnd ?? this.eatEnd,
      knowsFasting: knowsFasting ?? this.knowsFasting,
      eatingPlaces: eatingPlaces ?? this.eatingPlaces,
      dietType: dietType ?? this.dietType,
      allergies: allergies ?? this.allergies,
      waterHabit: waterHabit ?? this.waterHabit,
      disclaimerAck: disclaimerAck ?? this.disclaimerAck,
      challenges: challenges ?? this.challenges,
      gender: gender ?? this.gender,
      age: age ?? this.age,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      targetWeightKg: targetWeightKg ?? this.targetWeightKg,
      activity: activity ?? this.activity,
    );
  }

  /// The goal weight: the chosen one, else a sensible default for the goal
  /// (5 kg under/over the current weight, or the current weight to maintain).
  int get effectiveTargetKg {
    if (targetWeightKg > 0) return targetWeightKg;
    switch (goal) {
      case 'lose':
        return (weightKg - 5).clamp(30, 200);
      case 'gain':
        return (weightKg + 5).clamp(30, 200);
      default:
        return weightKg;
    }
  }

  /// First word of the user's name, or a neutral fallback.
  String get firstName {
    final t = userName.trim();
    if (t.isEmpty) return 'friend';
    return t.split(RegExp(r'\s+')).first;
  }

  Map<String, dynamic> toJson() => {
        'companionName': companionName,
        'userName': userName,
        'coachStyle': coachStyle,
        'goal': goal,
        'triedTracking': triedTracking,
        'reminderPref': reminderPref,
        'mealsPerDay': mealsPerDay,
        'eatStart': eatStart,
        'eatEnd': eatEnd,
        'knowsFasting': knowsFasting,
        'eatingPlaces': eatingPlaces.toList(),
        'dietType': dietType,
        'allergies': allergies.toList(),
        'waterHabit': waterHabit,
        'disclaimerAck': disclaimerAck,
        'challenges': challenges.toList(),
        'gender': gender,
        'age': age,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'targetWeightKg': targetWeightKg,
        'activity': activity,
      };

  factory OnboardingState.fromJson(Map<String, dynamic> j) {
    const d = OnboardingState();
    Set<String> set(Object? v) =>
        v is List ? v.map((e) => e.toString()).toSet() : <String>{};
    int i(Object? v, int fallback) => v is num ? v.toInt() : fallback;
    String s(Object? v, String fallback) => v is String ? v : fallback;
    return OnboardingState(
      companionName: s(j['companionName'], d.companionName),
      userName: s(j['userName'], d.userName),
      coachStyle: s(j['coachStyle'], d.coachStyle),
      goal: s(j['goal'], d.goal),
      triedTracking: s(j['triedTracking'], d.triedTracking),
      reminderPref: s(j['reminderPref'], d.reminderPref),
      mealsPerDay: i(j['mealsPerDay'], d.mealsPerDay),
      eatStart: i(j['eatStart'], d.eatStart),
      eatEnd: i(j['eatEnd'], d.eatEnd),
      knowsFasting: s(j['knowsFasting'], d.knowsFasting),
      eatingPlaces: set(j['eatingPlaces']),
      dietType: s(j['dietType'], d.dietType),
      allergies: set(j['allergies']),
      waterHabit: s(j['waterHabit'], d.waterHabit),
      disclaimerAck: j['disclaimerAck'] == true,
      challenges: set(j['challenges']),
      gender: s(j['gender'], d.gender),
      age: i(j['age'], d.age),
      heightCm: i(j['heightCm'], d.heightCm),
      weightKg: i(j['weightKg'], d.weightKg),
      targetWeightKg: i(j['targetWeightKg'], d.targetWeightKg),
      activity: s(j['activity'], d.activity),
    );
  }
}

/// Display helpers used by step copy.
extension OnboardingStateText on OnboardingState {
  /// Companion name as shown in copy. Falls back to "Kalo" when blank.
  String get companionDisplay {
    final t = companionName.trim();
    return t.isEmpty ? 'Kalo' : t;
  }

  /// First name capitalised for copy ("Friend" when unknown).
  String get greetingName {
    final f = firstName;
    if (f == 'friend') return 'Friend';
    return f[0].toUpperCase() + f.substring(1);
  }
}
