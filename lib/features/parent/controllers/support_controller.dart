import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/support.dart';
import '../services/student_api.dart';
import '../services/support_api.dart';

/// The parent support screens, backed by the real NovaSys backend.
///
/// The screens read [tickets], [filtered] and [children] straight inside their
/// build methods, so what the backend sends is cached here and handed back
/// without waiting. The first read starts the load, and the screen repaints
/// when the answer arrives - the same arrangement as PaymentController and
/// StudentController.
///
/// Two mappings matter:
///
/// * The screens show `#${ticket.id}`, so a ticket's [SupportTicket.id] is the
///   backend's TICKET NUMBER ("T-0042"), not its row id. The row id is what
///   POST .../messages needs, so it is kept aside in [_rowIds].
/// * The screens read a ticket's status as `updates.last.status`, so each
///   backend message becomes one [TicketUpdate]. A message only carries a
///   status when it is the one that CHANGED it, so the previous status is
///   carried forward along the timeline.
///
/// THE CHAT ASSISTANT IS UNCHANGED. [messages], [send], [answer], [joinQueue],
/// [cancelQueue] and [transcript] are still the local rule-based demo: real
/// live chat is a later step. Only the ticket half of this controller talks to
/// the backend.
class SupportController extends ChangeNotifier {
  SupportController({
    SupportApi? api,
    StudentApi? studentApi,
    this.delay = const Duration(milliseconds: 650),
  }) : api = api ?? SupportApi(),
       studentApi = studentApi ?? StudentApi();

  /// The support client. Settable so a test can put a fake in its place
  /// without replacing the controller the screens are already listening to,
  /// the same way parentPayments.api works.
  SupportApi api;

  /// The children client. The complaint form's "Child" dropdown offers the
  /// parent's real children, and the backend is sent the child's ID.
  StudentApi studentApi;

  /// How long the assistant takes to "think". Chat only.
  final Duration delay;

  static const quickQuestions = [
    'Change pickup point',
    'Payment not showing',
    'Change driver',
  ];

  final List<SupportTicket> _tickets = [];

  /// Ticket number -> the backend's row id, for the calls that need it.
  final Map<String, int> _rowIds = {};

  List<Child> _children = [];

  final List<SupportMessage> _messages = [
    const SupportMessage(
      'Hi! I’m the NovaSys assistant.\nWhat do you need help with?',
    ),
  ];

  /// True while the ticket list is being fetched.
  bool loading = false;

  /// The backend's own words when a load failed, or null.
  String? error;

  /// The backend's own words when the last submission failed, or null.
  String? submitError;

  bool submitting = false,
      replying = false,
      waiting = false,
      adminJoined = false;
  int queuePosition = 0;
  bool _disposed = false;
  Timer? _queueTimer;
  String draft = '';
  String? conversationTicketId;

  int _generation = 0;

  /// True once a load has been started, so a failed one is not retried on
  /// every repaint.
  bool _attempted = false;

  /// The load already running, if there is one.
  Future<void>? _inFlight;

  List<SupportTicket> get tickets {
    _ensureLoaded();
    return List.unmodifiable(_tickets);
  }

  /// The parent's own children, for the complaint form's dropdown.
  List<Child> get children {
    _ensureLoaded();
    return List.unmodifiable(_children);
  }

  List<SupportMessage> get messages => List.unmodifiable(_messages);

  /// True when the backend has answered and this parent has no tickets yet.
  /// False while loading or after a failure, so the screen does not flash the
  /// empty state before the real answer arrives.
  bool get isEmpty =>
      _attempted && !loading && error == null && _tickets.isEmpty;

  List<SupportTicket> filtered({
    String query = '',
    SupportCategory? category,
    TicketStatus? status,
  }) {
    final q = query.trim().toLowerCase();
    return tickets
        .where(
          (t) =>
              (category == null || t.category == category) &&
              (status == null || t.status == status) &&
              '${t.id} ${t.subject} ${t.description} ${t.category.label} ${t.child}'
                  .toLowerCase()
                  .contains(q),
        )
        .toList();
  }

  /// One ticket by its number ("T-0042"), or null while it is still loading or
  /// if this parent has no such ticket.
  SupportTicket? ticket(String id) {
    _ensureLoaded();
    for (final t in _tickets) {
      if (t.id == id) return t;
    }
    return null;
  }

