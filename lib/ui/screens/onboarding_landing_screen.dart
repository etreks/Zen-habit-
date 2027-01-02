import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/ui/widgets/galerie_chroma_widgets.dart';

/// Pure-white Version 5 (Galerie Chroma) first-launch welcome screen featuring
/// Satyam's Color-Field App Icon + crisp ZEN wordmark.
class OnboardingLandingScreen extends StatefulWidget {
  final AppDatabase db;
  final VoidCallback onComplete;

  const OnboardingLandingScreen({
    super.key,
    required this.db,
    required this.onComplete,
  });

  @override
  State<OnboardingLandingScreen> createState() =>
      _OnboardingLandingScreenState();
}

class _OnboardingLandingScreenState extends State<OnboardingLandingScreen> {
  static const String onboardingCompletedKey = 'onboarding_completed';

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _isSignInMode = false;
  bool _obscurePassword = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding({String? displayName}) async {
    final cleanName = displayName?.trim() ?? '';
    if (cleanName.isNotEmpty) {
      await widget.db.setSetting('settings_header_label', cleanName);
    }
    await widget.db.setSetting(onboardingCompletedKey, '1');
    if (mounted) widget.onComplete();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (!_isSignInMode && name.isEmpty) {
      setState(() => _error = 'Enter your name to get started.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    if (password.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters.');
      return;
    }

    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _error = null;
    });

    final accountService = ZenAccountService(db: widget.db);
    final res = _isSignInMode
        ? await accountService.signIn(email: email, password: password)
        : await accountService.continueWithEmail(
            email: email,
            password: password,
            name: name,
          );

    if (!mounted) return;
    if (res.ok) {
      await _finishOnboarding(displayName: name);
    } else {
      setState(() {
        _busy = false;
        _error = res.error ?? 'Could not continue. Please try again.';
      });
    }
  }

  Future<void> _continueOffline() async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    await _finishOnboarding(displayName: _nameCtrl.text.trim());
  }

  InputDecoration _fieldDecoration({
    required String hint,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTheme.body.copyWith(
        fontSize: 15.5,
        color: AppTheme.labelTertiary,
      ),
      filled: true,
      fillColor: AppTheme.pillFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: Color(0x3009090B), width: 1),
      ),
      suffixIcon: suffix,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ac = AppTheme.autocorrectEnabled;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
        key: const Key('onboarding_landing_screen'),
        backgroundColor: AppTheme.systemBackground,
        body: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(26, 44, 26, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Crisp Color-Field Icon & ZEN Wordmark
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset(
                      'assets/images/zen_icon_v5.png',
                      key: const Key('onboarding_hero_gradient'),
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Center(
                  child: ColorFiltered(
                    colorFilter: const ColorFilter.mode(
                      Color(0xFF09090B),
                      BlendMode.srcIn,
                    ),
                    child: Image.asset(
                      'assets/images/zen_wordmark.png',
                      height: 24,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Live consciously, not mindlessly.',
                  textAlign: TextAlign.center,
                  style: AppTheme.editorialItalic.copyWith(fontSize: 25),
                ),
                const SizedBox(height: 8),
                Text(
                  _isSignInMode
                      ? 'Sign in to sync your chats, bottlenecks, and focus across devices.'
                      : 'Create your account to start tracking deliberate focus blocks.',
                  textAlign: TextAlign.center,
                  style: AppTheme.subheadline.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 30),

                if (!_isSignInMode) ...[
                  TextField(
                    key: const Key('onboarding_name_input'),
                    controller: _nameCtrl,
                    autocorrect: ac,
                    enableSuggestions: ac,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _emailFocus.requestFocus(),
                    style: AppTheme.body.copyWith(fontSize: 15.5),
                    decoration: _fieldDecoration(hint: 'Your name'),
                  ),
                  const SizedBox(height: 12),
                ],

                TextField(
                  key: const Key('onboarding_email_input'),
                  controller: _emailCtrl,
                  focusNode: _emailFocus,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _passwordFocus.requestFocus(),
                  style: AppTheme.body.copyWith(fontSize: 15.5),
                  decoration: _fieldDecoration(hint: 'Email address'),
                ),
                const SizedBox(height: 12),

                TextField(
                  key: const Key('onboarding_password_input'),
                  controller: _passwordCtrl,
                  focusNode: _passwordFocus,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  style: AppTheme.body.copyWith(fontSize: 15.5),
                  decoration: _fieldDecoration(
                    hint: 'Password',
                    suffix: IconButton(
                      onPressed: () => setState(
                        () => _obscurePassword = !_obscurePassword,
                      ),
                      icon: Icon(
                        _obscurePassword
                            ? CupertinoIcons.eye
                            : CupertinoIcons.eye_slash,
                        size: 18,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                  ),
                ),

                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: AppTheme.caption1.copyWith(
                      fontSize: 13,
                      color: AppTheme.chromaDanger,
                    ),
                  ),
                ],

                const SizedBox(height: 22),

                ChromaPillButton(
                  key: const Key('onboarding_submit_button'),
                  solid: true,
                  minHeight: 50,
                  onTap: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _isSignInMode ? 'Sign in' : 'Continue',
                          style: AppTheme.buttonText.copyWith(
                            fontSize: 15,
                            color: Colors.white,
                          ),
                        ),
                ),

                const SizedBox(height: 18),

                Center(
                  child: GestureDetector(
                    key: const Key('onboarding_toggle_mode_button'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _busy
                        ? null
                        : () => setState(() {
                              _isSignInMode = !_isSignInMode;
                              _error = null;
                            }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        _isSignInMode
                            ? 'New to Zen? Create account'
                            : 'Already have an account? Sign in',
                        style: AppTheme.subheadline.copyWith(
                          color: AppTheme.labelPrimary,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                Center(
                  child: GestureDetector(
                    key: const Key('onboarding_skip_offline_button'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _busy ? null : _continueOffline,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Text(
                        'Continue offline',
                        style: AppTheme.caption1.copyWith(
                          color: AppTheme.labelSecondary,
                        ),
                      ),
                    ),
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
