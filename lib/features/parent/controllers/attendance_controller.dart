import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/attendance.dart';
import '../models/driver_search.dart';
import 'driver_search_controller.dart';

class AttendanceController extends ChangeNotifier {
  AttendanceController({
    required this.driverSearch,
    DateTime Function()? clock,
    Iterable<DateTime> holidays = const [],
    this.moderationDelay = const Duration(seconds: 30),
  }) : _clock = clock ?? DateTime.now,
       _holidays = holidays.map(dateOnly).toSet();

  final DriverSearchController driverSearch;
  final DateTime Function() _clock;
  final Set<DateTime> _holidays;
  final Duration moderationDelay;
  final _stopsSkipped =
      <(SeatRequest, DateTime, AttendanceTrip), AbsenceRecord>{};
  final _driverNotices = <AbsenceRecord>[];
  final _ratings = <(String, String, DateTime), MonthlyDriverRating>{};
  final _moderationTimers = <Timer>{};

  DateTime get now => _clock();
  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime firstAbsenceDate(SeatRequest assignment) {
    final today = dateOnly(now);
    final start = assignment.startsOn;
    final first = start != null && start.isAfter(today)
        ? dateOnly(start)
        : today;
    return first.weekday > DateTime.friday
        ? DateTime(first.year, first.month, first.day + 8 - first.weekday)
        : first;
  }

  DateTime absenceDateAt(DateTime first, int index) {
    final weekends = (first.weekday - 1 + index) ~/ DateTime.friday;
    return DateTime(first.year, first.month, first.day + index + 2 * weekends);
  }

  List<AbsenceRecord> get driverNotices => List.unmodifiable(_driverNotices);

  AbsenceRecord? receiptFor(int? id, String parent) {
    if (id == null || id < 1 || id > _driverNotices.length) return null;
    final record = _driverNotices[id - 1];
    return record.assignment.parent == parent.trim().toLowerCase()
        ? record
        : null;
  }

  bool isHoliday(DateTime date) =>
      date.weekday >= DateTime.saturday || _holidays.contains(dateOnly(date));

  bool _assigned(SeatRequest assignment) =>
      driverSearch.assignmentsFor(assignment.parent).contains(assignment);

  bool _hasTrip(SeatRequest assignment, AttendanceTrip trip) =>
      switch (assignment.details.trip) {
        SeatTrip.bothWays => true,
        SeatTrip.morning => trip == AttendanceTrip.morning,
        SeatTrip.afternoon => trip == AttendanceTrip.afternoon,
      };

  bool isSchoolDate(SeatRequest assignment, DateTime date) =>
      !isHoliday(date) &&
      assignment.startsOn != null &&
      !dateOnly(date).isBefore(dateOnly(assignment.startsOn!));

  Duration remaining(DateTime date, AttendanceTrip trip) =>
      trip.cutoff(date).difference(now);

  bool isStopSkipped(
    SeatRequest assignment,
    DateTime date,
    AttendanceTrip trip,
  ) => absenceFor(assignment, date, trip) != null;

  AbsenceRecord? absenceFor(
    SeatRequest assignment,
    DateTime date,
    AttendanceTrip trip,
  ) => _stopsSkipped[(assignment, dateOnly(date), trip)];

  bool canRecord(SeatRequest assignment, DateTime date, AbsencePeriod period) =>
      _recordError(assignment, date, period) == null;

  String? _recordError(
    SeatRequest assignment,
    DateTime date,
    AbsencePeriod period,
  ) {
    if (!_assigned(assignment)) {
      return 'This child no longer has an accepted seat.';
    }
    if (isHoliday(date)) return 'The selected date is a school holiday.';
    if (!isSchoolDate(assignment, date)) {
      return 'The reserved seat is unavailable on the selected date.';
    }
    for (final trip in period.trips) {
      final label = trip.label.toLowerCase();
      if (!_hasTrip(assignment, trip)) {
        return 'The reservation does not include $label.';
      }
      if (isStopSkipped(assignment, date, trip)) {
        return 'An absence is already recorded for $label.';
      }
      if (remaining(date, trip) <= Duration.zero) {
        return 'The cutoff for $label has passed. Contact Help & Support for changes.';
      }
    }
    return null;
  }

  Future<({AbsenceRecord? record, String? error})> submitAbsence(
    SeatRequest assignment,
    DateTime date,
    AbsencePeriod period,
    AbsenceReason reason,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final error = _recordError(assignment, date, period);
    return error == null
        ? (record: _saveRecord(assignment, date, period, reason), error: null)
        : (record: null, error: error);
  }

  AbsenceRecord? record(
    SeatRequest assignment,
    DateTime date,
    AbsencePeriod period,
    AbsenceReason reason,
  ) {
    if (!canRecord(assignment, date, period)) return null;
    return _saveRecord(assignment, date, period, reason);
  }

