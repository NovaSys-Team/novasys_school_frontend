import 'package:flutter/material.dart';

class TopUserBar extends StatelessWidget {
  const TopUserBar({super.key});

  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);
  static const _avatarBg = Color(0xFFCFE8E4);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const CircleAvatar(radius: 22, backgroundColor: _avatarBg),
      const SizedBox(width: 12),
      const Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Signed in with Google',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: _muted,
              ),
            ),
            Text(
              'Ruwan Jayasinghe',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
          ],
        ),
      ),
      TextButton(
        onPressed: () => debugPrint('Sign out tapped'),
        child: const Text(
          'Sign out',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: _teal,
          ),
        ),
      ),
    ],
  );
}
