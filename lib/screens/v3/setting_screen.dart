import 'dart:convert';

import 'package:calorai/api/api_call.dart';
import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/authenticate/auth_choice_screen.dart';
import 'package:calorai/screens/sources_screen.dart';
import 'package:calorai/screens/v3/subscription_page.dart';
import 'package:calorai/services/locale_service.dart';
import 'package:calorai/services/notification_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';

// ─────────────────────────────────────────────────────────────────────────────
// V3 color tokens
// ─────────────────────────────────────────────────────────────────────────────
const _green = Color(0xFF00834A);
const _navy = Color(0xFF243C85);
const _muted = Color(0xFF62708E);
const _ink = Color(0xFF101116);
const _bg = Color(0xFFF6F8F3);
const _white = Color(0xFFFFFFFF);
const _red = Color(0xFFE53935);

class SettingScreen extends StatefulWidget {
  const SettingScreen({super.key});

  @override
  State<SettingScreen> createState() => _SettingScreenState();
}

class _SettingScreenState extends State<SettingScreen> {
  bool _isPremium = false;
  bool _loadingSubscription = true;
  bool _deletingAccount = false;
  String _appVersion = '';
  String? _activePlanLabel;

  DateTime? _trialExpiryDate;
  bool _trialExpired = false;
  int _trialDaysLeft = 0;

  bool _notifBreakfast = true;
  bool _notifLunch = true;
  bool _notifDinner = true;
  bool _notifWater = true;

  int _waterCupMl = 250;

  @override
  void initState() {
    super.initState();
    _checkSubscription();
    _loadReminderPrefs();
    _loadVersion();
  }

