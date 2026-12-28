import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../parent/controllers/support_controller.dart' show ticketUpdatesOf;
import '../models/driver_support.dart';
import '../services/driver_support_api.dart';

/// The driver support screens, backed by the real NovaSys backend.
///
/// The screens read [tickets], [filtered] and [ticket] straight inside their
/// build methods, so what the backend sends is cached here and handed back
/// without waiting. The first read starts the load, and the screen repaints
/// when the answer arrives - the same arrangement as DriverPaymentController.
///
/// Two mappings matter, and they are the parent app's:
///
/// * The screens show `#${ticket.id}`, so a ticket's id is the backend's
///   TICKET NUMBER ("DS-0042"), not its row id. The row id is what
///   POST .../messages needs, so it is kept aside in [_rowIds].
/// * A ticket's status is read as `updates.last.status`, so each backend
///   message becomes one [TicketUpdate] through the shared [ticketUpdatesOf].
///
/// THE CHAT ASSISTANT IS UNCHANGED. [messages], [send], [answer], [joinQueue],
/// [leaveQueue] and [transcript] are still the local rule-based demo: real live
/// chat is a later step. Only the ticket half of this controller talks to the
/// backend.
class DriverSupportController extends ChangeNotifier {
  DriverSupportController({
    DriverSupportApi? api,
    this.delay = const Duration(milliseconds: 500),
  }) : api = api ?? DriverSupportApi();

  /// The support client. Settable so a test can put a fake in its place
  /// without replacing the controller the screens are already listening to,
  /// the same way driverPayments.api works.
  DriverSupportApi api;

  /// How long the assistant takes to "think". Chat only.
  final Duration delay;

  static const quickQuestions = [
    'When is my payout?',
    'Renew fitness certificate',
  ];

  final List<DriverChatMessage> _messages = [
    const DriverChatMessage(
      'Hi Ruwan. Ask me anything, or tap the mic to report an absence hands-free.',
    ),
  ];

  final List<DriverSupportTicket> _tickets = [];

  /// Ticket number -> the backend's row id, for the calls that need it.
  final Map<String, int> _rowIds = {};

  /// True while the ticket list is being fetched.
  bool loading = false;

  /// The backend's own words when a load failed, or null.
  String? error;

  /// The backend's own words when the last submission failed, or null.
  String? submitError;

  bool replying = false,
      submitting = false,
      waiting = false,
      adminJoined = false;
  bool _disposed = false;
  int queuePosition = 0;
  String draft = '';
  Timer? _timer;

  int _generation = 0;

  /// True once a load has been started, so a failed one is not retried on
  /// every repaint.
  bool _attempted = false;

  /// The load already running, if there is one.
  Future<void>? _inFlight;

  List<DriverChatMessage> get messages => List.unmodifiable(_messages);

  List<DriverSupportTicket> get tickets {
    _ensureLoaded();
    return List.unmodifiable(_tickets);
  }

  /// True when the backend has answered and this driver has no tickets yet.
  /// False while loading or after a failure, so the screen does not flash the
  /// empty state before the real answer arrives.
  bool get isEmpty =>
      _attempted && !loading && error == null && _tickets.isEmpty;

  List<DriverSupportTicket> filtered(String query, TicketStatus? status) =>
      tickets
          .where(
            (t) =>
                (status == null || t.status == status) &&
                '${t.id} ${t.subject} ${t.reference ?? ''}'
                    .toLowerCase()
                    .contains(query.toLowerCase().trim()),
          )
          .toList();

  /// One ticket by its number ("DS-0042"), or null while it is still loading
  /// or if this driver has no such ticket.
  DriverSupportTicket? ticket(String id) {
    _ensureLoaded();
    for (final t in _tickets) {
      if (t.id == id) return t;
    }
    return null;
  }

  static String? validate(String? value, [int minimum = 3]) =>
      (value?.trim().length ?? 0) < minimum
      ? 'Enter at least $minimum characters.'
      : null;

  /// Forgets everything on screen and fetches it again.
  void reset() {
    _generation++;
    _tickets.clear();
    _rowIds.clear();
    loading = false;
    submitting = false;
    error = null;
    submitError = null;
    _attempted = false;
    // Anything still in flight belongs to the state just thrown away.
    _inFlight = null;
    notifyListeners();
  }

