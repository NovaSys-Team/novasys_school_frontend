import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/attendance_controller.dart';
import '../models/attendance.dart';
import '../widgets/attendance_widgets.dart';
import '../widgets/payment_widgets.dart';

class AbsenceRecordedPage extends StatefulWidget {
  const AbsenceRecordedPage({super.key, required this.record});

  final AbsenceRecord record;

  @override
  State<AbsenceRecordedPage> createState() => _AbsenceRecordedPageState();
}

class _AbsenceRecordedPageState extends State<AbsenceRecordedPage> {
  final _controller = parentAttendance;
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final firstTrip = record.period.trips.first;
    final restored =
        _controller.absenceFor(record.assignment, record.date, firstTrip) !=
        record;
    final canRestore = _controller.canRestore(record);
    final format = MaterialLocalizations.of(context);
    final date = format.formatFullDate(record.date);
    final cutoff = format.formatTimeOfDay(
      TimeOfDay.fromDateTime(firstTrip.cutoff(record.date)),
      alwaysUse24HourFormat: true,
    );
    return _AbsenceOutcome(
      heading: restored ? 'Trip restored' : 'Absence recorded!',
      icon: restored
          ? Icons.check_circle_outline
          : Icons.event_available_outlined,
      description: restored
          ? 'The trip is back on the driver’s stop list.'
          : 'The selected trip has been marked absent.',
      details:
          '${record.assignment.details.childName} · $date · ${record.period.label}',
      notification: restored
          ? null
          : 'Driver ${record.assignment.driver.name} has been notified (simulated).',
      status: restored ? 'Status: Scheduled' : 'Status: Absent',
      nextSteps: restored
          ? 'Attendance has been updated and the reserved seat is ready for this trip.'
          : canRestore
          ? 'Restore before $cutoff on $date. After the cutoff, contact Help & Support.'
          : 'The $cutoff cutoff on $date has passed. Contact Help & Support for changes.',
      primary: (
        label: 'Back to home',
        onPressed: () => context.go(AppRoutes.home),
      ),
      secondary: (
        label: restored
            ? 'View trip & attendance'
            : canRestore
            ? 'Restore trip'
            : 'Ask support',
        onPressed: restored
            ? () => context.go(AppRoutes.attendance)
            : canRestore
            ? () {
                _controller.restore(record);
                setState(() {});
              }
            : () => context.push(AppRoutes.support),
      ),
    );
  }
}

class AbsenceFailedPage extends StatelessWidget {
  const AbsenceFailedPage({
    super.key,
    required this.reason,
    required this.onRetry,
  });

  final String reason;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => _AbsenceOutcome(
    heading: 'Unable to record absence',
    icon: Icons.error_outline,
    isError: true,
    description: 'Review the reason below and try again.',
    status: 'Submission failed',
    nextSteps: reason,
    primary: (label: 'Try again', onPressed: onRetry),
    secondary: (
      label: 'Back to home',
      onPressed: () => context.go(AppRoutes.home),
    ),
  );
}

typedef _OutcomeAction = ({String label, VoidCallback onPressed});

class _AbsenceOutcome extends StatelessWidget {
  const _AbsenceOutcome({
    required this.heading,
    required this.icon,
    required this.description,
    required this.status,
    required this.nextSteps,
    required this.primary,
    required this.secondary,
    this.details,
    this.notification,
    this.isError = false,
  });

  final String heading;
  final IconData icon;
  final String description;
  final String status;
  final String nextSteps;
  final _OutcomeAction primary;
  final _OutcomeAction secondary;
  final String? details;
  final String? notification;
  final bool isError;

  @override
  Widget build(BuildContext context) => AttendanceScaffold(
    title: 'Mark absent',
    plain: true,
    actions: Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: primary.onPressed,
            child: Text(primary.label),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: secondary.onPressed,
            child: Text(secondary.label),
          ),
        ],
      ),
    ),
    body: LayoutBuilder(
      builder: (context, constraints) {
        final theme = Theme.of(context);
        final dark = theme.brightness == Brightness.dark;
        final iconColor = isError
            ? theme.colorScheme.onErrorContainer
            : dark
            ? const Color(0xFF73DFA0)
            : const Color(0xFF107A43);
        final iconBackground = isError
            ? theme.colorScheme.errorContainer
            : dark
            ? const Color(0xFF183B2D)
            : const Color(0xFFE2F5E9);
        return PaymentBody(
          key: ValueKey(heading),
          children: [
            SizedBox(height: (constraints.maxHeight * .10).clamp(12.0, 62.0)),
            Semantics(
              liveRegion: true,
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: iconBackground,
                    foregroundColor: iconColor,
                    child: Icon(icon, size: 38),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    heading,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(description, textAlign: TextAlign.center),
                  if (details case final text?) ...[
                    const SizedBox(height: 8),
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (notification case final text?) ...[
                    const SizedBox(height: 6),
                    Text(
                      text,
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
            PaymentCard(
              tinted: true,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    status,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(nextSteps, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}
