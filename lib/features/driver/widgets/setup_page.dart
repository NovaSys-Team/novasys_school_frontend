import 'package:flutter/material.dart';

import 'setup_step_header.dart';

/// Setup wizard layout: header and title on top, scrolling content, and
/// Back / Next buttons fixed to the bottom.
class SetupPage extends StatelessWidget {
  const SetupPage({
    super.key,
    required this.currentStep,
    required this.title,
    required this.child,
    required this.onBack,
    required this.onNext,
    required this.onFinishLater,
    this.nextLabel = 'Next',
  });

  /// Zero-based, as in [SetupStepHeader].
  final int currentStep;
  final String title;
  final Widget child;
  final VoidCallback onBack;

  /// Next is disabled when null.
  final VoidCallback? onNext;
  final VoidCallback onFinishLater;
  final String nextLabel;

  static const _ink = Color(0xFF0F2A29);
  static const _teal = Color(0xFF0A7C70);
  static const _border = Color(0xFFDCE5E3);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: Column(
        children: [
          _centered(_header(), top: 12, bottom: 14),
          const Divider(height: 1, thickness: 1, color: _border),
          Expanded(
            child: SingleChildScrollView(
              child: _centered(child, top: 20, bottom: 24),
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFEEF2F1)),
          _centered(_buttons(), top: 14, bottom: 14),
        ],
      ),
    ),
  );

  Widget _centered(
    Widget child, {
    required double top,
    required double bottom,
  }) => Padding(
    padding: EdgeInsets.fromLTRB(20, top, 20, bottom),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );

  Widget _header() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SetupStepHeader(
        currentStep: currentStep,
        totalSteps: 4,
        onFinishLater: onFinishLater,
      ),
      const SizedBox(height: 14),
      Text(
        title,
        style: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: _ink,
        ),
      ),
    ],
  );

  Widget _buttons() {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    const textStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
    return Row(
      children: [
        Expanded(
          flex: 118,
          child: SizedBox(
            height: 54,
            child: OutlinedButton(
              onPressed: onBack,
              style: OutlinedButton.styleFrom(
                foregroundColor: _ink,
                side: const BorderSide(color: _border),
                shape: shape,
              ),
              child: const Text('Back', style: textStyle),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 222,
          child: SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: onNext,
              style: ElevatedButton.styleFrom(
                backgroundColor: _teal,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: shape,
              ),
              child: Text(nextLabel, style: textStyle),
            ),
          ),
        ),
      ],
    );
  }
}
