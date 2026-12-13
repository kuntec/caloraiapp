import 'package:calorai/api/api_call.dart';
import 'package:calorai/constants/utility.dart';
import 'package:calorai/models/UserRegisterData.dart';
import 'package:calorai/screens/v3/bmi/v3_bmi_screen.dart';
import 'package:calorai/screens/v3/workout/v3_workout_generator.dart';
import 'package:calorai/screens/v3/report/v3_weekly_report_screen.dart';
import 'package:calorai/screens/v3/challenges/v3_challenges_screen.dart';
import 'package:calorai/screens/v3/setting_screen.dart';
import 'package:calorai/screens/v3/v3_splash_screen.dart';
import 'package:calorai/widgets/editable_round_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
// V3 color tokens (duplicated here to keep screen self-contained)
// ─────────────────────────────────────────────────────────────────────────────
const _green = Color(0xFF00834A);
const _navy = Color(0xFF243C85);
const _muted = Color(0xFF62708E);
const _ink = Color(0xFF101116);
const _bg = Color(0xFFF6F8F3);
const _white = Color(0xFFFFFFFF);
const _red = Color(0xFFE53935);
const _border = Color(0xFFDDE3D5);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  String _goal = "maintenance";
  String _activity = "moderate";
  String _diet = 'halal';

  int _planDurationWeeks = 8;
  int _mealsPerDay = 3;

  // For BMI screen pre-fill
  String? _gender;
  DateTime? _dateOfBirth;

  bool _saving = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");
      final savedDiet = prefs.getString("dietPreference") ??
          AppLocalizations.of(context).halal;
      final savedPlanWeeks = prefs.getInt("planDurationWeeks") ?? 8;
      final savedMeals = prefs.getInt("mealsPerDay") ?? 3;

      if (token != null) {
        final data = await ApiCall().getMe(token);
        if (mounted) {
          if (data.user?.profile != null) {
            final p = data.user!.profile!;
            _nameCtrl.text = p.fullName?.toString() ?? '';
            _contactCtrl.text =
                data.user?.email?.toString() ?? prefs.getString("email") ?? '';
            _heightCtrl.text = p.heightCm?.toString() ?? '';
            _weightCtrl.text = p.weightKg?.toString() ?? '';
            _gender = p.gender?.toString();
            try {
              if (p.dateOfBirth != null) {
                _dateOfBirth = DateTime.parse(p.dateOfBirth.toString());
              }
            } catch (_) {}

            const validGoals = [
              'weight_loss',
              'muscle_gain',
              'maintenance',
              'keto',
              'intermittent_fasting'
            ];
            const validActivity = [
              'sedentary',
              'light',
              'moderate',
              'active',
              'very-active'
            ];
            final apiGoal = p.goalType?.toString() ?? '';
            final apiActivity = p.activityLevel?.toString() ?? '';
            _goal = validGoals.contains(apiGoal) ? apiGoal : 'maintenance';
            _activity =
                validActivity.contains(apiActivity) ? apiActivity : 'moderate';
          } else {
            _contactCtrl.text = prefs.getString("email") ?? '';
          }
          _diet = savedDiet;
          _planDurationWeeks = savedPlanWeeks;
          _mealsPerDay = savedMeals;
          setState(() => _loading = false);
        }
      } else {
        if (mounted) setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token") ?? '';

      await prefs.setString("dietPreference", _diet);
      await prefs.setInt("planDurationWeeks", _planDurationWeeks);
      await prefs.setInt("mealsPerDay", _mealsPerDay);
      if (prefs.getString("planStartDate") == null) {
        await prefs.setString(
          "planStartDate",
          DateTime.now().toIso8601String().substring(0, 10),
        );
      }

      await ApiCall().updateProfile(
        token: token,
        fullName: _nameCtrl.text.trim(),
        heightCm: _heightCtrl.text.trim(),
        weightKg: _weightCtrl.text.trim(),
        activityLevel: _activity,
        goalType: _goal,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).profileSaved),
          backgroundColor: _green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Save failed: \$e")),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await FirebaseAuth.instance.signOut();
    if (mounted) MyUtility.removePage(context, V3SplashScreen());
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: _ink,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          AppLocalizations.of(context).myProfile,
          style: TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        iconTheme: const IconThemeData(color: _ink),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            color: _navy,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingScreen()),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _green))
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Avatar + name header ─────────────────────────────
                    Center(
                      child: Column(
                        children: [
                          EditableRoundImage(
                            imageUrl:
                                FirebaseAuth.instance.currentUser?.photoURL ??
                                    '',
                            size: 88,
                            name: _nameCtrl.text,
                            onEdit: () {},
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _nameCtrl.text.isNotEmpty
                                ? _nameCtrl.text
                                : "Your Name",
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _contactCtrl.text,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: _muted,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ── Basic Details ────────────────────────────────────
                    _SectionLabel(
                        label: AppLocalizations.of(context).basicDetails),
                    const SizedBox(height: 8),
                    _Card(
                      child: Column(
                        children: [
                          _V3Field(
                            controller: _nameCtrl,
                            hint: AppLocalizations.of(context).fullName,
                            icon: Icons.person_outline,
                          ),
                          const SizedBox(height: 12),
                          _V3Field(
                            controller: _contactCtrl,
                            hint: AppLocalizations.of(context).email,
                            icon: Icons.email_outlined,
                            readOnly: true,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _V3Field(
                                  controller: _heightCtrl,
                                  hint: AppLocalizations.of(context).heightCm,
                                  icon: Icons.height,
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _V3Field(
                                  controller: _weightCtrl,
                                  hint: AppLocalizations.of(context).weightKg,
                                  icon: Icons.monitor_weight_outlined,
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ── Preferences ──────────────────────────────────────
                    _SectionLabel(
                        label: AppLocalizations.of(context).preferences),
                    const SizedBox(height: 8),
                    _Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _V3Dropdown(
                            label: AppLocalizations.of(context).goal,
                            value: _goal,
                            items: const [
                              'weight_loss',
                              'muscle_gain',
                              'maintenance',
                              'keto',
                              'intermittent_fasting'
                            ],
                            onChanged: (v) => setState(() => _goal = v),
                          ),
                          const SizedBox(height: 14),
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
                          const SizedBox(height: 14),
                          Text(
                            AppLocalizations.of(context).dietPreferenceLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _muted,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _V3Chip(
                                text: AppLocalizations.of(context).halal,
                                selected: _diet == 'halal',
                                onTap: () => setState(() => _diet = 'halal'),
                              ),
                              _V3Chip(
                                text: AppLocalizations.of(context).veg,
                                selected: _diet == 'veg',
                                onTap: () => setState(() => _diet = 'veg'),
                              ),
                              _V3Chip(
                                text: AppLocalizations.of(context).nonVeg,
                                selected: _diet == 'non-veg',
                                onTap: () => setState(() => _diet = 'non-veg'),
                              ),
                              _V3Chip(
                                text: AppLocalizations.of(context).keto,
                                selected: _diet == 'keto',
                                onTap: () => setState(() => _diet = 'keto'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ── Plan Settings ────────────────────────────────────
                    _SectionLabel(
                        label: AppLocalizations.of(context).planSettings),
                    const SizedBox(height: 8),
                    _Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            AppLocalizations.of(context).planDurationLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _muted,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [4, 8, 12, 16]
                                .map((w) => _V3Chip(
                                      text: "$w weeks",
                                      selected: _planDurationWeeks == w,
                                      onTap: () => setState(
                                          () => _planDurationWeeks = w),
                                    ))
                                .toList(),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            AppLocalizations.of(context).mealsPerDayLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _muted,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [2, 3, 4, 5]
                                .map((m) => _V3Chip(
                                      text: "$m meals",
                                      selected: _mealsPerDay == m,
                                      onTap: () =>
                                          setState(() => _mealsPerDay = m),
                                    ))
                                .toList(),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ── BMI Calculator entry ─────────────────────────────
                    _SectionLabel(label: 'HEALTH TOOLS'),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () {
                        // Calculate age from dateOfBirth
                        int? age;
                        if (_dateOfBirth != null) {
                          final now = DateTime.now();
                          age = now.year - _dateOfBirth!.year;
                          if (now.month < _dateOfBirth!.month ||
                              (now.month == _dateOfBirth!.month &&
                                  now.day < _dateOfBirth!.day)) {
                            age--;
                          }
                        }
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => V3BmiScreen(
                              initialHeightCm:
                                  double.tryParse(_heightCtrl.text),
                              initialWeightKg:
                                  double.tryParse(_weightCtrl.text),
                              initialAge: age,
                              initialGender: _gender,
                            ),
                          ),
                        );
                      },
                      child: _Card(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE6F4EE),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.monitor_weight_outlined,
                                color: _green,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'BMI Calculator',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: _ink,
                                      fontSize: 15,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Body mass index & sleep calorie burn',
                                    style: TextStyle(
                                        fontSize: 12, color: _muted),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded,
                                color: _muted),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // ── Workout Generator entry ──────────────────────────
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const V3WorkoutGeneratorScreen(),
                        ),
                      ),
                      child: _Card(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.fitness_center_rounded,
                                color: Color(0xFF6366F1),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Workout Generator',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: _ink,
                                      fontSize: 15,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'AI-generated weekly workout plan',
                                    style: TextStyle(fontSize: 12, color: _muted),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: _muted),
                          ],
                        ),
                      ),
                    ),


                    const SizedBox(height: 10),

                    // ── Weekly Report entry ──────────────────────────────
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const V3WeeklyReportScreen(),
                        ),
                      ),
                      child: _Card(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF059669).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.bar_chart_rounded,
                                color: Color(0xFF059669),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'AI Weekly Report',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: _ink,
                                      fontSize: 15,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'AI-powered nutrition insights',
                                    style: TextStyle(fontSize: 12, color: _muted),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: _muted),
                          ],
                        ),
                      ),
                    ),


                    const SizedBox(height: 10),

                    // ── Social Challenges ─────────────────────────────────
                    GestureDetector(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const V3ChallengesScreen())),
                      child: _Card(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E3A5F),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.emoji_events_rounded, color: Color(0xFF60A5FA), size: 22),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Social Challenges',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: _ink,
                                      fontSize: 15,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Compete with friends on fitness goals',
                                    style: TextStyle(fontSize: 12, color: _muted),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: _muted),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Save button ──────────────────────────────────────
                    _GreenButton(
                      text: _saving ? "Saving…" : "Save Changes",
                      enabled: !_saving,
                      onPressed: _saveProfile,
                    ),

                    const SizedBox(height: 12),

                    // ── Logout button ────────────────────────────────────
                    SizedBox(
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: _logout,
                        icon: const Icon(Icons.logout_rounded, color: _red),
                        label: Text(
                          AppLocalizations.of(context).logOut,
                          style: TextStyle(
                            color: _red,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: _red, width: 1.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          backgroundColor: const Color(0xFFFFF0F0),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Local widgets
// ─────────────────────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Text(
        label.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: _muted,
          letterSpacing: 0.8,
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              blurRadius: 16,
              offset: Offset(0, 4),
              color: Color(0x0A000000),
            ),
          ],
        ),
        child: child,
      );
}

