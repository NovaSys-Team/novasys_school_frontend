import 'package:flutter/material.dart';

class VerifyDocumentsReviewStub extends StatelessWidget {
  const VerifyDocumentsReviewStub({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F8F7),
    appBar: AppBar(
      title: const Text('Verification'),
      backgroundColor: const Color(0xFFF4F8F7),
      elevation: 0,
    ),
    body: const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.hourglass_top_rounded, size: 48, color: Color(0xFF0A7C70)),
          SizedBox(height: 16),
          Text(
            'Under review',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F2A29),
            ),
          ),
          SizedBox(height: 8),
          Text(
            'An admin is checking your documents.\nThis usually takes one working day.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Color(0xFF5E6F6D),
              height: 1.4,
            ),
          ),
        ],
      ),
    ),
  );
}
