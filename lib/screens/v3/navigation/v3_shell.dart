import 'dart:convert';

import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/exercise/v3_log_exercise.dart';
import 'package:calorai/screens/food-scan/screens/food_scan_home_screen.dart';
import 'package:calorai/screens/v3/food/v3_food_log.dart';
import 'package:calorai/screens/v3/meal_plan/v3_meal_plan_home.dart';
import 'package:calorai/screens/v3/goals/v3_goals_screen.dart';
import 'package:calorai/constants/subscription_guard.dart';
import 'package:calorai/services/free_generations.dart';
import 'package:calorai/screens/v3/widgets/free_tries_badge.dart';
import 'package:calorai/screens/v3/subscription_page.dart';
import 'package:calorai/screens/v3/widgets/kalo_name.dart';
import 'package:calorai/screens/v3/v3_home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/v3_theme.dart';
import '../profile_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
/// V3 navigation shell — replaces MainNavigationScreen.
///
/// Tabs:  Home | Food | [Scan FAB] | Exercise | Goals
/// Keeps all subscription / RevenueCat / paywall logic from the original shell.
// ─────────────────────────────────────────────────────────────────────────────
class V3Shell extends StatefulWidget {
  const V3Shell({super.key});

  @override
  State<V3Shell> createState() => _V3ShellState();
}

