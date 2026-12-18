import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/animated_option_card.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_decor.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_transition.dart';
import 'package:calorai/screens/v3/onboarding/flow/steps/info_steps.dart';
import 'package:flutter/material.dart';

/// One answer choice. [emoji] or [icon] is shown in the tile.
class ChoiceOption {
  const ChoiceOption(
    this.id,
    this.label, {
    this.icon,
    this.emoji,
    this.subtitle,
  });

  final String id;
  final String label;
  final IconData? icon;
  final String? emoji;
  final String? subtitle;
}

/// Chat-question step with a list (or 2-column grid) of answers. Single or
/// multi select. Multi steps may be skippable: the CTA reads Skip until one
/// answer is picked, then Continue.
/// Activity answer -> Kalo's base pose on the activity screen.
KaloClip _activityClip(OnboardingState s) {
  switch (s.activity) {
    case 'sedentary':
      return KaloClip.sleeping;
    case 'active':
    case 'very-active':
      return KaloClip.workout;
    default:
      return KaloClip.walking;
  }
}

class ChoiceChatStep extends ChatStep {
  const ChoiceChatStep({
    required this.id,
    required this.question,
    required this.options,
    required this.selectedOf,
    required this.writeSelection,
    this.section,
    this.avatarBaseClip = KaloClip.idle,
    this.avatarFor,
    this.extraClips = const [],
    this.multi = false,
    this.minSelection = 1,
    this.skippable = false,
    this.grid = false,
    this.gridCardHeight = 84,
    this.footer,
    this.companion = false,
    this.reactions = const {},
  });

  @override
  final String id;
  final String question;
  final List<ChoiceOption> options;

  /// Currently selected option ids.
  final Set<String> Function(OnboardingState s) selectedOf;

  /// Writes the selection back into the state.
  final OnboardingState Function(OnboardingState s, Set<String> selection)
      writeSelection;

  @override
  final int? section;
  /// Avatar base clip (idle unless the step says otherwise).
  final KaloClip avatarBaseClip;

  /// Optional: the base clip depends on the answer (activity step).
  final KaloClip Function(OnboardingState s)? avatarFor;

  /// Clips the step can show beyond the base, reactions and talking.
  final List<KaloClip> extraClips;
  final bool multi;
  final int minSelection;
  final bool skippable;
  final bool grid;
  final double gridCardHeight;

  /// Optional extra controls below the options (for example Skip / What is it?).
  final Widget Function(BuildContext context, OnboardingStepContext ctx)? footer;

  /// Whether the screen-edge companion may appear on this step.
  final bool companion;

  /// A short line the companion says after a single-select answer (option id
  /// to text). Empty: the question stays.
  final Map<String, String> reactions;

  @override
  List<String> get reserveTexts => [question, ...reactions.values];

  @override
  int get bubbleMinLines => reactions.isEmpty ? 1 : 2;

  @override
  bool get supportsCompanion => companion;

  @override
  bool get topAlignedAnswers => companion;

  @override
  KaloClip avatarBase(OnboardingState s) => avatarFor?.call(s) ?? avatarBaseClip;

  @override
  List<KaloClip> get clips => {
        avatarBaseClip,
        ...extraClips,
        KaloClip.idle,
        KaloClip.talking,
        KaloClip.happy,
      }.toList();

