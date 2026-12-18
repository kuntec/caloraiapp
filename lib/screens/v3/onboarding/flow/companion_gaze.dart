import 'dart:async';

import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_companion.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Eye centre in side_watch composition space (300 x 400): the midpoint of the
/// two eye whites, measured from a rendered frame (left eye centre ~ (199, 188),
/// right eye ~ (245, 179); the head bobs a little, so this is the average).
const Offset kEyeMidComposition = Offset(222, 184);
const Size kSideCompositionSize = Size(300, 400);

/// Pupil layers the gaze moves (top-level layers of side_watch.json).
const List<String> kPupilKeyPaths = ['Pupil L', 'Pupil R'];

/// The named shape groups inside each pupil layer (iris, pupil, highlights).
/// Their contents have no names, so a '**' wildcard would crash lottie's
/// key-path resolver; the groups are addressed by name instead.
const List<String> kPupilGroups = ['Iris', 'Pupil', 'Glint'];

/// The largest gaze offset (local pupil units) applied on top of the authored
/// glance. Kept below the eye's free travel (~11 units) because the authored
/// glance (up to ~9 units) is added to it and cannot be read back here.
const double kGazeMaxLocal = 5;

/// Delegates that move both pupils by [gaze].
///
/// NOTE: overriding the pupil LAYER's own position does nothing: lottie 3.3.3's
/// `PathKeyframeAnimation.getValue` returns the keyframe start value without
/// consulting the callback when the keyframes carry no spatial tangents, which
/// is the case for these animated positions. The STATIC transform of the groups
/// inside the pupil layer does honour the callback, and it is added on top of
/// the layer's animated glance, so that is what is moved. A test renders both
/// versions and proves the pixels move.
LottieDelegates pupilGazeDelegates(Offset gaze) {
  return LottieDelegates(
    values: [
      for (final layer in kPupilKeyPaths)
        for (final group in kPupilGroups)
          ValueDelegate.transformPosition(
            [layer, group],
            callback: (info) => (info.startValue ?? Offset.zero) + gaze,
          ),
    ],
  );
}

/// Gaze offset (local pupil units) that turns the eyes toward [tapGlobal].
///
/// Direction is from the eye to the tap (screen y points down, as does the
/// composition). Strength grows with distance and is clamped to 0.35-1.0 of
/// [maxLocal], so a tap right next to the eyes still moves them. A tap exactly
/// on the eye returns zero.
Offset gazeOffsetFor({
  required Offset eyeCenterGlobal,
  required Offset tapGlobal,
  double maxLocal = 9,
  double nearPx = 250,
}) {
  final delta = tapGlobal - eyeCenterGlobal;
  final distance = delta.distance;
  if (distance == 0) return Offset.zero;
  final direction = delta / distance;
  final strength = (distance / nearPx).clamp(0.35, 1.0).toDouble();
  return direction * (maxLocal * strength);
}

/// The authored pupil value at this frame: the keyframe pair interpolated by
/// the keyframe progress (the package exposes start/end values, not the
/// interpolated value itself).
Offset authoredOffset(Offset? from, Offset? to, double progress) {
  if (from != null && to != null) {
    return Offset.lerp(from, to, progress) ?? from;
  }
  return from ?? to ?? Offset.zero;
}

/// Adds [gaze] to an authored pupil [animated] offset, then clamps the result
/// so the pupil stays within [maxRadius] of the eye centre. With a zero gaze the
/// authored value comes back unchanged (unless it already exceeds the radius).
Offset applyGaze(Offset animated, Offset gaze, {double maxRadius = 10}) {
  final sum = animated + gaze;
  final length = sum.distance;
  if (length <= maxRadius || length == 0) return sum;
  return sum * (maxRadius / length);
}

enum _GazeCurve { easeOut, easeInOut }