class _V3Dropdown extends StatelessWidget {
  const _V3Dropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _muted,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: _bg,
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

class _V3Chip extends StatelessWidget {
  const _V3Chip({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFE6F4EE) : _white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? _green : _border,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? _green : _muted,
            ),
          ),
        ),
      );
}

class _V3Field extends StatelessWidget {
  const _V3Field({
    required this.controller,
    required this.hint,
    required this.icon,
    this.keyboardType,
    this.readOnly = false,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final TextInputType? keyboardType;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      readOnly: readOnly,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 14, color: _ink),
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFFECEFE8),
        hintText: hint,
        hintStyle: const TextStyle(color: _muted, fontSize: 13),
        prefixIcon: Icon(icon, color: _green, size: 20),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _green, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      ),
    );
  }
}

class _GreenButton extends StatelessWidget {
  const _GreenButton({
    required this.text,
    required this.enabled,
    required this.onPressed,
  });

  final String text;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 54,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: enabled
                ? const LinearGradient(
                    colors: [Color(0xFF00834A), Color(0xFF00A85A)],
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                  )
                : null,
            color: enabled ? null : _border,
            borderRadius: BorderRadius.circular(14),
            boxShadow: enabled
                ? const [
                    BoxShadow(
                      color: Color(0x3300834A),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: ElevatedButton(
            onPressed: enabled ? onPressed : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              text,
              style: const TextStyle(
                color: _white,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
        ),
      );
}
