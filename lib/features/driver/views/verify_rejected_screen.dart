import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/verification_controller.dart';
import '../models/verification.dart';
import '../widgets/top_user_bar.dart';
import '../widgets/document_row.dart';
import 'upload_document_sheet.dart';

class VerifyRejectedScreen extends StatefulWidget {
  const VerifyRejectedScreen({super.key});

  @override
  State<VerifyRejectedScreen> createState() => _VerifyRejectedScreenState();
}

class _VerifyRejectedScreenState extends State<VerifyRejectedScreen> {
  static const _bg = Color(0xFFF4F8F7);
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);
  static const _mutedBg = Color(0xFFE7EDEC);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => verificationController.fetchStatus(),
    );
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
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TopUserBar(),
                const SizedBox(height: 14),
                _buildBanner(ctrl),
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
                    child: DocumentRow(
                      doc: doc,
                      // A rejected document still has its old file, so
                      // `done` alone would leave the driver no way to
                      // replace the very file the admin turned down.
                      onUpload: doc.done && !doc.rejected
                          ? null
                          : () => _showUploadSheet(context, doc),
                    ),
                  ),
                ),
                if (ctrl.adminReview != null) ...[
                  const SizedBox(height: 4),
                  _AdminNoteCard(review: ctrl.adminReview!),
                ],
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
        _buildFooter(context, ctrl),
      ],
    );
  }

  Widget _buildBanner(VerificationController ctrl) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFFFFEDE6),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Documents rejected',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'The admin couldn\'t verify ${ctrl.rejectedCount} of your documents. '
          'Please re-upload them and submit again.',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: _ink,
            height: 1.4,
          ),
        ),
      ],
    ),
  );

  Widget _buildFooter(BuildContext context, VerificationController ctrl) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: Column(
          children: [
            const Text(
              'Trips, requests and earnings unlock after admin approval.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: _muted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: ctrl.allRejectedFixed
                  ? () async {
                      final ok = await ctrl.resubmit();
                      if (!context.mounted) return;
                      if (ok) context.go(AppRoutes.driverVerifyReview);
                    }
                  : null,
              child: Container(
                height: 54,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: ctrl.allRejectedFixed ? _teal : _mutedBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    'Re-upload and resubmit',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ctrl.allRejectedFixed ? Colors.white : _muted,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  void _showUploadSheet(BuildContext context, doc) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => UploadDocumentSheet(doc: doc),
    );
  }
}

class _AdminNoteCard extends StatelessWidget {
  const _AdminNoteCard({required this.review});

  final AdminReview review;

  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _border = Color(0xFFDCE5E3);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFFFEDE6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.error_outline,
                size: 20,
                color: Color(0xFFC94A28),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              "Admin's note",
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          '"${review.note}"',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: _muted,
            fontStyle: FontStyle.italic,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text(
              'Reviewed by  ',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: _muted,
              ),
            ),
            Text(
              review.adminName,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
            const Spacer(),
            Text(
              review.reviewedAt,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: _muted,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
