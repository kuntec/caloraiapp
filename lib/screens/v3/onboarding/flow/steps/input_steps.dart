import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_decor.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_step.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Screen 4: the mascot slides in from the right and the user names it.
class NameCompanionStep extends OnboardingStep {
  const NameCompanionStep();

  @override
  String get id => 'name_companion';

  @override
  StepKind get kind => StepKind.input;

  @override
  bool get supportsCompanion => true;

  @override
  bool canContinue(OnboardingState s, OnboardingStepContext ctx) =>
      s.companionName.trim().isNotEmpty;

  @override
  Widget buildPage(BuildContext context, OnboardingStepContext ctx) {
    return _NameCompanionPage(key: const ValueKey('name-companion'), ctx: ctx);
  }
}

class _NameCompanionPage extends StatefulWidget {
  const _NameCompanionPage({super.key, required this.ctx});

  final OnboardingStepContext ctx;

  @override
  State<_NameCompanionPage> createState() => _NameCompanionPageState();
}

class _NameCompanionPageState extends State<_NameCompanionPage> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.ctx.state.companionName);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    return FillScroll(child: _body(focused));
  }

  Widget _body(bool focused) {
    return Column(
      children: [
        const Text(
          'Name your buddy',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 26, fontWeight: FontWeight.w900, color: v3Ink),
        ),
        const SizedBox(height: 24),
        Center(
          child: SizedBox(
              width: 180,
              child: TextField(
                controller: _ctrl,
                focusNode: _focus,
                autofocus: true,
                textAlign: TextAlign.center,
                maxLength: 14,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                cursorColor: v3Green,
                enableInteractiveSelection: false,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[A-Za-z ]')),
                ],
                onChanged: (v) =>
                    widget.ctx.update((s) => s.copyWith(companionName: v)),
                style: const TextStyle(
                    fontSize: 30, fontWeight: FontWeight.w900, color: v3Ink),
                decoration: const InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.symmetric(vertical: 8),
                ),
              )),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: focused ? 3 : 2,
          width: 220,
          decoration: BoxDecoration(
            color: focused ? v3Green : const Color(0xFFB9C0B2),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Letters and spaces, up to 14 characters.',
          style: TextStyle(fontSize: 13, color: v3Muted),
        ),
      ],
    );
  }
}