/// Makes the side companion's eyes look toward the user's last tap.
///
/// Only while the companion is watching (not fading out, reduced motion off).
/// The offset tweens to the tap direction over 140 ms, holds for 1.6 s, then
/// tweens back to zero over 250 ms, so the authored glances resume. A new tap
/// restarts the hold. Leaving the watching phase resets it at once. With a
/// zero offset no delegates are passed, so the Lottie plays untouched.
class CompanionGaze extends StatefulWidget {
  const CompanionGaze({
    super.key,
    required this.controller,
    required this.width,
    required this.height,
    required this.builder,
  });

  final OnboardingCompanionController controller;
  final double width;
  final double height;

  /// Builds the Kalo widget with the gaze delegates (null when not looking).
  final Widget Function(BuildContext context, LottieDelegates? delegates)
      builder;

  static const Duration inDuration = Duration(milliseconds: 140);
  static const Duration hold = Duration(milliseconds: 1600);
  static const Duration backDuration = Duration(milliseconds: 250);

  @override
  State<CompanionGaze> createState() => CompanionGazeState();
}

/// State of [CompanionGaze]. Public for tests to read the current offset.
class CompanionGazeState extends State<CompanionGaze>
    with SingleTickerProviderStateMixin {
  final GlobalKey _boxKey = GlobalKey();
  late final AnimationController _anim = AnimationController(vsync: this);
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  _GazeCurve _curve = _GazeCurve.easeOut;
  Timer? _holdTimer;
  bool _reduce = false;

  /// The gaze offset right now (zero when idle).
  Offset get offset {
    final t = _anim.value;
    final eased = _curve == _GazeCurve.easeOut
        ? Curves.easeOut.transform(t)
        : Curves.easeInOut.transform(t);
    return Offset.lerp(_from, _to, eased) ?? Offset.zero;
  }

  bool get _watching {
    final c = widget.controller;
    return c.phase == CompanionPhase.watching &&
        c.clip == KaloClip.sideWatch &&
        !c.fadingOut;
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
    widget.controller.gaze.addListener(_onGaze);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    if (_reduce) _reset();
  }

  @override
  void didUpdateWidget(covariant CompanionGaze oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onController);
      oldWidget.controller.gaze.removeListener(_onGaze);
      widget.controller.addListener(_onController);
      widget.controller.gaze.addListener(_onGaze);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onController);
    widget.controller.gaze.removeListener(_onGaze);
    _holdTimer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  void _onController() {
    if (!_watching) _reset();
  }

  void _onGaze() {
    final target = widget.controller.gaze.value;
    if (target == null || _reduce || !_watching) return;
    final box = _boxKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final topLeft = box.localToGlobal(Offset.zero);
    final eye = topLeft +
        Offset(
          box.size.width * kEyeMidComposition.dx / kSideCompositionSize.width,
          box.size.height * kEyeMidComposition.dy / kSideCompositionSize.height,
        );
    _begin(gazeOffsetFor(
      eyeCenterGlobal: eye,
      tapGlobal: target.position,
      maxLocal: kGazeMaxLocal,
    ));
  }

  /// Tweens to [gaze], then holds and returns to zero.
  void _begin(Offset gaze) {
    _holdTimer?.cancel();
    _from = offset;
    _to = gaze;
    _curve = _GazeCurve.easeOut;
    _anim.duration = CompanionGaze.inDuration;
    _anim.forward(from: 0).then((_) {
      if (!mounted) return;
      _holdTimer = Timer(CompanionGaze.hold, _startBack);
    });
    setState(() {});
  }

  void _startBack() {
    _holdTimer = null;
    _from = _to;
    _to = Offset.zero;
    _curve = _GazeCurve.easeInOut;
    _anim.duration = CompanionGaze.backDuration;
    _anim.forward(from: 0).then((_) {
      if (!mounted) return;
      _from = Offset.zero;
      _to = Offset.zero;
      setState(() {});
    });
  }

  /// Back to zero at once (no tween).
  void _reset() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _anim.stop();
    _anim.value = 0;
    _from = Offset.zero;
    _to = Offset.zero;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final gaze = offset;
        final delegates = gaze == Offset.zero ? null : pupilGazeDelegates(gaze);
        return SizedBox(
          key: _boxKey,
          width: widget.width,
          height: widget.height,
          child: widget.builder(context, delegates),
        );
      },
    );
  }
}
