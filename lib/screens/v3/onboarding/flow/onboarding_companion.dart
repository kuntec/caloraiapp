import 'dart:async';

import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Where a finger is on screen, in global coordinates. [serial] changes on
/// every new target so listeners see each one.
class GazeTarget {
  const GazeTarget(this.position, this.serial);

  final Offset position;
  final int serial;
}

/// Where the persistent screen-edge Kalo is in its cycle.
enum CompanionPhase { hidden, entering, watching, completing, exiting }

/// Fraction of side_complete.json that is the thumbs-up only (frames 0-66 of
/// 126). Playing this range and then watching is the "stay" completion.
const double kThumbsUpEnd = 66 / 126;

/// State machine for the one edge companion. It lives in the scaffold and
/// survives step transitions. Only one clip plays at a time.
///
/// Rules:
/// - [stepEntered] while hidden waits [enterDelay] (the page transition
///   settles), then plays side_enter, then side_watch (loop).
/// - [stepEntered] while watching with a supported step carries the companion
///   over: nothing plays and the next answer completes again.
/// - A valid answer (or Continue) on a step whose next step is supported
///   plays the thumbs-up range of side_complete, then cross-fades to watching
///   (the companion stays). If the next step is not supported, the full
///   side_complete plays (it hops off), then the companion hides.
/// - A valid answer only counts once every [requiredInteractions] id has been
///   [touch]ed. Continue always counts.
/// - Continue when the next step is not supported starts side_exit at once
///   and fades the layer out over [fadeOutDuration] (nothing lingers over the
///   next screen).
/// - [stepEntered] during the thumbs-up or a full completion does not cut the
///   clip. When it ends, the latest step decides (stay, enter or hide).
/// - [backPressed] stays if the previous step supports the companion (while
///   watching), otherwise plays side_exit.
/// - Reduced motion hides the companion entirely (it is decorative).
/// - [setRoom] false (not enough free height) exits.
class OnboardingCompanionController extends ChangeNotifier {
  OnboardingCompanionController({
    this.enterDelay = const Duration(milliseconds: 280),
    this.swapFadeDuration = const Duration(milliseconds: 200),
    this.fadeOutDuration = const Duration(milliseconds: 350),
  });

  final Duration enterDelay;

  /// Cross-fade used only for the thumbs-up to watching swap.
  final Duration swapFadeDuration;

  /// Layer fade when leaving to an unsupported step.
  final Duration fadeOutDuration;

  /// Tight bounds of the step's content (its visible boxes), in px from the
  /// top-left of the step area. Null until measured. The layer keeps the
  /// companion's visible part clear of this rect.
  final ValueNotifier<Rect?> contentBounds = ValueNotifier<Rect?>(null);

  /// The latest tap (or drag) position. The side companion's eyes look at it.
  final ValueNotifier<GazeTarget?> gaze = ValueNotifier<GazeTarget?>(null);

  int _gazeSerial = 0;
  DateTime? _lastMove;

  /// Records a pointer position. Moves are throttled to about 30 ms.
  void look(Offset globalPosition, {bool move = false}) {
    if (_disposed) return;
    final now = DateTime.now();
    if (move &&
        _lastMove != null &&
        now.difference(_lastMove!) < const Duration(milliseconds: 30)) {
      return;
    }
    _lastMove = now;
    gaze.value = GazeTarget(globalPosition, ++_gazeSerial);
  }

  CompanionPhase _phase = CompanionPhase.hidden;
  KaloClip? _clip;
  Duration _clipFade = Duration.zero;
  bool _fadingOut = false;
  bool _thumbsUp = false;

  bool _stepSupported = false;
  bool _nextSupported = false;
  bool _prevSupported = false;
  Set<String> _required = const {};
  final Set<String> _touched = <String>{};
  bool _room = true;
  bool _reduceMotion = false;
  bool _answered = false;
  bool _enterAfterComplete = false;
  bool _disposed = false;
  Timer? _timer;

  CompanionPhase get phase => _phase;

  /// The clip to show now, or null when hidden.
  KaloClip? get clip => _clip;

  /// Cross-fade for the current clip change (zero except the thumbs-up swap).
  Duration get clipFade => _clipFade;

  /// True while the thumbs-up range of side_complete plays.
  bool get thumbsUpOnly => _phase == CompanionPhase.completing && _thumbsUp;

  /// True while the layer fades out (leaving to an unsupported step).
  bool get fadingOut => _fadingOut;

  /// True when the companion may be shown for the latest step.
  bool get supported => _stepSupported && _room && !_reduceMotion;

  /// A new step was entered.
  void stepEntered({
    required bool supported,
    bool nextSupported = false,
    bool prevSupported = false,
    Set<String> required = const {},
  }) {
    if (_disposed) return;
    _answered = false;
    // The new page is measured again before the companion is placed.
    contentBounds.value = null;
    _touched.clear();
    _required = required;
    _stepSupported = supported;
    _nextSupported = nextSupported;
    _prevSupported = prevSupported;
    if (_reduceMotion) {
      _hideNow();
      return;
    }
    switch (_phase) {
      case CompanionPhase.hidden:
        if (this.supported) {
          _scheduleEnter();
        } else {
          _cancelTimer();
        }
      case CompanionPhase.entering:
      case CompanionPhase.watching:
        // Carried over to a supported step: nothing restarts. Otherwise the
        // companion fades out while it hops off (never lingers on the next
        // screen as a standing pose).
        if (!this.supported) _beginExit();
      case CompanionPhase.completing:
        _enterAfterComplete = true;
      case CompanionPhase.exiting:
        break; // decided when the exit clip ends
    }
  }

