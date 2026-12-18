import 'dart:async';

import 'package:calorai/api/api_call.dart';
import 'package:calorai/models/UserRegisterData.dart';
import 'package:calorai/screens/v3/navigation/v3_shell.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_flow_screen.dart';
import 'package:calorai/screens/v3/onboarding/flow/onboarding_state.dart';
import 'package:calorai/screens/v3/onboarding/flow/plan_sync.dart';
import 'package:calorai/screens/v3/onboarding/flow/profile_mapping.dart';
import 'package:calorai/screens/v3/state/v3_home_controller.dart';
import 'package:calorai/screens/v3/subscription_page.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileSetupScreen extends StatefulWidget {
  final String email;
  final String password;
  final String? name;

  /// Test hook. Null uses the real [ApiCall].
  @visibleForTesting
  final ApiCall? apiCall;

  const ProfileSetupScreen({
    required this.email,
    required this.password,
    this.name,
    this.apiCall,
    super.key,
  });

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _nameCtrl = TextEditingController();
  DateTime? _dob;
  String _height = "170";
  String _weight = "70";
  String _gender = "male";
  String _goal = "maintenance";
  int? _targetKg;
  String _activity = "moderate";
  String _diet = 'any';
  bool _saving = false;

  /// Mirrors [_saving] for the flow's final CTA (spinner, double-submit guard).
  final ValueNotifier<bool> _savingNotifier = ValueNotifier<bool>(false);

  /// Answers from the flow; saved with the registration.
  OnboardingState _answers = const OnboardingState();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _savingNotifier.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFF243C85),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  DateTime get _maxDob {
    final n = DateTime.now();
    return DateTime(n.year - 5, n.month, n.day);
  }

  /// Called by the flow when the final CTA is pressed. Maps the answers onto
  /// the profile fields, validates them, then registers.
  void _onFlowFinished(OnboardingState s) {
    if (_saving) return; // double-submit guard
    _answers = s;
    final p = mapStateToProfile(s);
    if (p.name.isEmpty) {
      _snack("Name is required");
      return;
    }
    if (p.dob.isAfter(_maxDob)) {
      _snack("You must be at least 5 years old");
      return;
    }
    _nameCtrl.text = p.name;
    _dob = p.dob;
    _height = p.height;
    _weight = p.weight;
    _gender = p.gender;
    _goal = p.goal;
    _targetKg = s.effectiveTargetKg;
    _activity = p.activity;
    _diet = p.dietLegacy;
    unawaited(_submit());
  }

  // ── Submit ─────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    setState(() => _saving = true);
    _savingNotifier.value = true;
    try {
      if (!mounted) return;
      await _registerUser();
    } catch (e, st) {
      // Registration failed: say so, and leave the draft for a retry.
      debugPrint('Registration failed: $e\n$st');
      if (mounted) {
        _snack('Could not create your account. Please check your connection and try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
        _savingNotifier.value = false;
      }
    }
  }

  Future<void> _registerUser() async {
    final dobString = _dob != null
        ? '${_dob!.year.toString().padLeft(4, '0')}-'
            '${_dob!.month.toString().padLeft(2, '0')}-'
            '${_dob!.day.toString().padLeft(2, '0')}T00:00:00.000Z'
        : "";

    final UserRegisterData data = await (widget.apiCall ?? ApiCall()).register(
      _nameCtrl.text,
      widget.email,
      widget.password,
      dobString,
      _gender,
      _height,
      _weight,
      _activity,
      _goal,
      // The real Firebase user id (not the password, which is what an email
      // sign-up passes in widget.password). Null when nobody is signed in.
      firebaseUid: _currentFirebaseUid(),
      targetWeightKg: _targetKg,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("isRegisterComplete", true);
    await prefs.setString("token", data.token!);
    await prefs.setString("id", data.user!.id!);
    await prefs.setString("email", widget.email);
    // The server checks purchases with RevenueCat by this id, so the new
    // account has to be known there before anything is bought.
    try {
      await Purchases.logIn(data.user!.id!);
    } catch (_) {}
    await prefs.setString("dietPreference", _diet);
    // Each extra step is isolated: a failure is logged and never blocks navigation.
    // Reminder toggles are set without a permission request.
    await persistOnboardingExtras(prefs, _answers, widget.email);
    await _matchServerToPlan(prefs, data);

    final returnedGoal = data.user?.profile?.goalType?.toString() ?? '';
    if (!mounted) return;

    if (returnedGoal.isNotEmpty) {
      // Returning social-auth user — go straight to dashboard
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const V3Shell()),
        (_) => false,
      );
    } else {
      // New user — go through subscription setup
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const SubscriptionPage(showSkip: true),
        ),
        (_) => false,
      );
    }
  }

  String? _currentFirebaseUid() {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null; // Firebase not set up (tests, dev entry)
    }
  }

  /// The dashboard shows the account's target. If the server kept its fixed
  /// default instead of working one out, send it the plan the user just saw,
  /// so both screens show the same number. Never blocks the sign-up.
  Future<void> _matchServerToPlan(SharedPreferences prefs, UserRegisterData data) async {
    try {
      final kcal = prefs.getInt(kPlanCalories);
      if (kcal == null) return;
      var shown = data.user?.dailyTargets?.targetCalories;
      if (shouldPushPlanTargets(data.user?.dailyTargets, kcal)) {
        final ok = await (widget.apiCall ?? ApiCall()).updateDailyTargets(
          token: data.token!,
          calories: kcal,
          proteinG: prefs.getInt(kPlanProtein) ?? 100,
          carbsG: prefs.getInt(kPlanCarbs) ?? 250,
          fatsG: prefs.getInt(kPlanFat) ?? 70,
        );
        if (ok) shown = kcal;
      }
      // The dashboard reads this cache first.
      if (shown is num) await prefs.setInt(V3HomeController.calorieGoalCacheKey, shown.round());
    } catch (e) {
      debugPrint('matching targets to the plan failed: $e');
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final name = widget.name?.trim() ?? '';
    return OnboardingFlowScreen(
      draftKey: widget.email,
      initial: name.isEmpty ? null : OnboardingState(userName: name),
      saving: _savingNotifier,
      onFinished: _onFlowFinished,
    );
  }
}
