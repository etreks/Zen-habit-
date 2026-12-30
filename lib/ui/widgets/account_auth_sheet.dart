import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';

/// Unified, minimalist Zen Account sheet (Instagram / Notion style):
/// existing accounts sign straight in, new emails create an account automatically.
Future<ZenAccountSession?> showZenAccountAuthSheet({
  required BuildContext context,
  required ZenAccountService accountService,
}) {
  return showModalBottomSheet<ZenAccountSession?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ZenAccountAuthBody(accountService: accountService),
  );
}

class _ZenAccountAuthBody extends StatefulWidget {
  final ZenAccountService accountService;

  const _ZenAccountAuthBody({required this.accountService});

  @override
  State<_ZenAccountAuthBody> createState() => _ZenAccountAuthBodyState();
}

class _ZenAccountAuthBodyState extends State<_ZenAccountAuthBody> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }

    final password = _passwordCtrl.text;
    if (password.length < 6) {
      setState(() => _error = 'Use at least 6 characters for your password.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final res = await widget.accountService.continueWithEmail(
        email: email,
        password: password,
      );

      if (mounted) {
        if (res.ok && res.session != null) {
          Navigator.of(context).pop(res.session);
        } else {
          setState(() {
            _busy = false;
            _error = res.error ?? 'Could not sign in.';
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Connection error. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.systemBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(22, 12, 22, 24 + bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.separator,
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: Text('Zen Account', style: AppTheme.title2)),
                  FilledButton(
                    key: const Key('auth_submit_button'),
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.labelPrimary,
                      foregroundColor: AppTheme.systemBackground,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                    ),
                    child: _busy
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CupertinoActivityIndicator(
                              radius: 8,
                              color: AppTheme.systemBackground,
                            ),
                          )
                        : Text(
                            'Continue',
                            style: AppTheme.headline.copyWith(
                              fontSize: 14,
                              color: AppTheme.systemBackground,
                            ),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'One account across Android, iOS, and Web. Existing accounts sign straight in; new emails create one automatically.',
                style: AppTheme.subheadline,
              ),
              const SizedBox(height: 18),
              Text('Email', style: AppTheme.footnote),
              const SizedBox(height: 6),
              TextField(
                key: const Key('auth_email_input'),
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autofocus: true,
                style: AppTheme.callout,
                decoration: const InputDecoration(hintText: 'you@example.com'),
              ),
              const SizedBox(height: 14),
              Text('Password', style: AppTheme.footnote),
              const SizedBox(height: 6),
              TextField(
                key: const Key('auth_password_input'),
                controller: _passwordCtrl,
                obscureText: true,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                style: AppTheme.callout,
                decoration: const InputDecoration(
                  hintText: 'At least 6 characters',
                ),
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: AppTheme.caption1.copyWith(color: AppTheme.systemRed),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