  Future<void> _loadReminderPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notifBreakfast = prefs.getBool(NotificationService.kBreakfast) ?? true;
      _notifLunch = prefs.getBool(NotificationService.kLunch) ?? true;
      _notifDinner = prefs.getBool(NotificationService.kDinner) ?? true;
      _notifWater = prefs.getBool(NotificationService.kWater) ?? true;
      _waterCupMl = prefs.getInt('waterCupMl') ?? 250;
    });
  }

  Future<void> _toggleReminder(String key, bool value) async {
    if (value) await NotificationService.requestPermissions();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    await NotificationService.scheduleAllReminders();
    if (!mounted) return;
    setState(() {
      switch (key) {
        case NotificationService.kBreakfast:
          _notifBreakfast = value;
        case NotificationService.kLunch:
          _notifLunch = value;
        case NotificationService.kDinner:
          _notifDinner = value;
        case NotificationService.kWater:
          _notifWater = value;
      }
    });
  }

  Future<void> _showWaterCupPicker() async {
    const options = [100, 150, 200, 250, 300, 350, 400, 500];
    final picked = await showModalBottomSheet<int>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      backgroundColor: _white,
      builder: (_) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDDE3D5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  AppLocalizations.of(context).waterPerEntry,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ...options.map((ml) => ListTile(
                            title: Text(
                              '$ml ml',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: _ink,
                              ),
                            ),
                            trailing: _waterCupMl == ml
                                ? const Icon(Icons.check_circle_rounded,
                                    color: _green)
                                : null,
                            onTap: () => Navigator.pop(_, ml),
                          )),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (picked != null && picked != _waterCupMl) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('waterCupMl', picked);
      if (mounted) setState(() => _waterCupMl = picked);
    }
  }

  Future<void> _checkSubscription() async {
    try {
      final results = await Future.wait([
        Purchases.getCustomerInfo(),
        _fetchTrialStatus(),
      ]);
      final info = results[0] as CustomerInfo;
      final trial = results[1] as Map<String, dynamic>?;

      if (mounted) {
        String? label;
        if (info.activeSubscriptions.isNotEmpty) {
          final id = info.activeSubscriptions.first.toLowerCase();
          if (id.contains('annual') ||
              id.contains('yearly') ||
              id.contains('year')) {
            label = 'Annual Plan';
          } else if (id.contains('monthly') || id.contains('month')) {
            label = 'Monthly Plan';
          } else {
            label = 'Premium';
          }
        }

        DateTime? expiry;
        bool expired = false;
        int daysLeft = 0;
        if (trial != null && trial['trialStartDate'] != null) {
          final expiryStr = trial['trialExpiryDate'] as String?;
          if (expiryStr != null) expiry = DateTime.tryParse(expiryStr);
          expired = trial['trialExpired'] == true;
          if (expiry != null && !expired) {
            daysLeft = expiry.difference(DateTime.now()).inDays;
            if (daysLeft < 0) daysLeft = 0;
          }
        }
        setState(() {
          _isPremium = info.entitlements.active.isNotEmpty;
          _activePlanLabel = label;
          _trialExpiryDate = expiry;
          _trialExpired = expired;
          _trialDaysLeft = daysLeft;
          _loadingSubscription = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingSubscription = false);
    }
  }

  Future<Map<String, dynamic>?> _fetchTrialStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      if (token.isEmpty) return null;
      final response = await http.get(
        Uri.parse(APIResource.TRIAL_STATUS),
        headers: {'Authorization': 'Bearer \$token'},
      ).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _manageSubscription() async {
    final uri = Uri.parse('https://apps.apple.com/account/subscriptions');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted)
      setState(() => _appVersion = 'v${info.version} (${info.buildNumber})');
  }

  Future<void> _signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthChoiceScreen()),
      (_) => false,
    );
  }

  Future<void> _resetForTesting() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _V3Dialog(
        title: 'Reset for Testing',
        body:
            'This clears all local data and deletes the Firebase auth account '
            'so you can re-register with the same Google / Apple account.\n\n'
            'Backend data is NOT deleted.\n\n'
            'This option only appears in debug builds.',
        confirmLabel: 'Reset',
        confirmColor: const Color(0xFFFF7100),
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
      try {
        await FirebaseAuth.instance.currentUser?.delete();
      } on FirebaseAuthException catch (e) {
        if (e.code == 'requires-recent-login') {
          await FirebaseAuth.instance.signOut();
        }
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Reset complete — register again as a new user'),
          backgroundColor: _green,
        ),
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const AuthChoiceScreen()),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reset failed: \$e')),
      );
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _V3Dialog(
        title: AppLocalizations.of(context).deleteAccount,
        body: 'This will permanently delete your account and all your data — '
            'calorie logs, meal history, workouts, and profile. '
            'This action cannot be undone.',
        confirmLabel: 'Delete My Account',
        confirmColor: _red,
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deletingAccount = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      await ApiCall().deleteAccount(token);

      try {
        await FirebaseAuth.instance.currentUser?.delete();
      } on FirebaseAuthException catch (e) {
        if (e.code == 'requires-recent-login') {}
      }
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
      await FirebaseAuth.instance.signOut();
      await prefs.clear();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your account has been deleted.')),
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const AuthChoiceScreen()),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _deletingAccount = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not delete account: ${e.toString().replaceFirst("Exception: ", "")}',
          ),
        ),
      );
    }
  }

  // ── Language ──────────────────────────────────────────────────────────────
  Future<void> _showLanguagePicker() async {
    final current = localeNotifier.value?.languageCode ?? '';
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      backgroundColor: _white,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDDE3D5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'Language',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // "Device default" option
                      ListTile(
                        title: const Text(
                          '📱  Device Default',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: _ink),
                        ),
                        trailing: current.isEmpty
                            ? const Icon(Icons.check_circle_rounded,
                                color: _green)
                            : null,
                        onTap: () async {
                          await clearLocale();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      ),
                      const Divider(height: 1, indent: 16),
                      ...localeLabels.entries.map((entry) => ListTile(
                            title: Text(
                              entry.value,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: _ink),
                            ),
                            trailing: current == entry.key
                                ? const Icon(Icons.check_circle_rounded,
                                    color: _green)
                                : null,
                            onTap: () async {
                              await setLocale(Locale(entry.key));
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                          )),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          backgroundColor: _bg,
          appBar: AppBar(
            backgroundColor: _bg,
            foregroundColor: _ink,
            elevation: 0,
            surfaceTintColor: Colors.transparent,
            title: Text(
              AppLocalizations.of(context).settings,
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            centerTitle: true,
            iconTheme: const IconThemeData(color: _ink),
          ),
          body: ListView(
            children: [
              const SizedBox(height: 8),

              // ── Subscription ───────────────────────────────────────────
              _SectionHeader(title: AppLocalizations.of(context).subscription),
              if (_loadingSubscription)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child:
                      Center(child: CircularProgressIndicator(color: _green)),
                )
              else if (_isPremium)
                _SettingsTile(
                  icon: Icons.verified_rounded,
                  iconColor: _green,
                  title: _activePlanLabel ?? 'Premium Active',
                  subtitle: 'Tap to manage or cancel in the App Store',
                  onTap: _manageSubscription,
                  trailing: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F4EE),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF80C8A5)),
                    ),
                    child: const Text(
                      'Active',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _green,
                      ),
                    ),
                  ),
                )
              else ...[
                if (_trialExpiryDate != null)
                  _TrialBanner(
                    daysLeft: _trialDaysLeft,
                    expiryDate: _trialExpiryDate!,
                    expired: _trialExpired,
                    onSubscribe: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SubscriptionPage(showSkip: false),
                      ),
                    ).then((_) => _checkSubscription()),
                  ),
                _SettingsTile(
                  icon: Icons.star_rounded,
                  iconColor: const Color(0xFFFF7100),
                  title: AppLocalizations.of(context).getPremium,
                  subtitle: AppLocalizations.of(context).unlockAllFeatures,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SubscriptionPage(showSkip: false),
                    ),
                  ).then((_) => _checkSubscription()),
                ),
                _SettingsTile(
                  icon: Icons.restore_rounded,
                  iconColor: _muted,
                  title: AppLocalizations.of(context).restorePurchases,
                  subtitle: AppLocalizations.of(context).alreadySubscribed,
                  onTap: () async {
                    try {
                      final info = await Purchases.restorePurchases();
                      if (!mounted) return;
                      final active = info.entitlements.active.isNotEmpty;
                      setState(() => _isPremium = active);
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(active
                            ? 'Purchases restored!'
                            : 'No active purchases found.'),
                        backgroundColor: active ? _green : null,
                      ));
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Restore failed: \$e')),
                      );
                    }
                  },
                ),
              ],

              const SizedBox(height: 20),

              // ── Language ───────────────────────────────────────────────
              _SectionHeader(title: 'Language'),
              ValueListenableBuilder<Locale?>(
                valueListenable: localeNotifier,
                builder: (context, locale, _) {
                  final code = locale?.languageCode ?? '';
                  final label = code.isEmpty
                      ? '📱  Device Default'
                      : (localeLabels[code] ?? code);
                  return _SettingsTile(
                    icon: Icons.language_rounded,
                    iconColor: _green,
                    title: 'Language',
                    subtitle: label,
                    onTap: _showLanguagePicker,
                  );
                },
              ),

              const SizedBox(height: 20),

              // ── Reminders ──────────────────────────────────────────────
              _SectionHeader(title: AppLocalizations.of(context).reminders),
              _ReminderTile(
                icon: Icons.free_breakfast_outlined,
                title: AppLocalizations.of(context).breakfastReminder,
                subtitle: AppLocalizations.of(context).breakfastTime,
                value: _notifBreakfast,
                onChanged: (v) =>
                    _toggleReminder(NotificationService.kBreakfast, v),
              ),
              _ReminderTile(
                icon: Icons.lunch_dining_outlined,
                title: AppLocalizations.of(context).lunchReminder,
                subtitle: AppLocalizations.of(context).lunchTime,
                value: _notifLunch,
                onChanged: (v) =>
                    _toggleReminder(NotificationService.kLunch, v),
              ),
              _ReminderTile(
                icon: Icons.dinner_dining_outlined,
                title: AppLocalizations.of(context).dinnerReminder,
                subtitle: AppLocalizations.of(context).dinnerTime,
                value: _notifDinner,
                onChanged: (v) =>
                    _toggleReminder(NotificationService.kDinner, v),
              ),
              _ReminderTile(
                icon: Icons.water_drop_outlined,
                title: AppLocalizations.of(context).waterReminders,
                subtitle: AppLocalizations.of(context).waterReminderTime,
                value: _notifWater,
                onChanged: (v) =>
                    _toggleReminder(NotificationService.kWater, v),
              ),
              _SettingsTile(
                icon: Icons.water_drop_rounded,
                iconColor: const Color(0xFF2196F3),
                title: AppLocalizations.of(context).waterPerEntry,
                subtitle:
                    AppLocalizations.of(context).waterPerEntry_ml(_waterCupMl),
                onTap: _showWaterCupPicker,
              ),

              const SizedBox(height: 20),

              // ── Account ────────────────────────────────────────────────
              _SectionHeader(title: AppLocalizations.of(context).account),
              _SettingsTile(
                icon: Icons.logout_rounded,
                iconColor: _muted,
                title: AppLocalizations.of(context).signOut,
                subtitle: AppLocalizations.of(context).signOutSubtitle,
                onTap: _signOut,
              ),

              const SizedBox(height: 16),
              if (_appVersion.isNotEmpty)
                Center(
                  child: Text(
                    _appVersion,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                  ),
                ),
              const SizedBox(height: 20),

              // ── Danger Zone ────────────────────────────────────────────
              _SectionHeader(title: AppLocalizations.of(context).dangerZone),
              _SettingsTile(
                icon: Icons.delete_forever_rounded,
                iconColor: _red,
                title: AppLocalizations.of(context).deleteAccount,
                subtitle: AppLocalizations.of(context).deleteAccountSubtitle,
                titleColor: _red,
                onTap: _deletingAccount ? () {} : _confirmDeleteAccount,
              ),

              const SizedBox(height: 20),

              // ── Legal ──────────────────────────────────────────────────
              _SectionHeader(title: AppLocalizations.of(context).legal),
              _SettingsTile(
                icon: Icons.science_outlined,
                iconColor: _navy,
                title: AppLocalizations.of(context).scientificSources,
                subtitle:
                    'Research & guidelines behind our health calculations',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SourcesScreen()),
                ),
              ),
              _SettingsTile(
                icon: Icons.privacy_tip_outlined,
                iconColor: _muted,
                title: AppLocalizations.of(context).privacyPolicy,
                subtitle: 'How we handle your data',
                onTap: () async {
                  final uri = Uri.parse('https://www.calorai.app/privacy');
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
              ),
              _SettingsTile(
                icon: Icons.description_outlined,
                iconColor: _muted,
                title: AppLocalizations.of(context).termsOfService,
                subtitle: 'Our terms and conditions',
                onTap: () async {
                  final uri = Uri.parse('https://www.calorai.app/terms');
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
              ),

              const SizedBox(height: 20),

              // ── Apple Health ───────────────────────────────────────────
              _SectionHeader(title: AppLocalizations.of(context).appleHealth),
              _SettingsTile(
                icon: Icons.favorite_rounded,
                iconColor: _red,
                title: AppLocalizations.of(context).healthDataAccess,
                subtitle: 'CalorAI reads your Step Count from Apple Health. '
                    'No health data is uploaded to our servers.',
                onTap: () async {
                  final uri = Uri.parse('x-apple-health://');
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri);
                  } else {
                    final settingsUri = Uri.parse('app-settings:');
                    if (await canLaunchUrl(settingsUri)) {
                      await launchUrl(settingsUri);
                    }
                  }
                },
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text(
                  'To change Health access: Settings → Privacy & Security → Health → CalorAI.',
                  style: TextStyle(fontSize: 11, color: _muted),
                ),
              ),

              const SizedBox(height: 20),

              // ── Debug (debug builds only) ──────────────────────────────
              if (kDebugMode) ...[
                _SectionHeader(title: 'Developer'),
                _SettingsTile(
                  icon: Icons.bug_report_outlined,
                  iconColor: const Color(0xFFFF7100),
                  title: 'Reset for Testing',
                  subtitle: 'Clear local data & delete Firebase account',
                  onTap: _resetForTesting,
                ),
              ],

              const SizedBox(height: 40),
            ],
          ),
        ),
        if (_deletingAccount)
          Container(
            color: Colors.black45,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: _white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: _green),
                    SizedBox(height: 16),
                    Text(
                      'Deleting your account…',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Local widgets
// ─────────────────────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Text(
          title.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: _muted,
            letterSpacing: 0.8,
          ),
        ),
      );
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;
  final Color? titleColor;

  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.titleColor,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 1),
        color: _white,
        child: ListTile(
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: titleColor ?? _ink,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
          trailing: trailing ??
              const Icon(Icons.chevron_right_rounded, color: _muted),
          onTap: onTap,
        ),
      );
}

