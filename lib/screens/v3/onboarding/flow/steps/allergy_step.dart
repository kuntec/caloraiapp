import 'package:calorai/screens/v3/onboarding/flow/onboarding_decor.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_transition.dart';
import 'package:calorai/screens/v3/onboarding/allergy_sheet.dart';
import 'package:calorai/screens/v3/onboarding/option_chip.dart';
import 'package:flutter/material.dart';

/// Preset allergy labels (same list as the profile setup screen).
const List<String> allergyPresets = [
  'Lactose', 'Shellfish', 'Honey', 'Peanut', 'Fish', 'Wheat', 'Seafood',
  'Gluten', 'Dairy', 'Eggs', 'Nuts', 'Soy', 'Seeds', 'Citrus fruits',
];

/// Screen 18: allergies as chips, with a custom "+" sheet. The CTA reads
/// "I eat everything" until at least one is picked, then "Continue".
class AllergiesStep extends ChatStep {
  const AllergiesStep();

  @override
  String get id => 'allergies';

  @override
  bool get supportsCompanion => true;

  @override
  bool get topAlignedAnswers => true;

  @override
  int? get section => 1;

  @override
  String bubble(OnboardingState s) => 'Any foods you need to avoid?';

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) => bubbleTyped(ctx);

  @override
  String ctaLabel(OnboardingState s, OnboardingStepContext ctx) =>
      s.allergies.isEmpty ? 'I eat everything' : 'Continue';

  @override
  Widget buildAnswers(BuildContext context, OnboardingStepContext ctx, bool ready) {
    final selected = ctx.state.allergies;
    final custom = [
      for (final a in selected)
        if (!allergyPresets.contains(a)) a,
    ];
    final labels = [...allergyPresets, ...custom];

    void toggle(String label) {
      ctx.update((s) {
        final next = {...s.allergies};
        if (!next.remove(label)) next.add(label);
        return s.copyWith(allergies: next);
      });
      ctx.react();
    }

    Future<void> addCustom() async {
      final entry = await showAddAllergySheet(context);
      if (entry == null || entry.isEmpty) return;
      ctx.update((s) => s.copyWith(allergies: {...s.allergies, entry}));
      ctx.react();
    }

    return FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          StaggerFadeIn(
            active: ready,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final label in labels)
                  OptionChip(
                    key: ValueKey('allergy-$label'),
                    label: label,
                    selected: selected.contains(label),
                    onTap: () => toggle(label),
                  ),
                AddChip(onTap: addCustom),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
