import 'package:novasys_school_frontend/features/driver/controllers/driver_support_controller.dart';
import 'package:novasys_school_frontend/features/driver/services/driver_support_api.dart';

/// Points the global driver support controller at a fresh
/// [FakeDriverSupportApi] and waits for it to load.
///
/// CALL THIS FROM setUp, or from a plain test() - NEVER from inside a
/// testWidgets body, for the reason spelled out in fake_student_api.dart:
/// DriverSupportController._load awaits Future.delayed(zero), and inside
/// testWidgets a real timer only fires while the test pumps.
Future<FakeDriverSupportApi> useFakeDriverSupport({
  bool seed = true,
  Duration delay = Duration.zero,
  DriverSupportApiException? failure,
}) async {
  final api = FakeDriverSupportApi(seed: seed)
    ..delay = delay
    ..failure = failure;
  driverSupport.api = api;
  driverSupport.reset();
  await driverSupport.reload();
  return api;
}

/// A stand-in for the backend in driver support tests.
///
/// The driver half of one shared backend table: same four endpoints, same
/// rules, numbers DS-0042 instead of T-0042, and a TOPIC where a parent ticket
/// has a category. A category or a studentId sent by a driver is refused rather
/// than ignored, exactly as the backend refuses it.
///
/// [adminReply] and [changeStatus] are what the admin console does. The driver
/// ticket screen no longer has "Simulated admin controls", so this is how a
/// test produces an admin answer.
class FakeDriverSupportApi extends DriverSupportApi {
  FakeDriverSupportApi({bool seed = true}) {
    if (seed) {
      final opened = DateTime(2026, 10, 17, 9);
      final request = _add(
        kind: 'SERVICE_REQUEST',
        topic: 'FITNESS_CERTIFICATE',
        subject: 'Fitness certificate renewal',
        description: 'Please review my renewed vehicle fitness certificate.',
        createdAt: opened,
      );
      adminReply(
        request.ticketNo,
        'Your document is queued for review.',
        status: 'IN_PROGRESS',
      );
    }
  }

  /// The admin who answers in these tests.
  static const adminName = 'Admin Kavindu';

  /// Every ticket the "server" holds, newest first.
  final rows = <TicketData>[];

  /// Every ticket opened through [open], in order.
  final openCalls = <NewTicket>[];

  /// Every message added through [addMessage], in order.
  final messageCalls = <({int id, String text})>[];

  /// When set, every call fails with this.
  DriverSupportApiException? failure;

  /// How long each call takes to answer.
  Duration delay = Duration.zero;

  int _nextId = 1001;
  int _nextMessageId = 900;

  /// The ticket numbers the "server" has handed out, newest first.
  List<String> get ticketNumbers => [for (final row in rows) row.ticketNo];

  TicketData row(String ticketNo) =>
      rows.firstWhere((row) => row.ticketNo == ticketNo);

