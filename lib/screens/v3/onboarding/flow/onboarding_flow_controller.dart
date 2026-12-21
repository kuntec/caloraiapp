import 'package:flutter/widgets.dart';
import 'dart:async';

import 'package:calorai/screens/v3/onboarding/flow/onboarding_companion.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_draft_store.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:flutter/foundation.dart';

/// Owns the step index, collected answers, transient flags, navigation lock,
/// progress value and draft persistence for one onboarding run.
class OnboardingFlowController extends ChangeNotifier {
  OnboardingFlowController({
    required this.steps,
    required this.onFinished,
    this.store,
    this.saving,
    OnboardingState? initial,
    this.navLockDuration = const Duration(milliseconds: 350),
    OnboardingCompanionController? companion,
  })  : assert(steps.isNotEmpty),
        _state = initial ?? const OnboardingState(),
        _companion = companion ?? OnboardingCompanionController() {
    stepContext = OnboardingStepContext(this);
  }

  final OnboardingCompanionController _companion;

  /// The persistent screen-edge companion, driven by this controller.
  OnboardingCompanionController get companion => _companion;

  final List<OnboardingStep> steps;
  final ValueChanged<OnboardingState> onFinished;
  final OnboardingDraftStore? store;

  /// While true, the final CTA is busy and ignores taps (double-submit guard).
  final ValueListenable<bool>? saving;
  final Duration navLockDuration;

  late final OnboardingStepContext stepContext;

  /// Marks the step area, so content can be measured relative to it.
  final GlobalKey companionAreaKey = GlobalKey();

  int _index = 0;
  int? _previousIndex;

  /// The steps the user came through, in order. Back returns along it, so a
  /// step that was skipped over (see [skipTo]) is not shown on the way back.
  final List<int> _trail = <int>[];

  /// The step Back goes to.
  int get _backIndex => _trail.isNotEmpty ? _trail.last : _index - 1;
  OnboardingState _state;
  bool _forward = true;
  bool _navLocked = false;
  bool _finished = false;
  Timer? _lockTimer;
  final Set<String> _flags = <String>{};

  /// Increments on every avatar reaction (hop).
  int reactTick = 0;

  int get index => _index;
  OnboardingStep get current => steps[_index];
  OnboardingStep? get previous =>
      _previousIndex == null ? null : steps[_previousIndex!];
  OnboardingState get state => _state;

  /// True when the last navigation was forward (drives slide direction).
  bool get forward => _forward;
  bool get navLocked => _navLocked;
  bool get isFirst => _index == 0;
  bool get isLast => _index == steps.length - 1;
  bool get finished => _finished;

  /// Progress bar value: 0 while hidden (steps 1-6), then 0..3.
  /// Monotonic across the flow; the final step reports 3.0.
  double get progress {
    final s = current;
    if (!s.showsProgress) return 0;
    if (s.isFinal) return 3;
    final sec = s.section!;
    final members = steps.where((x) => x.section == sec).toList();
    final pos = members.indexOf(s);
    return sec + (pos + 1) / (members.length + 1);
  }

  bool flag(String key) => _flags.contains(key);

  void setFlag(String key, [bool value = true]) {
    final changed = value ? _flags.add(key) : _flags.remove(key);
    if (changed) notifyListeners();
  }

  void update(OnboardingState Function(OnboardingState s) change) {
    _state = change(_state);
    store?.scheduleSave(current.id, _state);
    // A user answer that leaves the step able to continue.
    if (current.canContinue(_state, stepContext)) _companion.answerValid();
    notifyListeners();
  }

  /// Tells the companion about the step on screen. Call once after the first
  /// frame, when the flow starts (or after a draft restore).
  void start() => _companionEntered();

  /// Hands the companion the current step and its neighbours' support.
  void _companionEntered() {
    final i = _index;
    final nextSupported = i + 1 < steps.length && steps[i + 1].supportsCompanion;
    final prevSupported = i > 0 && steps[_backIndex].supportsCompanion;
    _companion.stepEntered(
      supported: current.supportsCompanion,
      nextSupported: nextSupported,
      prevSupported: prevSupported,
      required: current.requiredInteractions,
    );
  }

  /// A required input was changed (see [OnboardingStepContext.touch]).
  void touch(String id) => _companion.touch(id);

  void react() {
    reactTick++;
    notifyListeners();
  }

  /// Restores a draft (interrupted recovery). Unknown step ids fall back to
  /// the first step. Does not start the navigation lock.
  void restore(OnboardingDraft draft) {
    final i = steps.indexWhere((s) => s.id == draft.stepId);
    _index = i < 0 ? 0 : i;
    _previousIndex = null;
    _trail.clear();
    _state = draft.state;
    _flags.clear();
    notifyListeners();
  }

  /// Runs the current step's primary action and advances when it allows it.
  void primary() {
    if (_navLocked || (saving?.value ?? false)) return;
    final s = current;
    if (!s.canContinue(_state, stepContext)) return;
    if (s.onPrimary(stepContext)) {
      _companion.continuePressed();
      next();
    }
  }

  /// Moves forward. Ignored while the navigation lock is active. On the last
  /// step this completes the flow.
  void next() {
    if (_navLocked) return;
    if (isLast) {
      _finish();
      return;
    }
    _go(_index + 1, forward: true);
  }

  /// Jumps forward to the step with [stepId], leaving out the ones in between
  /// (for example Skip on the reminders intro leaves out the reminder
  /// question). Ignored while locked, or when the step is not ahead.
  void skipTo(String stepId) {
    if (_navLocked) return;
    final target = steps.indexWhere((s) => s.id == stepId);
    if (target <= _index) return;
    _go(target, forward: true);
  }

  /// Moves back. Ignored while locked or on the first step.
  void back() {
    if (_navLocked || isFirst) return;
    _companion.backPressed();
    final target = _backIndex;
    if (_trail.isNotEmpty) _trail.removeLast();
    _go(target, forward: false);
  }

  void _go(int target, {required bool forward}) {
    if (forward) _trail.add(_index);
    _previousIndex = _index;
    _index = target;
    _forward = forward;
    _flags.clear();
    _lock();
    store?.save(current.id, _state);
    _companionEntered();
    notifyListeners();
  }

  void _lock() {
    _navLocked = true;
    _lockTimer?.cancel();
    _lockTimer = Timer(navLockDuration, () => _navLocked = false);
  }

  void _finish() {
    // The draft is kept: the owner clears it only after a successful save, so
    // a failed save can be retried from the same screen.
    _finished = true;
    _lock();
    onFinished(_state);
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    _companion.dispose();
    store?.dispose();
    super.dispose();
  }
}
