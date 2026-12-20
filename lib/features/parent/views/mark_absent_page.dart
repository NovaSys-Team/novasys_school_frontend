import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../auth/controllers/demo_auth_controller.dart';
import '../controllers/attendance_controller.dart';
import '../controllers/driver_search_controller.dart';
import '../models/attendance.dart';
import '../models/driver_search.dart';
import '../widgets/attendance_widgets.dart';
import '../widgets/payment_widgets.dart';
import 'absence_recorded_page.dart';

class MarkAbsentPage extends StatefulWidget {
  const MarkAbsentPage({super.key});

  @override
  State<MarkAbsentPage> createState() => _MarkAbsentPageState();
}

class _MarkAbsentPageState extends State<MarkAbsentPage> {
  final _controller = parentAttendance;
  SeatRequest? _child;
  DateTime? _date;
  AbsencePeriod? _period;
  AbsenceReason? _reason;
  bool _submitting = false;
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

  bool _available(SeatRequest child, DateTime date) => AbsencePeriod.values.any(
    (period) => _controller.canRecord(child, date, period),
  );

  String _tripDescription(
    SeatRequest child,
    DateTime date,
    AbsencePeriod period,
  ) {
    final trip = period.trips.first;
    final cutoff = trip == AttendanceTrip.morning ? '06:30' : '13:00';
    final remaining = _controller.remaining(date, trip);
    if (remaining <= Duration.zero) {
      return period == AbsencePeriod.wholeDay
          ? 'Unavailable after morning cutoff'
          : 'Cutoff $cutoff passed · ask support';
    }
    if (!_controller.canRecord(child, date, period)) {
      return 'Unavailable for this date';
    }
    final minutes = (remaining.inSeconds / 60).ceil();
    return 'Cutoff $cutoff · ${minutes ~/ 60} h ${minutes % 60} min left';
  }

  Future<void> _submit(
    SeatRequest child,
    DateTime date,
    AbsencePeriod period,
    AbsenceReason reason,
  ) async {
    if (_submitting) return;
    setState(() {
      _child = child;
      _date = date;
      _submitting = true;
    });
    final result = await _controller.submitAbsence(child, date, period, reason);
    if (!mounted) return;
    if (result.record case final record?) {
      context.go(AppRoutes.absenceReceipt(record.id));
      return;
    }
    setState(() => _submitting = false);
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => AbsenceFailedPage(
          reason: result.error!,
          onRetry: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final assignments = parentDriverSearch
        .assignmentsFor(demoAuth.email)
        .toList();
    if (assignments.isEmpty) {
      return const AttendanceScaffold(
        plain: true,
        title: 'Mark absent',
        body: Center(
          child: Text('An accepted seat is required to mark an absence.'),
        ),
      );
    }
    final child = assignments.contains(_child) ? _child! : assignments.first;
    final firstDate = _controller.firstAbsenceDate(child);
    final chosenDate = _date;
    final date = chosenDate != null && !chosenDate.isBefore(firstDate)
        ? chosenDate
        : firstDate;
    final period = _period;
    final reason = _reason;
    final availablePeriods = AbsencePeriod.values
        .where((option) => _controller.canRecord(child, date, option))
        .toSet();
    final format = MaterialLocalizations.of(context);
    final today = AttendanceController.dateOnly(_controller.now);
    final canConfirm =
        !_submitting &&
        period != null &&
        reason != null &&
        availablePeriods.contains(period);
    return AttendanceScaffold(
      plain: true,
      title: 'Mark absent',
      actions: FilledButton(
        onPressed: !canConfirm
            ? null
            : () => _submit(child, date, period, reason),
        child: _submitting
            ? const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      'Recording absence…',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              )
            : const Text('Confirm absence'),
      ),
      body: IgnorePointer(
        ignoring: _submitting,
        child: PaymentBody(
          children: [
            _AbsenceSection(
              'Child',
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final assignment in assignments)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: SizedBox(
                          width: 160,
                          child: AttendanceChoice(
                            selected: child == assignment,
                            onTap: () => setState(() {
                              _child = assignment;
                              _date = null;
                              _period = null;
                            }),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    foregroundImage:
                                        assignment.details.photo == null
                                        ? null
                                        : MemoryImage(
                                            assignment.details.photo!,
                                          ),
                                    child: Text(
                                      assignment
                                          .details
                                          .childName
                                          .characters
                                          .first,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      assignment.details.childName,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            _AbsenceSection(
              'Date',
              SizedBox(
                height: 72,
                child: ListView.builder(
                  key: ValueKey(child),
                  scrollDirection: Axis.horizontal,
                  itemBuilder: (context, index) {
                    final day = _controller.absenceDateAt(firstDate, index);
                    final holiday = _controller.isHoliday(day);
                    final available = _available(child, day);
                    final theme = Theme.of(context);
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: SizedBox(
                        width: 63,
                        child: Tooltip(
                          message: format.formatFullDate(day),
                          child: AttendanceChoice(
                            selected: date == day && available,
                            solid: true,
                            onTap: available
                                ? () => setState(() {
                                    _date = day;
                                    _period = null;
                                  })
                                : null,
                            child: Center(
                              child: DefaultTextStyle.merge(
                                style: TextStyle(
                                  color: !available
                                      ? theme.disabledColor
                                      : date == day
                                      ? theme.colorScheme.surface
                                      : null,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      const [
                                        'MON',
                                        'TUE',
                                        'WED',
                                        'THU',
                                        'FRI',
                                      ][day.weekday - 1],
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    Text(
                                      '${day.day}',
                                      style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (holiday || day == today)
                                      Text(
                                        holiday ? 'HOLIDAY' : 'TODAY',
                                        style: const TextStyle(fontSize: 9),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            _AbsenceSection(
              'Which trip?',
              Column(
                children: [
                  for (final option in AbsencePeriod.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AttendanceChoice(
                        selected:
                            period == option &&
                            availablePeriods.contains(option),
                        onTap: availablePeriods.contains(option)
                            ? () => setState(() => _period = option)
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                period == option &&
                                        availablePeriods.contains(option)
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                size: 21,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      option.label,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Builder(
                                      builder: (context) => Text(
                                        _tripDescription(child, date, option),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color:
                                                  _controller.remaining(
                                                        date,
                                                        option.trips.first,
                                                      ) <=
                                                      Duration.zero
                                                  ? Theme.of(context)
                                                        .colorScheme
                                                        .error
                                                  : null,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _AbsenceSection(
              'Reason',
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final option in AbsenceReason.values)
                    ChoiceChip(
                      label: Text(option.label),
                      selected: reason == option,
                      showCheckmark: false,
                      shape: const StadiumBorder(),
                      onSelected: (_) => setState(() => _reason = option),
                    ),
                ],
              ),
            ),
            PaymentCard(
              tinted: true,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: attendanceText(
                      context,
                      '${child.details.childName} keeps their seat. '
                      '${attendanceDriverName(child)}’s stop list updates for this trip only.',
                    ),
                  ),
                ],
              ),
            ),
            if (AbsencePeriod.values.any(
              (option) =>
                  _controller.remaining(date, option.trips.first) <=
                  Duration.zero,
            ))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => context.push(AppRoutes.support),
                  child: const Text('Ask support'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AbsenceSection extends StatelessWidget {
  const _AbsenceSection(this.label, this.child);

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      child,
    ],
  );
}
