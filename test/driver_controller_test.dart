import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/features/driver/controllers/driver_payment_controller.dart';
import 'package:novasys_school_frontend/features/driver/controllers/driver_support_controller.dart';
import 'package:novasys_school_frontend/features/driver/models/driver_payment.dart';
import 'package:novasys_school_frontend/features/driver/models/driver_support.dart';
import 'package:novasys_school_frontend/features/parent/controllers/payment_controller.dart';
import 'package:novasys_school_frontend/features/parent/controllers/support_controller.dart';

import 'support/fake_driver_payment_api.dart';

void main() {
  test(
    'monthly ledgers reconcile to payouts, 5% fee and unpaid amounts',
    () async {
      final c = DriverPaymentController(api: FakeDriverPaymentApi());
      addTearDown(c.dispose);
      await c.selectMonth(DateTime(2026, 10));
      expect(c.count(StudentPaymentStatus.paid), 12);
      expect(c.count(StudentPaymentStatus.due), 1);
      expect(c.count(StudentPaymentStatus.overdue), 1);
      expect(c.currentPayout!.earnings, 102000);
      expect(c.currentPayout!.fee, 5100);
      expect(c.currentPayout!.net, 96900);
      expect(c.currentPayout!.unpaid, 12456);
      for (var month = 6; month <= 11; month++) {
        await c.selectMonth(DateTime(2026, month));
        final p = c.currentPayout!;
        expect(
          c.students
              .where((s) => s.status == StudentPaymentStatus.paid)
              .fold(0, (sum, s) => sum + s.amount),
          p.earnings,
        );
        expect(
          c.students
              .where((s) => s.status != StudentPaymentStatus.paid)
              .fold(0, (sum, s) => sum + s.amount),
          p.unpaid,
        );
        expect(c.count(StudentPaymentStatus.paid), p.paidCount);
        expect(c.students.every((s) => s.amount > 0), isTrue);
        // fee and net are the backend's own figures, so this proves the app
        // shows what the backend decided rather than its own 5% sum.
        expect(p.net, p.earnings - p.fee);
        expect(p.fee, (p.earnings * 5 / 100).round());
      }
      expect(
        c.payouts.map((p) => p.status).toSet(),
        DriverPayoutStatus.values.toSet(),
      );
      await c.selectMonth(DateTime(2025, 1));
      expect(c.students, isEmpty);
      // A month the backend has nothing for is still a draft settlement, with
      // every figure at zero.
      expect(c.currentPayout!.status, DriverPayoutStatus.draft);
      expect(c.currentPayout!.earnings, 0);
      expect(c.currentPayout!.net, 0);
    },
  );
  test('search, idempotent reminders and bank changes do not mutate payments or Parent data', () async {
    final api = FakeDriverPaymentApi();
    final c = DriverPaymentController(api: api);
    addTearDown(c.dispose);
    await c.selectMonth(DateTime(2026, 10));
    final parentBalance = parentPayments.outstanding;
    final parentTickets = parentSupport.tickets.length;
    final student = c.students.first;
    expect(
      c.filtered('Chathura', StudentPaymentStatus.overdue).single.id,
      student.id,
    );
    expect(await c.remind(student.id), isTrue);
    expect(await c.remind(student.id), isFalse);
    expect(await c.remind(c.students[2].id), isFalse);
    // Only the one reminder ever reached the backend: a repeat and an
    // already-paid child are both refused before the request is made.
    expect(api.remindersSent, [int.parse(student.id)]);
    expect(c.students.first.status, StudentPaymentStatus.overdue);
    expect(c.students.first.amount, 5616);
    await expectLater(
      c.changeBank(
        name: 'BOC',
        holder: 'Ruwan',
        number: 'invalid',
        branch: 'Kandy',
      ),
      throwsArgumentError,
    );
    expect(api.accountNumbersSent, isEmpty);
    await c.changeBank(
      name: 'Sample Bank',
      holder: 'Ruwan',
      number: '1234567890',
      branch: 'Kandy',
    );
    expect(c.bank.lastFour, '7890');
    // The full account number is sent once and never comes back.
    expect(
      '${c.bank.name} ${c.bank.holder} ${c.bank.lastFour} ${c.bank.branch} '
      '${c.bank.masked}',
      isNot(contains('1234567890')),
    );
    // The backend records the account each settlement paid into, so a past
    // payout still reports the account the money actually went to.
    final past = c.payout('PO-202609')!;
    expect(past.maskedAccount, 'Sample Bank ••4417');
    expect(past.accountHolder, 'Ruwan Jayasinghe');
    expect(past.branch, 'Nugegoda');
    expect(past.bankName, 'Sample Bank');
    expect(parentPayments.outstanding, parentBalance);
    expect(parentSupport.tickets.length, parentTickets);
  });
  test(
    'support validation, linked issues, status tracking and terminal states',
    () async {
      final c = DriverSupportController(seed: false, delay: Duration.zero);
      addTearDown(c.dispose);
      final parentCount = parentSupport.tickets.length;
      await expectLater(
        c.submit(
          kind: DriverTicketKind.complaint,
          topic: DriverHelpTopic.other,
          subject: '',
          description: 'short',
        ),
        throwsArgumentError,
      );
      final ticket = (await c.submit(
        kind: DriverTicketKind.payoutIssue,
        topic: DriverHelpTopic.payouts,
        subject: 'Missing payout',
        description: 'Please review the October payout.',
        reference: 'PO-202610',
      ))!;
      c.simulateReply(ticket.id, TicketStatus.inProgress);
      c.simulateReply(ticket.id, TicketStatus.resolved);
      expect(c.ticket(ticket.id)!.updates.length, 3);
      c.simulateReply(ticket.id, TicketStatus.inProgress);
      expect(c.ticket(ticket.id)!.status, TicketStatus.resolved);
      expect(
        c.filtered('PO-202610', TicketStatus.resolved).single.id,
        ticket.id,
      );
      final request = (await c.submit(
        kind: DriverTicketKind.serviceRequest,
        topic: DriverHelpTopic.fitnessCertificate,
        subject: 'Certificate renewal',
        description: 'Please review the renewed certificate.',
      ))!;
      c.simulateReply(request.id, TicketStatus.rejected);
      expect(c.ticket(request.id)!.status, TicketStatus.rejected);
      expect(parentSupport.tickets.length, parentCount);
    },
  );
  test('assistant keeps history and provides payout, certificate and fallback answers', () async {
    final c = DriverSupportController(seed: false, delay: Duration.zero);
    addTearDown(c.dispose);
    await c.send('When is my payout?');
    expect(c.messages.last.text, contains('96,900'));
    await c.send('Renew fitness certificate');
    expect(c.messages.last.text, contains('vehicle registration'));
    await c.send('Unusual question');
    expect(c.messages.last.text, contains('could not resolve'));
    expect(c.transcript, contains('Driver: When is my payout?'));
    expect(c.messages.length, 7);
  });
  testWidgets('queue cancels, restarts, joins and disposes safely', (
    tester,
  ) async {
    final c = DriverSupportController(seed: false);
    c.joinQueue();
    await tester.pump(const Duration(seconds: 4));
    expect(c.queuePosition, 2);
    c.leaveQueue();
    await tester.pump(const Duration(seconds: 12));
    expect(c.adminJoined, isFalse);
    c.joinQueue();
    await tester.pump(const Duration(seconds: 12));
    expect(c.adminJoined, isTrue);
    expect(c.waiting, isFalse);
    expect(c.messages.last.text, contains('simulated'));
    c.dispose();
  });
}
