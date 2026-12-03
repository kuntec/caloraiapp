import 'dart:io';

import 'package:calorai/api/api_call.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:calorai/constants/utility.dart';
import 'package:calorai/models/UserRegisterData.dart';
import 'package:calorai/screens/authenticate/forgot_password_screen.dart';
import 'package:calorai/screens/v3/profile_setup_screen.dart';
import 'package:calorai/screens/register_screen.dart';
import 'package:calorai/screens/v3/navigation/v3_shell.dart';
import 'package:calorai/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── V3 color tokens ─────────────────────────────────────────────────────────
const _green  = Color(0xFF00834A);
const _navy   = Color(0xFF243C85);
const _ink    = Color(0xFF101116);
const _muted  = Color(0xFF62708E);
const _bg     = Color(0xFFF6F8F3);
const _white  = Color(0xFFFFFFFF);
const _border = Color(0xFFDDE3D5);
const _red    = Color(0xFFE53935);

class AuthChoiceScreen extends StatefulWidget {
  const AuthChoiceScreen({super.key});
  @override
  State<AuthChoiceScreen> createState() => _AuthChoiceScreenState();
}

class _AuthChoiceScreenState extends State<AuthChoiceScreen> {
  final _formKey  = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl  = TextEditingController();

  bool _obscure       = true;
  bool _loading       = false;
  bool _loadingGoogle = false;
  bool _loadingApple  = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  // ── Social auth ────────────────────────────────────────────────────────────
  Future<void> _handleGoogle() async {
    setState(() => _loadingGoogle = true);
    try {
      final cred = await AuthService().signInWithGoogle();
      if (!mounted) return;
      final email = cred.user!.email!;
      final uid   = cred.user!.uid;
      final name  = cred.user!.displayName ?? '';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('email', email);
      await prefs.setString('uid', uid);
      await _loginWithSocial(email: email, uid: uid, name: name);
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loadingGoogle = false);
    }
  }

  Future<void> _handleApple() async {
    setState(() => _loadingApple = true);
    try {
      final result = await AuthService().signInWithApple();
      if (!mounted) return;
      final user   = result.credential.user!;
      final prefs  = await SharedPreferences.getInstance();
      final saved  = prefs.getString('email') ?? '';
      final email  = (user.email?.isNotEmpty == true) ? user.email!
          : (saved.isNotEmpty ? saved : '${user.uid}@apple.com');
      final name   = result.displayName ?? user.displayName ?? '';
      await prefs.setString('email', email);
      await prefs.setString('uid', user.uid);
      await _loginWithSocial(email: email, uid: user.uid, name: name);
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loadingApple = false);
    }
  }

  Future<void> _loginWithSocial({
    required String email,
    required String uid,
    required String name,
  }) async {
    try {
      final result = await ApiCall().socialLogin(uid, email);
      final token  = result.token?.toString() ?? '';
      if (token.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', token);
        await prefs.setString('id', result.user?.id?.toString() ?? '');
        await prefs.setString('email', result.user?.email?.toString() ?? email);
        await prefs.setBool('isRegisterComplete', true);
        final userId = result.user?.id?.toString() ?? '';
        if (userId.isNotEmpty) await Purchases.logIn(userId);
        if (!mounted) return;
        MyUtility.replacePage(context, const V3Shell());
        return;
      }
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(
          builder: (_) => ProfileSetupScreen(email: email, password: uid, name: name)));
    } catch (e) {
      _snack('Sign in error: $e');
    }
  }

  // ── Email login ────────────────────────────────────────────────────────────
  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final data = await ApiCall().login(_emailCtrl.text.trim(), _passCtrl.text);
      if (!mounted) return;
      if (data.status == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('isRegisterComplete', true);
        await prefs.setString('token', data.token!);
        await prefs.setString('id', data.user!.id!);
        await Purchases.logIn(data.user!.id!);
        MyUtility.replacePage(context, const V3Shell());
      } else {
        _snack(data.message ?? 'Invalid email or password');
      }
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Logo + headline ──────────────────────────────────────────
                Center(
                  child: Column(
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: _white,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x1400834A),
                              blurRadius: 24,
                              offset: Offset(0, 8),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(12),
                        child: Image.asset(
                          'assets/images/logo-new.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Welcome back',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Log in to continue tracking your nutrition',
                        style: TextStyle(fontSize: 14, color: _muted),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // ── Form card ────────────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: _white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0A000000),
                        blurRadius: 20,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Field(
                          controller: _emailCtrl,
                          hint: 'Email address',
                          icon: Icons.email_outlined,
                          type: TextInputType.emailAddress,
                          validator: (v) {
                            final s = (v ?? '').trim();
                            if (s.isEmpty) return 'Email is required';
                            if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(s))
                              return 'Enter a valid email';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        _Field(
                          controller: _passCtrl,
                          hint: 'Password',
                          icon: Icons.lock_outline,
                          obscure: _obscure,
                          suffixIcon: _obscure
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          onSuffix: () =>
                              setState(() => _obscure = !_obscure),
                          validator: (v) {
                            if ((v ?? '').isEmpty) return 'Password is required';
                            if (v!.length < 6) return 'Minimum 6 characters';
                            return null;
                          },
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => Navigator.push(context,
                                MaterialPageRoute(
                                    builder: (_) => ForgotPasswordScreen())),
                            style: TextButton.styleFrom(
                              foregroundColor: _green,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4),
                            ),
                            child: const Text('Forgot password?',
                                style: TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600)),
                          ),
                        ),
                        const SizedBox(height: 4),
                        _PrimaryButton(
                          label: _loading ? 'Logging in…' : 'Log In',
                          enabled: !_loading,
                          onTap: _login,
                        ),
                        const SizedBox(height: 20),
                        _Divider(),
                        const SizedBox(height: 16),
                        _SocialButton(
                          label: _loadingGoogle
                              ? 'Signing in…'
                              : 'Continue with Google',
                          asset: 'assets/images/google.png',
                          loading: _loadingGoogle,
                          onTap: _handleGoogle,
                        ),
                        if (Platform.isIOS) ...[
                          const SizedBox(height: 10),
                          _SocialButton(
                            label: _loadingApple
                                ? 'Signing in…'
                                : 'Continue with Apple',
                            icon: Icons.apple,
                            loading: _loadingApple,
                            onTap: _handleApple,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Don't have an account?",
                        style: TextStyle(fontSize: 14, color: _muted)),
                    TextButton(
                      onPressed: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => RegisterScreen())),
                      style: TextButton.styleFrom(
                        foregroundColor: _green,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child: const Text('Sign Up',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const Center(
                  child: Text(
                    'By continuing you agree to our Terms & Privacy Policy.',
                    style: TextStyle(fontSize: 12, color: _muted),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Shared widgets ─────────────────────────────────────────────────────────

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    required this.icon,
    this.type,
    this.validator,
    this.obscure = false,
    this.suffixIcon,
    this.onSuffix,
  });
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final TextInputType? type;
  final String? Function(String?)? validator;
  final bool obscure;
  final IconData? suffixIcon;
  final VoidCallback? onSuffix;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: type,
        obscureText: obscure,
        validator: validator,
        autocorrect: false,
        enableSuggestions: false,
        style: const TextStyle(fontSize: 15, color: _ink),
        decoration: InputDecoration(
          filled: true,
          fillColor: _bg,
          hintText: hint,
          hintStyle: const TextStyle(color: _muted, fontSize: 14),
          prefixIcon: Icon(icon, color: _green, size: 20),
          suffixIcon: suffixIcon == null
              ? null
              : IconButton(
                  icon: Icon(suffixIcon, color: _muted, size: 20),
                  onPressed: onSuffix,
                ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          enabledBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: _border),
            borderRadius: BorderRadius.circular(13),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: _green, width: 1.5),
            borderRadius: BorderRadius.circular(13),
          ),
          errorBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: _red),
            borderRadius: BorderRadius.circular(13),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: _red, width: 1.5),
            borderRadius: BorderRadius.circular(13),
          ),
        ),
      );
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.onTap,
    this.enabled = true,
  });
  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: ElevatedButton(
          onPressed: enabled ? onTap : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _green,
            foregroundColor: _white,
            disabledBackgroundColor: _green.withValues(alpha: 0.5),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            elevation: 0,
          ),
          child: Text(label,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      );
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Row(
        children: const [
          Expanded(child: Divider(color: _border)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('OR',
                style: TextStyle(fontSize: 12, color: _muted)),
          ),
          Expanded(child: Divider(color: _border)),
        ],
      );
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.label,
    this.asset,
    this.icon,
    required this.loading,
    required this.onTap,
  });
  final String label;
  final String? asset;
  final IconData? icon;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: OutlinedButton(
          onPressed: loading ? null : onTap,
          style: OutlinedButton.styleFrom(
            backgroundColor: _white,
            side: const BorderSide(color: _border),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: _green),
                )
              else if (asset != null)
                Image.asset(asset!, width: 22, height: 22)
              else
                Icon(icon, size: 22, color: _ink),
              const SizedBox(width: 10),
              Text(label,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: _ink)),
            ],
          ),
        ),
      );
}