  @override
  String bubble(OnboardingState s) {
    if (reactions.isEmpty || multi) return question;
    final picked = selectedOf(s);
    return picked.isEmpty ? question : (reactions[picked.first] ?? question);
  }

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) {
    // With reactions the bubble retypes after a pick; only the question has to
    // have typed (so the pick counts at once, as without reactions).
    final typed = reactions.isEmpty
        ? bubbleTyped(ctx)
        : ctx.flag(OnboardingStepContext.questionTypedFlag);
    if (!typed) return false;
    if (skippable) return true;
    return selectedOf(s).length >= minSelection;
  }

  @override
  String ctaLabel(OnboardingState s, OnboardingStepContext ctx) {
    if (skippable && selectedOf(s).isEmpty) return 'Skip';
    return 'Continue';
  }

  void _tap(OnboardingStepContext ctx, String optionId) {
    final current = selectedOf(ctx.state);
    final Set<String> next;
    if (multi) {
      next = {...current};
      if (!next.remove(optionId)) next.add(optionId);
    } else {
      next = {optionId};
    }
    ctx.update((s) => writeSelection(s, next));
    ctx.react();
  }

  @override
  Widget buildAnswers(BuildContext context, OnboardingStepContext ctx, bool ready) {
    final selected = selectedOf(ctx.state);
    final footerWidget = footer?.call(context, ctx);

    final answers = grid
        ? AnimatedOptionGrid(
            options: [
              for (final o in options)
                OptionSpec(id: o.id, label: o.label, emoji: o.emoji, icon: o.icon),
            ],
            selected: selected,
            ready: ready,
            multi: multi,
            cardHeight: gridCardHeight,
            onTap: (id) => _tap(ctx, id),
          )
        : Column(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                StaggerFadeIn(
                  active: ready,
                  index: i,
                  child: AnimatedOptionCard(
                    key: ValueKey('choice-$id-${options[i].id}'),
                    label: options[i].label,
                    icon: options[i].icon,
                    emoji: options[i].emoji,
                    subtitle: options[i].subtitle,
                    multi: multi,
                    selected: selected.contains(options[i].id),
                    onTap: () => _tap(ctx, options[i].id),
                  ),
                ),
              ],
            ],
          );

    return FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          answers,
          if (footerWidget != null) ...[const SizedBox(height: 12), footerWidget],
        ],
      ),
    );
  }

  static Set<String> _single(String v) => v.isEmpty ? <String>{} : {v};

  /// Screen 23: gender. No default: the CTA stays disabled until chosen.
  factory ChoiceChatStep.gender() => ChoiceChatStep(
        id: 'gender',
        companion: true,
        question: "What's your gender?",
        section: 2,
        options: const [
          ChoiceOption('male', 'Male'),
          ChoiceOption('female', 'Female'),
          ChoiceOption('other', 'Other'),
        ],
        selectedOf: (s) => _single(s.gender),
        writeSelection: (s, sel) => s.copyWith(gender: sel.isEmpty ? '' : sel.first),
      );

  /// Screen 26: activity level, Running avatar, emoji tiles with subtitles.
  /// Ids and copy match the profile setup screen.
  factory ChoiceChatStep.activity() => ChoiceChatStep(
        id: 'activity',
        question: 'How active are you most weeks?',
        reactions: {
          'sedentary': 'Okay! Small steps add up. We will start easy.',
          'light': 'A nice base. A few walks make a big difference.',
          'moderate': 'Solid routine! I will fuel it properly.',
          'active': 'Impressive! You will need good fuel for that.',
          'very-active': 'Athlete mode! I will plan for serious energy.',
        },
        section: 2,
        avatarBaseClip: KaloClip.walking,
        avatarFor: _activityClip,
        extraClips: const [KaloClip.walking, KaloClip.sleeping, KaloClip.workout],
        options: const [
          ChoiceOption('sedentary', 'Mostly sitting',
              emoji: '🛋️', subtitle: 'Desk job, little exercise'),
          ChoiceOption('light', 'Lightly active',
              emoji: '🚶', subtitle: 'Exercise 1–3 days a week'),
          ChoiceOption('moderate', 'Moderately active',
              emoji: '🚴', subtitle: 'Exercise 3–5 days a week'),
          ChoiceOption('active', 'Very active',
              emoji: '🏃', subtitle: 'Hard exercise 6–7 days a week'),
          ChoiceOption('very-active', 'Athlete',
              emoji: '🏋️', subtitle: 'Intense daily training or physical job'),
        ],
        selectedOf: (s) => _single(s.activity),
        writeSelection: (s, sel) => s.copyWith(activity: sel.isEmpty ? '' : sel.first),
      );

  /// Screen 10: tracking history.
  factory ChoiceChatStep.triedTracking() => ChoiceChatStep(
        id: 'tried_tracking',
        companion: true,
        question: 'Have you tracked calories before?',
        reactions: {
          'yes': 'You already know the drill. I will make it faster.',
          'a_little': 'A little is a great start. I will keep it simple.',
          'no': 'No problem! You will be surprised how easy it is.',
        },
        section: 0,
        options: const [
          ChoiceOption('yes', 'Yes, I have'),
          ChoiceOption('a_little', 'A little'),
          ChoiceOption('no', 'Not yet'),
        ],
        selectedOf: (s) => _single(s.triedTracking),
        writeSelection: (s, sel) =>
            s.copyWith(triedTracking: sel.isEmpty ? '' : sel.first),
      );

  /// Screen 12: reminder preference. No notification permission is requested.
  factory ChoiceChatStep.reminderPrefs() => ChoiceChatStep(
        id: 'reminder_prefs',
        companion: true,
        question: 'When should I remind you?',
        section: 1,
        options: const [
          ChoiceOption('morning', 'In the morning'),
          ChoiceOption('meals', 'Before all meals'),
          ChoiceOption('personalized', 'Personalized reminders'),
          ChoiceOption('later', 'Set up later'),
        ],
        selectedOf: (s) => _single(s.reminderPref),
        writeSelection: (s, sel) =>
            s.copyWith(reminderPref: sel.isEmpty ? '' : sel.first),
      );

  /// Screen 13: meals per day, number tiles in a 2-column grid.
  factory ChoiceChatStep.mealsPerDay() => ChoiceChatStep(
        id: 'meals_per_day',
        companion: true,
        question: 'How many meals do you eat per day?',
        reactions: {
          '2': 'Two bigger meals can work well. I will plan around it.',
          '3': 'Classic. Three meals keeps the day easy to plan.',
          '4': 'Four meals: small and steady energy. Nice.',
          '5': 'Lots of small meals. I will help you balance them.',
        },
        section: 1,
        avatarBaseClip: KaloClip.eating,
        grid: true,
        gridCardHeight: 84,
        options: const [
          ChoiceOption('2', '2 meals'),
          ChoiceOption('3', '3 meals'),
          ChoiceOption('4', '4 meals'),
          ChoiceOption('5', '5+ meals'),
        ],
        selectedOf: (s) => s.mealsPerDay == 0 ? <String>{} : {'${s.mealsPerDay}'},
        writeSelection: (s, sel) =>
            s.copyWith(mealsPerDay: sel.isEmpty ? 0 : int.parse(sel.first)),
      );

  /// Screen 15: fasting awareness. Skip records 'skip' and moves on. The info
  /// sheet is neutral and never recommends fasting.
  factory ChoiceChatStep.fasting() => ChoiceChatStep(
        id: 'fasting',
        companion: true,
        question: 'Do you know about intermittent fasting?',
        reactions: {
          'yes': 'Great, then your eating window will make sense.',
          'no': 'No worries, it is just choosing when you eat.',
        },
        section: 1,
        avatarBaseClip: KaloClip.thinking,
        options: const [
          ChoiceOption('yes', 'Yes'),
          ChoiceOption('no', 'No'),
        ],
        selectedOf: (s) => _single(s.knowsFasting == 'skip' ? '' : s.knowsFasting),
        writeSelection: (s, sel) =>
            s.copyWith(knowsFasting: sel.isEmpty ? '' : sel.first),
        footer: (context, ctx) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () => showFastingInfoSheet(context),
              child: const Text('What is it?',
                  style: TextStyle(fontWeight: FontWeight.w800, color: v3Green)),
            ),
            TextButton(
              onPressed: () {
                ctx.update((s) => s.copyWith(knowsFasting: 'skip'));
                ctx.controller.next();
              },
              child: const Text('Skip',
                  style: TextStyle(fontWeight: FontWeight.w800, color: v3Muted)),
            ),
          ],
        ),
      );

  /// Screen 16: eating places (multi select, at least one).
  factory ChoiceChatStep.eatingPlaces() => ChoiceChatStep(
        id: 'eating_places',
        companion: true,
        question: 'How do you usually get your meals?',
        section: 1,
        avatarBaseClip: KaloClip.eating,
        multi: true,
        minSelection: 1,
        options: const [
          ChoiceOption('cook_home', 'Cook at home'),
          ChoiceOption('eat_out', 'Eat out'),
          ChoiceOption('delivery', 'Order delivery'),
        ],
        selectedOf: (s) => s.eatingPlaces,
        writeSelection: (s, sel) => s.copyWith(eatingPlaces: sel),
      );

  /// Screen 17: diet type (single, list with emoji tiles).
  factory ChoiceChatStep.diet() => ChoiceChatStep(
        id: 'diet',
        question: 'Do you follow a particular diet?',
        reactions: {
          'balanced': 'Balanced is a great base. Everything in moderation.',
          'halal': 'Noted. I will keep your meal ideas halal.',
          'vegetarian': 'Lovely. Plenty of good plant protein ahead.',
          'vegan': 'Plant-powered! I will watch your protein and B12.',
          'paleo': 'Got it: whole foods, lean protein.',
          'ketogenic': 'Keto: I will keep a close eye on your carbs.',
          'high_protein': 'High protein: great for fullness and muscle.',
          'low_carb': 'Low carb it is. I will track carbs for you.',
        },
        section: 1,
        avatarBaseClip: KaloClip.eating,
        options: const [
          ChoiceOption('balanced', 'Balanced', emoji: '🥗'),
          ChoiceOption('halal', 'Halal', emoji: '🥙'),
          ChoiceOption('vegetarian', 'Vegetarian', emoji: '🥕'),
          ChoiceOption('vegan', 'Vegan', emoji: '🌱'),
          ChoiceOption('paleo', 'Paleo', emoji: '🥩'),
          ChoiceOption('ketogenic', 'Ketogenic', emoji: '🥑'),
          ChoiceOption('high_protein', 'High protein', emoji: '🍗'),
          ChoiceOption('low_carb', 'Low carb', emoji: '🥦'),
        ],
        selectedOf: (s) => _single(s.dietType),
        writeSelection: (s, sel) => s.copyWith(dietType: sel.isEmpty ? '' : sel.first),
      );

  /// Screen 19: water habit.
  factory ChoiceChatStep.hydration() => ChoiceChatStep(
        id: 'hydration',
        companion: true,
        question: 'Do you think you drink enough water?',
        reactions: {
          'yes': 'Awesome! I will help you keep that habit.',
          'no': 'Most people do not. I will nudge you gently.',
          'not_sure': 'No problem. Tracking it will show you.',
        },
        section: 1,
        avatarBaseClip: KaloClip.drinking,
        options: const [
          ChoiceOption('yes', 'Yes'),
          ChoiceOption('no', 'No'),
          ChoiceOption('not_sure', 'Not sure'),
        ],
        selectedOf: (s) => _single(s.waterHabit),
        writeSelection: (s, sel) => s.copyWith(waterHabit: sel.isEmpty ? '' : sel.first),
      );

  /// Screen 21: habits to improve (multi, skippable).
  factory ChoiceChatStep.challenges() => ChoiceChatStep(
        id: 'challenges',
        question: "Any habits you'd like to improve?",
        section: 1,
        multi: true,
        skippable: true,
        options: const [
          ChoiceOption('nutrition', 'Learn more about nutrition'),
          ChoiceOption('gut', 'Improve gut health'),
          ChoiceOption('energy', 'Boost daily energy'),
          ChoiceOption('relationship', 'Build a healthy relationship with food'),
          ChoiceOption('self', 'Feel better about myself'),
          ChoiceOption('wellbeing', 'Improve overall wellbeing'),
          ChoiceOption('stress', 'Reduce stress'),
          ChoiceOption('sleep', 'Sleep better'),
        ],
        selectedOf: (s) => s.challenges,
        writeSelection: (s, sel) => s.copyWith(challenges: sel),
      );
}
