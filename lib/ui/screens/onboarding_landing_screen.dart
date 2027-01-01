import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';

/// ElevenLabs-inspired split first-launch landing page for Zen:
/// - Upper hero: edge-to-edge flipped rainbow film-grain gradient
///   (warm orangish/peach at top -> deep sage green at bottom)
/// - Lower panel (pure black): Zen flower logo beside Zen wordmark,
///   plus Name, Email & Password account creation / sign-in.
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
        color: Colors.white.withValues(alpha: 0.42),
      ),
      filled: true,
      fillColor: const Color(0xFF141416),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(100),
        borderSide: BorderSide(
          color: Colors.white.withValues(alpha: 0.14),
          width: 0.9,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(100),
        borderSide: BorderSide(
          color: Colors.white.withValues(alpha: 0.14),
          width: 0.9,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(100),
        borderSide: BorderSide(
          color: Colors.white.withValues(alpha: 0.42),
          width: 1.0,
        ),
      ),
      suffixIcon: suffix,
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboardOpen = media.viewInsets.bottom > 40;
    final heroHeight = keyboardOpen
        ? (media.size.height * 0.16).clamp(96.0, 140.0)
        : (media.size.height * 0.40).clamp(210.0, 340.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        key: const Key('onboarding_landing_screen'),
        backgroundColor: Colors.black,
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Upper hero: full-bleed flipped rainbow film-grain gradient
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                height: heroHeight,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/images/zen_gradient_bg.png',
                      key: const Key('onboarding_hero_gradient'),
                      fit: BoxFit.cover,
                    ),
                    // Crisp edge into OLED black below
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 36,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.0),
                              Colors.black,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Lower half: Logo beside title + Name, Email & Password form
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(26, 22, 26, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Zen flower logo beside Zen wordmark
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          ColorFiltered(
                            colorFilter: const ColorFilter.mode(
                              Colors.white,
                              BlendMode.srcIn,
                            ),
                            child: Image.asset(
                              'assets/images/zen_lotus.png',
                              width: 30,
                              height: 30,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                            ),
                          ),
                          const SizedBox(width: 10),
                          ColorFiltered(
                            colorFilter: const ColorFilter.mode(
                              Colors.white,
                              BlendMode.srcIn,
                            ),
                            child: Image.asset(
                              'assets/images/zen_wordmark.png',
                              height: 24,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Live consciously, not mindlessly.',
                        textAlign: TextAlign.center,
                        style: AppTheme.title3.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _isSignInMode
                            ? 'Sign in to sync your chats, bottlenecks, and focus across devices.'
                            : 'Create your account to start tracking deliberate focus blocks.',
                        textAlign: TextAlign.center,
                        style: AppTheme.subheadline.copyWith(
                          fontSize: 14,
                          height: 1.4,
                          color: Colors.white.withValues(alpha: 0.62),
                        ),
                      ),
                      const SizedBox(height: 24),

                      if (!_isSignInMode) ...[
                        TextField(
                          key: const Key('onboarding_name_input'),
                          controller: _nameCtrl,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          onSubmitted: (_) => _emailFocus.requestFocus(),
                          style: AppTheme.body.copyWith(
                            fontSize: 15.5,
                            color: Colors.white,
                          ),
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
                        style: AppTheme.body.copyWith(
                          fontSize: 15.5,
                          color: Colors.white,
                        ),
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
                        style: AppTheme.body.copyWith(
                          fontSize: 15.5,
                          color: Colors.white,
                        ),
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
                              color: Colors.white.withValues(alpha: 0.50),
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
                            fontSize: 13.5,
                            color: AppTheme.systemRed,
                          ),
                        ),
                      ],

                      const SizedBox(height: 20),

                      FilledButton(
                        key: const Key('onboarding_submit_button'),
                        onPressed: _busy ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                          disabledBackgroundColor:
                              Colors.white.withValues(alpha: 0.35),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: const StadiumBorder(),
                        ),
                        child: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.black,
                                ),
                              )
                            : Text(
                                _isSignInMode ? 'Sign in' : 'Create account',
                                style: AppTheme.headline.copyWith(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black,
                                ),
                              ),
                      ),

                      const SizedBox(height: 18),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          GestureDetector(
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
                                horizontal: 8,
                                vertical: 6,
                              ),
                              child: Text(
                                _isSignInMode
                                    ? 'New to Zen? Create account'
                                    : 'Already have an account? Sign in',
                                style: AppTheme.subheadline.copyWith(
                                  fontSize: 14,
                                  color: Colors.white.withValues(alpha: 0.78),
                                ),
                              ),
                            ),
                          ),
                        ],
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
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.42),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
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
