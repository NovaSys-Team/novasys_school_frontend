import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/features/parent/controllers/attendance_controller.dart';
import 'package:novasys_school_frontend/features/parent/controllers/driver_search_controller.dart';
import 'package:novasys_school_frontend/features/parent/models/attendance.dart';
import 'package:novasys_school_frontend/features/parent/models/driver_search.dart';

void main() {
  const parent = 'parent@example.test';
  final monday = DateTime(2026, 10, 19);
  final tuesday = DateTime(2026, 10, 20);
  final holiday = DateTime(2026, 10, 22);
  late DateTime now;
  late DriverSearchController search;
  late AttendanceController attendance;
  late SeatRequest child;

  Future<SeatRequest> assign(
    SchoolDriver driver,
    String owner,
    SeatTrip trip,
  ) async {
    final school = driver.schools.first;
    expect(
      await search.submit(
        driver,
        owner,
        SeatRequestDetails(
          childName: 'Private child',
          grade: 5,
          school: school,
          pickup: DriverSearchController.pickupPins.first,
          dropOff: DriverSearchController.dropOffPins(school).first,
          trip: trip,
        ),
      ),
      isNull,
    );
    final request = search.requestFor(driver, owner)!;
    expect(search.simulateAcceptance(request), isNull);
    return request;
  }

  setUp(() async {
    now = DateTime(2026, 10, 19, 6, 29);
    search = DriverSearchController(clock: () => DateTime(2026, 10, 18));
    attendance = AttendanceController(
      driverSearch: search,
      clock: () => now,
      holidays: [holiday],
    );
    child = await assign(
      search.driverById('ruwan')!,
      parent,
      SeatTrip.bothWays,
    );
  });
  tearDown(() {
    attendance.dispose();
    search.dispose();
  });

  test('absence updates one stop, notifies the driver, and keeps the seat reserved', () async {
    final sibling = await assign(
      search.driverById('dilshan')!,
      parent,
      SeatTrip.bothWays,
    );
    final seats = search.seatsLeft(child.driver);
    final record = attendance.record(
      child,
      monday,
      AbsencePeriod.morning,
      AbsenceReason.sick,
    )!;
    expect(attendance.driverNotices, [record]);
    expect(
      attendance.isStopSkipped(child, monday, AttendanceTrip.morning),
      isTrue,
    );
    expect(
      attendance.isStopSkipped(child, monday, AttendanceTrip.afternoon),
      isFalse,
    );
    expect(
      attendance.isStopSkipped(sibling, monday, AttendanceTrip.morning),
      isFalse,
    );
    expect(
      attendance.isStopSkipped(child, tuesday, AttendanceTrip.morning),
      isFalse,
    );
    expect(search.seatsLeft(child.driver), seats);
    expect(
      attendance.record(
        child,
        monday,
        AbsencePeriod.wholeDay,
        AbsenceReason.other,
      ),
      isNull,
    );
    expect(attendance.driverNotices, hasLength(1));
  });

  test(
    'cutoffs, holidays, unavailable legs, and dates before a seat starts',
    () async {
      final sibling = await assign(
        search.driverById('dilshan')!,
        parent,
        SeatTrip.afternoon,
      );
      expect(
        attendance.remaining(monday, AttendanceTrip.morning),
        const Duration(minutes: 1),
      );
      expect(
        attendance.canRecord(child, monday, AbsencePeriod.wholeDay),
        isTrue,
      );
      expect(
        attendance.canRecord(child, holiday, AbsencePeriod.afternoon),
        isFalse,
      );
      expect(
        attendance.canRecord(
          child,
          DateTime(2026, 10, 16),
          AbsencePeriod.morning,
        ),
        isFalse,
      );
      expect(
        attendance.canRecord(sibling, monday, AbsencePeriod.morning),
        isFalse,
      );
      expect(
        attendance.canRecord(sibling, monday, AbsencePeriod.wholeDay),
        isFalse,
      );
      now = DateTime(2026, 10, 19, 6, 30);
      expect(
        attendance.canRecord(child, monday, AbsencePeriod.morning),
        isFalse,
      );
      expect(
        attendance.canRecord(child, monday, AbsencePeriod.wholeDay),
        isFalse,
      );
      expect(
        attendance.canRecord(child, monday, AbsencePeriod.afternoon),
        isTrue,
      );
      now = DateTime(2026, 10, 19, 13);
      expect(
        attendance.record(
          child,
          monday,
          AbsencePeriod.afternoon,
          AbsenceReason.other,
        ),
        isNull,
      );
      expect(
        attendance.canRecord(child, tuesday, AbsencePeriod.wholeDay),
        isTrue,
      );
    },
  );

  test('restoration updates attendance, with whole-day restoration atomic at cutoff', () {
    final record = attendance.record(
      child,
      monday,
      AbsencePeriod.wholeDay,
      AbsenceReason.family,
    )!;
    expect(attendance.dayStatus(child, monday), TripStatus.absent);
    expect(attendance.restore(record), isTrue);
    expect(attendance.dayStatus(child, monday), TripStatus.scheduled);
    expect(attendance.restore(record), isFalse);
    final replacement = attendance.record(
      child,
      monday,
      AbsencePeriod.wholeDay,
      AbsenceReason.sick,
    )!;
    now = DateTime(2026, 10, 19, 6, 30);
    expect(attendance.restore(replacement), isFalse);
    expect(
      attendance.leg(child, monday, AttendanceTrip.morning).status,
      TripStatus.absent,
    );
    expect(
      attendance.leg(child, monday, AttendanceTrip.afternoon).status,
      TripStatus.absent,
    );
    final afternoon = attendance.record(
      child,
      tuesday,
      AbsencePeriod.afternoon,
      AbsenceReason.other,
    )!;
    now = DateTime(2026, 10, 20, 12, 59);
    expect(attendance.restore(afternoon), isTrue);
  });

  test('history shows completed times, holidays, and partial absences', () {
    attendance.record(
      child,
      monday,
      AbsencePeriod.afternoon,
      AbsenceReason.medical,
    );
    now = DateTime(2026, 10, 21, 15);
    final morning = attendance.leg(child, monday, AttendanceTrip.morning);
    final afternoon = attendance.leg(child, monday, AttendanceTrip.afternoon);
    expect(morning.status, TripStatus.travelled);
    expect(morning.boarded, DateTime(2026, 10, 19, 6, 45));
    expect(morning.droppedOff, DateTime(2026, 10, 19, 7, 15));
    expect(afternoon.status, TripStatus.absent);
    expect(afternoon.boarded, isNull);
    expect(attendance.dayStatus(child, monday), TripStatus.absent);
    expect(attendance.dayStatus(child, tuesday), TripStatus.travelled);
    expect(attendance.dayStatus(child, holiday), TripStatus.holiday);
  });

  test('ratings are limited by parent, driver and month and published anonymously after moderation', () async {
    final otherParent = await assign(
      child.driver,
      'other@example.test',
      SeatTrip.morning,
    );
    final otherDriver = await assign(
      search.driverById('dilshan')!,
      parent,
      SeatTrip.bothWays,
    );
    expect(attendance.submitRating(child, monday, 0), isFalse);
    expect(attendance.submitRating(child, monday, 6), isFalse);
    expect(attendance.submitRating(child, monday, 5), isTrue);
    expect(attendance.submitRating(child, tuesday, 3), isFalse);
    expect(attendance.submitRating(otherParent, monday, 4), isTrue);
    expect(attendance.submitRating(otherDriver, monday, 4), isTrue);
    expect(attendance.ratingFor(child, tuesday)?.stars, 5);
    expect(attendance.publishedReviews(child.driver.id), isEmpty);
    now = now.add(attendance.moderationDelay);
    final reviews = attendance.publishedReviews(child.driver.id);
    expect(reviews.map((review) => review.rating), [5, 4]);
    expect(
      reviews.every(
        (review) => review.author == 'Parent' && review.comment.isEmpty,
      ),
      isTrue,
    );
    now = DateTime(2026, 11, 2);
    expect(attendance.submitRating(child, now, 3), isTrue);
  });
}
