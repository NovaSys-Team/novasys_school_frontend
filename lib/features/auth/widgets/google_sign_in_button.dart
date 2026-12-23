import 'package:flutter/material.dart';

import 'auth_scaffold.dart';
import 'busy_label.dart';

class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    super.key,
    required this.onPressed,
    this.busy = false,
  });

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// Shows the same spinner as the other buttons, in place of the Google
  /// logo, while Google sign-in runs. The button is disabled meanwhile.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: authInk,
      side: const BorderSide(color: authBorder),
      minimumSize: const Size(0, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    );
    if (busy) {
      return OutlinedButton(
        onPressed: null,
        style: style,
        child: const BusyLabel(
          busy: true,
          label: 'Continue with Google',
          busyLabel: 'Signing in with Google…',
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: style,
      icon: Image.asset(
        'assets/auth/google_g.png',
        width: 18,
        height: 18,
        excludeFromSemantics: true,
      ),
      label: const Text('Continue with Google', textAlign: TextAlign.center),
    );
  }
}
