import 'package:calorai/screens/v3/onboarding/flow/companion_gaze.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_companion.dart';
import 'package:flutter/material.dart';

/// Gap kept between the companion's visible part and the step's content.
const double companionContentGap = 8;

/// Share of the 300-wide side clip that is empty on the left. Kalo only sits
/// in the right part of the box (the left edge is cropped on purpose), so the
/// overlap checks use the visible part only.
const double kCompanionEmptyLeftFraction = 0.35;

/// Draws the persistent companion bottom-right, directly above the CTA, under
/// the step content in z-order and never intercepting touches.
///
/// The companion has ONE size everywhere: width = 40% of the short side,
/// clamped to 120-170 px, height = 4/3 of the width. It is never shrunk and
/// never cut. If its visible part would overlap the step's content, the
/// companion is hidden for that step (the controller exits it gracefully)
/// instead. A new companion is only drawn once the content has been measured.
class OnboardingCompanionLayer extends StatelessWidget {
  const OnboardingCompanionLayer({super.key, required this.controller});

  final OnboardingCompanionController controller;

  /// The one companion size for a screen of [screen].
  static Size sizeFor({required Size screen}) {
    final width = (screen.shortestSide * 0.40).clamp(120.0, 170.0).toDouble();
    return Size(width, width * 4 / 3);
  }

  /// The part of the clip box that Kalo can occupy (right of the empty strip).
  static Rect visibleRectFor(Rect box) => Rect.fromLTRB(
        box.left + kCompanionEmptyLeftFraction * box.width,
        box.top,
        box.right,
        box.bottom,
      );

  /// Where the companion sits inside a step area of [area] px.
  static Rect placementIn(Size area, Size size) =>
      Rect.fromLTWH(area.width - size.width, area.height - size.height,
          size.width, size.height);

  /// True when the companion's visible part clears [content] (with the gap).
  static bool fits(Rect box, Rect? content) {
    if (content == null) return true;
    return !visibleRectFor(box).overlaps(content.inflate(companionContentGap));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, controller.contentBounds]),
      builder: (context, _) {
        final content = controller.contentBounds.value;
        return LayoutBuilder(
          builder: (context, area) {
            final size = sizeFor(screen: MediaQuery.sizeOf(context));
            final box = placementIn(area.biggest, size);
            // Not measured yet: nothing is drawn, and the room is not judged.
            final room = content == null || fits(box, content);
            // Post-frame: the controller notifies its listeners.
            WidgetsBinding.instance
                .addPostFrameCallback((_) => controller.setRoom(room));
            final clip = controller.clip;
            // A clip that is already playing keeps playing while the next
            // step is measured (a rebuild would restart it from frame 0).
            final measured = content != null ||
                controller.phase != CompanionPhase.entering;
            if (clip == null || !measured || !room) {
              return const SizedBox.shrink();
            }
            return Stack(
              children: [
                Positioned.fromRect(
                  rect: box,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: controller.fadingOut ? 0 : 1,
                      duration: controller.fadeOutDuration,
                      child: CompanionGaze(
                        controller: controller,
                        width: size.width,
                        height: size.height,
                        builder: (context, delegates) => KaloLottie(
                          delegates: delegates,
                          clip: clip,
                          width: size.width,
                          height: size.height,
                          fps: clip.loops ? 30 : 60,
                          holdLastFrame: controller.thumbsUpOnly,
                          // Hard swaps everywhere except the thumbs-up to watch swap.
                          crossFade: controller.clipFade,
                          range: controller.thumbsUpOnly
                              ? const KaloRange(0, kThumbsUpEnd)
                              : null,
                          onCompleted: clip.loops
                              ? null
                              : () => controller.clipCompleted(clip),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
