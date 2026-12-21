import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/profile_setup_controller.dart';
import '../widgets/setup_form_card.dart';
import '../widgets/setup_step_header.dart';

class VehicleSetupScreen extends StatelessWidget {
  const VehicleSetupScreen({super.key});

  static const _bg = Color(0xFFF4F8F7);
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    body: SafeArea(
      child: ListenableBuilder(
        listenable: profileSetup,
        builder: (context, _) {
          final v = profileSetup.vehicle;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SetupStepHeader(
                      currentStep: 0,
                      totalSteps: 4,
                      onBack: () {
                        if (context.canPop()) context.pop();
                      },
                      onFinishLater: () {
                        if (context.canPop()) context.pop();
                      },
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Your vehicle',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Vehicle photos (parents see these)',
                      style: TextStyle(fontSize: 13, color: _muted),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final (i, label)
                            in ProfileSetupController
                                .vehiclePhotoLabels
                                .indexed) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(child: _photoSlot(label)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    _fieldRow('Model', '${v.make} ${v.model}', 'Year', v.year),
                    const SizedBox(height: 12),
                    _fieldRow(
                      'Number plate',
                      v.plateNumber,
                      'Student seats',
                      '${v.seatCapacity}',
                    ),
                    const SizedBox(height: 12),
                    _toggleRow(
                      'Air conditioned',
                      profileSetup.airConditioned,
                      profileSetup.toggleAirConditioned,
                    ),
                    const SizedBox(height: 12),
                    _toggleRow(
                      'Female attendant on board',
                      profileSetup.femaleAttendant,
                      profileSetup.toggleFemaleAttendant,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 54,
                      child: ElevatedButton(
                        onPressed: () =>
                            context.push(AppRoutes.driverPricingSetup),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _teal,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Next',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _photoSlot(String label) {
    final uploaded = profileSetup.hasVehiclePhoto(label);
    final slot = Container(
      decoration: uploaded
          ? BoxDecoration(
              color: const Color(0xFFCFE8E4),
              borderRadius: BorderRadius.circular(12),
            )
          : null,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: uploaded
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check, size: 20, color: _teal),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _teal,
                    ),
                  ),
                ],
              )
            : Text(
                '+ $label',
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
      ),
    );
    return Semantics(
      button: true,
      label: '$label photo, ${uploaded ? 'added' : 'not added'}',
      excludeSemantics: true,
      onTap: () => profileSetup.toggleVehiclePhoto(label),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => profileSetup.toggleVehiclePhoto(label),
        child: AspectRatio(
          aspectRatio: 1,
          child: uploaded
              ? slot
              : CustomPaint(painter: const _DashedBorderPainter(), child: slot),
        ),
      ),
    );
  }

  Widget _fieldRow(
    String leftLabel,
    String leftValue,
    String rightLabel,
    String rightValue,
  ) => Row(
    children: [
      Expanded(child: _field(leftLabel, leftValue)),
      const SizedBox(width: 12),
      Expanded(child: _field(rightLabel, rightValue)),
    ],
  );

  Widget _field(String label, String value) => SetupFormCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: _muted)),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
        ),
      ],
    ),
  );

  Widget _toggleRow(String label, bool value, VoidCallback onTap) => Semantics(
    checked: value,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SetupFormCard(
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
              ),
            ),
            Icon(
              value ? Icons.check_box : Icons.check_box_outline_blank,
              color: value ? _teal : _muted,
            ),
          ],
        ),
      ),
    ),
  );
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF9AABA8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final border = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      );
    for (final metric in border.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => false;
}
