import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/features/parent/controllers/support_controller.dart';
import 'package:novasys_school_frontend/features/parent/models/support.dart';
import 'package:novasys_school_frontend/features/parent/services/support_api.dart';

import 'support/fake_student_api.dart';
import 'support/fake_support_api.dart';

/// A controller on a fresh fake backend, already loaded.
Future<(SupportController, FakeSupportApi)> loaded({bool seed = true}) async {
  final api = FakeSupportApi(seed: seed);
  final controller = SupportController(
    api: api,
    studentApi: FakeStudentApi(),
    delay: Duration.zero,
  );
  await controller.reload();
  return (controller, api);
}

void main() {
  test('loads the parent\'s own tickets and maps the backend timeline', () async {
    final (c, api) = await loaded();
    addTearDown(c.dispose);

    // Newest first, numbered by the backend, not by the app.
    expect(c.tickets.map((t) => t.id).toList(), api.ticketNumbers);
    expect(c.tickets.map((t) => t.id).toList(), ['T-0042', 'T-0041']);

    final complaint = c.ticket('T-0042')!;
    expect(complaint.child, 'Sanuli Perera');
    expect(complaint.category, SupportCategory.complaint);
    // The opening SYSTEM line plus the admin's reply.
    expect(complaint.updates.length, 2);
    expect(complaint.updates.first.status, TicketStatus.pending);
    // The screens read the status as updates.last.status.
    expect(complaint.status, TicketStatus.inProgress);
    // An admin reply keeps its author's name.
    expect(
      complaint.updates.last.text,
      'Admin Shehani: We are reviewing the route with the driver.',
    );

    final request = c.ticket('T-0041')!;
    expect(request.serviceType, ServiceType.time);
    expect(request.reason, 'School timetable changed.');
    expect(request.status, TicketStatus.approved);
    expect(request.child, 'Kavin Perera');

    // The complaint form offers this parent's real children.
    expect(c.children.map((child) => child.fullName).toList(), [
      'Sanuli Perera',
      'Kavin Perera',
    ]);

    expect(c.filtered(query: 'late').single.id, 'T-0042');
    expect(c.filtered(status: TicketStatus.approved).single.id, 'T-0041');
    expect(c.filtered(category: SupportCategory.payment), isEmpty);
    expect(c.error, isNull);
  });

  test('an ordinary admin reply keeps the status it did not change', () async {
    final (c, api) = await loaded();
    addTearDown(c.dispose);

    api.adminReply('T-0042', 'One more thing we checked.');
    await c.reload();

    final complaint = c.ticket('T-0042')!;
    expect(complaint.updates.length, 3);
    // The message carries no status, so the ticket keeps the one it had.
    expect(complaint.status, TicketStatus.inProgress);

    api.changeStatus('T-0042', 'RESOLVED');
    await c.reload();
    expect(c.ticket('T-0042')!.status, TicketStatus.resolved);
  });

  test('submits a complaint, a payment issue and a service request', () async {
    final (c, api) = await loaded(seed: false);
    addTearDown(c.dispose);

    final complaint = (await c.submit(
      studentId: 1,
      category: SupportCategory.complaint,
      subject: 'Late arrival',
      description: 'The van arrived twenty minutes late.',
      attachment: 'demo.jpg',
    ))!;
    expect(complaint.id, 'T-0041');
    expect(complaint.child, 'Sanuli Perera');
    expect(complaint.status, TicketStatus.pending);
    expect(complaint.updates.single.text, contains('Submitted successfully'));
    expect(complaint.attachment, 'demo.jpg');
    // The ID is sent, never the name.
    expect(api.openCalls.single.toJson(), {
      'kind': 'COMPLAINT',
      'subject': 'Late arrival',
      'description': 'The van arrived twenty minutes late.',
      'category': 'COMPLAINT',
      'studentId': 1,
      'attachmentName': 'demo.jpg',
    });

    await c.submit(
      studentId: 1,
      category: SupportCategory.payment,
      subject: 'Payment missing',
      description: 'October payment is not showing on my invoice.',
    );
    expect(api.openCalls.last.kind, 'PAYMENT_ISSUE');

    final request = (await c.submit(
      studentId: 2,
      category: SupportCategory.pickup,
      subject: 'Pickup time',
      description: 'Please change pickup to 7:00 am.',
      serviceType: ServiceType.time,
      reason: 'New timetable',
    ))!;
    expect(api.openCalls.last.kind, 'SERVICE_REQUEST');
    expect(api.openCalls.last.serviceType, 'TIME');
    expect(api.openCalls.last.reason, 'New timetable');
    expect(api.openCalls.last.topic, isNull, reason: 'a driver-only field');

    // Newest first, and every number is the backend's own.
    expect(c.tickets.map((t) => t.id).toList(), [
      request.id,
      'T-0042',
      complaint.id,
    ]);
    expect(c.submitError, isNull);
  });

  test('refuses an incomplete form before it reaches the backend', () async {
    final (c, api) = await loaded(seed: false);
    addTearDown(c.dispose);

    await expectLater(
      c.submit(
        studentId: 1,
        category: SupportCategory.other,
        subject: 'Bad',
        description: 'Too short',
      ),
      throwsArgumentError,
    );
    await expectLater(
      c.submit(
        studentId: 1,
        category: SupportCategory.pickup,
        subject: 'Pickup time',
        description: 'Please change the pickup time.',
        serviceType: ServiceType.time,
        reason: 'no',
      ),
      throwsArgumentError,
    );
    expect(api.openCalls, isEmpty);
    expect(c.tickets, isEmpty);
  });

  test('keeps the backend\'s own words when a submission is refused', () async {
    final (c, api) = await loaded(seed: false);
    addTearDown(c.dispose);

    // A child who is not this parent's own, which the backend reports as 404.
    expect(
      await c.submit(
        studentId: 99,
        category: SupportCategory.complaint,
        subject: 'Late arrival',
        description: 'The van arrived twenty minutes late.',
      ),
      isNull,
    );
    expect(c.submitError, 'That child was not found.');
    expect(c.tickets, isEmpty);
    expect(api.rows, isEmpty);
  });

  test('prevents a duplicate submission while one is in flight', () async {
    final (c, api) = await loaded(seed: false);
    addTearDown(c.dispose);
    api.delay = const Duration(milliseconds: 10);

    final first = c.submit(
      studentId: 1,
      category: SupportCategory.other,
      subject: 'Question',
      description: 'Please help with my transport.',
    );
    expect(
      await c.submit(
        studentId: 1,
        category: SupportCategory.other,
        subject: 'Question',
        description: 'Please help with my transport.',
      ),
      isNull,
    );
    await first;
    expect(c.tickets.length, 1);
    expect(api.openCalls.length, 1);
  });

  test('adds a message to a ticket and shows it on the timeline', () async {
    final (c, api) = await loaded();
    addTearDown(c.dispose);

    expect(await c.reply('T-0042', 'Here is the arrival time I recorded.'), isNull);
    expect(api.messageCalls.single.id, 42, reason: 'the row id, not the number');
    final complaint = c.ticket('T-0042')!;
    expect(complaint.updates.length, 3);
    expect(complaint.updates.last.text, 'Here is the arrival time I recorded.');
    // A message of the parent's own does not change the status.
    expect(complaint.status, TicketStatus.inProgress);

    expect(await c.reply('T-9999', 'Nobody owns this.'), isNotNull);
  });

  test('a failed load leaves the screen empty with the error', () async {
    final api = FakeSupportApi()
      ..failure = SupportApiException('Please sign in again.', statusCode: 401);
    final c = SupportController(
      api: api,
      studentApi: FakeStudentApi(),
      delay: Duration.zero,
    );
    addTearDown(c.dispose);

    await c.reload();
    expect(c.tickets, isEmpty);
    expect(c.error, 'Please sign in again.');
    expect(c.isEmpty, isFalse, reason: 'a failure is not an empty inbox');

    api.failure = null;
    c.reset();
    await c.reload();
    expect(c.error, isNull);
    expect(c.tickets.length, 2);
  });

  test('preserves the assistant transcript', () async {
    final (c, _) = await loaded(seed: false);
    addTearDown(c.dispose);
    await c.send('Payment not showing');
    expect(c.messages.last.text, contains('Payments'));
    await c.send('Something unusual');
    expect(c.messages.last.text, contains('couldn’t resolve'));
    expect(c.transcript, contains('Parent: Something unusual'));
  });

  testWidgets('queue advances and cancels without a live connection', (
    tester,
  ) async {
    final c = SupportController(
      api: FakeSupportApi(seed: false),
      studentApi: FakeStudentApi(),
    );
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
