import 'package:calorai/screens/v3/onboarding/flow/animated_speech_bubble.dart';
import 'package:calorai/screens/v3/onboarding/flow/companion_scope.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_chat_avatar.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:flutter/material.dart';

/// Avatar + speech bubble on top, the step's answers below. Consecutive chat
/// steps share this page (same key), so the avatar stays mounted and only the
/// bubble retypes and the answers swap.
class ChatPage extends StatelessWidget {
  const ChatPage({super.key, required this.step, required this.ctx});

  final ChatStep step;
  final OnboardingStepContext ctx;

  @override
  Widget build(BuildContext context) {
    final text = step.bubble(ctx.state);
    final typed = ctx.isTyped(text);
    final answersReady = ctx.flag(OnboardingStepContext.questionTypedFlag);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KaloChatAvatar(
              key: const ValueKey('chat-avatar'),
              base: step.avatarBase(ctx.state),
              reaction: step.avatarReaction,
              talking: !typed,
              reactionTick: ctx.reactTick,
              size: 68,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: AnimatedSpeechBubble(
                  key: const ValueKey('chat-bubble'),
                  text: text,
                  onDone: (t) {
                    ctx.markTyped(t);
                    ctx.setFlag(OnboardingStepContext.questionTypedFlag);
                  },
                  reserveTexts: step.reserveTexts,
                  minLines: step.bubbleMinLines,
                ),
              ),
            ),
          ],
        ),
        // Companion steps put the answers right under the bubble.
        SizedBox(
          height: (CompanionScope.maybeOf(context)?.topAlign ?? false) ? 20 : 16,
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            reverseDuration: const Duration(milliseconds: 100),
            layoutBuilder: (current, previous) => Stack(
              fit: StackFit.expand,
              children: [...previous, if (current != null) current],
            ),
            child: KeyedSubtree(
              key: ValueKey<String>('answers-${step.id}'),
              child: step.buildAnswers(context, ctx, answersReady),
            ),
          ),
        ),
      ],
    );
  }
}