  static String? requiredField(String? value, {int minimum = 1}) =>
      (value?.trim().length ?? 0) < minimum
      ? 'Enter at least $minimum ${minimum == 1 ? 'character' : 'characters'}.'
      : null;

  /// Forgets everything on screen and fetches it again.
  void reset() {
    _generation++;
    _tickets.clear();
    _rowIds.clear();
    _children = [];
    loading = false;
    submitting = false;
    error = null;
    submitError = null;
    _attempted = false;
    // Anything still in flight belongs to the state just thrown away.
    _inFlight = null;
    notifyListeners();
  }

  /// Loads this parent's tickets and children.
  ///
  /// When a load is already running this JOINS it instead of returning early,
  /// so awaiting reload() always waits for an answer.
  Future<void> reload() {
    final running = _inFlight;
    if (running != null) return running;

    late final Future<void> run;
    run = _load().whenComplete(() {
      if (identical(_inFlight, run)) _inFlight = null;
    });
    _inFlight = run;
    return run;
  }

  Future<void> _load() async {
    final generation = ++_generation;
    _attempted = true;
    loading = true;
    error = null;

    // A screen may ask for data while it is painting, and notifying listeners
    // during a build is not allowed, so the first repaint waits for the frame
    // in progress to finish.
    await Future<void>.delayed(Duration.zero);
    if (_stale(generation)) return;
    notifyListeners();

    try {
      // One call after another, on purpose: if the first one fails the second
      // is never started, so no request is left hanging.
      final rows = await api.tickets();
      final kids = await studentApi.children();
      if (_stale(generation)) return;
      _apply(rows);
      _children = kids;
    } on SupportApiException catch (failure) {
      if (_stale(generation)) return;
      // The backend's own words, so the screen can show what really went wrong.
      error = failure.message;
      _tickets.clear();
      _rowIds.clear();
    } on StudentApiException catch (failure) {
      if (_stale(generation)) return;
      // The tickets arrived; only the dropdown's children did not.
      error = failure.message;
      _children = [];
    }

    loading = false;
    notifyListeners();
  }

  /// Opens a ticket on the backend.
  ///
  /// Returns the created ticket, or null when nothing was created - either
  /// because a submission is already running, or because the backend refused
  /// it, in which case [submitError] carries its message.
  Future<SupportTicket?> submit({
    required int studentId,
    required SupportCategory category,
    required String subject,
    required String description,
    ServiceType? serviceType,
    String? reason,
    String? attachment,
  }) async {
    if (submitting) return null;
    if (requiredField(subject, minimum: 3) != null ||
        requiredField(description, minimum: 10) != null ||
        (serviceType != null && requiredField(reason, minimum: 5) != null)) {
      throw ArgumentError('Complete the required support fields.');
    }
    submitting = true;
    submitError = null;
    notifyListeners();

    final TicketData created;
    try {
      created = await api.open(
        NewTicket(
          kind: _kindOf(category, serviceType),
          category: _categoryCode(category),
          studentId: studentId,
          serviceType: serviceType == null
              ? null
              : _serviceTypeCode(serviceType),
          reason: serviceType == null ? null : reason,
          subject: subject,
          description: description,
          attachmentName: attachment,
        ),
      );
    } on SupportApiException catch (failure) {
      if (_disposed) return null;
      submitError = failure.message;
      submitting = false;
      notifyListeners();
      return null;
    }

    if (_disposed) return null;

    // The reply is the whole ticket, opening message included, so the list is
    // updated from what the server actually stored rather than from a guess.
    final ticket = _toTicket(created);
    _tickets.insert(0, ticket);
    _rowIds[ticket.id] = created.id;
    submitting = false;
    notifyListeners();
    return ticket;
  }