class _V3ShellState extends State<V3Shell> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _paywallPushed = false;
  bool _isPremium = false;

  final _homeKey = GlobalKey<V3HomeScreenState>();

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    KaloName.load();
    _screens = [
      // 0 — Home (V3)
      Scaffold(
        backgroundColor: v3Bg,
        body: V3HomeScreen(
          key: _homeKey,
          onNavigate: (route) => _handleRoute(route),
        ),
      ),
      // 1 — Food log (V3)
      V3FoodLogScreen(onFoodLogged: () => _homeKey.currentState?.refresh()),
      // 2 — Exercise (existing; will be redesigned in a later phase)
      V3LogExercise(),
      // 3 — Goals / Streak (existing; will be redesigned in a later phase)
      const V3GoalsScreen(),
    ];

    WidgetsBinding.instance.addObserver(this);
    _checkSubscription();
    Purchases.addCustomerInfoUpdateListener(_onCustomerInfoUpdated);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Purchases.removeCustomerInfoUpdateListener(_onCustomerInfoUpdated);
    super.dispose();
  }

  // ── Route handler for V3 screens ─────────────────────────────────────────
  void _handleRoute(String route) {
    switch (route) {
      case '/food':
        setState(() => _selectedIndex = 1);
      case '/exercise':
        setState(() => _selectedIndex = 2);
      case '/goals':
        setState(() => _selectedIndex = 3);
      case '/scan':
        _openScanner();
      case '/meal-plan':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const V3MealPlanHome()),
        );
      case '/profile':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ProfileScreen()),
        );
      default:
        break;
    }
  }

  // ── Open camera scan ─────────────────────────────────────────────────────
  Future<void> _openScanner() async {
    // 3 free scans, then the paywall (the server keeps the count).
    if (!await FreeGenerations.checkAndGate(context, FreeGenerations.foodScan)) return;
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('id') ?? '';
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FoodScanHomeScreen(userId: id),
      ),
    );
  }

  // ── RevenueCat listener ──────────────────────────────────────────────────
  void _onCustomerInfoUpdated(CustomerInfo info) {
    if (!mounted) return;
    final premium = info.entitlements.active.isNotEmpty;
    setState(() => _isPremium = premium);
    // Keep SharedPrefs in sync so SubscriptionGuard reads the latest value
    SharedPreferences.getInstance()
        .then((p) => p.setBool('isPremium', premium))
        .then((_) => SubscriptionGuard.changes.value++);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkSubscription();
  }

  /// Syncs RevenueCat subscription status to the backend (no webhooks needed)
  Future<void> _syncSubscriptionToBackend(bool isPremium, String? expiresAt) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      if (token.isEmpty) return;
      await http.post(
        Uri.parse(APIResource.SYNC_SUBSCRIPTION),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: jsonEncode({'isPremium': isPremium, 'expiresAt': expiresAt}),
      );
    } catch (_) {}
  }

  Future<void> _checkSubscription() async {
    try {
      final info = await Purchases.getCustomerInfo();
      if (!mounted) return;
      final premium = info.entitlements.active.isNotEmpty;
      setState(() => _isPremium = premium);

      // Persist for SubscriptionGuard (offline-safe local check)
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isPremium', premium);
      SubscriptionGuard.changes.value++; // lock badges re-check

      // Sync to backend silently
      final expiry = info.entitlements.active.values.isNotEmpty
          ? info.entitlements.active.values.first.expirationDate
          : null;
      _syncSubscriptionToBackend(premium, expiry);

      if (premium) return;

      final trial = await _fetchTrialStatus();
      if (!mounted) return;
      if (trial['trialStartDate'] == null && !_paywallPushed) {
        _paywallPushed = true;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                const SubscriptionPage(showSkip: true, isReminder: false),
          ),
        ).then((_) {
          if (mounted) setState(() => _paywallPushed = false);
        });
      }
    } catch (_) {
      // RevenueCat error — never block the user
    }
  }

  void _showPaywall() {
    if (_paywallPushed) return;
    _paywallPushed = true;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const SubscriptionPage(showSkip: true, isReminder: true),
      ),
    ).then((_) async {
      if (!mounted) return;
      setState(() => _paywallPushed = false);
      try {
        final info = await Purchases.getCustomerInfo();
        if (mounted) {
          setState(() => _isPremium = info.entitlements.active.isNotEmpty);
        }
      } catch (_) {}
    });
  }

  Future<Map<String, dynamic>> _fetchTrialStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      if (token.isEmpty) return {'trialStartDate': null};

      final response = await http.get(
        Uri.parse(APIResource.TRIAL_STATUS),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['trialStartDate'] != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
              'trialStartDate', data['trialStartDate'].toString());
        }
        return data;
      }
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('trialStartDate') ?? '';
      if (cached.isNotEmpty) return {'trialStartDate': cached};
    }
    return {'trialStartDate': null};
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _selectedIndex,
          children: _screens,
        ),
      ),
      floatingActionButton: FreeTriesOverlay(
        feature: FreeGenerations.foodScan,
        compact: true,
        alignment: Alignment.topRight,
        padding: EdgeInsets.zero,
        child: _ScanFab(onTap: _openScanner),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: _V3BottomNav(
        selectedIndex: _selectedIndex,
        onSelect: (i) {
          HapticFeedback.selectionClick();
          setState(() => _selectedIndex = i);
          if (i == 0) _homeKey.currentState?.refresh();
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Scan FAB
// ─────────────────────────────────────────────────────────────────────────────
class _ScanFab extends StatelessWidget {
  const _ScanFab({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 64,
          width: 64,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: v3Green,
            boxShadow: [
              BoxShadow(
                color: Color(0x3300834A),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(Icons.qr_code_scanner_rounded,
              color: Colors.white, size: 30),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Bottom navigation bar
// ─────────────────────────────────────────────────────────────────────────────
class _V3BottomNav extends StatelessWidget {
  const _V3BottomNav({
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  static const _items = [
    _NavItemData(icon: Icons.home_rounded, label: 'Home'),
    _NavItemData(icon: Icons.restaurant_menu_rounded, label: 'Food'),
    _NavItemData(icon: Icons.directions_run_rounded, label: 'Exercise'),
    _NavItemData(icon: Icons.emoji_events_outlined, label: 'Goals'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;
    return Container(
      height: 72 + bottomPad,
      padding: EdgeInsets.only(bottom: bottomPad, left: 8, right: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Left side: items 0 and 1
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _NavItem(
                  data: _items[0],
                  active: selectedIndex == 0,
                  onTap: () => onSelect(0),
                ),
                _NavItem(
                  data: _items[1],
                  active: selectedIndex == 1,
                  onTap: () => onSelect(1),
                ),
              ],
            ),
          ),
          // Central FAB gap
          const SizedBox(width: 72),
          // Right side: items 2 and 3
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _NavItem(
                  data: _items[2],
                  active: selectedIndex == 2,
                  onTap: () => onSelect(2),
                ),
                _NavItem(
                  data: _items[3],
                  active: selectedIndex == 3,
                  onTap: () => onSelect(3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItemData {
  final IconData icon;
  final String label;
  const _NavItemData({required this.icon, required this.label});
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.data,
    required this.active,
    required this.onTap,
  });

  final _NavItemData data;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? v3Green : v3Navy.withValues(alpha: 0.5);
    return Semantics(
      button: true,
      selected: active,
      label: data.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(data.icon, size: 26, color: color),
              const SizedBox(height: 3),
              Text(
                data.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              // Active indicator dot
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: active ? 5 : 0,
                height: active ? 5 : 0,
                decoration: const BoxDecoration(
                  color: v3Green,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
