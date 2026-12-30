import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/verification_controller.dart';
import '../models/verification.dart';
import '../widgets/top_user_bar.dart';
import '../widgets/document_row.dart';

class VerifyUnderReviewScreen extends StatefulWidget {
  const VerifyUnderReviewScreen({super.key});

  @override
  State<VerifyUnderReviewScreen> createState() =>
      _VerifyUnderReviewScreenState();
}

class _VerifyUnderReviewScreenState extends State<VerifyUnderReviewScreen> {
  static const _bg = Color(0xFFF4F8F7);
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _tealDark = Color(0xFF0B3B3A);
  static const _green = Color(0xFF157A40);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _refreshAndRoute(context),
    );
  }

  /// Pulls the latest status from the backend; if the driver has now been
  /// approved or rejected, moves them to the right screen.
  Future<void> _refreshAndRoute(BuildContext context) async {
    await verificationController.fetchStatus();
    if (!context.mounted) return;
    switch (verificationController.status) {
      case VerificationStatus.approved:
        context.go(AppRoutes.driverVerifyApproved);
      case VerificationStatus.rejected:
        context.go(AppRoutes.driverVerifyRejected);
      case VerificationStatus.underReview:
      case VerificationStatus.draft:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    body: SafeArea(
      child: ListenableBuilder(
        listenable: verificationController,
        builder: (context, _) => _buildBody(context),
      ),
    ),
  );

  Widget _buildBody(BuildContext context) {
    final ctrl = verificationController;
    final submitted = ctrl.submittedAt;
    final timeStr = submitted != null
        ? 'Today ${submitted.hour.toString().padLeft(2, '0')}:${submitted.minute.toString().padLeft(2, '0')}'
        : 'Today 09:12';

    // Pulling down does the same as "Check status again", which is the
    // gesture a driver waiting on a decision reaches for first.
    return RefreshIndicator(
      onRefresh: () => _refreshAndRoute(context),
      child: SingleChildScrollView(
        // Always scrollable, or the pull does nothing on a short screen.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          const TopUserBar(),
          const SizedBox(height: 14),
          _buildBanner(timeStr),
          const SizedBox(height: 18),
          Text(
            'Required documents · ${ctrl.doneCount} of ${ctrl.totalDocs}',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          const SizedBox(height: 14),
          ...ctrl.docs.map(
            (doc) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: DocumentRow(doc: doc),
            ),
          ),
          const SizedBox(height: 4),
          _buildWhatHappensNext(),
          const SizedBox(height: 18),
          _buildDemoActions(context),
          const SizedBox(height: 14),
          ],
        ),
      ),
    );
  }

  Widget _buildBanner(String timeStr) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF8EC),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Under review',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: _green,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Thanks! Your documents are in the admin queue. '
          'You will get a push when a decision is made.',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: _ink,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        // The queue position and the average review time were invented
        // numbers, the same for every driver. The backend does not report
        // either, so only the time they actually submitted is shown.
        Row(
          children: [
            _statColumn('SUBMITTED', timeStr),
          ],
        ),
      ],
    ),
  );

  Widget _statColumn(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: _muted,
          letterSpacing: 0.5,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        value,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: _tealDark,
        ),
      ),
    ],
  );

  Widget _buildWhatHappensNext() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFDCE5E3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'What happens next',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
        const SizedBox(height: 14),
        _stepRow(
          '1',
          'Admin opens your documents, usually within 1 working day.',
        ),
        const SizedBox(height: 12),
        // No push notifications exist yet, so do not promise one.
        _stepRow('2', 'Check back here to see the decision.'),
        const SizedBox(height: 12),
        _stepRow(
          '3',
          'If approved, you can set up vehicle and start taking students.',
        ),
      ],
    ),
  );

  Widget _stepRow(String number, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 24,
        child: Text(
          number,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: _tealDark,
          ),
        ),
      ),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: _muted,
            height: 1.4,
          ),
        ),
      ),
    ],
  );

  Widget _buildDemoActions(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFDCE5E3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Waiting for the admin',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: _muted,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            onPressed: verificationController.loading
                ? null
                : () => _refreshAndRoute(context),
            icon: const Icon(Icons.refresh, size: 18),
            label: Text(
              verificationController.loading
                  ? 'Checking…'
                  : 'Check status again',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: _tealDark,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