  /// Adds one message to a ticket this parent owns, then refreshes that
  /// ticket's timeline. Returns null on success, or the backend's message.
  ///
  /// Nothing calls this yet: the ticket screen has no reply box. It is the
  /// fourth endpoint of the support API, ready for one.
  Future<String?> reply(String id, String text) async {
    final rowId = _rowIds[id];
    if (rowId == null) return 'That ticket was not found.';
    try {
      await api.addMessage(rowId, text);
      final refreshed = await api.ticket(rowId);
      if (_disposed) return null;
      _replace(_toTicket(refreshed), refreshed.id);
    } on SupportApiException catch (failure) {
      if (_disposed) return null;
      return failure.message;
    }
    notifyListeners();
    return null;
  }

  // ---------- chat assistant (unchanged, still local) ----------

  Future<void> send(String text) async {
    if (replying || text.trim().isEmpty) return;
    final input = text.trim();
    _messages.add(SupportMessage(input, fromParent: true));
    draft = '';
    replying = true;
    notifyListeners();
    await Future<void>.delayed(delay);
    if (_disposed) return;
    _messages.add(SupportMessage(answer(input)));
    replying = false;
    notifyListeners();
  }

  String answer(String input) {
    final q = input.toLowerCase();
    if (q.contains('driver') || q.contains('route')) {
      return 'Driver changes after approval need an admin to review them, so your child’s seat stays safe. Want me to connect you to an admin?';
    }
    if (q.contains('payment') ||
        q.contains('invoice') ||
        q.contains('refund')) {
      return 'Check Payments for your invoice and receipt. If a payment is missing, create a Payment ticket with the reference number. Never share card details here.';
    }
    if (q.contains('pickup') || q.contains('drop') || q.contains('time')) {
      return 'Create a new service request, select your child and enter the new pickup point or time. Changes remain pending until an admin approves them.';
    }
    if (q.contains('account') || q.contains('password')) {
      return 'Use Account to review your profile, or Forgot password on the sign-in screen. For help accessing your account, create an Account ticket.';
    }
    if (q.contains('late') || q.contains('complaint')) {
      return 'You can submit a complaint with your child, trip details and what happened. Track admin replies in My tickets.';
    }
    return 'I couldn’t resolve that with the demo help topics. Talk to an admin or create a support ticket to keep this conversation for review.';
  }

  void joinQueue() {
    if (waiting || adminJoined) return;
    waiting = true;
    queuePosition = 3;
    notifyListeners();
    _queueTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      queuePosition--;
      if (queuePosition <= 0) {
        timer.cancel();
        waiting = false;
        adminJoined = true;
        _messages.add(
          const SupportMessage(
            'Admin Shehani (simulated): Thanks for waiting. Please create a ticket below so the team can review your request. This is a demo; no live admin is connected.',
          ),
        );
      }
      notifyListeners();
    });
  }

  void cancelQueue() {
    _queueTimer?.cancel();
    waiting = false;
    queuePosition = 0;
    notifyListeners();
  }

  String get transcript => _messages
      .map((m) => '${m.fromParent ? 'Parent' : 'Assistant'}: ${m.text}')
      .join('\n\n');

  void linkConversation(String id) {
    conversationTicketId = id;
    notifyListeners();
  }

  // ---------- mapping ----------

  void _apply(List<TicketData> rows) {
    _tickets
      ..clear()
      ..addAll(rows.map(_toTicket));
    _rowIds
      ..clear()
      ..addEntries(rows.map((row) => MapEntry(row.ticketNo, row.id)));
  }

  void _replace(SupportTicket ticket, int rowId) {
    final index = _tickets.indexWhere((t) => t.id == ticket.id);
    if (index < 0) {
      _tickets.insert(0, ticket);
    } else {
      _tickets[index] = ticket;
    }
    _rowIds[ticket.id] = rowId;
  }

  SupportTicket _toTicket(TicketData row) {
    final created = row.createdAt ?? DateTime.now();
    return SupportTicket(
      // The screens print this as "#T-0042", so it is the ticket number.
      id: row.ticketNo,
      child: row.studentName ?? '',
      category: _categoryOf(row.category),
      subject: row.subject,
      description: row.description,
      createdAt: created,
      serviceType: _serviceTypeOf(row.serviceType),
      reason: row.reason,
      attachment: row.attachmentName,
      updates: ticketUpdatesOf(row),
    );
  }

  bool _stale(int generation) => _disposed || generation != _generation;

  void _ensureLoaded() {
    if (_disposed || _attempted || loading) return;
    unawaited(reload());
  }

  @override
  void dispose() {
    _disposed = true;
    _queueTimer?.cancel();
    super.dispose();
  }
}

