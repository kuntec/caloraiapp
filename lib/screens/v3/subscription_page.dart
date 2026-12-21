import 'package:calorai/screens/v3/paywall_pricing.dart';
import 'dart:convert';

import 'package:calorai/api/api_resources.dart';
import 'package:calorai/screens/v3/navigation/v3_shell.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_clip.dart';
import 'package:calorai/screens/v3/onboarding/flow/kalo_lottie.dart';
import 'package:calorai/screens/v3/onboarding/flow/profile_mapping.dart';
import 'package:calorai/services/analytics_service.dart';
import 'package:flutter/foundation.dart';
import 'package:calorai/constants/subscription_guard.dart';
import 'package:flutter/material.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class SubscriptionPage extends StatefulWidget {
  /// Show a skip button (first-time users). Set false for blocking paywall.
  final bool showSkip;

  /// True when the user is already in a trial and this is a reminder popup.
  /// Skip just dismisses the page — no trial-start API call or dialog.
  final bool isReminder;

  const SubscriptionPage({
    super.key,
    this.showSkip = false,
    this.isReminder = false,
  });

  /// Leaves the paywall. When it was pushed over the app (from Settings, a
  /// locked feature...) this just pops back. When it is the ONLY screen (right
  /// after onboarding, or at start-up with an expired trial, where every other
  /// route was removed) there is nothing to pop to, so it opens the dashboard.
  /// [shell] is only for tests.
  static void leaveToDashboard(BuildContext context, {Widget Function()? shell}) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => shell?.call() ?? const V3Shell()),
      (_) => false,
    );
  }

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  static const _primary = Color(0xFF00834A);

  Offerings? _offerings;
  CustomerInfo? _customerInfo;
  bool _loading = true;
  bool _purchasing = false;
  bool _restoring = false;
  String? _error;

  /// "Your plan: ..." from onboarding, when there is one.
  String? _planLine;

  @override
  void initState() {
    super.initState();
    _load();
    _loadPlanLine();
    AnalyticsService.subscriptionViewed(isReminder: widget.isReminder);
  }

  Future<void> _loadPlanLine() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final line = savedPlanLine(prefs);
      if (mounted && line != null) setState(() => _planLine = line);
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        Purchases.getOfferings(),
        Purchases.getCustomerInfo(),
      ]);
      if (!mounted) return;
      setState(() {
        _offerings = results[0] as Offerings;
        _customerInfo = results[1] as CustomerInfo;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _isPremium {
    return _customerInfo?.entitlements.active.isNotEmpty ?? false;
  }

  Future<void> _syncSubscriptionToBackend(CustomerInfo info) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      if (token.isEmpty) return;
      final isPremium = info.entitlements.active.isNotEmpty;
      final expiry = info.entitlements.active.values.isNotEmpty
          ? info.entitlements.active.values.first.expirationDate
          : null;
      await http.post(
        Uri.parse(APIResource.SYNC_SUBSCRIPTION),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: jsonEncode({'isPremium': isPremium, 'expiresAt': expiry}),
      );
    } catch (_) {}
  }

  Future<void> _purchase(Package package) async {
    setState(() => _purchasing = true);
    try {
      final result = await Purchases.purchasePackage(package);
      if (!mounted) return;
      setState(() => _customerInfo = result.customerInfo);
      await _syncSubscriptionToBackend(result.customerInfo);
      AnalyticsService.subscriptionPurchased(
        plan: package.packageType.name,
      );
      if (mounted) _goToDashboard();
    } on PurchasesErrorCode catch (e) {
      if (e == PurchasesErrorCode.purchaseCancelledError) return;
      if (!mounted) return;
      // Sandbox sometimes throws an error even when payment succeeded —
      // re-fetch customer info to confirm before showing an error.
      await _verifyAndNavigate(fallbackError: e.name);
    } catch (e) {
      if (!mounted) return;
      await _verifyAndNavigate(fallbackError: e.toString());
    } finally {
      if (mounted) setState(() => _purchasing = false);
    }
  }

  /// Maps a RevenueCat error code (e.name) to a user-friendly message.
  String _friendlyPurchaseError(String errorCode) {
    switch (errorCode) {
      case 'purchaseCancelledError':
        return 'Purchase was cancelled.';
      case 'storeProblemError':
        return 'The App Store is temporarily unavailable. Please try again in a moment.';
      case 'purchaseNotAllowedError':
        return 'Purchases are not allowed on this device. Check your Screen Time or parental settings.';
      case 'purchaseInvalidError':
        return 'This purchase could not be completed. Please try a different plan.';
      case 'productNotAvailableForPurchaseError':
        return 'This plan is not available right now. Please try again later.';
      case 'networkError':
        return 'No internet connection. Please check your network and try again.';
      case 'receiptAlreadyInUseError':
        return 'This Apple ID is already linked to another account. Please contact support.';
      case 'missingReceiptFileError':
        return 'Could not verify your purchase. Please try restoring purchases.';
      case 'invalidCredentialsError':
        return 'There was an issue with your App Store account. Please sign in to the App Store and try again.';
      default:
        return 'Something went wrong. Please try again or contact support if the issue persists.';
    }
  }

  /// After a purchase error, check if RevenueCat actually granted the entitlement.
  /// If yes, navigate to dashboard silently. If not, show a friendly error.
  Future<void> _verifyAndNavigate({required String fallbackError}) async {
    try {
      final info = await Purchases.getCustomerInfo();
      if (!mounted) return;
      if (info.entitlements.active.isNotEmpty) {
        setState(() => _customerInfo = info);
        _goToDashboard();
      } else {
        _showSnack(_friendlyPurchaseError(fallbackError));
      }
    } catch (_) {
      if (mounted) _showSnack(_friendlyPurchaseError(fallbackError));
    }
  }

  Future<void> _restore() async {
    setState(() => _restoring = true);
    try {
      final info = await Purchases.restorePurchases();
      if (!mounted) return;
      setState(() => _customerInfo = info);
      if (info.entitlements.active.isNotEmpty) {
        _goToDashboard();
      } else {
        _showSnack('No active purchases found. If you subscribed before, make sure you\'re signed in with the same Apple ID.');
      }
    } catch (e) {
      if (!mounted) return;
      _showSnack('Could not restore purchases. Please check your internet connection and try again.');
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  Future<void> _skip() async {
    // Reminder mode — trial is already active; just dismiss this page.
    if (widget.isReminder) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    // First-time skip: register trial start on the server.
    DateTime? trialExpiry;
    var trialRunning = true; // false: this email already used its 7 days (deleted account, signed up again)
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      if (token.isNotEmpty) {
        final response = await http.post(
          Uri.parse(APIResource.START_TRIAL),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        ).timeout(const Duration(seconds: 10));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final expiryStr = data['trialExpiryDate'] as String?;
          if (expiryStr != null) {
            trialExpiry = DateTime.tryParse(expiryStr);
          }
          if (data['isTrialActive'] == false) trialRunning = false;
          // Cache locally as a backup so the app works offline
          await prefs.setString(
              'trialStartDate', data['trialStartDate'] ?? '');
        }
      }
    } catch (_) {
      // API failed — fall back to local storage so user isn't blocked
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getString('trialStartDate') ?? '').isEmpty) {
        final now = DateTime.now();
        await prefs.setString('trialStartDate', now.toIso8601String());
        trialExpiry = now.add(const Duration(days: 7));
      }
    }

    // The trial is saved now: lock badges that were built earlier must re-check.
    SubscriptionGuard.changes.value++;
    if (!mounted) return;
    // Show trial-started dialog before going to dashboard (not when the trial is already used up)
    if (trialRunning) await _showTrialStartedDialog(trialExpiry);
    if (mounted) _goToDashboard();
  }

  Future<void> _showTrialStartedDialog(DateTime? expiryDate) async {
    final expiry = expiryDate ?? DateTime.now().add(const Duration(days: 7));
    final expiryFormatted =
        '${expiry.day} ${_monthName(expiry.month)} ${expiry.year}';

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: const Color(0xFF00834A).withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.star_rounded,
                    color: Color(0xFF00834A), size: 40),
              ),
              const SizedBox(height: 18),
              const Text(
                '7-Day Free Trial Started!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                'You have full access to all CalorAI Premium features until $expiryFormatted.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.black54, fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 6),
              const Text(
                'After your trial ends you can subscribe to keep your progress.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00834A),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(AppLocalizations.of(context).startExploring,
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _monthName(int month) {
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[month];
  }

  void _goToDashboard() => SubscriptionPage.leaveToDashboard(context);

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F3),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF6F8F3),
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: widget.showSkip
            ? null
            : IconButton(
                icon: const Icon(Icons.close, color: Colors.black87),
                onPressed: () {
                  _goToDashboard();
                },
              ),
        title: Text(AppLocalizations.of(context).premiumTitle, style: TextStyle(color: Colors.black87)),
        iconTheme: const IconThemeData(color: Colors.black87),
        actions: [
          if (widget.showSkip)
            TextButton(
              onPressed: _skip,
              child: Text(AppLocalizations.of(context).skip,
                  style: TextStyle(color: Colors.grey, fontSize: 13)),
            )
          else
            TextButton(
              onPressed: (_restoring || _loading) ? null : _restore,
              child: _restoring
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(AppLocalizations.of(context).restore,
                      style: TextStyle(color: _primary, fontSize: 13)),
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      // Emulators have no store, so loading plans always fails there: show the
      // preview paywall in debug builds so the design can be reviewed.
      if (kDebugMode) return _buildMockPaywall();
      // Show a friendly message if offerings fail to load
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            const Text(
              'Unable to load plans.\nPlease check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 14),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _load,
              style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(140, 44)),
              child: Text(AppLocalizations.of(context).retry),
            ),
          ],
        ),
      );
    }

    if (_isPremium) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified, color: _primary, size: 64),
            SizedBox(height: 16),
            Text(AppLocalizations.of(context).youArePremiumMember,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            SizedBox(height: 8),
            Text(AppLocalizations.of(context).enjoyAllFeatures,
                style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    final offering = _offerings?.current;
    if (offering == null || offering.availablePackages.isEmpty) {
      // Show mock UI in debug/simulator so the screen can be previewed
      if (kDebugMode) return _buildMockPaywall();
      return Center(child: Text(AppLocalizations.of(context).noPlansAvailable));
    }

    // Sort: monthly first, then yearly
    final packages = [...offering.availablePackages]..sort((a, b) {
        final order = [
          PackageType.monthly,
          PackageType.annual,
          PackageType.weekly,
          PackageType.lifetime,
        ];
        return order
            .indexOf(a.packageType)
            .compareTo(order.indexOf(b.packageType));
      });

    // Worked out from the store's own prices, so it is right for every country.
    final prices = planPricesOf(packages);
    return _buildPaywall(
      cards: packages
          .map((pkg) => _PackageCard(
                package: pkg,
                onTap: _purchasing ? null : () => _purchase(pkg),
                loading: _purchasing,
                savingPercent: pkg.packageType == PackageType.annual ? prices.savingPercent : null,
                perMonthText: pkg.packageType == PackageType.annual ? prices.annualPerMonthText : null,
              ))
          .toList(),
    );
  }

  /// Debug / simulator only: the paywall with made-up prices, to look at the layout.
  /// `flutter run --dart-define=PAYWALL_PREVIEW_REGION=PK` (or IN) previews the rupee layouts.
  /// The real paywall never shows these: it shows the prices the store sends for the user's country.
  Widget _buildMockPaywall() {
    const region = String.fromEnvironment('PAYWALL_PREVIEW_REGION');
    final (monthlyText, annualText, perMonthText, monthlyValue, annualValue) = switch (region) {
      'PK' => ('Rs 1,499', 'Rs 9,999', 'Rs 833', 1499.0, 9999.0),
      'IN' => ('₹399', '₹2,499', '₹208', 399.0, 2499.0),
      _ => ('\$4.99', '\$29.99', '\$2.50', 4.99, 29.99),
    };
    final saving = annualSavingPercent(monthlyPrice: monthlyValue, annualPrice: annualValue);
    return _buildPaywall(
      cards: [
        _MockPackageCard(
          title: 'Monthly',
          description: 'Billed every month',
          price: monthlyText,
          period: '/ month',
          isYearly: false,
          onTap: () => _showSnack('Purchase unavailable in simulator'),
        ),
        _MockPackageCard(
          title: 'Annual',
          description: saving == null ? 'Billed once a year' : 'Billed once a year · save $saving%',
          price: annualText,
          period: '/ year  ≈ $perMonthText / month',
          isYearly: true,
          onTap: () => _showSnack('Purchase unavailable in simulator'),
        ),
        if (region.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Preview prices for $region (debug only, not the real prices)',
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 11)),
          ),
      ],
    );
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Widget _buildPaywall({required List<Widget> cards}) {
    // Wrapped in SingleChildScrollView to prevent overflow on smaller screens
    // and to accommodate the extra legal links required by guideline 3.1.2(c).
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: KaloLottie(clip: KaloClip.happy, width: 120)),
          if (_planLine != null) ...[
            const SizedBox(height: 4),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF6F0),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  _planLine!,
                  key: const ValueKey('paywall-plan-line'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800, color: _primary),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context).unlockCaloraiPremium,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context).everythingYouNeed,
            style: TextStyle(color: Colors.grey, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          // Feature list — required by App Store guideline 3.1.2(c)
          _FeatureRow(
              icon: Icons.camera_alt_rounded,
              text:
                  'AI Food Scanner — instant calorie & macro detection from photos'),
          _FeatureRow(
              icon: Icons.restaurant_menu_rounded,
              text:
                  'Personalised AI Meal Plans — tailored to your goals daily'),
          _FeatureRow(
              icon: Icons.bar_chart_rounded,
              text: 'Unlimited Calorie & Macro Tracking — no daily cap'),
          _FeatureRow(
              icon: Icons.fitness_center_rounded,
              text:
                  'Workout Logging — log exercises and track calories burned'),
          _FeatureRow(
              icon: Icons.water_drop_rounded,
              text: 'Water Intake Tracking — hit your daily hydration goal'),
          _FeatureRow(
              icon: Icons.directions_walk_rounded,
              text: 'Step Counter — connected to Apple Health'),
          const SizedBox(height: 20),
          ...cards,
          const SizedBox(height: 12),
          TextButton(
            onPressed: (_restoring || _loading) ? null : _restore,
            child: Text(
              _restoring ? AppLocalizations.of(context).restoring : AppLocalizations.of(context).restorePurchases,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ),
          const SizedBox(height: 4),
          // Privacy Policy & Terms links — required by guideline 3.1.2(c)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () => _launchUrl('https://www.calorai.app/privacy'),
                child: Text(
                  AppLocalizations.of(context).privacyPolicy,
                  style: TextStyle(
                    color: _primary,
                    fontSize: 12,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
              const Text('  ·  ',
                  style: TextStyle(color: Colors.grey, fontSize: 12)),
              GestureDetector(
                onTap: () => _launchUrl('https://www.calorai.app/terms'),
                child: Text(
                  AppLocalizations.of(context).termsOfUse,
                  style: TextStyle(
                    color: _primary,
                    fontSize: 12,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Subscriptions auto-renew unless cancelled at least 24 hours before the end of the current period. Manage or cancel anytime in your App Store settings.',
            style: TextStyle(color: Colors.grey, fontSize: 10),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _FeatureRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: const Color(0xFF00834A)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                  fontSize: 13, color: Colors.black87, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _MockPackageCard extends StatelessWidget {
  const _MockPackageCard({
    required this.title,
    required this.description,
    required this.price,
    required this.period,
    required this.isYearly,
    required this.onTap,
  });

  final String title;
  final String description;
  final String price;
  final String period;
  final bool isYearly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF00834A);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isYearly ? primary.withOpacity(0.08) : Colors.white,
          border: Border.all(
            color: isYearly ? primary : Colors.grey.shade300,
            width: isYearly ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 16)),
                  if (isYearly) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(AppLocalizations.of(context).bestValue,
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700)),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(description,
                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(price,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: primary)),
                Text(period,
                    style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PackageCard extends StatelessWidget {
  const _PackageCard({
    required this.package,
    required this.onTap,
    required this.loading,
    this.savingPercent,
    this.perMonthText,
  });

  final Package package;

  /// "Save 33%" on the annual plan, worked out from the store prices.
  final int? savingPercent;

  /// What the annual price comes to per month, in the store's format.
  final String? perMonthText;
  final VoidCallback? onTap;
  final bool loading;

  bool get _isYearly => package.packageType == PackageType.annual;

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF00834A);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _isYearly ? primary.withOpacity(0.08) : Colors.white,
          border: Border.all(
            color: _isYearly ? primary : Colors.grey.shade300,
            width: _isYearly ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    package.storeProduct.title
                        .replaceAll(RegExp(r'\s*\(.*?\)'), ''),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  if (_isYearly) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(AppLocalizations.of(context).bestValue,
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700)),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    // The store's description may carry a saving written for one currency;
                    // with a computed saving, the paywall says it itself.
                    savingPercent != null && _isYearly
                        ? 'Billed once a year · save $savingPercent%'
                        : package.storeProduct.description,
                    key: const ValueKey('plan-description'),
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  package.storeProduct.priceString,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      color: primary),
                ),
                Text(
                  _isYearly ? '/ year' : '/ month',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                if (_isYearly && perMonthText != null)
                  Text(
                    '≈ $perMonthText / month',
                    key: const ValueKey('plan-per-month'),
                    style: const TextStyle(color: Colors.grey, fontSize: 11),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
