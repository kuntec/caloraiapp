import 'dart:io';

import 'package:calorai/constants/app_globals.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:calorai/services/locale_service.dart';
import 'package:calorai/services/notification_service.dart';
import 'package:calorai/screens/v3/v3_splash_screen.dart';
import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/l10n/app_localizations.dart';
import 'package:calorai/services/analytics_service.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:upgrader/upgrader.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

const String _clientId =
    '82830612690-pghni5dc5ria234qe09ev6l7f0q70gs2.apps.googleusercontent.com';
const String _revenueCatAppleApiKey = 'appl_QhcxijxDcgbDPgbtSEJgaBlxrvD';
const String _revenueCatGoogleApiKey = 'goog_XVQICTPuNlFqSADdjQRhVFqzNYe';

void main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  await Firebase.initializeApp();
  await GoogleSignIn.instance.initialize(serverClientId: _clientId);
  await _configureRevenueCat();
  await NotificationService.init();
  // Request notification permission from the OS.
  // On iOS: shows the system dialog the very first time; subsequent launches
  // return the existing grant/deny status without showing a dialog again.
  // On Android 13+: requests POST_NOTIFICATIONS permission.
  await NotificationService.requestPermissions();
  await NotificationService.scheduleAllReminders();
  await loadSavedLocale(); // restore user's language choice

  FlutterNativeSplash.remove(); // hand off to Flutter SplashScreen
  runApp(const MyApp());
}

Future<void> _configureRevenueCat() async {
  await Purchases.setLogLevel(LogLevel.debug);
  final apiKey =
      Platform.isIOS ? _revenueCatAppleApiKey : _revenueCatGoogleApiKey;
  await Purchases.configure(PurchasesConfiguration(apiKey));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale?>(
      valueListenable: localeNotifier,
      builder: (context, locale, _) {
        return MaterialApp(
          title: 'Calor AI',
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: v3Theme(),
          navigatorObservers: [
            FirebaseAnalyticsObserver(analytics: AnalyticsService.instance),
          ],
          locale: locale, // null = follow device locale
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: supportedLocales,
          home: UpgradeAlert(
            dialogStyle: UpgradeDialogStyle.cupertino,
            showIgnore: false,
            showLater: true,
            upgrader: Upgrader(
              durationUntilAlertAgain: const Duration(days: 7),
            ),
            child: const V3SplashScreen(),
          ),
        );
      },
    );
  }
}