/// Turns a backend timeline into the [TicketUpdate] list the screens read.
///
/// Both apps read a ticket's status as `updates.last.status`, and only the
/// message that CHANGED the status carries one, so the previous status is
/// carried forward along the timeline. The ticket's own status column is the
/// source of truth, so the last entry is made to agree with it whatever the
/// messages say.
///
/// Shared with the driver controller: one backend table serves both roles, so
/// both map their timelines the same way.
List<TicketUpdate> ticketUpdatesOf(TicketData row) {
  final ticketStatus = statusOf(row.status) ?? TicketStatus.pending;
  final created = row.createdAt ?? DateTime.now();
  var carried = TicketStatus.pending;
  final updates = <TicketUpdate>[
    for (final message in row.updates)
      TicketUpdate(
        carried = statusOf(message.status) ?? carried,
        ticketMessageText(message),
        message.sentAt ?? created,
      ),
  ];
  if (updates.isEmpty) {
    // Cannot happen - every ticket is created with an opening SYSTEM line -
    // but the models read updates.last, so never hand them an empty list.
    return [TicketUpdate(ticketStatus, row.description, created)];
  }
  if (updates.last.status != ticketStatus) {
    final last = updates.last;
    updates[updates.length - 1] = TicketUpdate(ticketStatus, last.text, last.at);
  }
  return updates;
}

/// An admin reply keeps its author's name, the way the timeline has always
/// shown one ("Admin Shehani: ..."). Everything else is shown as written.
String ticketMessageText(TicketMessageData message) {
  final name = (message.senderName ?? '').trim();
  return message.fromAdmin && name.isNotEmpty
      ? '$name: ${message.text}'
      : message.text;
}

/// PENDING, IN_PROGRESS, RESOLVED, APPROVED or REJECTED. Null when the backend
/// sent nothing, which it does for a message that did not change the status.
TicketStatus? statusOf(String? code) => switch (code?.toUpperCase()) {
  'PENDING' => TicketStatus.pending,
  'IN_PROGRESS' => TicketStatus.inProgress,
  'RESOLVED' => TicketStatus.resolved,
  'APPROVED' => TicketStatus.approved,
  'REJECTED' => TicketStatus.rejected,
  _ => null,
};

/// The backend needs a kind on every ticket, and the parent forms do not ask
/// for one: a transport change is a SERVICE_REQUEST, anything filed under
/// Payment is a PAYMENT_ISSUE, and the rest are complaints. A parent can never
/// raise PAYOUT_ISSUE - a payout is money NovaSys pays a driver.
String _kindOf(SupportCategory category, ServiceType? serviceType) {
  if (serviceType != null) return 'SERVICE_REQUEST';
  return category == SupportCategory.payment ? 'PAYMENT_ISSUE' : 'COMPLAINT';
}

String _categoryCode(SupportCategory category) => switch (category) {
  SupportCategory.payment => 'PAYMENT',
  SupportCategory.driver => 'DRIVER',
  SupportCategory.pickup => 'PICKUP',
  SupportCategory.account => 'ACCOUNT',
  SupportCategory.complaint => 'COMPLAINT',
  SupportCategory.other => 'OTHER',
};

SupportCategory _categoryOf(String? code) => switch (code?.toUpperCase()) {
  'PAYMENT' => SupportCategory.payment,
  'DRIVER' => SupportCategory.driver,
  'PICKUP' => SupportCategory.pickup,
  'ACCOUNT' => SupportCategory.account,
  'COMPLAINT' => SupportCategory.complaint,
  _ => SupportCategory.other,
};

String _serviceTypeCode(ServiceType type) => switch (type) {
  ServiceType.pickup => 'PICKUP',
  ServiceType.time => 'TIME',
  ServiceType.driver => 'DRIVER',
};

ServiceType? _serviceTypeOf(String? code) => switch (code?.toUpperCase()) {
  'PICKUP' => ServiceType.pickup,
  'TIME' => ServiceType.time,
  'DRIVER' => ServiceType.driver,
  _ => null,
};

final parentSupport = SupportController();
