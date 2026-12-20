import 'package:calorai/api/api_call.dart';
import 'package:calorai/screens/meal_plan/models/nutrition_profile_model.dart';
import 'package:calorai/screens/meal_plan/nutrition_prefill.dart';
import 'package:calorai/screens/v3/onboarding/onboarding_preferences.dart';
import 'package:calorai/screens/meal_plan/services/meal_plan_service.dart';
import 'package:calorai/services/free_generations.dart';
import 'package:calorai/screens/v3/meal_plan/v3_meal_plan_generated.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── V3 color tokens ───────────────────────────────────────────────────────────
const _green  = Color(0xFF00834A);
const _ink    = Color(0xFF101116);
const _muted  = Color(0xFF62708E);
const _bg     = Color(0xFFF6F8F3);
const _white  = Color(0xFFFFFFFF);
const _fill   = Color(0xFFECEFE8);
const _border = Color(0xFFDDE3D5);

class V3NutritionProfile extends StatefulWidget {
  final String userId;
  final int selectedDays;

  const V3NutritionProfile({
    super.key,
    required this.userId,
    this.selectedDays = 1,
  });

  @override
  State<V3NutritionProfile> createState() => _V3NutritionProfileState();
}

class _V3NutritionProfileState extends State<V3NutritionProfile> {
  final ageController           = TextEditingController();
  final heightController        = TextEditingController();
  final weightController        = TextEditingController();
  final targetWeightController  = TextEditingController();
  final cuisineController       = TextEditingController();
  final allergiesController     = TextEditingController();
  final excludedFoodsController = TextEditingController();
  final notesController         = TextEditingController();

  String gender        = 'male';
  String activityLevel = 'moderate';
  String goal          = 'weight_loss';
  String dietType      = 'non_veg';
  bool   halalRequired = true;
  int    mealsPerDay   = 4;
  bool   isLoading     = false;

