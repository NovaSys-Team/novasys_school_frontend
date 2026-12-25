import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import 'payment_widgets.dart';

/// Back button for the child screens.
///
/// Its own copy rather than RequestBackButton, because that one falls back to
/// the Find driver screen when there is nothing to pop, which is the wrong
/// place to land from "My children".
class ChildBackButton extends StatelessWidget {
  const ChildBackButton({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 16),
    child: IconButton.outlined(
      tooltip: 'Back',
      onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.more);
        }
      },
      icon: const Icon(Icons.chevron_left),
      style: IconButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.surface,
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}

/// Marks a child who has a health note, so a driver knows to read it.
class HealthNoteChip extends StatelessWidget {
  const HealthNoteChip({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: paymentCoral.withValues(alpha: .16),
      borderRadius: BorderRadius.circular(24),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.medical_information_outlined, size: 14),
        SizedBox(width: 5),
        Text(
          'Health note',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}
