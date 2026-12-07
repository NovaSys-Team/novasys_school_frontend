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

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key});

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  final _controller = parentAttendance;
  SeatRequest? _child;
  DateTime? _month;
  DateTime? _date;
  int _stars = 0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_controller, parentDriverSearch, demoAuth]),
    builder: (context, _) {
      final children = parentDriverSearch
          .assignmentsFor(demoAuth.email)
          .toList();
      if (children.isEmpty) {
        return const AttendanceScaffold(
          title: 'Trip & attendance',
          body: Center(
            child: Text('Attendance appears after a seat is accepted.'),
          ),
        );
      }
      final child = children.contains(_child) ? _child! : children.first;
      final today = AttendanceController.dateOnly(_controller.now);
      final month = _month ?? DateTime(today.year, today.month);
      final days = {
        for (
          var day = 1;
          day <= DateTime(month.year, month.month + 1, 0).day;
          day++
        )
          if (DateTime(month.year, month.month, day).weekday <= DateTime.friday)
            DateTime(month.year, month.month, day): _controller.dayStatus(
              child,
              DateTime(month.year, month.month, day),
            ),
      };
      final date = days.containsKey(_date)
          ? _date!
          : days.entries
                    .where((entry) => entry.value == TripStatus.travelled)
                    .lastOrNull
                    ?.key ??
                (days.containsKey(today) ? today : days.keys.first);
      final absences = {
        for (final trip in AttendanceTrip.values)
          ?_controller.absenceFor(child, date, trip),
      };
      return AttendanceScaffold(
        title: 'Trip & attendance',
        subtitle: Builder(
          builder: (context) => attendanceText(
            context,
            '${child.details.childName} · ${paymentMonth(month)}',
          ),
        ),
        body: PaymentBody(
          children: [
            if (children.length > 1)
              Wrap(
                spacing: 8,
                children: [
                  for (final assignment in children)
                    ChoiceChip(
                      label: Text(assignment.details.childName),
                      selected: assignment == child,
                      onSelected: (_) => setState(() {
                        _child = assignment;
                        _date = null;
                        _stars = 0;
                      }),
                    ),
                ],
              ),
            Row(
              children: [
                _summary('Days travelled', TripStatus.travelled, days.values),
                const SizedBox(width: 8),
                _summary('Absent', TripStatus.absent, days.values),
                const SizedBox(width: 8),
                _summary('Holiday', TripStatus.holiday, days.values),
              ],
            ),
            PaymentCard(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: 'Previous month',
                        onPressed: () => _changeMonth(month, -1),
                        icon: const Icon(Icons.chevron_left, size: 18),
                      ),
                      Text(
                        paymentMonth(month),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      IconButton(
                        tooltip: 'Next month',
                        onPressed: () => _changeMonth(month, 1),
                        icon: const Icon(Icons.chevron_right, size: 18),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      for (final day in const [
                        'Mon',
                        'Tue',
                        'Wed',
                        'Thu',
                        'Fri',
                      ])
                        Expanded(
                          child: Center(child: attendanceText(context, day)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  for (final week in _weeks(days.keys))
                    Row(
                      children: [
                        for (final day in week)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: day == null
                                  ? const SizedBox(height: 43)
                                  : _CalendarDay(
                                      date: day,
                                      status: days[day]!,
                                      today: day == today,
                                      selected: day == date,
                                      onTap: () => setState(() => _date = day),
                                    ),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 6),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        _CalendarLegend(TripStatus.travelled),
                        _CalendarLegend(TripStatus.absent),
                        _CalendarLegend(TripStatus.holiday),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            PaymentCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${date.day} ${paymentMonths[date.month - 1]}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  for (final trip in AttendanceTrip.values)
                    _TripRow(trip, _controller.leg(child, date, trip)),
                  for (final record in absences)
                    TextButton(
                      onPressed: () =>
                          context.push(AppRoutes.absenceReceipt(record.id)),
                      child: Text(
                        'View ${record.period.label.toLowerCase()} absence',
                      ),
                    ),
                ],
              ),
            ),
            _ReviewCard(
              driverName: attendanceDriverName(child),
              stars: _stars,
              sent: _controller.ratingFor(child, month) != null,
              canRate: _controller.canRate(child, month),
              onSelect: (stars) => setState(() => _stars = stars),
              onSubmit: () {
                if (_controller.submitRating(child, month, _stars)) {
                  setState(() => _stars = 0);
                }
              },
            ),
          ],
        ),
      );
    },
  );

  void _changeMonth(DateTime month, int offset) => setState(() {
    _month = DateTime(month.year, month.month + offset);
    _date = null;
    _stars = 0;
  });

  Iterable<List<DateTime?>> _weeks(Iterable<DateTime> days) sync* {
    final cells = <DateTime?>[
      for (var i = 1; i < days.first.weekday; i++) null,
      ...days,
    ];
    while (cells.length % 5 != 0) {
      cells.add(null);
    }
    for (var i = 0; i < cells.length; i += 5) {
      yield cells.sublist(i, i + 5);
    }
  }

  Widget _summary(
    String label,
    TripStatus status,
    Iterable<TripStatus> values,
  ) => Expanded(
    child: PaymentCard(
      padding: const EdgeInsets.all(12),
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${values.where((value) => value == status).length}',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: _statusColor(context, status),
              ),
            ),
            attendanceText(context, label),
          ],
        ),
      ),
    ),
  );
}

