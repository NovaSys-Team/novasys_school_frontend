import 'package:flutter/material.dart';

class DriverRequestsPlaceholder extends StatelessWidget {
  const DriverRequestsPlaceholder({super.key});

  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.person_add_alt_1_outlined, size: 48, color: _muted),
          SizedBox(height: 12),
          Text(
            'Transport requests',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          SizedBox(height: 6),
          Text(
            "This screen isn't built yet.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: _muted),
          ),
        ],
      ),
    ),
  );
}
