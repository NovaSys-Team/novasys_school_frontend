import 'package:flutter/material.dart';

import 'auth_scaffold.dart';

class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: authInk,
      side: const BorderSide(color: authBorder),
      minimumSize: const Size(0, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    ),
    icon: Image.asset(
      'assets/auth/google_g.png',
      width: 18,
      height: 18,
      excludeFromSemantics: true,
    ),
    label: const Text('Continue with Google', textAlign: TextAlign.center),
  );
}
