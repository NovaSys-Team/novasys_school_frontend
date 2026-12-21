import 'package:flutter/material.dart';

class SetupStepHeader extends StatelessWidget {
  const SetupStepHeader({
    super.key,
    required this.currentStep,
    required this.totalSteps,
    this.onBack,
    this.onFinishLater,
  });

  final int currentStep;
  final int totalSteps;
  final VoidCallback? onBack;
  final VoidCallback? onFinishLater;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: EdgeInsets.symmetric(
          horizontal: onBack == null ? 0 : 4,
          vertical: 8,
        ),
        child: Row(
          children: [
            if (onBack != null) ...[
              GestureDetector(
                onTap: onBack,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFDCE5E3)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.chevron_left,
                    color: Color(0xFF0F2A29),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Text(
              'Step ${currentStep + 1} of $totalSteps',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5E6F6D),
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: onFinishLater,
              child: const Text(
                'Finish later',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF0A7C70),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Row(
        children: List.generate(totalSteps, (index) {
          final isActive = index <= currentStep;
          return Expanded(
            child: Container(
              height: 4,
              margin: EdgeInsets.only(right: index < totalSteps - 1 ? 6 : 0),
              decoration: BoxDecoration(
                color: isActive
                    ? const Color(0xFF0A7C70)
                    : const Color(0xFFDCE5E3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    ],
  );
}
