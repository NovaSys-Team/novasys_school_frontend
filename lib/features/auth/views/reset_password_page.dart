import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/auth_validation.dart';
import '../controllers/demo_auth_controller.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/password_field.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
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
            onPressed: () {
              if (_form.currentState!.validate()) {
                demoAuth.finishReset(GoRouter.of(context));
              }
            },
            child: const Text('Reset password'),
          ),
        ],
      ),
    ),
  );
}
