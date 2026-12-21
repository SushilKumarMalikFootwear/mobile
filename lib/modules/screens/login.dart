import 'package:flutter/material.dart';

import '../../config/constants/app_constants.dart';
import '../../config/theme/app_theme.dart';
import '../../utils/services/auth_service.dart';
import '../../utils/services/order_alerts.dart';
import '../../utils/services/startup.dart';

enum _Step { login, code, signup, signupCode, forgot, reset }

/// Admin login: email + password, then a 6-digit code sent to the email.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  _Step step = _Step.login;
  final email = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  bool busy = false;
  String? error;
  String? info;
  bool _readArgs = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A message passed when the app sent us back here (e.g. login expired).
    if (!_readArgs) {
      _readArgs = true;
      final arg = ModalRoute.of(context)?.settings.arguments;
      if (arg is String) info = arg;
      if (AuthService.email != null) email.text = AuthService.email!;
    }
  }

  void _go(_Step s, {String? message}) {
    setState(() {
      step = s;
      error = null;
      info = message;
      code.clear();
    });
  }

  Future<void> _run(
    Future<AuthResult> Function() action,
    void Function(AuthResult r) onDone,
  ) async {
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    final r = await action();
    if (!mounted) return;
    setState(() => busy = false);
    onDone(r);
  }

  Future<void> _loggedIn() async {
    setState(() => busy = true);
    await Startup.loadAppData();
    OrderAlerts.loggedIn(); // may ask to allow notifications; the app opens meanwhile
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      RouteConstants.manageProducts,
      (_) => false,
    );
  }

  void _submit() {
    final e = email.text.trim();
    switch (step) {
      case _Step.login:
        _run(() => AuthService.login(e, password.text), (r) {
          if (r.codeSent) {
            _go(
              r.message!.startsWith('Verify') ? _Step.signupCode : _Step.code,
              message: r.message,
            );
          } else {
            setState(() => error = r.message);
          }
        });
      case _Step.code:
      case _Step.signupCode:
        _run(
          () => AuthService.verifyLoginCode(
            e,
            code.text.trim(),
            firstTime: step == _Step.signupCode,
          ),
          (r) {
            if (r.loggedIn) {
              _loggedIn();
            } else {
              setState(() => error = r.message);
            }
          },
        );
      case _Step.signup:
        _run(() => AuthService.signup(e, password.text), (r) {
          if (r.codeSent) {
            _go(_Step.signupCode, message: 'We sent a 6-digit code to $e.');
          } else {
            setState(() => error = r.message);
          }
        });
      case _Step.forgot:
        _run(() => AuthService.forgotPassword(e), (r) {
          if (r.codeSent) {
            _go(_Step.reset, message: r.message);
          } else {
            setState(() => error = r.message);
          }
        });
      case _Step.reset:
        _run(
          () => AuthService.resetPassword(e, code.text.trim(), password.text),
          (r) {
            password.clear();
            _go(_Step.login, message: r.message);
          },
        );
    }
  }

  void _resend() {
    final purpose = switch (step) {
      _Step.signupCode => 'VERIFY_EMAIL',
      _Step.reset => 'RESET_PASSWORD',
      _ => 'ADMIN_LOGIN',
    };
    _run(
      () => AuthService.resendCode(email.text.trim(), purpose),
      (r) => setState(() => info = r.message),
    );
  }

  @override
  Widget build(BuildContext context) {
    final needsEmail =
        step == _Step.login || step == _Step.signup || step == _Step.forgot;
    final needsPassword =
        step == _Step.login || step == _Step.signup || step == _Step.reset;
    final needsCode =
        step == _Step.code || step == _Step.signupCode || step == _Step.reset;
    final title = switch (step) {
      _Step.login => 'Admin login',
      _Step.code => 'Enter login code',
      _Step.signup => 'Create admin account',
      _Step.signupCode => 'Verify your email',
      _Step.forgot => 'Forgot password',
      _Step.reset => 'Set a new password',
    };
    final button = switch (step) {
      _Step.login => 'Log in',
      _Step.code || _Step.signupCode => 'Verify',
      _Step.signup => 'Create account',
      _Step.forgot => 'Send code',
      _Step.reset => 'Change password',
    };

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.gloss),
        child: Container(
          decoration: const BoxDecoration(gradient: AppColors.sheen),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.18),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.7),
                              width: 2,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'N.D.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'N.D. Footwear',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Shop admin',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 26),
                      Card(
                        elevation: 10,
                        shadowColor: Colors.black26,
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                title,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.text,
                                ),
                              ),
                              const SizedBox(height: 20),
                              if (info != null)
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  margin: const EdgeInsets.only(bottom: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.green[50],
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    info!,
                                    style: TextStyle(color: Colors.green[900]),
                                  ),
                                ),
                              if (needsEmail)
                                TextField(
                                  controller: email,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [AutofillHints.email],
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              if (!needsEmail)
                                Text(
                                  'Code sent to ${email.text.trim()}',
                                  textAlign: TextAlign.center,
                                ),
                              const SizedBox(height: 12),
                              if (needsCode) ...[
                                TextField(
                                  controller: code,
                                  keyboardType: TextInputType.number,
                                  maxLength: 6,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    letterSpacing: 8,
                                  ),
                                  autofillHints: const [
                                    AutofillHints.oneTimeCode,
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: '6-digit code',
                                    border: OutlineInputBorder(),
                                    counterText: '',
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (needsPassword) ...[
                                TextField(
                                  controller: password,
                                  obscureText: true,
                                  autofillHints: const [AutofillHints.password],
                                  decoration: InputDecoration(
                                    labelText: step == _Step.reset
                                        ? 'New password'
                                        : 'Password',
                                    helperText: step == _Step.login
                                        ? null
                                        : 'At least 8 characters',
                                    border: const OutlineInputBorder(),
                                  ),
                                  onSubmitted: (_) => _submit(),
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (error != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Text(
                                    error!,
                                    style: TextStyle(color: Colors.red[700]),
                                  ),
                                ),
                              SizedBox(
                                height: 48,
                                child: ElevatedButton(
                                  onPressed: busy ? null : _submit,
                                  child: busy
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(button),
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (needsCode)
                                TextButton(
                                  onPressed: busy ? null : _resend,
                                  child: const Text('Send a new code'),
                                ),
                              if (step == _Step.login) ...[
                                TextButton(
                                  onPressed: () => _go(_Step.forgot),
                                  child: const Text('Forgot password?'),
                                ),
                                TextButton(
                                  onPressed: () => _go(
                                    _Step.signup,
                                    message: 'First time only: create the admin account with the email set as admin on the server.',
                                  ),
                                  child: const Text(
                                    'First time? Create admin account',
                                  ),
                                ),
                              ] else
                                TextButton(
                                  onPressed: () => _go(_Step.login),
                                  child: const Text('Back to log in'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
