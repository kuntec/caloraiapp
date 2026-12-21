import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:flutter/material.dart';

/// Kalo with a short line next to (or above) it. Used for greetings, empty
/// states and encouragement all over the app.
class KaloMoment extends StatelessWidget {
  const KaloMoment({
    super.key,
    required this.message,
    this.title,
    this.clip = KaloClip.happy,
    this.size = 84,
    this.vertical = false,
    this.action,
    this.card = true,
  });

  final String? title;
  final String message;
  final KaloClip clip;
  final double size;

  /// Kalo above the text (centred) instead of beside it.
  final bool vertical;
  final Widget? action;

  /// Wraps the moment in a white rounded card.
  final bool card;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: vertical ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          Text(
            title!,
            textAlign: vertical ? TextAlign.center : TextAlign.start,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: v3Ink),
          ),
        if (title != null) const SizedBox(height: 2),
        Text(
          message,
          textAlign: vertical ? TextAlign.center : TextAlign.start,
          style: const TextStyle(fontSize: 13.5, height: 1.35, color: v3Muted),
        ),
        if (action != null) ...[const SizedBox(height: 10), action!],
      ],
    );
    final kalo = KaloLottie(clip: clip, width: size);
    final body = vertical
        ? Column(mainAxisSize: MainAxisSize.min, children: [kalo, const SizedBox(height: 8), text])
        : Row(children: [kalo, const SizedBox(width: 12), Expanded(child: text)]);
    if (!card) return body;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: body,
    );
  }
}
