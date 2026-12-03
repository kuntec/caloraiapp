import 'package:calorai/screens/authenticate/auth_choice_screen.dart';
import 'package:calorai/screens/v3/navigation/v3_shell.dart';
import 'package:calorai/screens/v3/subscription_page.dart';
import 'package:flutter/material.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _v3Green = Color(0xFF00834A);

class V3SplashScreen extends StatefulWidget {
  const V3SplashScreen({super.key});
  @override
  State<V3SplashScreen> createState() => _V3SplashScreenState();
}

class _V3SplashScreenState extends State<V3SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _fade = CurvedAnimation(parent: _anim, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.84, end: 1.0)
        .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutBack));
    _anim.forward();
    Future.delayed(const Duration(milliseconds: 3200), _goToHome);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _goToHome() async {
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final bool isRegisterComplete =
        prefs.getBool('isRegisterComplete') ?? false;

    if (!isRegisterComplete) {
      if (mounted) _go(AuthChoiceScreen());
      return;
    }

    try {
      final customerInfo = await Purchases.getCustomerInfo();
      final isPremium = customerInfo.entitlements.active.isNotEmpty;

      if (isPremium) {
        if (mounted) _go(const V3Shell());
        return;
      }

      final int? trialStart = prefs.getInt('trialStartDate');
      if (trialStart != null) {
        final trialStartDate =
            DateTime.fromMillisecondsSinceEpoch(trialStart);
        final trialExpired = DateTime.now()
            .isAfter(trialStartDate.add(const Duration(days: 7)));
        if (!trialExpired) {
          if (mounted) _go(const V3Shell());
          return;
        }
      }

      if (mounted) _go(SubscriptionPage(showSkip: false));
    } catch (_) {
      if (mounted) _go(const V3Shell());
    }
  }

  void _go(Widget screen) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => screen),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _v3Green,
      body: SafeArea(
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo card
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 24,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(14),
                    child: Image.asset(
                      'assets/images/logo-new.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Calor AI',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Smart nutrition tracking',
                    style: TextStyle(
                      fontSize: 15,
                      color: Color(0xCCFFFFFF),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 36),
                  // Running GIF
                  Image.asset(
                    'assets/images/Running.gif',
                    height: 140,
                    fit: BoxFit.contain,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
