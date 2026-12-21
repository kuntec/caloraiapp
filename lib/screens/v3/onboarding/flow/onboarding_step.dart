import 'package:calorai/screens/v3/onboarding/flow/chat_page.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_controller.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:flutter/widgets.dart';

/// Layout family of a step. Consecutive [StepKind.chat] steps share one
/// mounted page (avatar + bubble) and only swap their answers in place.
enum StepKind { hero, chat, input, info }

/// One screen of the onboarding flow. Steps are immutable; all answers live in
/// [OnboardingState] and transient UI facts (typed, revealed...) live in the
/// controller flags accessed through [OnboardingStepContext].
abstract class OnboardingStep {
  const OnboardingStep();

  /// Unique, stable id. Used for drafts and tests.
  String get id;

  StepKind get kind;

  /// Whether the screen-edge companion may appear on this step.
  bool get supportsCompanion => false;

  /// Hero screens (a large mascot as the main content). Two heroes in a row
  /// fade through each other; a hero on one side fades out or in.
  bool get isHero => false;

  /// Inputs that must all be touched before a valid answer completes the
  /// companion's thumbs-up. Empty: any valid answer counts.
  Set<String> get requiredInteractions => const {};

  /// Answers sit right under the bubble (top-aligned) instead of centred. Used
  /// on companion steps so the free band below them is as large as possible.
  bool get topAlignedAnswers => false;

  /// Kalo clips this step may show. Used to warm the cache ahead of time.
  List<KaloClip> get clips => const [KaloClip.idle];

  /// Progress section (0..2) or null when the progress bar is hidden.
  int? get section => null;

  /// The last step of the flow; completes the progress bar at 3.0.
  bool get isFinal => false;

  bool get showsProgress => section != null || isFinal;

  /// Whether the primary CTA is enabled.
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) => true;

  String ctaLabel(OnboardingState s, OnboardingStepContext ctx) => 'Continue';

  /// Runs when the CTA is pressed. Return true to advance, false to stay
  /// (for example to open a reveal first).
  bool onPrimary(OnboardingStepContext ctx) => true;

  /// Builds the page body. Chat steps return the shared chat page.
  Widget buildPage(BuildContext context, OnboardingStepContext ctx);
}

/// A chat-question step: avatar + speech bubble on top, answers below.
abstract class ChatStep extends OnboardingStep {
  const ChatStep();

  @override
  StepKind get kind => StepKind.chat;

  /// Bubble text for the current state. Changing it retypes the bubble.
  String bubble(OnboardingState s);

  /// Avatar base clip for this state (shown when the bubble is not typing).
  KaloClip avatarBase(OnboardingState s) => KaloClip.idle;

  /// Played once when the user picks an answer.
  KaloClip get avatarReaction => KaloClip.happy;

  @override
  List<KaloClip> get clips => const [KaloClip.idle, KaloClip.talking, KaloClip.happy];

  /// Answers below the bubble. [ready] turns true once the bubble has typed.
  Widget buildAnswers(
    BuildContext context,
    OnboardingStepContext ctx,
    bool ready,
  );

  /// Every text the bubble can show on this step. Reserved so the bubble
  /// height does not change when the text changes.
  List<String> get reserveTexts => const [];

  /// Minimum bubble height in lines.
  int get bubbleMinLines => 1;

  /// Bubble text the answers are gated on.
  bool bubbleTyped(OnboardingStepContext ctx) =>
      ctx.isTyped(bubble(ctx.state));

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) =>
      ChatPage(step: this, ctx: ctx);
}

/// Gives steps access to state and transient UI facts without exposing the
/// controller's internals.
class OnboardingStepContext {
  OnboardingStepContext(this.controller);

  final OnboardingFlowController controller;

  OnboardingState get state => controller.state;

  void update(OnboardingState Function(OnboardingState s) change) =>
      controller.update(change);

  bool flag(String key) => controller.flag(key);

  void setFlag(String key, [bool value = true]) =>
      controller.setFlag(key, value);

  /// True once the bubble with [text] has finished typing on this step.
  bool isTyped(String text) => controller.flag(typedKey(text));

  void markTyped(String text) => controller.setFlag(typedKey(text));

  static String typedKey(String text) => 'typed:$text';

  /// Set once the first bubble of this step has finished typing. The answers
  /// stay shown while later bubbles (replies) retype.
  static const String questionTypedFlag = 'questionTyped';

  int get reactTick => controller.reactTick;

  void react() => controller.react();

  /// An input was changed by the user (a wheel, for example). Feeds the
  /// step's required interactions.
  void touch(String id) => controller.touch(id);
}
