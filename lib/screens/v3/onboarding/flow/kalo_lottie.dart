import 'dart:async';

import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Parses each clip once and keeps the composition for the app's lifetime.
class KaloCompositions {
  KaloCompositions._();

  static final Map<KaloClip, Future<LottieComposition>> _cache = {};
  static final Map<KaloClip, LottieComposition> _resolved = {};

  static Future<LottieComposition> load(KaloClip clip) {
    return _cache.putIfAbsent(clip, () {
      final future = AssetLottie(clip.asset).load();
      // A failed parse is forgotten so a later call can retry.
      unawaited(future.then<void>(
        (composition) => _resolved[clip] = composition,
        onError: (_) => _cache.remove(clip),
      ));
      return future;
    });
  }

  /// The parsed composition if it is already loaded, else null. Lets a player
  /// build on its first frame with no placeholder.
  static LottieComposition? peek(KaloClip clip) => _resolved[clip];

  static Future<void> precache(Iterable<KaloClip> clips) =>
      Future.wait([for (final c in clips.toSet()) load(c)]);

  @visibleForTesting
  static int get parsedCount => _cache.length;

  @visibleForTesting
  static void clear() {
    _cache.clear();
    _resolved.clear();
  }
}

/// Loads the given clips in the background (no-op for clips already parsed).
Future<void> precacheKaloClips(Iterable<KaloClip> clips) =>
    KaloCompositions.precache(clips);

/// A part of a clip, as fractions of its length. Plays once and holds the
/// frame at [end].
class KaloRange {
  const KaloRange(this.start, this.end)
      : assert(start >= 0 && end <= 1 && start < end);

  final double start;
  final double end;
}

/// Frame rate a clip plays at: [override] if given, otherwise 30 for small
/// widgets (width <= 120), otherwise the clip's [KaloClip.preferredFps].
int kaloEffectiveFps(KaloClip clip, double width, {int? override}) {
  if (override != null) return override;
  if (width <= 120) return 30;
  return clip.preferredFps;
}

/// Plays one Kalo clip. Switching [clip] swaps to the new clip, cross-fading
/// over [crossFade] (zero swaps directly). Loop clips repeat; once clips play
/// through, hold the last frame and call [onCompleted]. [range] plays only part
/// of a once clip. [frozen] shows the poster frame with no ticking. Reduced
/// motion shows the poster frame, and once clips report completion at once.
/// Playback pauses when the app is not resumed and when the route is hidden.
class KaloLottie extends StatelessWidget {
  const KaloLottie({
    super.key,
    required this.clip,
    this.width = 120,
    this.height,
    this.repeat,
    this.frozen = false,
    this.holdLastFrame = true,
    this.onCompleted,
    this.frameRate,
    this.fps,
    this.crossFade = switchDuration,
    this.replayToken = 0,
    this.range,
    this.delegates,
  });

  final KaloClip clip;
  final double width;
  final double? height;

  /// Overrides the clip's own loop setting.
  final bool? repeat;

  /// Shows [KaloClip.posterProgress] without animating.
  final bool frozen;

  /// For once clips: keep the last frame after completion.
  final bool holdLastFrame;

  final VoidCallback? onCompleted;

  /// Defaults to 30 fps for small avatars and native frame rate otherwise.
  final FrameRate? frameRate;

  /// Playback rate override (30 or 60). Null uses [kaloEffectiveFps].
  final int? fps;

  /// Cross-fade time when [clip] changes. Zero swaps directly.
  final Duration crossFade;

  /// Change to restart the same clip (for example a new reaction).
  final int replayToken;

  /// Plays only this part of the clip (once).
  final KaloRange? range;

  /// Lottie value delegates (for example the side companion's gaze). Null: the
  /// authored animation plays untouched.
  final LottieDelegates? delegates;

  static const Duration switchDuration = Duration(milliseconds: 150);

  Widget _switched({required bool reduce, required Widget child}) {
    final duration = reduce ? Duration.zero : crossFade;
    if (duration == Duration.zero) return child;
    return AnimatedSwitcher(duration: duration, child: child);
  }

  @override
  Widget build(BuildContext context) {
    final h = height ?? (clip.isEdge ? width * 4 / 3 : width);
    final effectiveFps = kaloEffectiveFps(clip, width, override: fps);
    final rate = frameRate ??
        (effectiveFps <= 30 ? const FrameRate(30) : FrameRate.composition);
    final reduce = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: h,
        child: _switched(
          reduce: reduce,
          child: _KaloPlayer(
            // Keyed by clip (plus replayToken), never by widget identity, so
            // a rebuild with the same clip does not restart it.
            key: ValueKey<String>('${clip.name}#$replayToken'),
            clip: clip,
            width: width,
            height: h,
            repeat: repeat,
            frozen: frozen,
            holdLastFrame: holdLastFrame,
            frameRate: rate,
            fps: effectiveFps,
            onCompleted: onCompleted,
            range: range,
            delegates: delegates,
          ),
        ),
      ),
    );
  }
}

class _KaloPlayer extends StatefulWidget {
  const _KaloPlayer({
    super.key,
    required this.clip,
    required this.width,
    required this.height,
    required this.repeat,
    required this.frozen,
    required this.holdLastFrame,
    required this.frameRate,
    required this.fps,
    required this.onCompleted,
    required this.range,
    required this.delegates,
  });

  final KaloClip clip;
  final double width;
  final double height;
  final bool? repeat;
  final bool frozen;
  final bool holdLastFrame;
  final FrameRate frameRate;
  final int fps;
  final VoidCallback? onCompleted;
  final KaloRange? range;
  final LottieDelegates? delegates;

