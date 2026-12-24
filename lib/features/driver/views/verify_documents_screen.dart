import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/verification_controller.dart';
import '../models/verification.dart';
import '../widgets/top_user_bar.dart';
import '../widgets/hero_banner.dart';
import '../widgets/vehicle_type_picker.dart';
import '../widgets/seat_capacity_row.dart';
import '../widgets/document_row.dart';
import 'upload_document_sheet.dart';

class VerifyDocumentsScreen extends StatefulWidget {
  const VerifyDocumentsScreen({super.key});

  @override
  State<VerifyDocumentsScreen> createState() => _VerifyDocumentsScreenState();
}

class _VerifyDocumentsScreenState extends State<VerifyDocumentsScreen> {
  static const _bg = Color(0xFFF4F8F7);
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);
  static const _mutedBg = Color(0xFFE7EDEC);

  @override
  void initState() {
    super.initState();
    // Load any already-saved document statuses from the backend, and move
    // the driver to the right stage if they are past D01 already.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await verificationController.fetchStatus();
      if (!mounted) return;
      switch (verificationController.status) {
        case VerificationStatus.approved:
          context.go(AppRoutes.driverVerifyApproved);
        case VerificationStatus.underReview:
          context.go(AppRoutes.driverVerifyReview);
        case VerificationStatus.rejected:
          context.go(AppRoutes.driverVerifyRejected);
        case VerificationStatus.draft:
          break;
      }
    });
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
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TopUserBar(),
          const SizedBox(height: 14),
          const HeroBanner(),
          const SizedBox(height: 18),
          const Text(
            'Vehicle type',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          const SizedBox(height: 10),
          VehicleTypePicker(
            selected: ctrl.vehicleType,
            onChanged: ctrl.setVehicleType,
          ),
          const SizedBox(height: 14),
          SeatCapacityRow(
            capacity: ctrl.seatCapacity,
            onChanged: ctrl.setSeatCapacity,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Text(
                'Required documents',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
              const Spacer(),
              Text(
                '${ctrl.doneCount} of 5',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...ctrl.docs.map(
            (doc) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: DocumentRow(
                doc: doc,
                onUpload: doc.done
                    ? null
                    : () => _showUploadSheet(context, doc),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Center(
            child: Text(
              'Trips, requests and earnings unlock after admin approval.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: _muted,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: ctrl.allDone && !ctrl.loading
                ? () async {
                    final ok = await ctrl.submit();
                    if (!context.mounted) return;
                    if (ok) {
                      context.go(AppRoutes.driverVerifyReview);
                    } else {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(ctrl.error ?? 'Submission failed.'),
                          ),
                        );
                    }
                  }
                : null,
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                color: ctrl.allDone ? _teal : _mutedBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: Text(
                  'Submit for review',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ctrl.allDone ? Colors.white : _muted,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ),
    );
  }

  void _showUploadSheet(BuildContext context, doc) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => UploadDocumentSheet(doc: doc),
    );
  }
}
