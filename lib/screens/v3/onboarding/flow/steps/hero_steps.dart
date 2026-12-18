import 'dart:math' as math;

import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/animated_speech_bubble.dart';
import 'package:calorai/screens/v3/onboarding/flow/mascot_reveal_widget.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_decor.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_info_widgets.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_transition.dart';
import 'package:flutter/material.dart';

const TextStyle _heroTitle = TextStyle(
  fontSize: 30,
  height: 1.15,
  fontWeight: FontWeight.w900,
  color: v3Ink,
);

/// Screen 1: big heading rises word by word over floating food shapes.
class IntroStep extends OnboardingStep {
  const IntroStep();

  @override
  String get id => 'intro';

  @override
  StepKind get kind => StepKind.hero;

  @override
  String ctaLabel(OnboardingState s, OnboardingStepContext ctx) => "Let's go!";

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) {
    const words = ["Let's", 'meet', 'your', 'nutrition', 'buddy!'];
    return FloatingFoodIcons(
      child: FillScroll(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                for (var i = 0; i < words.length; i++)
                  StaggerFadeIn(
                    active: true,
                    index: i,
                    baseDelay: const Duration(milliseconds: 150),
                    step: const Duration(milliseconds: 90),
                    child: Text(words[i],
                        textAlign: TextAlign.center, style: _heroTitle),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF6F0),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Snap meals. Track calories. Build habits.',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700, color: v3Green),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Screen 2: the basket reveal. "Open" starts it; the CTA becomes "Continue"
/// once the mascot has popped out.
class RevealStep extends OnboardingStep {
  const RevealStep();

  static const String _open = 'revealOpen';
  static const String _done = 'revealDone';

  @override
  String get id => 'reveal';

  @override
  bool get isHero => true;

  @override
  StepKind get kind => StepKind.hero;

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) =>
      !ctx.flag(_open) || ctx.flag(_done);

  @override
  String ctaLabel(OnboardingState s, OnboardingStepContext ctx) =>
      ctx.flag(_open) ? 'Continue' : 'Open';

  @override
  bool onPrimary(OnboardingStepContext ctx) {
    if (!ctx.flag(_open)) {
      ctx.setFlag(_open);
      return false;
    }
    return true;
  }

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) {
    // Heading and stage are separate regions; the stage scales to what is left.
    return Column(
      children: [
        const SizedBox(height: 12),
        const Text('Your buddy is hiding in here!',
            textAlign: TextAlign.center, style: _heroTitle),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => Center(
              child: MascotRevealWidget(
                open: ctx.flag(_open),
                size: math.min(box.maxWidth, box.maxHeight),
                onRevealed: () => ctx.setFlag(_done),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Screen 3: the mascot pops in and introduces itself (typed).
class MeetStep extends OnboardingStep {
  const MeetStep();

  @override
  String get id => 'meet';

  @override
  bool get isHero => true;

  @override
  List<KaloClip> get clips => const [KaloClip.talking, KaloClip.scanning, KaloClip.idle];

  @override
  StepKind get kind => StepKind.hero;

  String _text(OnboardingState s) =>
      "Hi! I'm ${s.companionDisplay}, your personal nutrition buddy. "
      "I'll help you scan meals and stay on track.";

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) =>
      ctx.isTyped(_text(s));

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) {
    final text = _text(ctx.state);
    final typed = ctx.isTyped(text);
    return FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Talks while the text types, then scans (the camera) once it is done.
          KaloLottie(
            clip: typed ? KaloClip.scanning : KaloClip.talking,
            width: math.min(MediaQuery.sizeOf(context).width * 0.62, 300),
          ),
          const SizedBox(height: 20),
          TypewriterText(
            text: text,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 18,
                height: 1.4,
                fontWeight: FontWeight.w700,
                color: v3Ink),
            onDone: ctx.markTyped,
          ),
        ],
      ),
    );
  }
}

/// Screen 6: the mascot reacts to the user's name. The bubble types, then the
/// mascot hops and hearts float around it.
class ReactionStep extends OnboardingStep {
  const ReactionStep();

  @override
  String get id => 'reaction';

  @override
  bool get isHero => true;

  @override
  List<KaloClip> get clips => const [KaloClip.happy];

  @override
  StepKind get kind => StepKind.hero;

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) {
    final text = '${ctx.state.greetingName}! My new favourite human!';
    return FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSpeechBubble(
            text: text,
            onDone: (t) {
              ctx.markTyped(t);
              ctx.react();
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 300,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const HeartsSparkles(count: 8),
                KaloLottie(clip: KaloClip.happy, width: 240),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 11: reminders intro. A notification card slides in as a preview.
/// No permission is requested here.
class RemindersIntroStep extends OnboardingStep {
  const RemindersIntroStep();

  @override
  String get id => 'reminders_intro';

  @override
  bool get isHero => true;

  @override
  List<KaloClip> get clips => const [KaloClip.waving];

  @override
  StepKind get kind => StepKind.hero;

  @override
  int? get section => 1;

  @override
  String ctaLabel(OnboardingState s, OnboardingStepContext ctx) => 'Set up reminders';

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) {
    return FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('Gentle reminders help habits stick',
              textAlign: TextAlign.center, style: _heroTitle),
          const SizedBox(height: 16),
          Stack(
            alignment: Alignment.center,
            children: [
              const BlobBackground(height: 280),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SlideDownCard(
                    child: Container(
                      width: 260,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: v3White,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [v3CardShadow],
                      ),
                      child: Text(
                        'Time for lunch! Snap your meal with ${ctx.state.companionDisplay}',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700, color: v3Ink),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  KaloLottie(clip: KaloClip.waving, width: 200),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextButton(
            // Skip means no reminders: it does not open the reminder question.
            onPressed: () {
              ctx.update((st) => st.copyWith(reminderPref: 'later'));
              ctx.controller.skipTo('meals_per_day');
            },
            child: const Text('Skip',
                style: TextStyle(fontWeight: FontWeight.w800, color: v3Muted)),
          ),
        ],
      ),
    );
  }
}
