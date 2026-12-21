import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_decor.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_info_widgets.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:flutter/material.dart';

const TextStyle _infoTitle = TextStyle(
  fontSize: 26,
  height: 1.2,
  fontWeight: FontWeight.w900,
  color: v3Ink,
);

/// Screen 9: progress reassurance with a self-drawing chart. No numbers, no
/// claims.
class ProgressInfoStep extends OnboardingStep {
  const ProgressInfoStep();

  @override
  String get id => 'progress_info';

  @override
  StepKind get kind => StepKind.info;

  @override
  int? get section => 0;

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) {
    return FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Steady progress beats quick fixes',
            textAlign: TextAlign.center,
            style: _infoTitle,
          ),
          const SizedBox(height: 28),
          const TiltInCard(child: ProgressIllustrationCard()),
          const SizedBox(height: 28),
          const GreenInfoPill(
            text: "Small daily habits add up. I'll help you keep them.",
          ),
        ],
      ),
    );
  }
}

/// Screen 20: general guidance with a required acknowledgement. The CTA stays
/// disabled until the checkbox is ticked. Full text is in a bottom sheet.
class HealthGuidanceStep extends OnboardingStep {
  const HealthGuidanceStep();

  @override
  String get id => 'health_guidance';

  @override
  bool get isHero => true;

  @override
  StepKind get kind => StepKind.info;

  @override
  int? get section => 1;

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) => s.disclaimerAck;

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) {
    final s = ctx.state;
    return FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const KaloLottie(clip: KaloClip.talking, width: 140),
          const SizedBox(height: 12),
          const Text('AI guidance, with care',
              textAlign: TextAlign.center, style: _infoTitle),
          const SizedBox(height: 16),
          Text(
            "${s.companionDisplay} gives general nutrition guidance. "
            "It doesn't replace advice from a doctor or dietitian.",
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, height: 1.4, color: v3Ink),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => showHealthDetailsSheet(context),
            child: const Text(
              'Read details',
              style: TextStyle(fontWeight: FontWeight.w800, color: v3Green),
            ),
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            value: s.disclaimerAck,
            activeColor: v3Green,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'I understand',
              style: TextStyle(fontWeight: FontWeight.w800, color: v3Ink),
            ),
            onChanged: (v) => ctx.update((st) => st.copyWith(disclaimerAck: v ?? false)),
          ),
        ],
      ),
    );
  }
}

/// Plain-language sections of the full disclaimer. Neutral; no claims.
const List<(String, String)> healthDisclaimerSections = [
  (
    'What this is',
    'CalorAI gives general nutrition information and tracking tools. It is not '
        'medical advice and cannot diagnose, treat or prevent any condition.',
  ),
  (
    'Talk to a professional',
    'Speak with a doctor or registered dietitian before you change how you eat, '
        'especially if you are pregnant, have a medical condition, or take medication.',
  ),
  (
    'Estimates can be wrong',
    'Calorie and nutrition values from photos or food databases are estimates. '
        'Use your own judgement and check labels.',
  ),
  (
    'Your choices',
    'You decide what to eat. Nothing in the app is a requirement.',
  ),
];

/// Full disclaimer in a scrollable bottom sheet with real headings.
Future<void> showHealthDetailsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: v3White,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.8;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'About AI guidance',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: v3Ink),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (title, body) in healthDisclaimerSections) ...[
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: v3Ink,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(body,
                              style: const TextStyle(fontSize: 15, height: 1.4, color: v3Muted)),
                          const SizedBox(height: 14),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Close',
                      style: TextStyle(fontWeight: FontWeight.w800, color: v3Green)),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Neutral explanation of intermittent fasting. Does not recommend it.
Future<void> showFastingInfoSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: v3White,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'What is intermittent fasting?',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: v3Ink),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Intermittent fasting is an eating pattern that alternates set periods '
              'of eating with set periods of not eating. There are several ways to do it.\n\n'
              'It is not right for everyone, so talk to a professional first. '
              'CalorAI does not recommend or set up fasting for you.',
              style: TextStyle(fontSize: 15, height: 1.4, color: v3Ink),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: const Text('Close',
                  style: TextStyle(fontWeight: FontWeight.w800, color: v3Green)),
            ),
          ],
        ),
      ),
    ),
  );
}
