import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/verification_controller.dart';
import '../widgets/top_user_bar.dart';

class VerifyApprovedScreen extends StatefulWidget {
  const VerifyApprovedScreen({super.key});

  @override
  State<VerifyApprovedScreen> createState() => _VerifyApprovedScreenState();
}

class _VerifyApprovedScreenState extends State<VerifyApprovedScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => verificationController.fetchStatus(),
    );
  }

  static const _bg = Color(0xFFF4F8F7);
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);
  static const _green = Color(0xFF157A40);
  static const _greenSoft = Color(0xFFE5F6EC);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TopUserBar(),
                  const SizedBox(height: 14),
                  _buildBanner(),
                  const SizedBox(height: 14),
                  _buildNextStep(),
                ],
              ),
            ),
          ),
          _buildFooter(context),
        ],
      ),
    ),
  );

  Widget _buildBanner() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _greenSoft,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: _green, width: 2)),
          ),
          child: const Text(
            "You're approved",
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: _green,
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Your documents are verified. One more step before you can take students.',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: _ink,
            height: 1.4,
          ),
        ),
      ],
    ),
  );

  Widget _buildNextStep() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFDCE5E3)),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Next: finish your account',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'Vehicle details · price per km · schools you serve · your home point',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: _muted,
            height: 1.4,
          ),
        ),
      ],
    ),
  );

  Widget _buildFooter(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
    child: Column(
      children: [
        const Text(
          // This screen is only shown to a driver who is already approved,
          // so it used to tell them to wait for something that had happened.
          'Finish these steps to start receiving transport requests.',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: _muted,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: () => context.go(AppRoutes.driverFinishProfile),
            style: ElevatedButton.styleFrom(
              backgroundColor: _teal,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Complete account'),
          ),
        ),
      ],
    ),
  );
}
