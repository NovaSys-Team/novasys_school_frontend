import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/auth_validation.dart';
import '../controllers/demo_auth_controller.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/busy_label.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();

  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  /// Asks for a reset code and shows the backend's reply, which is the same
  /// for every email address (or the error, if the call failed).
  Future<void> _send() async {
    if (_busy || !_form.currentState!.validate()) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final message = await demoAuth.startRecovery(router, _email.text);
    if (mounted) setState(() => _busy = false);
    if (message.isEmpty) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
            onPressed: _busy ? null : _send,
            child: BusyLabel(
              busy: _busy,
              label: 'Send reset code',
              busyLabel: 'Sending code…',
            ),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => demoAuth.finishReset(GoRouter.of(context)),
            child: const Text('Back to sign in'),
          ),
        ],
      ),
    ),
  );
}
