import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/animated_option_card.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_decor.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_transition.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Screen 5: the mascot asks for the user's name.
class UserNameStep extends ChatStep {
  const UserNameStep();

  @override
  String get id => 'user_name';

  @override
  bool get supportsCompanion => true;

  @override
  String bubble(OnboardingState s) =>
      "${s.companionDisplay}! I like it. And what's your name?";

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) =>
      s.userName.trim().isNotEmpty && bubbleTyped(ctx);

  @override
  Widget buildAnswers(
    BuildContext context,
    OnboardingStepContext ctx,
    bool ready,
  ) {
    return FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          StaggerFadeIn(
            active: ready,
            child: _NameField(ctx: ctx, ready: ready),
          ),
        ],
      ),
    );
  }
}

class _NameField extends StatefulWidget {
  const _NameField({required this.ctx, required this.ready});

  final OnboardingStepContext ctx;

  /// True once the bubble has finished typing and the answers are shown.
  final bool ready;

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.ctx.state.userName);
  final FocusNode _focus = FocusNode();

  /// Focus is requested once per entry into the step, so a dismissed keyboard
  /// is not brought back.
  bool _focusRequested = false;

  @override
  void initState() {
    super.initState();
    _requestFocusIfReady();
  }

  @override
  void didUpdateWidget(covariant _NameField oldWidget) {
    super.didUpdateWidget(oldWidget);
    _requestFocusIfReady();
  }

  void _requestFocusIfReady() {
    if (!widget.ready || _focusRequested) return;
    _focusRequested = true;
    // Post-frame: the field is laid out before focus is requested.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      focusNode: _focus,
      textAlign: TextAlign.center,
      maxLength: 24,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.done,
      cursorColor: v3Green,
      enableInteractiveSelection: false,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp("[A-Za-z' ]")),
      ],
      onChanged: (v) => widget.ctx.update((s) => s.copyWith(userName: v)),
      style: const TextStyle(
          fontSize: 28, fontWeight: FontWeight.w900, color: v3Ink),
      decoration: const InputDecoration(
        hintText: 'Your name',
        counterText: '',
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
      ),
    );
  }
}

/// Screen 7: pick how the companion talks. The bubble replies with a short
/// line in the chosen style and the avatar hops.
class PersonalityStep extends ChatStep {
  const PersonalityStep();

  static const Map<String, String> replies = {
    'cheerleader': "You've got this! I'll cheer every win.",
    'gentle': "No pressure. We'll go step by step.",
    'straight': 'Clear and direct. No sugarcoating.',
    'mindful': 'Slow down, notice, and enjoy your food.',
  };

  static const List<OptionSpec> options = [
    OptionSpec(id: 'cheerleader', label: 'Cheerleader', clip: KaloClip.happy),
    OptionSpec(id: 'gentle', label: 'Gentle & kind', clip: KaloClip.goodbye),
    OptionSpec(
        id: 'straight', label: 'Straight talker', clip: KaloClip.talking),
    OptionSpec(id: 'mindful', label: 'Mindful guide', clip: KaloClip.thinking),
  ];

  @override
  String get id => 'personality';

  @override
  bool get topAlignedAnswers => true;

  @override
  bool get supportsCompanion => true;

  @override
  int? get section => 0;

  @override
  List<String> get reserveTexts =>
      ['How should I talk to you?', ...replies.values];

  @override
  int get bubbleMinLines => 2;

  @override
  List<KaloClip> get clips => const [
        KaloClip.idle,
        KaloClip.happy,
        KaloClip.goodbye,
        KaloClip.talking,
        KaloClip.thinking,
      ];

  @override
  String bubble(OnboardingState s) => replies[s.coachStyle] ?? 'How should I talk to you?';

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) =>
      s.coachStyle.isNotEmpty && bubbleTyped(ctx);

  @override
  Widget buildAnswers(
    BuildContext context,
    OnboardingStepContext ctx,
    bool ready,
  ) {
    return FillScroll(
      child: AnimatedOptionGrid(
        options: options,
        // Slightly shorter cards keep the full-size companion visible on a
        // 411x891 phone.
        cardHeight: 160,
        selected: {ctx.state.coachStyle},
        ready: ready,
        onTap: (id) {
          ctx.update((s) => s.copyWith(coachStyle: id));
          ctx.react();
        },
      ),
    );
  }
}

/// Screen 8: main goal.
class GoalStep extends ChatStep {
  const GoalStep();

  static const List<({String id, String label, IconData icon})> goals = [
    (id: 'lose', label: 'Lose weight', icon: Icons.trending_down_rounded),
    (id: 'maintain', label: 'Maintain weight', icon: Icons.balance_rounded),
    (id: 'gain', label: 'Gain weight', icon: Icons.fitness_center_rounded),
  ];

  @override
  String get id => 'goal';

  @override
  bool get topAlignedAnswers => true;

  @override
  bool get supportsCompanion => true;

  @override
  int? get section => 0;

  @override
  String bubble(OnboardingState s) => "What's your main goal?";

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) =>
      s.goal.isNotEmpty && bubbleTyped(ctx);

  @override
  Widget buildAnswers(
    BuildContext context,
    OnboardingStepContext ctx,
    bool ready,
  ) {
    final selected = ctx.state.goal;
    return FillScroll(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < goals.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            StaggerFadeIn(
              active: ready,
              index: i,
              child: AnimatedOptionCard(
                key: ValueKey('goal-${goals[i].id}'),
                label: goals[i].label,
                icon: goals[i].icon,
                selected: selected == goals[i].id,
                onTap: () =>
                    ctx.update((s) => s.copyWith(goal: goals[i].id)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
