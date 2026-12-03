import 'package:calorai/api/api_call.dart';
import 'package:calorai/models/UserRegisterData.dart';
import 'package:calorai/screens/v3/subscription_page.dart';
import 'package:calorai/screens/v3/navigation/v3_shell.dart';
import 'package:calorai/widgets/input_field.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
// V3 color tokens
// ─────────────────────────────────────────────────────────────────────────────
const _green = Color(0xFF00834A);
const _navy = Color(0xFF243C85);
const _muted = Color(0xFF62708E);
const _ink = Color(0xFF101116);
const _bg = Color(0xFFF6F8F3);
const _white = Color(0xFFFFFFFF);
const _border = Color(0xFFDDE3D5);

// ─────────────────────────────────────────────────────────────────────────────
// Step metadata
// ─────────────────────────────────────────────────────────────────────────────
List<String> _buildStepTitles(BuildContext context) => [
  AppLocalizations.of(context).basicDetails,
  "Your Goal",
  "Lifestyle & Diet",
];
const _stepSubtitles = [
  "Tell us a bit about yourself",
  "What do you want to achieve?",
  "Help us personalise your plan",
];

class ProfileSetupScreen extends StatefulWidget {
  final String email;
  final String password;
  final String? name;

  const ProfileSetupScreen({
    required this.email,
    required this.password,
    this.name,
    super.key,
  });

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  int _step = 0;

  final _nameCtrl = TextEditingController();

  DateTime? _dob;
  String _height = "170";
  String _weight = "70";
  String _gender = "male";
  String _goal = "maintenance";
  String _activity = "moderate";
  String _diet = 'any';

  bool _saving = false;

  final List<String> _heightOptions =
      List.generate(151, (i) => (i + 100).toString());
  final List<String> _weightOptions =
      List.generate(171, (i) => (i + 30).toString());

