import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ─── Colour tokens (single source of truth for all V3 screens) ───────────────
const v3Green  = Color(0xFF00834A);   // primary — brand green
const v3Orange = Color(0xFFFF7100);   // accent  — calorie / fire
const v3Navy   = Color(0xFF243C85);   // secondary text / inactive icons
const v3Muted  = Color(0xFF62708E);   // subtle labels
const v3Ink    = Color(0xFF101116);   // body text
const v3Bg     = Color(0xFFF6F8F3);   // scaffold background
const v3White  = Color(0xFFFFFFFF);   // card surfaces
const v3Red    = Color(0xFFE53935);   // errors / alerts
const v3Blue   = Color(0xFF007BFF);   // water

// ─── Semantic shorthands ──────────────────────────────────────────────────────
const v3CardShadow = BoxShadow(
  color: Color(0x110F172A),
  blurRadius: 12,
  offset: Offset(0, 3),
);

BoxDecoration v3CardDecoration({double radius = 17}) => BoxDecoration(
  color: v3White,
  borderRadius: BorderRadius.circular(radius),
  boxShadow: const [v3CardShadow],
);

// ─── ThemeData ────────────────────────────────────────────────────────────────
ThemeData v3Theme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: v3Green,
    onPrimary: v3White,
    secondary: v3Orange,
    onSecondary: v3White,
    error: v3Red,
    onError: v3White,
    surface: v3White,
    onSurface: v3Ink,
    surfaceContainerHighest: v3Bg,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: v3Bg,

    // ── App bar ──────────────────────────────────────────────────────────────
    appBarTheme: const AppBarTheme(
      backgroundColor: v3Bg,
      foregroundColor: v3Ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: v3Ink,
      ),
    ),

    // ── Cards ────────────────────────────────────────────────────────────────
    cardTheme: CardThemeData(
      color: v3White,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
      ),
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    ),

    // ── Inputs ───────────────────────────────────────────────────────────────
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFECEFE8),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: v3Green, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: v3Red, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: v3Red, width: 1.5),
      ),
      hintStyle: const TextStyle(
        color: v3Muted,
        fontSize: 15,
      ),
      labelStyle: const TextStyle(color: v3Muted),
      floatingLabelStyle: const TextStyle(color: v3Green),
    ),

    // ── Elevated button ──────────────────────────────────────────────────────
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: v3Green,
        foregroundColor: v3White,
        disabledBackgroundColor: const Color(0xFFBDCFBE),
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        elevation: 0,
        textStyle: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),

    // ── Outlined button ──────────────────────────────────────────────────────
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: v3Green,
        side: const BorderSide(color: v3Green, width: 1.5),
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),

    // ── Text button ──────────────────────────────────────────────────────────
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: v3Green,
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),

    // ── Chip ─────────────────────────────────────────────────────────────────
    chipTheme: ChipThemeData(
      backgroundColor: const Color(0xFFEFF5FF),
      selectedColor: v3Green,
      labelStyle: const TextStyle(fontSize: 13, color: v3Navy),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      side: BorderSide.none,
    ),

    // ── Bottom sheet ─────────────────────────────────────────────────────────
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: v3White,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      showDragHandle: true,
    ),

    // ── Divider ──────────────────────────────────────────────────────────────
    dividerTheme: const DividerThemeData(
      color: Color(0xFFF0F2F5),
      thickness: 1,
      space: 1,
    ),

    // ── Progress indicator ───────────────────────────────────────────────────
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: v3Green,
      linearTrackColor: Color(0xFFE0EDEA),
    ),

    // ── FloatingActionButton ─────────────────────────────────────────────────
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: v3Green,
      foregroundColor: v3White,
      elevation: 4,
      shape: CircleBorder(),
    ),

    // ── Typography ───────────────────────────────────────────────────────────
    textTheme: const TextTheme(
      displayLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w900,
          color: v3Ink),
      displayMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          color: v3Ink),
      displaySmall: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: v3Ink),
      headlineMedium: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: v3Ink),
      headlineSmall: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: v3Ink),
      titleLarge: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: v3Ink),
      titleMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: v3Ink),
      bodyLarge: TextStyle(fontSize: 16, color: v3Ink),
      bodyMedium: TextStyle(fontSize: 14, color: v3Ink),
      bodySmall: TextStyle(fontSize: 13, color: v3Muted),
      labelLarge: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: v3Muted),
    ),
  );
}
