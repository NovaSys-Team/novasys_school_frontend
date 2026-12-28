import 'package:novasys_school_frontend/features/parent/controllers/support_controller.dart';
import 'package:novasys_school_frontend/features/parent/services/support_api.dart';

import 'fake_student_api.dart';

/// Points the global parent support controller at a fresh [FakeSupportApi] and
/// a fresh [FakeStudentApi], and waits for both to load.
///
/// CALL THIS FROM setUp, or from a plain test() - NEVER from inside a
/// testWidgets body, for the reason spelled out in fake_student_api.dart:
/// SupportController._load awaits Future.delayed(zero), and inside testWidgets
/// a real timer only fires while the test pumps.
///
/// [delay] is how long each call takes to answer. A widget test that wants to
/// see the "Submitting…" state needs one; a plain controller test does not.
/// [failure] makes every call fail, for the error state.
Future<FakeSupportApi> useFakeSupport({
  bool seed = true,
  Duration delay = Duration.zero,
  SupportApiException? failure,
}) async {
  final api = FakeSupportApi(seed: seed)
    ..delay = delay
    ..failure = failure;
  parentSupport.api = api;
  parentSupport.studentApi = FakeStudentApi();
  parentSupport.reset();
  await parentSupport.reload();
  return api;
}

/// A stand-in for the backend in parent support tests.
///
/// It answers like the real `/api/parent/support/tickets` endpoints, including
/// the behaviours that matter to the app:
///
/// * a ticket NUMBER ("T-0042") built from the row id, which is what the
///   screens display, while the row id is what the message endpoint needs;
/// * an opening SYSTEM message on every new ticket, so the timeline is never
///   empty;
/// * a status ONLY on the message that changed it - an ordinary reply carries
///   none, and the ticket's own status column is the source of truth;
/// * the role checks the backend makes: a parent ticket needs a category, a
///   reason only belongs to a service request, and a child that is not this
///   parent's own is reported as not found.
///
/// [adminReply] and [changeStatus] are what the admin console does. The screens
/// no longer have "Demo controls" buttons, so this is how a test produces an
/// admin answer.
class FakeSupportApi extends SupportApi {
  FakeSupportApi({bool seed = true}) {
    if (seed) {
      // Oldest first, so that rows - which inserts at the front - ends up
      // newest first, the order the real endpoint returns.
      final request = _add(
        kind: 'SERVICE_REQUEST',
        category: 'PICKUP',
        studentId: 2,
        serviceType: 'TIME',
        reason: 'School timetable changed.',
        subject: 'Pickup time change',
        description: 'Please arrange pickup at 7:00 am.',
        createdAt: DateTime(2026, 12, 19, 17, 40),
      );
      adminReply(
        request.ticketNo,
        'Your pickup time request has been approved.',
        status: 'APPROVED',
      );
      final complaint = _add(
        kind: 'COMPLAINT',
        category: 'COMPLAINT',
        studentId: 1,
        subject: 'Van arrived 20 min late twice this week',
        description: 'Please review the morning arrival time.',
        createdAt: DateTime(2026, 12, 20, 8, 15),
      );
      adminReply(
        complaint.ticketNo,
        'We are reviewing the route with the driver.',
        status: 'IN_PROGRESS',
      );
    }
  }

  /// The admin who answers in these tests.
  static const adminName = 'Admin Shehani';

  /// The children this parent owns, by id, matching [FakeStudentApi].
  static const _children = {1: 'Sanuli Perera', 2: 'Kavin Perera'};

  /// Every ticket the "server" holds, newest first.
  final rows = <TicketData>[];

  /// Every ticket opened through [open], in order.
  final openCalls = <NewTicket>[];

  /// Every message added through [addMessage], in order.
  final messageCalls = <({int id, String text})>[];

  /// When set, every call fails with this.
  SupportApiException? failure;

  /// How long each call takes to answer.
  Duration delay = Duration.zero;

  int _nextId = 41;
  int _nextMessageId = 500;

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
      throw SupportApiException('Ticket not found.', statusCode: 404);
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
      category: ticket.category,
      studentId: ticket.studentId,
      serviceType: ticket.serviceType,
      reason: ticket.reason,
      subject: ticket.subject.trim(),
      description: ticket.description.trim(),
      attachmentName: ticket.attachmentName,
    );
  }

  @override
  Future<TicketMessageData> addMessage(int id, String text) async {
    await _answer();
    final index = rows.indexWhere((row) => row.id == id);
    if (index < 0) {
      throw SupportApiException('Ticket not found.', statusCode: 404);
    }
    if (text.trim().isEmpty) {
      throw SupportApiException('Message is required', statusCode: 400);
    }
    messageCalls.add((id: id, text: text.trim()));
    final message = TicketMessageData(
      id: _nextMessageId++,
      senderRole: 'PARENT',
      senderName: 'Demo Parent',
      text: text.trim(),
      // An ordinary reply changes nothing, exactly like the backend.
      status: null,
      sentAt: DateTime(2026, 12, 21, 9),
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
      sentAt: (current.updates.last.sentAt ?? DateTime(2026, 12, 20)).add(
        const Duration(hours: 3),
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
    if (ticket.category == null) {
      throw SupportApiException(
        'Category is required on a parent ticket.',
        statusCode: 400,
      );
    }
    if (ticket.topic != null) {
      throw SupportApiException(
        'Topic belongs to a driver ticket.',
        statusCode: 400,
      );
    }
    if (ticket.kind == 'PAYOUT_ISSUE') {
      throw SupportApiException(
        'A parent cannot raise a payout issue.',
        statusCode: 400,
      );
    }
    if (ticket.serviceType != null && (ticket.reason ?? '').trim().isEmpty) {
      throw SupportApiException(
        'A reason is required when a service change is requested.',
        statusCode: 400,
      );
    }
    if (ticket.serviceType == null && (ticket.reason ?? '').trim().isNotEmpty) {
      throw SupportApiException(
        'A reason only belongs to a service change request.',
        statusCode: 400,
      );
    }
    final subject = ticket.subject.trim();
    if (subject.length < 3 || subject.length > 120) {
      throw SupportApiException(
        'Subject must be 3 to 120 characters',
        statusCode: 400,
      );
    }
    final description = ticket.description.trim();
    if (description.length < 10 || description.length > 2000) {
      throw SupportApiException(
        'Description must be 10 to 2000 characters',
        statusCode: 400,
      );
    }
    if (ticket.studentId != null &&
        !_children.containsKey(ticket.studentId)) {
      // Another parent's child is reported exactly like one that is not there.
      throw SupportApiException('That child was not found.', statusCode: 404);
    }
  }

  /// Inserts a ticket with its opening SYSTEM message, the way the backend
  /// does: the number is built from the row's own id.
  TicketData _add({
    required String kind,
    required String subject,
    required String description,
    String? category,
    int? studentId,
    String? serviceType,
    String? reason,
    String? attachmentName,
    DateTime? createdAt,
  }) {
    final id = _nextId++;
    final opened = createdAt ?? DateTime(2026, 12, 21, 10, 30);
    final ticket = TicketData(
      id: id,
      ticketNo: 'T-${id.toString().padLeft(4, '0')}',
      raisedByRole: 'PARENT',
      kind: kind,
      category: category,
      topic: null,
      studentId: studentId,
      studentName: studentId == null ? null : _children[studentId],
      serviceType: serviceType,
      reason: reason,
      subject: subject,
      description: description,
      reference: null,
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
