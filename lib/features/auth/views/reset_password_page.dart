import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/auth_validation.dart';
import '../controllers/demo_auth_controller.dart';
import '../models/email_verification.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/busy_label.dart';
import '../widgets/password_field.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key, required this.details});

  /// The email and the reset code typed on "Check your email".
  final PasswordResetCode details;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  /// Sends the code and the new password. On success the controller opens
  /// sign-in; otherwise the backend's message is shown here.
  Future<void> _reset() async {
    if (_busy || !_form.currentState!.validate()) return;
    final router = GoRouter.of(context);
    setState(() => _busy = true);
    final error = await demoAuth.resetPassword(
      router,
      widget.details,
      _password.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error)));
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AuthHeading(
            'Set a new password',
            icon: Icons.lock_reset_outlined,
            description:
                'Use at least ${AuthValidation.minimumPasswordLength} characters.',
          ),
          const SizedBox(height: 24),
          PasswordField(
            controller: _password,
            label: 'New password',
            validator: AuthValidation.password,
          ),
          const SizedBox(height: 16),
          PasswordField(
            controller: _confirmation,
            label: 'Confirm password',
            validator: (value) =>
                value == _password.text ? null : 'Passwords must match',
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _reset,
            child: BusyLabel(
              busy: _busy,
              label: 'Reset password',
              busyLabel: 'Saving password…',
            ),
          ),
        ],
      ),
    ),
  );
}