class _ReminderTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ReminderTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 1),
        color: _white,
        child: ListTile(
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _green.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: _green, size: 20),
          ),
          title: Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: _ink,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
          trailing: Switch.adaptive(
            value: value,
            activeColor: _green,
            onChanged: onChanged,
          ),
        ),
      );
}

class _V3Dialog extends StatelessWidget {
  final String title;
  final String body;
  final String confirmLabel;
  final Color confirmColor;

  const _V3Dialog({
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.confirmColor,
  });

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: _white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
        content: Text(
          body,
          style: const TextStyle(fontSize: 14, color: _muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: _muted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              confirmLabel,
              style: TextStyle(
                color: confirmColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Trial Banner
// ─────────────────────────────────────────────────────────────────────────────
class _TrialBanner extends StatelessWidget {
  final int daysLeft;
  final DateTime expiryDate;
  final bool expired;
  final VoidCallback onSubscribe;

  const _TrialBanner({
    required this.daysLeft,
    required this.expiryDate,
    required this.expired,
    required this.onSubscribe,
  });

  static String _monthName(int month) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return months[month];
  }

  @override
  Widget build(BuildContext context) {
    final Color bgColor;
    final Color borderColor;
    final Color iconColor;
    final String headline;
    final String subline;
    final IconData icon;

    if (expired) {
      bgColor = const Color(0xFFFFF0F0);
      borderColor = const Color(0xFFE89090);
      iconColor = _red;
      icon = Icons.timer_off_rounded;
      headline = 'Your free trial has ended';
      subline = 'Subscribe now to continue using CalorAI.';
    } else if (daysLeft <= 2) {
      bgColor = const Color(0xFFFFF8E1);
      borderColor = const Color(0xFFFFCC80);
      iconColor = const Color(0xFFE65100);
      icon = Icons.warning_amber_rounded;
      headline = daysLeft == 0
          ? 'Trial expires today!'
          : 'Trial ends in \$daysLeft \${daysLeft == 1 ? "day" : "days"}';
      subline =
          'Subscribe before \${daysLeft == 0 ? "midnight" : "\${_monthName(expiryDate.month)} \${expiryDate.day}"} to keep access.';
    } else {
      bgColor = const Color(0xFFE6F4EE);
      borderColor = const Color(0xFF80C8A5);
      iconColor = _green;
      icon = Icons.timer_rounded;
      headline = '\$daysLeft days left in your free trial';
      subline =
          'Trial ends \${_monthName(expiryDate.month)} \${expiryDate.day}, \${expiryDate.year}.';
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  headline,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: iconColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subline,
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onSubscribe,
              style: ElevatedButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: _white,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Subscribe Now',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