  /// A required input was changed (for example a wheel).
  void touch(String id) {
    if (!_disposed) _touched.add(id);
  }

  /// The user gave a valid answer. Ignored until every required input has
  /// been touched, and only once per step entry.
  void answerValid() {
    if (_disposed || _reduceMotion || _answered) return;
    if (_phase != CompanionPhase.entering && _phase != CompanionPhase.watching) {
      return;
    }
    if (_required.difference(_touched).isNotEmpty) return;
    _answered = true;
    _beginComplete();
  }

  /// Continue was pressed. Called before navigating; does not delay it.
  void continuePressed() {
    if (_disposed || _reduceMotion) return;
    if (!_nextSupported) {
      _leaveNow();
      return;
    }
    if (_answered) return;
    if (_phase == CompanionPhase.entering || _phase == CompanionPhase.watching) {
      _answered = true;
      _beginComplete();
    }
  }

  /// Back was pressed. The following [stepEntered] (previous step) decides.
  void backPressed() {
    if (_disposed) return;
    if (_phase == CompanionPhase.entering || _phase == CompanionPhase.watching) {
      if (_prevSupported) return; // stays; the previous step carries it over
      // The exit ends for the step we go back to.
      _stepSupported = false;
      _beginExit();
    }
  }

  /// Whether the content area has room for the companion.
  void setRoom(bool room) {
    if (_disposed || room == _room) return;
    _room = room;
    if (!room) {
      _cancelTimer();
      if (_phase == CompanionPhase.entering || _phase == CompanionPhase.watching) {
        _beginExit();
      }
    } else if (_phase == CompanionPhase.hidden && supported) {
      _scheduleEnter();
    }
  }

  /// Reduced motion hides the companion; it never plays.
  void setReduceMotion(bool reduce) {
    if (_disposed || reduce == _reduceMotion) return;
    _reduceMotion = reduce;
    if (reduce) {
      _hideNow();
    } else if (_phase == CompanionPhase.hidden && supported) {
      _scheduleEnter();
    }
  }

  /// A once clip finished playing (or its range ended).
  void clipCompleted(KaloClip finished) {
    if (_disposed || finished != _clip) return;
    switch (finished) {
      case KaloClip.sideEnter:
        if (_phase == CompanionPhase.entering) {
          _start(CompanionPhase.watching, KaloClip.sideWatch);
        }
      case KaloClip.sideComplete:
        if (_phase != CompanionPhase.completing) return;
        if (_thumbsUp) {
          // Thumbs-up done: stay if the latest step supports it, else hop off.
          if (supported) {
            _start(CompanionPhase.watching, KaloClip.sideWatch,
                fade: swapFadeDuration);
          } else {
            _beginExit();
          }
        } else {
          _hideAndMaybeReenter(_enterAfterComplete && supported);
        }
      case KaloClip.sideExit:
        if (_phase == CompanionPhase.exiting) {
          _hideAndMaybeReenter(supported);
        }
      default:
        break;
    }
  }

  void _beginComplete() {
    _thumbsUp = _nextSupported;
    _enterAfterComplete = false;
    _start(CompanionPhase.completing, KaloClip.sideComplete);
  }

  /// Continue on a step whose next step is unsupported: exit now, fade out.
  void _leaveNow() {
    if (_phase == CompanionPhase.hidden) return;
    _answered = true;
    // The exit ends for the unsupported next step: no re-enter.
    _stepSupported = false;
    _enterAfterComplete = false;
    if (_phase == CompanionPhase.exiting) {
      _setFadingOut();
    } else if (_phase == CompanionPhase.completing && !_thumbsUp) {
      // The full hop-off is already playing: let it finish (restarting it
      // would pop Kalo back to the standing pose) and fade it out.
      _setFadingOut();
    } else {
      _thumbsUp = false;
      _beginExit();
    }
  }

  /// Plays side_exit and fades the layer out over [fadeOutDuration].
  void _beginExit() {
    _thumbsUp = false;
    _fadingOut = true;
    _start(CompanionPhase.exiting, KaloClip.sideExit);
  }

  void _setFadingOut() {
    if (_fadingOut) return;
    _fadingOut = true;
    notifyListeners();
  }

  void _start(CompanionPhase phase, KaloClip clip, {Duration fade = Duration.zero}) {
    _cancelTimer();
    _phase = phase;
    _clip = clip;
    _clipFade = fade;
    notifyListeners();
  }

  void _scheduleEnter() {
    _cancelTimer();
    _timer = Timer(enterDelay, () {
      _timer = null;
      if (_disposed || _reduceMotion || !supported) return;
      _start(CompanionPhase.entering, KaloClip.sideEnter);
    });
  }

  void _hideAndMaybeReenter(bool reenter) {
    _cancelTimer();
    _phase = CompanionPhase.hidden;
    _clip = null;
    _clipFade = Duration.zero;
    _fadingOut = false;
    _thumbsUp = false;
    notifyListeners();
    if (reenter) _scheduleEnter();
  }

  void _hideNow() {
    _cancelTimer();
    _enterAfterComplete = false;
    _fadingOut = false;
    _thumbsUp = false;
    if (_phase == CompanionPhase.hidden && _clip == null) return;
    _phase = CompanionPhase.hidden;
    _clip = null;
    _clipFade = Duration.zero;
    notifyListeners();
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelTimer();
    contentBounds.dispose();
    gaze.dispose();
    super.dispose();
  }
}
