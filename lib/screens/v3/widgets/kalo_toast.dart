import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/widgets/confetti_burst.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A short celebration with Kalo (goal reached, streak, first meal...). It is
/// a floating snack bar, so it never blocks the screen.
void showKaloToast(
  BuildContext context, {
  required String message,
  KaloClip clip = KaloClip.happy,
  bool confetti = false,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  HapticFeedback.mediumImpact();
  if (confetti) _showConfetti(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      key: const ValueKey('kalo-toast'),
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.white,
      elevation: 6,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 90),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      duration: const Duration(seconds: 3),
      content: Row(
        children: [
          KaloLottie(clip: clip, width: 52),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF1B2A22)),
            ),
          ),
        ],
      ),
    ));
}

/// Confetti over the whole screen for about two seconds.
void _showConfetti(BuildContext context) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned.fill(
      child: ConfettiBurst(onDone: () {
        if (entry.mounted) entry.remove();
      }),
    ),
  );
  overlay.insert(entry);
}