Color _statusColor(BuildContext context, TripStatus status) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return switch (status) {
    TripStatus.travelled =>
      dark ? const Color(0xFF73DFA0) : const Color(0xFF107A43),
    TripStatus.absent =>
      dark ? const Color(0xFFFFA08B) : const Color(0xFFBD4429),
    _ => Theme.of(context).colorScheme.onSurfaceVariant,
  };
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({
    required this.date,
    required this.status,
    required this.selected,
    required this.today,
    required this.onTap,
  });

  final DateTime date;
  final TripStatus status;
  final bool selected;
  final bool today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final showDot =
        status == TripStatus.travelled ||
        status == TripStatus.absent ||
        status == TripStatus.holiday;
    return Semantics(
      selected: selected,
      button: true,
      onTap: onTap,
      label:
          '${MaterialLocalizations.of(context).formatFullDate(date)}, ${status.label}',
      excludeSemantics: true,
      child: Material(
        color: selected
            ? scheme.onSurface
            : today
            ? scheme.primaryContainer
            : scheme.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .6)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 43),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${date.day}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? scheme.surface
                        : status == TripStatus.unavailable ||
                              status == TripStatus.scheduled
                        ? scheme.onSurfaceVariant
                        : scheme.onSurface,
                  ),
                ),
                if (showDot) _StatusDot(status, selected: selected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot(this.status, {this.selected = false});
  final TripStatus status;
  final bool selected;

  @override
  Widget build(BuildContext context) => Icon(
    Icons.circle,
    size: 7,
    color: selected && status == TripStatus.travelled
        ? const Color(0xFF66D695)
        : _statusColor(context, status),
  );
}

class _CalendarLegend extends StatelessWidget {
  const _CalendarLegend(this.status);
  final TripStatus status;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _StatusDot(status),
      const SizedBox(width: 4),
      attendanceText(context, status.label),
    ],
  );
}

class _TripRow extends StatelessWidget {
  const _TripRow(this.trip, this.leg);
  final AttendanceTrip trip;
  final AttendanceLeg leg;

  @override
  Widget build(BuildContext context) {
    final morning = trip == AttendanceTrip.morning;
    final travelled = leg.status == TripStatus.travelled;
    final format = MaterialLocalizations.of(context);
    final color = _statusColor(context, leg.status);
    String time(DateTime value) => format.formatTimeOfDay(
      TimeOfDay.fromDateTime(value),
      alwaysUse24HourFormat: true,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: attendanceText(context, morning ? 'Morning' : 'Afternoon'),
          ),
          Expanded(
            flex: 4,
            child: travelled
                ? Text(
                    'Boarded ${time(leg.boarded!)} → ${morning ? 'school' : 'home'} ${time(leg.droppedOff!)}',
                  )
                : attendanceText(context, 'Boarding and drop-off —'),
          ),
          const SizedBox(width: 6),
          Flexible(
            flex: 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  travelled ? 'Dropped off' : leg.status.label,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.driverName,
    required this.stars,
    required this.sent,
    required this.canRate,
    required this.onSelect,
    required this.onSubmit,
  });

  final String driverName;
  final int stars;
  final bool sent;
  final bool canRate;
  final ValueChanged<int> onSelect;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF0D3939),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            sent
                ? 'Thanks for your review'
                : 'Rate $driverName’s service this month',
            style: const TextStyle(
              fontSize: 16,
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (sent)
            Text(
              'It will appear on $driverName’s profile after a quick check. '
              'Your child’s name and address are never shown.',
              style: const TextStyle(
                color: Color(0xFFD2E7E4),
                fontSize: 13,
                height: 1.45,
              ),
            )
          else if (!canRate)
            const Text(
              'Reviews are available for months with an active seat.',
              style: TextStyle(color: Color(0xFFD2E7E4)),
            )
          else ...[
            Wrap(
              spacing: 5,
              children: [
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    tooltip: '$star ${star == 1 ? 'star' : 'stars'}',
                    isSelected: star <= stars,
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF214C4B),
                      foregroundColor: const Color(0xFF9CC7C3),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => onSelect(star),
                    icon: const Icon(Icons.star_border_rounded),
                    selectedIcon: const Icon(
                      Icons.star_rounded,
                      color: paymentCoral,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: paymentCoral,
                foregroundColor: const Color(0xFF123231),
                disabledBackgroundColor: const Color(0xFF875C4B),
                disabledForegroundColor: Colors.white70,
                minimumSize: const Size.fromHeight(46),
              ),
              onPressed: stars == 0 ? null : onSubmit,
              child: const Text('Submit review'),
            ),
          ],
        ],
      ),
    ),
  );
}
