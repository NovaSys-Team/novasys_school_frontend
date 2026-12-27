import 'package:flutter/material.dart';

class SetupStepHeader extends StatelessWidget {
  const SetupStepHeader({
    super.key,
    this.currentStep,
    this.totalSteps,
    this.onBack,
    this.onFinishLater,
  });

  /// Zero-based position among the numbered setup steps, or null for a
  /// screen that sits outside them. The profile review is one: the four
  /// numbered steps are the vehicle, the price, the schools and the home
  /// point, so numbering the profile as well repeated "Step 1 of 4".
  final int? currentStep;
  final int? totalSteps;
  final VoidCallback? onBack;
  final VoidCallback? onFinishLater;

  @override
  Widget build(BuildContext context) {
    final step = currentStep;
    final total = totalSteps;
    return Column(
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
              if (step != null && total != null)
                Text(
                  'Step ${step + 1} of $total',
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
        if (step != null && total != null) ...[
          const SizedBox(height: 8),
          Row(
            children: List.generate(total, (index) {
              final isActive = index <= step;
              return Expanded(
                child: Container(
                  height: 4,
                  margin: EdgeInsets.only(right: index < total - 1 ? 6 : 0),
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
      ],
    );
  }
}
