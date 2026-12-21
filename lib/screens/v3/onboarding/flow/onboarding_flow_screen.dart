import 'dart:async';

import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_draft_store.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_controller.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_scaffold.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_steps.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The onboarding flow. Restores an unfinished draft for [draftKey] (usually
/// the account email) unless [initial] is given, persists answers as the user
/// goes, and calls [onFinished] with the final answers.
class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({
    super.key,
    required this.onFinished,
    this.draftKey,
    this.initial,
    this.steps,
    this.saving,
  });

  final ValueChanged<OnboardingState> onFinished;

  /// Account key for the draft (`ob_draft_v2_<draftKey>`). Null disables
  /// persistence.
  final String? draftKey;

  /// Starting answers. Skips draft restore when set.
  final OnboardingState? initial;

  /// Step list override (tests). Defaults to [onboardingSteps].
  final List<OnboardingStep>? steps;

  /// True while the final save runs: the final CTA shows a spinner and ignores
  /// taps.
  final ValueListenable<bool>? saving;

  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  late final OnboardingFlowController _controller;
  AppLifecycleListener? _lifecycle;
  bool _ready = false;
  bool _resumed = true;
  bool _precachedBase = false;

  @override
  void initState() {
    super.initState();
    final key = widget.draftKey;
    _controller = OnboardingFlowController(
      steps: widget.steps ?? onboardingSteps,
      onFinished: widget.onFinished,
      store: key == null ? null : OnboardingDraftStore(key),
      initial: widget.initial,
      saving: widget.saving,
    );
    _controller.addListener(_onControllerChanged);
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        final resumed = state == AppLifecycleState.resumed;
        if (resumed != _resumed && mounted) setState(() => _resumed = resumed);
      },
    );
    // Deferred so no MediaQuery lookups happen inside initState.
    unawaited(Future<void>.microtask(_restore));
  }

  /// A saved draft for this account wins (interrupted recovery). The [initial]
  /// answers only fill in a blank name from the draft.
  Future<void> _restore() async {
    final store = _controller.store;
    if (store != null) {
      final draft = await store.load();
      if (!mounted) return;
      if (draft != null) {
        final initialName = widget.initial?.userName ?? '';
        final state = draft.state.userName.isEmpty && initialName.isNotEmpty
            ? draft.state.copyWith(userName: initialName)
            : draft.state;
        _controller.restore(OnboardingDraft(stepId: draft.stepId, state: state));
      }
    }
    if (!mounted) return;
    setState(() => _ready = true);
    // The companion starts on the first (or restored) step.
    _controller.start();
    _onControllerChanged();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precachedBase) {
      _precachedBase = true;
      unawaited(precacheKaloClips(const [
        KaloClip.idle,
        KaloClip.talking,
        KaloClip.happy,
        KaloClip.sideEnter,
        KaloClip.sideWatch,
        KaloClip.sideComplete,
        KaloClip.sideExit,
      ]));
    }
  }

  /// Warms the current step's clips and the next step's, so only the visible
  /// and the upcoming clips are parsed (not all twenty at once).
  void _onControllerChanged() {
    if (!mounted) return;
    final index = _controller.index;
    final steps = _controller.steps;
    final clips = <KaloClip>{
      ..._controller.current.clips,
      if (index + 1 < steps.length) ...steps[index + 1].clips,
    };
    if (clips.isEmpty) return;
    unawaited(precacheKaloClips(clips));
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(backgroundColor: v3Bg, body: SizedBox.shrink());
    }
    // Pauses GIF and animation tickers while the app is in the background.
    return TickerMode(
      enabled: _resumed,
      child: OnboardingScaffold(controller: _controller),
    );
  }
}
