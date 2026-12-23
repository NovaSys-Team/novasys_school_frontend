import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/auth_validation.dart';
import '../controllers/demo_auth_controller.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/busy_label.dart';
import '../widgets/google_sign_in_button.dart';
import '../widgets/password_field.dart';

class AuthFormPage extends StatefulWidget {
  const AuthFormPage({super.key, required this.isSignup});

  final bool isSignup;

  @override
  State<AuthFormPage> createState() => _AuthFormPageState();
}

class _AuthFormPageState extends State<AuthFormPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  bool _busy = false;

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final router = GoRouter.of(context);
    final password = _password.text;
    setState(() => _busy = true);
    final String? error;
    if (widget.isSignup) {
      error = await demoAuth.startRegistration(
        router,
        _name.text,
        _email.text,
        password,
      );
      // Keep what was typed if the code could not be sent, so it can be retried.
      if (error == null) {
        _password.clear();
        _confirmation.clear();
      }
    } else {
      _password.clear();
      _confirmation.clear();
      error = await demoAuth.signIn(router, _email.text, password);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error)));
  }

  bool _googleBusy = false;

  Future<void> _continueWithGoogle() async {
    if (_busy || _googleBusy) return;
    final router = GoRouter.of(context);
    setState(() => _googleBusy = true);
    final message = await demoAuth.continueWithGoogle(router);
    if (!mounted) return;
    setState(() => _googleBusy = false);
    if (message == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final isSignup = widget.isSignup;
    return AuthScaffold(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthHeading(
              isSignup ? 'Create your account' : 'Sign in',
              description: isSignup
                  ? 'Enter your details to get started with NovaSys.'
                  : 'Welcome back to NovaSys.',
            ),
            const SizedBox(height: 24),
            if (isSignup) ...[
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                decoration: const InputDecoration(labelText: 'Full name'),
                validator: AuthValidation.name,
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: AuthValidation.email,
            ),
            const SizedBox(height: 16),
            PasswordField(
              controller: _password,
              label: 'Password',
              validator: isSignup
                  ? AuthValidation.password
                  : (value) =>
                        (value ?? '').isEmpty ? 'Enter your password' : null,
            ),
            if (isSignup) ...[
              const SizedBox(height: 8),
              const Text(
                'At least ${AuthValidation.minimumPasswordLength} characters',
                style: TextStyle(color: authMuted),
              ),
              const SizedBox(height: 16),
              PasswordField(
                controller: _confirmation,
                label: 'Confirm password',
                validator: (value) =>
                    value == _password.text ? null : 'Passwords must match',
              ),
              const SizedBox(height: 12),
              FormField<bool>(
                initialValue: false,
                validator: (value) => value == true
                    ? null
                    : 'Accept the Terms and Privacy Policy to continue',
                builder: (field) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'I agree to the Terms and Privacy Policy',
                      ),
                      value: field.value,
                      onChanged: field.didChange,
                    ),
                    if (field.errorText case final error?)
                      Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
            ] else
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => demoAuth.openRecovery(GoRouter.of(context)),
                  child: const Text('Forgot password?'),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy || _googleBusy ? null : _submit,
              child: BusyLabel(
                busy: _busy,
                label: isSignup ? 'Create account' : 'Sign in',
                busyLabel: isSignup ? 'Sending code…' : 'Signing in…',
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(child: Divider(color: authBorder)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text('or', style: TextStyle(color: authMuted)),
                  ),
                  Expanded(child: Divider(color: authBorder)),
                ],
              ),
            ),
            GoogleSignInButton(
              busy: _googleBusy,
              onPressed: _busy ? null : _continueWithGoogle,
            ),
            TextButton(
              onPressed: () =>
                  demoAuth.switchForm(GoRouter.of(context), isSignup: isSignup),
              child: Text(
                isSignup
                    ? 'Already have an account? Sign in'
                    : 'Create account',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