  Future<void> _answer() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (failure case final error?) throw error;
  }

  @override
  Future<List<TicketData>> tickets() async {
    await _answer();
    return List.of(rows);
  }

  @override
  Future<TicketData> ticket(int id) async {
    await _answer();
    final index = rows.indexWhere((row) => row.id == id);
    if (index < 0) {
      throw DriverSupportApiException('Ticket not found.', statusCode: 404);
    }
    return rows[index];
  }

  @override
  Future<TicketData> open(NewTicket ticket) async {
    await _answer();
    _validate(ticket);
    openCalls.add(ticket);
    return _add(
      kind: ticket.kind,
      topic: ticket.topic,
      subject: ticket.subject.trim(),
      description: ticket.description.trim(),
      reference: ticket.reference,
      attachmentName: ticket.attachmentName,
    );
  }

  @override
  Future<TicketMessageData> addMessage(int id, String text) async {
    await _answer();
    final index = rows.indexWhere((row) => row.id == id);
    if (index < 0) {
      throw DriverSupportApiException('Ticket not found.', statusCode: 404);
    }
    if (text.trim().isEmpty) {
      throw DriverSupportApiException('Message is required', statusCode: 400);
    }
    messageCalls.add((id: id, text: text.trim()));
    final message = TicketMessageData(
      id: _nextMessageId++,
      senderRole: 'DRIVER',
      senderName: 'Ruwan Jayasinghe',
      text: text.trim(),
      // An ordinary reply changes nothing, exactly like the backend.
      status: null,
      sentAt: DateTime(2026, 10, 19, 8),
    );
    rows[index] = _withMessages(rows[index], [
      ...rows[index].updates,
      message,
    ]);
    return message;
  }

  /// What POST /admin/support/{id}/reply does: adds an ADMIN line, and changes
  /// the status only when [status] is given.
  TicketData adminReply(String ticketNo, String text, {String? status}) {
    final index = rows.indexWhere((row) => row.ticketNo == ticketNo);
    if (index < 0) throw StateError('No ticket $ticketNo');
    final current = rows[index];
    final message = TicketMessageData(
      id: _nextMessageId++,
      senderRole: 'ADMIN',
      senderName: adminName,
      text: text,
      status: status,
      sentAt: (current.updates.last.sentAt ?? DateTime(2026, 10, 17)).add(
        const Duration(days: 1),
      ),
    );
    return rows[index] = _withMessages(current, [
      ...current.updates,
      message,
    ], status: status);
  }

  /// What POST /admin/support/{id}/status does: the change is recorded as a
  /// message of its own.
  TicketData changeStatus(String ticketNo, String status) =>
      adminReply(ticketNo, 'Status changed to $status.', status: status);

  /// The same checks the backend makes, so an error-message test is realistic.
  void _validate(NewTicket ticket) {
    if (ticket.topic == null) {
      throw DriverSupportApiException(
        'Topic is required on a driver ticket.',
        statusCode: 400,
      );
    }
    if (ticket.category != null) {
      throw DriverSupportApiException(
        'Category belongs to a parent ticket.',
        statusCode: 400,
      );
    }
    if (ticket.studentId != null) {
      throw DriverSupportApiException(
        'A driver ticket cannot be about a child.',
        statusCode: 400,
      );
    }
    final subject = ticket.subject.trim();
    if (subject.length < 3 || subject.length > 120) {
      throw DriverSupportApiException(
        'Subject must be 3 to 120 characters',
        statusCode: 400,
      );
    }
    final description = ticket.description.trim();
    if (description.length < 10 || description.length > 2000) {
      throw DriverSupportApiException(
        'Description must be 10 to 2000 characters',
        statusCode: 400,
      );
    }
  }

  /// Inserts a ticket with its opening SYSTEM message, the way the backend
  /// does: the number is built from the row's own id.
  TicketData _add({
    required String kind,
    required String subject,
    required String description,
    String? topic,
    String? reference,
    String? attachmentName,
    DateTime? createdAt,
  }) {
    final id = _nextId++;
    final opened = createdAt ?? DateTime(2026, 10, 20, 11);
    final ticket = TicketData(
      id: id,
      ticketNo: 'DS-${id.toString().padLeft(4, '0')}',
      raisedByRole: 'DRIVER',
      kind: kind,
      category: null,
      topic: topic,
      studentId: null,
      studentName: null,
      serviceType: null,
      reason: null,
      subject: subject,
      description: description,
      reference: reference,
      attachmentName: attachmentName,
      status: 'PENDING',
      createdAt: opened,
      updatedAt: opened,
      updates: [
        TicketMessageData(
          id: _nextMessageId++,
          senderRole: 'SYSTEM',
          senderName: null,
          text: 'Submitted successfully. Awaiting admin review.',
          status: 'PENDING',
          sentAt: opened,
        ),
      ],
    );
    rows.insert(0, ticket);
    return ticket;
  }

  /// TicketData has no copyWith, so this rebuilds one with a new timeline and,
  /// when the admin changed it, a new status column.
  static TicketData _withMessages(
    TicketData row,
    List<TicketMessageData> updates, {
    String? status,
  }) => TicketData(
    id: row.id,
    ticketNo: row.ticketNo,
    raisedByRole: row.raisedByRole,
    kind: row.kind,
    category: row.category,
    topic: row.topic,
    studentId: row.studentId,
    studentName: row.studentName,
    serviceType: row.serviceType,
    reason: row.reason,
    subject: row.subject,
    description: row.description,
    reference: row.reference,
    attachmentName: row.attachmentName,
    status: status ?? row.status,
    createdAt: row.createdAt,
    updatedAt: updates.last.sentAt ?? row.updatedAt,
    updates: updates,
  );
}