  AbsenceRecord _saveRecord(
    SeatRequest assignment,
    DateTime date,
    AbsencePeriod period,
    AbsenceReason reason,
  ) {
    final record = AbsenceRecord(
      _driverNotices.length + 1,
      assignment,
      dateOnly(date),
      period,
      reason,
    );
    for (final trip in period.trips) {
      _stopsSkipped[(assignment, record.date, trip)] = record;
    }
    _driverNotices.add(record);
    notifyListeners();
    return record;
  }

  bool canRestore(AbsenceRecord record) =>
      _assigned(record.assignment) &&
      record.period.trips.every(
        (trip) =>
            remaining(record.date, trip) > Duration.zero &&
            _stopsSkipped[(record.assignment, record.date, trip)] == record,
      );

  bool restore(AbsenceRecord record) {
    if (!canRestore(record)) return false;
    for (final trip in record.period.trips) {
      _stopsSkipped.remove((record.assignment, record.date, trip));
    }
    notifyListeners();
    return true;
  }

  AttendanceLeg leg(
    SeatRequest assignment,
    DateTime date,
    AttendanceTrip trip,
  ) {
    if (isHoliday(date)) return const AttendanceLeg(TripStatus.holiday);
    if (!isSchoolDate(assignment, date) || !_hasTrip(assignment, trip)) {
      return const AttendanceLeg(TripStatus.unavailable);
    }
    if (isStopSkipped(assignment, date, trip)) {
      return const AttendanceLeg(TripStatus.absent);
    }
    final morning = trip == AttendanceTrip.morning;
    final boarded = DateTime(
      date.year,
      date.month,
      date.day,
      morning ? 6 : 13,
      45,
    );
    final droppedOff = boarded.add(const Duration(minutes: 30));
    if (now.isBefore(droppedOff)) {
      return const AttendanceLeg(TripStatus.scheduled);
    }
    return AttendanceLeg(
      TripStatus.travelled,
      boarded: boarded,
      droppedOff: droppedOff,
    );
  }

  TripStatus dayStatus(SeatRequest assignment, DateTime date) {
    final statuses = AttendanceTrip.values.map(
      (trip) => leg(assignment, date, trip).status,
    );
    return [
      TripStatus.absent,
      TripStatus.travelled,
      TripStatus.holiday,
      TripStatus.scheduled,
      TripStatus.unavailable,
    ].firstWhere(statuses.contains);
  }

  (String, String, DateTime) _ratingKey(
    SeatRequest assignment,
    DateTime month,
  ) => (
    assignment.parent,
    assignment.driver.id,
    DateTime(month.year, month.month),
  );

  MonthlyDriverRating? ratingFor(SeatRequest assignment, DateTime month) =>
      _ratings[_ratingKey(assignment, month)];

  bool canRate(SeatRequest assignment, DateTime month) {
    final start = assignment.startsOn;
    final current = now;
    return _assigned(assignment) &&
        start != null &&
        !DateTime(
          month.year,
          month.month,
        ).isAfter(DateTime(current.year, current.month)) &&
        start.isBefore(DateTime(month.year, month.month + 1)) &&
        !dateOnly(start).isAfter(dateOnly(current)) &&
        ratingFor(assignment, month) == null;
  }

  bool submitRating(SeatRequest assignment, DateTime month, int stars) {
    if (stars < 1 || stars > 5 || !canRate(assignment, month)) return false;
    _ratings[_ratingKey(assignment, month)] = MonthlyDriverRating(
      stars,
      now.add(moderationDelay),
    );
    late final Timer timer;
    timer = Timer(moderationDelay, () {
      _moderationTimers.remove(timer);
      notifyListeners();
    });
    _moderationTimers.add(timer);
    notifyListeners();
    return true;
  }

  Iterable<DriverReview> publishedReviews(String driverId) sync* {
    final current = now;
    for (final entry in _ratings.entries) {
      if (entry.key.$2 == driverId &&
          !current.isBefore(entry.value.publishAfter)) {
        yield DriverReview('Parent', entry.value.stars, '');
      }
    }
  }

  @override
  void dispose() {
    for (final timer in _moderationTimers) {
      timer.cancel();
    }
    super.dispose();
  }
}

final _mockStart = DateTime.tryParse(
  const String.fromEnvironment('NOVA_MOCK_NOW'),
);
final _mockElapsed = Stopwatch()..start();

final parentAttendance = AttendanceController(
  driverSearch: parentDriverSearch,
  clock: () => _mockStart?.add(_mockElapsed.elapsed) ?? DateTime.now(),
  holidays: [DateTime(2026, 10, 22), DateTime(2026, 12, 25)],
);