  /// Loads this driver's tickets.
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
      final rows = await api.tickets();
      if (_stale(generation)) return;
      _apply(rows);
    } on DriverSupportApiException catch (failure) {
      if (_stale(generation)) return;
      // The backend's own words, so the screen can show what really went wrong.
      error = failure.message;
      _tickets.clear();
      _rowIds.clear();
    }

    loading = false;
    notifyListeners();
  }

  /// Opens a ticket on the backend.
  ///
  /// Returns the created ticket, or null when nothing was created - either
  /// because a submission is already running, or because the backend refused
  /// it, in which case [submitError] carries its message.
  Future<DriverSupportTicket?> submit({
    required DriverTicketKind kind,
    required DriverHelpTopic topic,
    required String subject,
    required String description,
    String? reference,
    String? attachment,
  }) async {
    if (submitting) return null;
    if (validate(subject) != null || validate(description, 10) != null) {
      throw ArgumentError('Complete the required fields');
    }
    submitting = true;
    submitError = null;
    notifyListeners();

    final TicketData created;
    try {
      created = await api.open(
        NewTicket(
          kind: _kindCode(kind),
          topic: _topicCode(topic),
          subject: subject,
          description: description,
          reference: reference,
          attachmentName: attachment,
        ),
      );
    } on DriverSupportApiException catch (failure) {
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

  /// Adds one message to a ticket this driver owns, then refreshes that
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
    } on DriverSupportApiException catch (failure) {
      if (_disposed) return null;
      return failure.message;
    }
    notifyListeners();
    return null;
  }

  // ---------- chat assistant (unchanged, still local) ----------

  String answer(String value) {
    final q = value.toLowerCase();
    if (q.contains('payout') || q.contains('fee') || q.contains('earning')) {
      return 'Payouts are scheduled for the 5th of each month. In the October demo, LKR 102,000 collected minus the 5% NovaSys fee (LKR 5,100) gives LKR 96,900. Unpaid student fees are paid later. Check My payouts or report a payout issue.';
    }
    if (q.contains('fitness') || q.contains('certificate')) {
      return 'Choose New service request and Fitness certificate. Include the vehicle registration and renewal date, and attach the sample document for admin review. This demo does not renew a real certificate.';
    }
    if (q.contains('bank')) {
      return 'Open My payouts and tap Change beside the bank account. Demo changes apply to scheduled payouts only; past payouts keep their original bank details.';
    }
    if (q.contains('payment') ||
        q.contains('student') ||
        q.contains('remind')) {
      return 'Open Students, choose a month and expand a student to view payment details or send a simulated reminder. Drivers cannot change student amounts or payment statuses.';
    }
    if (q.contains('absence') || q.contains('absent')) {
      return 'Submit a service request with the absence date, route and reason. Voice recording is demo-only; please type your request. No recording is made.';
    }
    return 'I could not resolve that from the demo help topics. Talk to admin or create a support ticket with this conversation for review.';
  }

  Future<void> send(String value) async {
    if (value.trim().isEmpty || replying) return;
    _messages.add(DriverChatMessage(value.trim(), isDriver: true));
    draft = '';
    replying = true;
    notifyListeners();
    await Future<void>.delayed(delay);
    if (_disposed) return;
    _messages.add(DriverChatMessage(answer(value)));
    replying = false;
    notifyListeners();
  }

  String get transcript => _messages
      .map((m) => '${m.isDriver ? 'Driver' : 'Assistant'}: ${m.text}')
      .join('\n\n');

  void joinQueue() {
    if (waiting || adminJoined) return;
    waiting = true;
    queuePosition = 3;
    notifyListeners();
    _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
      queuePosition--;
      if (queuePosition == 0) {
        timer.cancel();
        waiting = false;
        adminJoined = true;
        _messages.add(
          const DriverChatMessage(
            'Admin (simulated): Thanks for waiting. Create a support ticket below and include your payment or vehicle details. No live admin is connected.',
          ),
        );
      }
      notifyListeners();
    });
  }

  void leaveQueue() {
    _timer?.cancel();
    waiting = false;
    queuePosition = 0;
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

  void _replace(DriverSupportTicket ticket, int rowId) {
    final index = _tickets.indexWhere((t) => t.id == ticket.id);
    if (index < 0) {
      _tickets.insert(0, ticket);
    } else {
      _tickets[index] = ticket;
    }
    _rowIds[ticket.id] = rowId;
  }

  DriverSupportTicket _toTicket(TicketData row) => DriverSupportTicket(
    // The screens print this as "#DS-0042", so it is the ticket number.
    id: row.ticketNo,
    kind: _kindOf(row.kind),
    topic: _topicOf(row.topic),
    subject: row.subject,
    description: row.description,
    createdAt: row.createdAt ?? DateTime.now(),
    reference: row.reference,
    attachment: row.attachmentName,
    updates: ticketUpdatesOf(row),
  );

  bool _stale(int generation) => _disposed || generation != _generation;

  void _ensureLoaded() {
    if (_disposed || _attempted || loading) return;
    unawaited(reload());
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}

String _kindCode(DriverTicketKind kind) => switch (kind) {
  DriverTicketKind.complaint => 'COMPLAINT',
  DriverTicketKind.serviceRequest => 'SERVICE_REQUEST',
  DriverTicketKind.paymentIssue => 'PAYMENT_ISSUE',
  DriverTicketKind.payoutIssue => 'PAYOUT_ISSUE',
};

DriverTicketKind _kindOf(String? code) => switch (code?.toUpperCase()) {
  'SERVICE_REQUEST' => DriverTicketKind.serviceRequest,
  'PAYMENT_ISSUE' => DriverTicketKind.paymentIssue,
  'PAYOUT_ISSUE' => DriverTicketKind.payoutIssue,
  _ => DriverTicketKind.complaint,
};

String _topicCode(DriverHelpTopic topic) => switch (topic) {
  DriverHelpTopic.payments => 'PAYMENTS',
  DriverHelpTopic.payouts => 'PAYOUTS',
  DriverHelpTopic.fitnessCertificate => 'FITNESS_CERTIFICATE',
  DriverHelpTopic.route => 'ROUTE',
  DriverHelpTopic.absence => 'ABSENCE',
  DriverHelpTopic.other => 'OTHER',
};

DriverHelpTopic _topicOf(String? code) => switch (code?.toUpperCase()) {
  'PAYMENTS' => DriverHelpTopic.payments,
  'PAYOUTS' => DriverHelpTopic.payouts,
  'FITNESS_CERTIFICATE' => DriverHelpTopic.fitnessCertificate,
  'ROUTE' => DriverHelpTopic.route,
  'ABSENCE' => DriverHelpTopic.absence,
  _ => DriverHelpTopic.other,
};

final driverSupport = DriverSupportController();
