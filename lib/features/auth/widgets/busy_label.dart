import 'package:flutter/material.dart';

/// A button label that shows a small spinner while the app waits for the
/// backend. Same look as the checkout's "Processing payment…" button.
class BusyLabel extends StatelessWidget {
  const BusyLabel({
    super.key,
    required this.busy,
    required this.label,
    required this.busyLabel,
  });

  final bool busy;
  final String label;
  final String busyLabel;

  @override
  Widget build(BuildContext context) => busy
      ? Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Flexible(child: Text(busyLabel)),
          ],
        )
      : Text(label);
}
