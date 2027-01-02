import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/verification_controller.dart';
import '../models/verification.dart';
import 'upload_document_sheet.dart';

/// D16 read-only "Documents" view. Pushed from D13's "Documents" row.
/// Shows which documents the admin approved and which were rejected, and
/// lets the driver replace a rejected one via the existing upload sheet.
class DriverDocumentsScreen extends StatefulWidget {
  const DriverDocumentsScreen({super.key});

  @override
  State<DriverDocumentsScreen> createState() => _DriverDocumentsScreenState();
}

class _DriverDocumentsScreenState extends State<DriverDocumentsScreen> {
  // Colour tokens shared with D15 driver_price_route_screen.dart.
  static const _bg = Color(0xFFF4F8F7);
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);
  static const _tile = Color(0xFFEEF2F1);

  // Banner + pill palette.
  static const _okBg = Color(0xFFE3F1EE);
  static const _okInk = Color(0xFF0B3B3A);
  static const _okSub = Color(0xFF2F5C58);
  static const _badBg = Color(0xFFFBE3E4);
  static const _badInk = Color(0xFF8C1D22);
  static const _badSub = Color(0xFF6B1418);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      verificationController.fetchStatus();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    body: SafeArea(
      child: ListenableBuilder(
        listenable: verificationController,
        builder: (context, _) {
          final docs = verificationController.docs;
          final review = verificationController.adminReview;
          final anyRejected = docs.any((d) => d.rejected);
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _topBar(context),
                const SizedBox(height: 16),
                _banner(anyRejected: anyRejected, review: review),
                const SizedBox(height: 14),
                _documentsCard(docs),
                const SizedBox(height: 14),
                _footerCard(),
              ],
            ),
          );
        },
      ),
    ),
  );

  Widget _topBar(BuildContext context) => Row(
    children: [
      _backButton(context),
      const SizedBox(width: 12),
      const Expanded(
        child: Text(
          'Documents',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _ink),
        ),
      ),
    ],
  );

  Widget _backButton(BuildContext context) => InkWell(
    onTap: () {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.driverAccount);
      }
    },
    borderRadius: BorderRadius.circular(10),
    child: Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.chevron_left, size: 20, color: _ink),
    ),
  );

  // ── Banner ─────────────────────────────────────────────────────────────

  Widget _banner({required bool anyRejected, required AdminReview? review}) {
    final bg = anyRejected ? _badBg : _okBg;
    final titleColor = anyRejected ? _badInk : _okInk;
    final subColor = anyRejected ? _badSub : _okSub;
    final icon = anyRejected
        ? Icons.error_outline
        : Icons.check_circle_outline;
    final title = anyRejected ? 'Action needed' : 'All documents verified';
    final String? subtitle;
    if (anyRejected) {
      subtitle = 'Upload a new copy of the documents below.';
    } else if (review != null) {
      subtitle = 'Reviewed ${review.reviewedAt}. You can take students.';
    } else {
      subtitle = null;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: titleColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 13, color: subColor),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Documents card ─────────────────────────────────────────────────────

  Widget _documentsCard(List<RequiredDocument> docs) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < docs.length; i++) _docRow(docs[i], first: i == 0),
      ],
    ),
  );

  Widget _docRow(RequiredDocument doc, {required bool first}) {
    final file = doc.originalFileName;
    final fileLabel = (file == null || file.isEmpty) ? 'Not uploaded' : file;
    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: first ? BorderSide.none : const BorderSide(color: _tile, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      fileLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: _muted),
                    ),
                  ],
                ),
              ),
              // No pill when the backend holds no file for this document:
              // an admin cannot have approved something never sent.
              if (doc.done) ...[
                const SizedBox(width: 10),
                _statusPill(doc.rejected),
              ],
            ],
          ),
          if (doc.rejected) ...[
            if ((doc.rejectionNote ?? '').isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: _badBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  doc.rejectionNote!,
                  style: const TextStyle(fontSize: 12, color: _badSub),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                onTap: () => _openUpload(doc),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: _teal,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Upload a new one',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusPill(bool rejected) {
    final bg = rejected ? _badBg : _okBg;
    final fg = rejected ? _badInk : _okInk;
    final label = rejected ? 'Rejected' : 'Approved';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Future<void> _openUpload(RequiredDocument doc) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => UploadDocumentSheet(doc: doc),
  );

  // ── Footer ─────────────────────────────────────────────────────────────

  Widget _footerCard() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 18, color: _muted),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            'Replace a document when it expires or your details change. '
            'An admin reviews every new upload.',
            style: TextStyle(fontSize: 13, color: _muted),
          ),
        ),
      ],
    ),
  );
}