  final _service = MealPlanService();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    ageController.dispose();
    heightController.dispose();
    weightController.dispose();
    targetWeightController.dispose();
    cuisineController.dispose();
    allergiesController.dispose();
    excludedFoodsController.dispose();
    notesController.dispose();
    super.dispose();
  }

  /// Fills the form from what the app already knows: the profile saved last
  /// time, else the account (gender, age, height, weight, goal...) and the
  /// onboarding answers (diet, allergies, meals a day). The user can change
  /// anything; nothing is sent until they press the button.
  Future<void> _loadProfile() async {
    setState(() => isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      Map<String, dynamic>? account;
      if (token.isNotEmpty) {
        final me = await ApiCall().getMe(token);
        final p = me.user?.profile;
        if (p != null) {
          account = {
            'gender': p.gender,
            'dateOfBirth': p.dateOfBirth,
            'heightCm': p.heightCm,
            'weightKg': p.weightKg,
            'targetWeightKg': p.weightGoal?.targetWeightKg,
            'activityLevel': p.activityLevel,
            'goalType': p.goalType,
          };
        }
      }
      final onboarding = await OnboardingPreferences.load();
      final fill = buildNutritionPrefill(
        account: account,
        onboardingDiet: onboarding?.dietType ?? '',
        onboardingAllergies: onboarding?.allergies ?? const [],
        onboardingMeals: onboarding?.mealsPerDay ?? 0,
      );
      _apply(fill);
    } catch (_) {
      // Pre-filling is a convenience: the form still works empty.
    }
    if (mounted) setState(() => isLoading = false);
  }

  void _apply(NutritionPrefill f) {
    String text(num? n) => n == null ? '' : (n == n.roundToDouble() ? n.toInt().toString() : n.toString());
    if (f.age != null) ageController.text = '${f.age}';
    if (f.heightCm != null) heightController.text = text(f.heightCm);
    if (f.weightKg != null) weightController.text = text(f.weightKg);
    if (f.targetWeightKg != null) targetWeightController.text = text(f.targetWeightKg);
    if (f.cuisine.isNotEmpty) cuisineController.text = f.cuisine;
    if (f.allergies.isNotEmpty) allergiesController.text = f.allergies;
    if (f.excludedFoods.isNotEmpty) excludedFoodsController.text = f.excludedFoods;
    if (f.notes.isNotEmpty) notesController.text = f.notes;
    if (!mounted) return;
    setState(() {
      gender = f.gender ?? gender;
      activityLevel = f.activityLevel ?? activityLevel;
      goal = f.goal ?? goal;
      dietType = f.dietType ?? dietType;
      halalRequired = f.halalRequired ?? halalRequired;
      mealsPerDay = f.mealsPerDay ?? mealsPerDay;
    });
  }

  List<String> _splitComma(String v) =>
      v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  Future<void> _submit() async {
    setState(() => isLoading = true);
    try {
      final profile = NutritionProfile(
        userId: widget.userId,
        age: int.tryParse(ageController.text.trim()) ?? 25,
        gender: gender,
        heightCm: double.tryParse(heightController.text.trim()) ?? 170,
        weightKg: double.tryParse(weightController.text.trim()) ?? 70,
        targetWeightKg: targetWeightController.text.trim().isNotEmpty
            ? double.tryParse(targetWeightController.text.trim())
            : null,
        activityLevel: activityLevel,
        goal: goal.toLowerCase(),
        dietType: dietType.toLowerCase(),
        halalRequired: halalRequired,
        mealsPerDay: mealsPerDay,
        cuisinePreference: _splitComma(cuisineController.text),
        allergies: _splitComma(allergiesController.text),
        excludedFoods: _splitComma(excludedFoodsController.text),
        notes: notesController.text.trim(),
      );

      await _service.saveProfile(profile);
      final plan = await _service.generateMealPlan(
        widget.userId,
        numberOfDays: widget.selectedDays,
      );

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => V3MealPlanGenerated(plan: plan)),
      );
    } on FreeLimitReached {
      // The free tries are used up: the paywall opens.
      if (mounted) await FreeGenerations.showPaywall(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          // "Exception: " is a code detail, not for the user.
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: _ink,
        elevation: 0,
        title: Text(AppLocalizations.of(context).nutritionProfile,
            style: TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800, color: _ink)),
        centerTitle: true,
      ),
      body: isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/images/Mixing.gif',
                    height: 200,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Generating your plan...',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Personalising to your goals ✨',
                    style: TextStyle(fontSize: 13, color: _muted),
                  ),
                ],
              ),
            )
          : Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── Basic Details ──────────────────────────────────
                      _Section(
                        title: AppLocalizations.of(context).basicDetails,
                        icon: Icons.person_outline_rounded,
                        children: [
                          _Label(AppLocalizations.of(context).gender),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              _Chip(AppLocalizations.of(context).male,   gender == 'male',   () => setState(() => gender = 'male')),
                              _Chip(AppLocalizations.of(context).female, gender == 'female', () => setState(() => gender = 'female')),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _Field(
                            controller: ageController,
                            hint: AppLocalizations.of(context).age,
                            icon: Icons.cake_outlined,
                            type: TextInputType.number,
                          ),
                          const SizedBox(height: 10),
                          Row(children: [
                            Expanded(
                              child: _Field(
                                controller: heightController,
                                hint: 'Height (cm)',
                                icon: Icons.height_rounded,
                                type: TextInputType.number,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _Field(
                                controller: weightController,
                                hint: 'Weight (kg)',
                                icon: Icons.monitor_weight_outlined,
                                type: TextInputType.number,
                              ),
                            ),
                          ]),
                          const SizedBox(height: 10),
                          _Field(
                            controller: targetWeightController,
                            hint: 'Target Weight (optional)',
                            icon: Icons.flag_outlined,
                            type: TextInputType.number,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // ── Preferences ────────────────────────────────────
                      _Section(
                        title: AppLocalizations.of(context).preferences,
                        icon: Icons.tune_rounded,
                        children: [
                          _Label(AppLocalizations.of(context).goal),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8, runSpacing: 8,
                            children: [
                              _Chip(AppLocalizations.of(context).weightLoss,  goal == 'weight_loss',  () => setState(() => goal = 'weight_loss')),
                              _Chip(AppLocalizations.of(context).muscleGain,  goal == 'muscle_gain',  () => setState(() => goal = 'muscle_gain')),
                              _Chip(AppLocalizations.of(context).maintain,     goal == 'maintain',     () => setState(() => goal = 'maintain')),
                              _Chip(AppLocalizations.of(context).weightGain,  goal == 'weight_gain',  () => setState(() => goal = 'weight_gain')),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _Label(AppLocalizations.of(context).activityLevel),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8, runSpacing: 8,
                            children: [
                              _Chip(AppLocalizations.of(context).sedentary,   activityLevel == 'sedentary',    () => setState(() => activityLevel = 'sedentary')),
                              _Chip(AppLocalizations.of(context).light,       activityLevel == 'light',        () => setState(() => activityLevel = 'light')),
                              _Chip(AppLocalizations.of(context).moderate,    activityLevel == 'moderate',     () => setState(() => activityLevel = 'moderate')),
                              _Chip(AppLocalizations.of(context).active,      activityLevel == 'active',       () => setState(() => activityLevel = 'active')),
                              _Chip(AppLocalizations.of(context).veryActive, activityLevel == 'very-active',  () => setState(() => activityLevel = 'very-active')),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _Label(AppLocalizations.of(context).dietPreference),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8, runSpacing: 8,
                            children: [
                              _Chip('Non-Veg', dietType == 'non_veg', () => setState(() => dietType = 'non_veg')),
                              _Chip(AppLocalizations.of(context).veg,     dietType == 'veg',     () => setState(() => dietType = 'veg')),
                              _Chip(AppLocalizations.of(context).keto,    dietType == 'keto',    () => setState(() => dietType = 'keto')),
                              _Chip(AppLocalizations.of(context).vegan,   dietType == 'vegan',   () => setState(() => dietType = 'vegan')),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Halal toggle
                          GestureDetector(
                            onTap: () => setState(() => halalRequired = !halalRequired),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: halalRequired
                                    ? const Color(0xFFE6F4EE)
                                    : _fill,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: halalRequired ? _green : _border),
                              ),
                              child: Row(children: [
                                Icon(Icons.verified_outlined,
                                    color: halalRequired ? _green : _muted,
                                    size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                    child: Text(AppLocalizations.of(context).halalRequired,
                                        style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: _ink))),
                                Switch(
                                  value: halalRequired,
                                  onChanged: (v) =>
                                      setState(() => halalRequired = v),
                                  activeColor: _green,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ]),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _Label(AppLocalizations.of(context).mealsPerDay),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [3, 4, 5, 6].map((n) {
                              return _Chip('$n meals', mealsPerDay == n,
                                  () => setState(() => mealsPerDay = n));
                            }).toList(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // ── Additional Details ─────────────────────────────
                      _Section(
                        title: AppLocalizations.of(context).additionalDetails,
                        icon: Icons.notes_rounded,
                        children: [
                          _Field(
                            controller: cuisineController,
                            hint: 'Cuisine Preferences (e.g. Indian, Arabic)',
                            icon: Icons.restaurant_rounded,
                          ),
                          const SizedBox(height: 10),
                          _Field(
                            controller: allergiesController,
                            hint: 'Allergies / Diseases (e.g. nuts, dairy)',
                            icon: Icons.warning_amber_rounded,
                          ),
                          const SizedBox(height: 10),
                          _Field(
                            controller: excludedFoodsController,
                            hint: 'Excluded Foods (e.g. broccoli)',
                            icon: Icons.block_rounded,
                          ),
                          const SizedBox(height: 10),
                          _Field(
                            controller: notesController,
                            hint: AppLocalizations.of(context).anyOtherNotes,
                            icon: Icons.edit_note_rounded,
                            maxLines: 3,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // ── Sticky bottom button ───────────────────────────────
                Positioned(
                  left: 0, right: 0, bottom: 0,
                  child: Container(
                    padding: EdgeInsets.fromLTRB(
                        16, 12, 16,
                        12 + MediaQuery.of(context).padding.bottom),
                    decoration: const BoxDecoration(
                      color: _white,
                      boxShadow: [
                        BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 16,
                            offset: Offset(0, -4))
                      ],
                    ),
                    child: SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _green,
                          foregroundColor: _white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        onPressed: isLoading ? null : _submit,
                        icon: isLoading
                            ? const SizedBox(
                                width: 18, height: 18,
                                child: CircularProgressIndicator(
                                    color: _white, strokeWidth: 2))
                            : const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(
                          isLoading ? 'Generating…' : 'Save & Generate Plan',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

// ── Section card ──────────────────────────────────────────────────────────────
class _Section extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  const _Section(
      {required this.title, required this.icon, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 10,
              offset: Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFFE6F4EE),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: _green),
            ),
            const SizedBox(width: 10),
            Text(title,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _ink)),
          ]),
          const SizedBox(height: 14),
          const Divider(color: Color(0xFFEEF0EB), height: 1),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

// ── Label ─────────────────────────────────────────────────────────────────────
class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
            fontSize: 12, fontWeight: FontWeight.w700,
            color: _muted, letterSpacing: 0.3),
      );
}

// ── Text field ────────────────────────────────────────────────────────────────
class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final TextInputType type;
  final int maxLines;

  const _Field({
    required this.controller,
    required this.hint,
    required this.icon,
    this.type = TextInputType.text,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: type,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 14, color: _ink),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: _muted, fontSize: 13),
        prefixIcon: Icon(icon, color: _muted, size: 18),
        filled: true,
        fillColor: const Color(0xFFF9FBF7),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _green, width: 1.5),
        ),
      ),
    );
  }
}

// ── Selection chip ────────────────────────────────────────────────────────────
class _Chip extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;
  const _Chip(this.text, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE6F4EE) : _fill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? _green : _border),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? _green : _muted,
          ),
        ),
      ),
    );
  }
}