  @override
  State<_KaloPlayer> createState() => _KaloPlayerState();
}

class _KaloPlayerState extends State<_KaloPlayer>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _c = AnimationController(vsync: this);
  LottieComposition? _composition;
  bool _reduce = false;
  bool _resumed = true;
  bool _completedSent = false;
  bool _disposed = false;

  /// Timer that drives 30 fps clips (see [_onSmallStep]).
  Timer? _timer;
  int _step = 0;

  bool get _repeats => widget.repeat ?? widget.clip.loops;
  bool get _small => widget.fps <= 30;
  bool get _ranged => widget.range != null;
  double get _start => widget.range?.start ?? 0;
  double get _end => widget.range?.end ?? 1;
  Duration get _smallStep => Duration(microseconds: 1000000 ~/ widget.fps);
  double get _durationMs => _composition!.duration.inMicroseconds / 1000;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _c.addStatusListener(_onStatus);
    // Already parsed: build on the first frame, with no placeholder.
    final parsed = KaloCompositions.peek(widget.clip);
    if (parsed != null) {
      _composition = parsed;
      _play();
    } else {
      _load();
    }
  }

  void _load() {
    KaloCompositions.load(widget.clip).then((composition) {
      if (!mounted) return;
      setState(() => _composition = composition);
      _play();
    }).catchError((Object error, StackTrace stack) {
      debugPrint('KaloLottie: could not load ${widget.clip.asset}: $error');
      _notifyCompleted();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce != _reduce) {
      _reduce = reduce;
      if (_composition != null) _play();
    }
  }

  @override
  void didUpdateWidget(covariant _KaloPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.frozen != widget.frozen ||
        oldWidget.repeat != widget.repeat ||
        oldWidget.range?.start != widget.range?.start ||
        oldWidget.range?.end != widget.range?.end) {
      _play();
    }
  }

  void _play() {
    final composition = _composition;
    if (composition == null || _disposed) return;
    _completedSent = false;
    _c.duration = composition.duration;
    _stopSmall();
    if (widget.frozen || _reduce) {
      _c.stop();
      _c.value = _ranged ? _start : widget.clip.posterProgress;
      if (_reduce && !widget.frozen && !_repeats) _notifyCompleted();
      return;
    }
    if (!_resumed) return; // resumes from the lifecycle callback
    if (_small) {
      _c.value = _start;
      _step = 0;
      _startSmall();
      return;
    }
    if (_repeats) {
      _c.repeat();
    } else if (_ranged) {
      _runRange(_start);
    } else {
      _c.forward(from: 0);
    }
  }

  /// Plays from [from] to the range end once, then reports completion.
  void _runRange(double from) {
    _c.value = from;
    final remaining = (_end - from) * _durationMs;
    _c
        .animateTo(
          _end,
          duration: Duration(microseconds: (remaining * 1000).round()),
        )
        .then((_) => _notifyCompleted());
  }

  void _startSmall() {
    _timer?.cancel();
    _timer = Timer.periodic(_smallStep, (_) => _onSmallStep());
  }

  void _stopSmall() {
    _timer?.cancel();
    _timer = null;
  }

  /// Drives 30 fps clips. Sets the controller value once per step, so the
  /// engine repaints about 30 times a second. A Timer is used rather than a
  /// Ticker because a Ticker requests a frame on every vsync.
  void _onSmallStep() {
    if (!mounted || _disposed) {
      _stopSmall();
      return;
    }
    // Route hidden (TickerMode off): hold the frame; the clock resumes later.
    if (!TickerMode.of(context)) return;
    _step++;
    final elapsedMs = _step * _smallStep.inMicroseconds / 1000;
    final duration = _durationMs;
    if (_repeats) {
      _c.value = (elapsedMs % duration) / duration;
      return;
    }
    final progress = elapsedMs / duration;
    if (progress >= 1) {
      _stopSmall();
      _c.value = _end; // holds the last frame of the range
      _notifyCompleted();
    } else {
      _c.value = _start + (_end - _start) * progress;
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_repeats) _notifyCompleted();
  }

  void _notifyCompleted() {
    if (_completedSent || _disposed) return;
    _completedSent = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _disposed) return;
      widget.onCompleted?.call();
      if (!widget.holdLastFrame && !_repeats) _c.value = 0;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _resumed) return;
    _resumed = resumed;
    if (!resumed) {
      _stopSmall();
      _c.stop(canceled: false);
      return;
    }
    if (_composition == null || widget.frozen || _reduce) return;
    if (_small) {
      final span = _end - _start;
      final fraction = span == 0 ? 0 : (_c.value - _start) / span;
      _step =
          (fraction * _durationMs * 1000 / _smallStep.inMicroseconds).round();
      _startSmall();
    } else if (_repeats) {
      _c.repeat();
    } else if (_ranged) {
      if (_c.value < _end) _runRange(_c.value);
    } else if (_c.value < 1) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stopSmall();
    WidgetsBinding.instance.removeObserver(this);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final composition = _composition;
    if (composition == null) {
      return SizedBox(width: widget.width, height: widget.height);
    }
    return Lottie(
      composition: composition,
      controller: _c,
      width: widget.width,
      height: widget.height,
      fit: BoxFit.contain,
      frameRate: widget.frameRate,
      options: LottieOptions(enableMergePaths: false),
      delegates: widget.delegates,
      addRepaintBoundary: false,
    );
  }
}
