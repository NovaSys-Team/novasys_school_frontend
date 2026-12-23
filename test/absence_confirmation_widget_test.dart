import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/app/app.dart';
import 'package:novasys_school_frontend/app/router.dart';
import 'package:novasys_school_frontend/features/auth/controllers/demo_auth_controller.dart';
import 'package:novasys_school_frontend/features/parent/controllers/attendance_controller.dart';
import 'package:novasys_school_frontend/features/parent/controllers/driver_search_controller.dart';
import 'package:novasys_school_frontend/features/parent/models/attendance.dart';
import 'package:novasys_school_frontend/features/parent/models/driver_search.dart';
import 'package:novasys_school_frontend/features/parent/views/absence_recorded_page.dart';

import 'support/fake_auth_api.dart';

Future<SeatRequest> openAbsenceForm(
  WidgetTester tester,
  Size viewport, {
  bool dark = false,
  String scenario = 'success',
}) async {
  await tester.binding.setSurfaceSize(viewport);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  tester.binding.platformDispatcher.platformBrightnessTestValue = dark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(
    tester.binding.platformDispatcher.clearPlatformBrightnessTestValue,
  );
  demoAuth.reset();
  addTearDown(demoAuth.reset);
  appRouter.go(AppRoutes.welcome);
  await tester.pumpWidget(const StarterApp());
  final parent = 'confirmation-$scenario-${viewport.width}@example.test';
  final driver = parentDriverSearch.driverById('ruwan')!;
  final pending = parentDriverSearch.submit(
    driver,
    parent,
    const SeatRequestDetails(
      childName: 'Sanuli',
      grade: 5,
      school: 'Royal',
      pickup: '42 Lake Drive, Rajagiriya',
      dropOff: 'Royal main gate',
      trip: SeatTrip.bothWays,
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
  expect(await pending, isNull);
  final assignment = parentDriverSearch.requestFor(driver, parent)!;
  expect(parentDriverSearch.simulateAcceptance(assignment), isNull);
  demoAuth.api = FakeAuthApi()
    ..addAccount(email: parent, password: 'made-up-pass-1', fullName: 'Parent');
  await demoAuth.signIn(appRouter, parent, 'made-up-pass-1');
  await tester.pumpAndSettle();
  await tester.tap(find.text('Mark absent'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Afternoon return'));
  await tester.tap(find.text('Afternoon return'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Sick'));
  await tester.tap(find.text('Sick'));
  await tester.pumpAndSettle();
  return assignment;
}

void main() {
  for (final viewport in const [
    Size(360, 580),
    Size(390, 800),
    Size(430, 932),
  ]) {
    testWidgets('absence receipt renders at ${viewport.width}px', (
      tester,
    ) async {
      final dark = viewport.width == 390;
      final assignment = await openAbsenceForm(tester, viewport, dark: dark);
      final noticesBefore = parentAttendance.driverNotices.length;
      final confirm = find.widgetWithText(FilledButton, 'Confirm absence');
      final submit = tester.widget<FilledButton>(confirm).onPressed!;
      await tester.tap(confirm);
      submit();
      await tester.pump();
      final loading = find.widgetWithText(FilledButton, 'Recording absence…');
      expect(tester.widget<FilledButton>(loading).onPressed, isNull);
      expect(
        find.byType(CircularProgressIndicator).hitTestable(),
        findsOneWidget,
      );
      await tester.pumpAndSettle();

      final receipt = find.byType(AbsenceRecordedPage);
      final record = tester.widget<AbsenceRecordedPage>(receipt).record;
      expect(record.assignment, same(assignment));
      expect(
        appRouter.routeInformationProvider.value.uri.path,
        AppRoutes.absenceReceipt(record.id),
      );
      expect(parentAttendance.driverNotices, hasLength(noticesBefore + 1));
      final date = MaterialLocalizations.of(tester.element(receipt))
          .formatFullDate(record.date);
      final icon = find.byIcon(Icons.event_available_outlined);
      expect(icon.hitTestable(), findsOneWidget);
      expect(tester.getSize(icon).width, 38);
      final badge = tester.widget<CircleAvatar>(
        find.ancestor(of: icon, matching: find.byType(CircleAvatar)),
      );
      expect(
        badge.foregroundColor,
        dark ? const Color(0xFF73DFA0) : const Color(0xFF107A43),
      );
      expect(find.text('Absence recorded!').hitTestable(), findsOneWidget);
      expect(
        find.text('Sanuli · $date · Afternoon return').hitTestable(),
        findsOneWidget,
      );
      final notification = find.textContaining('has been notified');
      await tester.ensureVisible(notification);
      await tester.pumpAndSettle();
      expect(notification.hitTestable(), findsOneWidget);
      final cutoff = find.textContaining('Restore before 13:00 on $date');
      await tester.ensureVisible(cutoff);
      await tester.pumpAndSettle();
      expect(cutoff.hitTestable(), findsOneWidget);
      final home = find.widgetWithText(FilledButton, 'Back to home');
      final restore = find.widgetWithText(OutlinedButton, 'Restore trip');
      expect(home.hitTestable(), findsOneWidget);
      expect(restore.hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(home).dy, greaterThan(viewport.height - 170));
      expect(
        tester.getBottomRight(restore).dy,
        inInclusiveRange(viewport.height - 45, viewport.height),
      );
      expect(
        tester.getBottomRight(cutoff).dy,
        lessThan(tester.getTopLeft(home).dy),
      );

      await tester.tap(restore);
      await tester.pumpAndSettle();
      expect(
        find.byIcon(Icons.check_circle_outline).hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Trip restored').hitTestable(), findsOneWidget);
      expect(
        parentAttendance.isStopSkipped(
          assignment,
          record.date,
          AttendanceTrip.afternoon,
        ),
        isFalse,
      );
      await tester.tap(home);
      await tester.pumpAndSettle();
      expect(appRouter.routeInformationProvider.value.uri.path, AppRoutes.home);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'failed submission shows the reason and Try again preserves the form',
    (tester) async {
      final assignment = await openAbsenceForm(
        tester,
        const Size(390, 800),
        scenario: 'failure',
      );
      final date = parentAttendance.firstAbsenceDate(assignment);
      await tester.tap(find.text('Confirm absence'));
      await tester.pump();
      expect(find.text('Recording absence…'), findsOneWidget);
      final competingRecord = parentAttendance.record(
        assignment,
        date,
        AbsencePeriod.afternoon,
        AbsenceReason.other,
      )!;
      await tester.pumpAndSettle();
      expect(find.byType(AbsenceFailedPage), findsOneWidget);
      expect(find.byIcon(Icons.error_outline).hitTestable(), findsOneWidget);
      expect(
        find.text('Unable to record absence').hitTestable(),
        findsOneWidget,
      );
      expect(
        find
            .text('An absence is already recorded for afternoon return.')
            .hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Absence recorded!'), findsNothing);
      expect(find.text('Back to home').hitTestable(), findsOneWidget);

      expect(parentAttendance.restore(competingRecord), isTrue);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Sanuli'), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Sick'))
            .selected,
        isTrue,
      );
      await tester.tap(find.text('Confirm absence'));
      await tester.pumpAndSettle();
      final receipt = tester.widget<AbsenceRecordedPage>(
        find.byType(AbsenceRecordedPage),
      );
      expect(receipt.record.date, date);
      expect(receipt.record.period, AbsencePeriod.afternoon);
      expect(receipt.record.reason, AbsenceReason.sick);
      expect(find.text('Absence recorded!').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
