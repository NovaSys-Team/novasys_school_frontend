import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/features/parent/controllers/support_controller.dart';
import 'package:novasys_school_frontend/features/parent/models/support.dart';

void main() {
  test(
    'validates submissions, assigns unique IDs, filters and tracks decisions',
    () async {
      final c = SupportController(seed: false, delay: Duration.zero);
      addTearDown(c.dispose);
      await expectLater(
        c.submit(
          child: '',
          category: SupportCategory.other,
          subject: 'Bad',
          description: 'Too short',
        ),
        throwsArgumentError,
      );
      final complaint = (await c.submit(
        child: SupportController.children.first,
        category: SupportCategory.complaint,
        subject: 'Late arrival',
        description: 'The van arrived twenty minutes late.',
        attachment: 'demo.jpg',
      ))!;
      final request = (await c.submit(
        child: SupportController.children.last,
        category: SupportCategory.pickup,
        subject: 'Pickup time',
        description: 'Please change pickup to 7:00 am.',
        serviceType: ServiceType.time,
        reason: 'New timetable',
      ))!;
      expect(complaint.id, isNot(request.id));
      expect(c.filtered(query: 'late').single.id, complaint.id);
      expect(c.filtered(category: SupportCategory.payment), isEmpty);
      c.simulateReply(complaint.id, TicketStatus.inProgress);
      c.simulateReply(complaint.id, TicketStatus.resolved);
      expect(c.ticket(complaint.id)!.updates.length, 3);
      expect(c.ticket(complaint.id)!.attachment, 'demo.jpg');
      c.simulateReply(request.id, TicketStatus.rejected);
      expect(c.filtered(status: TicketStatus.rejected).single.id, request.id);
      c.simulateReply(request.id, TicketStatus.approved);
      expect(c.ticket(request.id)!.status, TicketStatus.rejected);
    },
  );
  test(
    'prevents duplicate submissions and preserves assistant transcript',
    () async {
      final c = SupportController(
        seed: false,
        delay: const Duration(milliseconds: 10),
      );
      addTearDown(c.dispose);
      final first = c.submit(
        child: SupportController.children.first,
        category: SupportCategory.other,
        subject: 'Question',
        description: 'Please help with my transport.',
      );
      expect(
        await c.submit(
          child: SupportController.children.first,
          category: SupportCategory.other,
          subject: 'Question',
          description: 'Please help with my transport.',
        ),
        isNull,
      );
      await first;
      await c.send('Payment not showing');
      expect(c.messages.last.text, contains('Payments'));
      await c.send('Something unusual');
      expect(c.messages.last.text, contains('couldn’t resolve'));
      expect(c.transcript, contains('Parent: Something unusual'));
      expect(c.tickets.length, 1);
    },
  );
  testWidgets('queue advances and cancels without a live connection', (
    tester,
  ) async {
    final c = SupportController(seed: false);
    c.joinQueue();
    expect(c.queuePosition, 3);
    await tester.pump(const Duration(seconds: 4));
    expect(c.queuePosition, 2);
    c.cancelQueue();
    await tester.pump(const Duration(seconds: 12));
    expect(c.adminJoined, isFalse);
    c.joinQueue();
    await tester.pump(const Duration(seconds: 12));
    expect(c.waiting, isFalse);
    expect(c.adminJoined, isTrue);
    expect(c.messages.last.text, contains('simulated'));
    c.dispose();
  });
}
