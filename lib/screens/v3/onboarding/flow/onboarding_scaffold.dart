import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_continue_button.dart';
import 'package:calorai/screens/v3/onboarding/flow/companion_scope.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_companion_layer.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_controller.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_progress_bar.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_transition.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Frame shared by every onboarding step: header (back + progress), the
/// transitioning page area, and the bottom CTA. The CTA sits above the keyboard
/// (resizeToAvoidBottomInset); tapping outside dismisses it; it is dismissed
/// before any navigation.
final ValueNotifier<bool> _idle = ValueNotifier<bool>(false);

class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({super.key, required this.controller});

  final OnboardingFlowController controller;

  @override
  Widget build(BuildContext context) {
    // Taps and drags only inform the companion's eyes. The listener never
    // takes part in the gesture arena, so buttons, fields, wheels and scrolling
    // behave exactly as before.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => controller.companion.look(event.position),
      onPointerMove: (event) =>
          controller.companion.look(event.position, move: true),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final step = controller.current;
          final ctx = controller.stepContext;
          final reduce = reduceMotion(context);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => controller.companion.setReduceMotion(reduce),
          );
          final showBack = !controller.isFirst;

          return Scaffold(
            backgroundColor: v3Bg,
            resizeToAvoidBottomInset: true,
            body: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Row(
                        children: [
                          Opacity(
                            opacity: showBack ? 1 : 0,
                            child: IgnorePointer(
                              ignoring: !showBack,
                              child: Semantics(
                                button: true,
                                label: 'Back',
                                child: GestureDetector(
                                  key: const ValueKey('onboarding-back'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                    controller.back();
                                  },
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: v3White,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: const Color(0xFFE3E8DC)),
                                    ),
                                    child: const Icon(
                                      Icons.chevron_left_rounded,
                                      size: 24,
                                      color: v3Ink,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: step.showsProgress
                                ? OnboardingProgressBar(
                                    value: controller.progress)
                                : const SizedBox(height: 6),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          // The layer decides room from the measured band.
                          return Stack(
                            key: controller.companionAreaKey,
                            children: [
                              Positioned.fill(
                                child: OnboardingCompanionLayer(
                                  controller: controller.companion,
                                ),
                              ),
                              Positioned.fill(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 20),
                                  child: OnboardingTransition(
                                    page: CompanionScope(
                                      controller: controller,
                                      stepId: step.id,
                                      topAlign: step.topAlignedAnswers,
                                      child: step.buildPage(context, ctx),
                                    ),
                                    pageKey: step is ChatStep
                                        ? 'chat-page'
                                        : step.id,
                                    forward: controller.forward,
                                    kind: TransitionKind.choose(
                                        controller.previous, step),
                                    reduceMotion: reduce,
                                    outgoingHero:
                                        controller.previous?.isHero ?? false,
                                    incomingHero: step.isHero,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      child: ValueListenableBuilder<bool>(
                        valueListenable: controller.saving ?? _idle,
                        builder: (context, busy, _) {
                          final enabled =
                              step.canContinue(controller.state, ctx) && !busy;
                          return OnboardingContinueButton(
                            key: const ValueKey('onboarding-cta'),
                            label: step.ctaLabel(controller.state, ctx),
                            enabled: enabled,
                            loading: busy,
                            onPressed: busy
                                ? null
                                : () {
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                    controller.primary();
                                  },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
