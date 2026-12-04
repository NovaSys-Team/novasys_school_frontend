import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/auth_validation.dart';
import '../controllers/demo_auth_controller.dart';
import '../widgets/auth_scaffold.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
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
            'Forgot your password?',
            icon: Icons.lock_outline,
            description:
                'Enter the email address associated with your account.',
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Email'),
            validator: AuthValidation.email,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () {
              if (_form.currentState!.validate()) {
                demoAuth.startRecovery(GoRouter.of(context), _email.text);
              }
            },
            child: const Text('Send reset code'),
          ),
          TextButton(
            onPressed: () => demoAuth.finishReset(GoRouter.of(context)),
            child: const Text('Back to sign in'),
          ),
        ],
      ),
    ),
  );
}
