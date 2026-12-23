import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../controllers/verification_controller.dart';
import '../models/email_verification.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/busy_label.dart';

class VerifyPage extends StatefulWidget {
  const VerifyPage({super.key, required this.details});

  final EmailVerification details;

  @override
  State<VerifyPage> createState() => _VerifyPageState();
}

class _VerifyPageState extends State<VerifyPage> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  late final VerificationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = VerificationController(GoRouter.of(context), widget.details);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _input.dispose();
    super.dispose();
  }

  Future<void> _verify() => _show(_controller.verify());

  Future<void> _resend() {
    _input.clear();
    _controller.updateCode('');
    _focus.requestFocus();
    return _show(_controller.resend());
  }

  /// Shows the backend's error message, if any, in a SnackBar.
  Future<void> _show(Future<String?> action) async {
    final error = await action;
    if (!mounted || error == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error)));
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
    child: ListenableBuilder(
      listenable: Listenable.merge([_controller, _focus]),
      builder: (context, child) {
        final seconds = _controller.secondsRemaining;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthHeading('Check your email', icon: Icons.mail_outline),
            const SizedBox(height: 8),
            Text(
              widget.details.email,
              style: const TextStyle(
                color: authInk,
                fontWeight: FontWeight.w600,
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: _controller.changeEmail,
                child: const Text('Change email'),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Verification code',
              style: TextStyle(color: authInk, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.ltr,
              child: SizedBox(
                height: 54,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ExcludeSemantics(
                      child: Row(
                        children: [
                          for (
                            var index = 0;
                            index < VerificationController.codeLength;
                            index++
                          ) ...[
                            if (index > 0) const SizedBox(width: 8),
                            Expanded(child: _digitBox(index)),
                          ],
                        ],
                      ),
                    ),
                    Semantics(
                      label: 'Six-digit verification code',
                      child: TextField(
                        controller: _input,
                        focusNode: _focus,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(
                            VerificationController.codeLength,
                          ),
                        ],
                        showCursor: false,
                        style: const TextStyle(color: Colors.transparent),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                        onChanged: _controller.updateCode,
                        onSubmitted: (_) => _verify(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _controller.canVerify ? _verify : null,
              child: BusyLabel(
                busy: _controller.verifying,
                label: 'Verify & continue',
                busyLabel: 'Verifying…',
              ),
            ),
            TextButton(
              onPressed:
                  seconds > 0 || _controller.verifying || _controller.resending
                  ? null
                  : _resend,
              child: BusyLabel(
                busy: _controller.resending,
                label: seconds > 0
                    ? 'Resend code in ${seconds}s'
                    : 'Resend code',
                busyLabel: 'Sending code…',
              ),
            ),
            // Password recovery has no backend yet, so it is still a preview.
            if (widget.details.purpose ==
                EmailVerificationPurpose.passwordRecovery) ...[
              const SizedBox(height: 8),
              const Text(
                'UI preview. Enter six digits to continue.',
                style: TextStyle(color: authMuted),
              ),
            ],
          ],
        );
      },
    ),
  );

  Widget _digitBox(int index) {
    final code = _controller.code;
    final active = index == code.length && _focus.hasFocus;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF4F8F7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? authTeal : authBorder,
          width: active ? 2 : 1,
        ),
      ),
      child: Center(
        child: Text(
          index < code.length ? code[index] : '',
          style: const TextStyle(
            color: authInk,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
