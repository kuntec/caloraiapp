import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:flutter/material.dart';

/// Chat avatar for the onboarding bubble.
///
/// Shows [talking] while the bubble types, otherwise [base]. When
/// [reactionTick] changes (an answer was picked) it plays [reaction] once,
/// then returns to the base. With reduced motion there is no reaction.
class KaloChatAvatar extends StatefulWidget {
  const KaloChatAvatar({
    super.key,
    required this.base,
    this.reaction = KaloClip.happy,
    this.talking = false,
    this.reactionTick = 0,
    this.size = 68,
  });

  final KaloClip base;
  final KaloClip reaction;
  final bool talking;
  final int reactionTick;
  final double size;

  @override
  State<KaloChatAvatar> createState() => _KaloChatAvatarState();
}

class _KaloChatAvatarState extends State<KaloChatAvatar> {
  bool _reacting = false;
  int _epoch = 0;
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(covariant KaloChatAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reactionTick != widget.reactionTick && !_reduce) {
      setState(() {
        _reacting = true;
        _epoch++;
      });
    }
  }

  void _endReaction() {
    if (mounted && _reacting) setState(() => _reacting = false);
  }

  @override
  Widget build(BuildContext context) {
    // One KaloLottie for the whole avatar. A reaction is a different clip with
    // a new replay token, so it plays once; returning to the base cross-fades.
    if (_reacting) {
      return KaloLottie(
        clip: widget.reaction,
        width: widget.size,
        repeat: false,
        replayToken: _epoch,
        onCompleted: _endReaction,
      );
    }
    return KaloLottie(
      clip: widget.talking ? KaloClip.talking : widget.base,
      width: widget.size,
    );
  }
}