  @override
  void initState() {
    super.initState();
    if (widget.name != null && widget.name!.isNotEmpty) {
      _nameCtrl.text = widget.name!;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _next() {
    if (_step == 0) {
      if (_nameCtrl.text.trim().isEmpty) {
        _snack("Name is required");
        return;
      }
      if (_dob == null) {
        _snack("Please select your date of birth");
        return;
      }
    }
    if (_step < 2) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  void _back() {
    if (_step > 0) setState(() => _step--);
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: _navy,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      if (!mounted) return;
      await _registerUser();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _registerUser() async {
    final dobString = _dob != null
        ? _dob!.year.toString().padLeft(4, '0') +
            '-' +
            _dob!.month.toString().padLeft(2, '0') +
            '-' +
            _dob!.day.toString().padLeft(2, '0') +
            'T00:00:00.000Z'
        : "";

    final UserRegisterData data = await ApiCall().register(
      _nameCtrl.text,
      widget.email,
      widget.password,
      dobString,
      _gender,
      _height,
      _weight,
      _activity,
      _goal,
      firebaseUid: widget.password,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("isRegisterComplete", true);
    await prefs.setString("token", data.token!);
    await prefs.setString("id", data.user!.id!);
    await prefs.setString("email", widget.email);
    await prefs.setString("dietPreference", _diet);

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

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isLast = _step == 2;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: _ink,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: _step > 0
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                color: _ink,
                onPressed: _back,
              )
            : const SizedBox(),
        title: Text(
          AppLocalizations.of(context).profileSetup,
          style: TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // ── Step progress bar ──────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
            child: _StepProgressBar(step: _step),
          ),

          // ── Step content ───────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Step headline
                  Text(
                    _buildStepTitles(context)[_step],
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _stepSubtitles[_step],
                    style: const TextStyle(
                      fontSize: 14,
                      color: _muted,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildStep(),
                  // Extra bottom padding so content clears the bottom sheet
                  const SizedBox(height: 120),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomSheet: _BottomBar(
        step: _step,
        isLast: isLast,
        saving: _saving,
        onNext: _saving ? null : _next,
        onBack: _step > 0 ? _back : null,
      ),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case 0:
        return _stepBasic();
      case 1:
        return _stepGoals();
      case 2:
        return _stepLifestyle();
      default:
        return const SizedBox();
    }
  }

  // ── Step 1: Basic ──────────────────────────────────────────────────────────
  Widget _stepBasic() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InputField(
          controller: _nameCtrl,
          hintText: AppLocalizations.of(context).fullName,
          prefixIcon: Icons.person_outline,
        ),
        const SizedBox(height: 14),

        // Gender row
        _FieldLabel(text: AppLocalizations.of(context).gender),
        const SizedBox(height: 8),
        Row(
          children: ["male", "female", "other"].map((g) {
            final sel = _gender == g;
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _gender = g),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: sel ? const Color(0xFFE6F4EE) : _white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: sel ? _green : _border,
                      width: sel ? 1.5 : 1.0,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    g[0].toUpperCase() + g.substring(1),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: sel ? _green : _muted,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 14),

        // DOB picker
        _FieldLabel(text: AppLocalizations.of(context).dateOfBirth),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _dob ?? DateTime(2000, 1, 1),
              firstDate: DateTime(1920),
              lastDate: DateTime.now().subtract(const Duration(days: 365 * 5)),
              builder: (ctx, child) => Theme(
                data: Theme.of(ctx).copyWith(
                  colorScheme: const ColorScheme.light(
                    primary: _green,
                    onPrimary: _white,
                  ),
                ),
                child: child!,
              ),
            );
            if (picked != null) setState(() => _dob = picked);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            decoration: BoxDecoration(
              color: _white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                const Icon(Icons.cake_outlined, color: _green, size: 20),
                const SizedBox(width: 12),
                Text(
                  _dob == null
                      ? AppLocalizations.of(context).selectDateOfBirth
                      : (_dob!.day < 10 ? '0' : '') +
                          _dob!.day.toString() +
                          '/' +
                          (_dob!.month < 10 ? '0' : '') +
                          _dob!.month.toString() +
                          '/' +
                          _dob!.year.toString(),
                  style: TextStyle(
                    fontSize: 14,
                    color: _dob == null ? _muted : _ink,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Height + Weight
        Row(
          children: [
            Expanded(
              child: _V3Dropdown(
                label: AppLocalizations.of(context).heightCm,
                value: _height,
                items: _heightOptions,
                onChanged: (v) => setState(() => _height = v),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _V3Dropdown(
                label: AppLocalizations.of(context).weightKg,
                value: _weight,
                items: _weightOptions,
                onChanged: (v) => setState(() => _weight = v),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Step 2: Goals ──────────────────────────────────────────────────────────
  Widget _stepGoals() {
    final goals = [
      (
        'weight_loss',
        AppLocalizations.of(context).weightLoss,
        Icons.trending_down_rounded,
        AppLocalizations.of(context).burnFatGoal
      ),
      (
        'maintenance',
        AppLocalizations.of(context).maintain,
        Icons.balance_rounded,
        AppLocalizations.of(context).maintainWeightGoal
      ),
      (
        'muscle_gain',
        AppLocalizations.of(context).muscleGain,
        Icons.fitness_center_rounded,
        AppLocalizations.of(context).buildMuscleGoal
      ),
      (
        'keto',
        AppLocalizations.of(context).keto,
        Icons.local_fire_department_rounded,
        AppLocalizations.of(context).ketoDietGoal
      ),
      (
        'intermittent_fasting',
        AppLocalizations.of(context).intermittentFasting,
        Icons.schedule_rounded,
        AppLocalizations.of(context).intermittentFastingGoal
      ),
    ];

    return Column(
      children: goals.map((g) {
        final (value, label, icon, subtitle) = g;
        final sel = _goal == value;
        return GestureDetector(
          onTap: () => setState(() => _goal = value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: sel ? const Color(0xFFE6F4EE) : _white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: sel ? _green : _border,
                width: sel ? 1.5 : 1.0,
              ),
              boxShadow: sel
                  ? [
                      const BoxShadow(
                        color: Color(0x1400834A),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: sel ? _green : const Color(0xFFEEF0EB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: sel ? _white : _muted,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: sel ? _green : _ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: _muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (sel)
                  const Icon(Icons.check_circle_rounded,
                      color: _green, size: 22),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Step 3: Lifestyle ──────────────────────────────────────────────────────
  Widget _stepLifestyle() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _V3Dropdown(
          label: AppLocalizations.of(context).activityLevel,
          value: _activity,
          items: const [
            'sedentary',
            'light',
            'moderate',
            'active',
            'very-active'
          ],
          onChanged: (v) => setState(() => _activity = v),
        ),
        const SizedBox(height: 20),
        _FieldLabel(text: AppLocalizations.of(context).dietPreferenceLabel),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: {
            'any': AppLocalizations.of(context).any,
            'halal': AppLocalizations.of(context).halal,
            'veg': AppLocalizations.of(context).veg,
            'non-veg': AppLocalizations.of(context).nonVeg,
            'keto': AppLocalizations.of(context).keto,
          }.entries.map((e) {
            final sel = _diet == e.key;
            return GestureDetector(
              onTap: () => setState(() => _diet = e.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: sel ? const Color(0xFFE6F4EE) : _white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: sel ? _green : _border,
                    width: sel ? 1.5 : 1.0,
                  ),
                ),
                child: Text(
                  e.value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: sel ? _green : _muted,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Local widgets
// ─────────────────────────────────────────────────────────────────────────────

class _StepProgressBar extends StatelessWidget {
  final int step;
  const _StepProgressBar({required this.step});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(3, (i) {
        final done = i <= step;
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
            height: 5,
            decoration: BoxDecoration(
              color: done ? _green : _border,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        );
      }),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int step;
  final bool isLast;
  final bool saving;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const _BottomBar({
    required this.step,
    required this.isLast,
    required this.saving,
    required this.onNext,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        14 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: const BoxDecoration(
        color: _white,
        boxShadow: [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Pill + Arrow button
          SizedBox(
            height: 58,
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onNext,
              style: ElevatedButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: _white,
                shadowColor: const Color(0x4000834A),
                elevation: 4,
                shape: const StadiumBorder(),
              ),
              child: saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(_white),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Left spacer (mirrors arrow width for centering)
                        const SizedBox(width: 28),
                        Text(
                          isLast ? "Finish" : AppLocalizations.of(context).next,
                          style: const TextStyle(
                            color: _white,
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            letterSpacing: 0.2,
                          ),
                        ),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: _white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.arrow_forward_rounded,
                            color: _white,
                            size: 16,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          // Back link
          if (onBack != null) ...[
            const SizedBox(height: 6),
            TextButton(
              onPressed: onBack,
              style: TextButton.styleFrom(
                minimumSize: const Size(double.infinity, 36),
              ),
              child: Text(
                AppLocalizations.of(context).back,
                style: TextStyle(
                  color: _muted,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel({required this.text});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: _muted,
          letterSpacing: 0.4,
        ),
      );
}

class _V3Dropdown extends StatelessWidget {
  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String> onChanged;

  const _V3Dropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FieldLabel(text: label),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: _white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                dropdownColor: _white,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                items: items
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
                onChanged: (v) => onChanged(v!),
              ),
            ),
          ),
        ],
      );
}
