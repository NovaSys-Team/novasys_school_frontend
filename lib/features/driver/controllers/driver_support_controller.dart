import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/driver_support.dart';

class DriverSupportController extends ChangeNotifier {
  DriverSupportController({
    this.delay = const Duration(milliseconds: 500),
    bool seed = true,
  }) {
    if (seed) {
      final date = DateTime(2026, 10, 17);
      _tickets.add(
        DriverSupportTicket(
          id: 'DS-1001',
          kind: DriverTicketKind.serviceRequest,
          topic: DriverHelpTopic.fitnessCertificate,
          subject: 'Fitness certificate renewal',
          description: 'Please review my renewed vehicle fitness certificate.',
          createdAt: date,
          updates: [
            TicketUpdate(TicketStatus.pending, 'Request submitted.', date),
            TicketUpdate(
              TicketStatus.inProgress,
              'Admin (simulated): Your document is queued for review.',
              date.add(const Duration(days: 1)),
            ),
          ],
        ),
      );
    }
  }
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
  List<DriverChatMessage> get messages => List.unmodifiable(_messages);
  List<DriverSupportTicket> get tickets => List.unmodifiable(_tickets);
  bool replying = false,
      submitting = false,
      waiting = false,
      adminJoined = false;
  bool _disposed = false;
  int queuePosition = 0, _sequence = 1001;
  String draft = '';
  Timer? _timer;
  List<DriverSupportTicket> filtered(String query, TicketStatus? status) =>
      _tickets
          .where(
            (t) =>
                (status == null || t.status == status) &&
                '${t.id} ${t.subject} ${t.reference ?? ''}'
                    .toLowerCase()
                    .contains(query.toLowerCase().trim()),
          )
          .toList();
  DriverSupportTicket? ticket(String id) {
    for (final t in _tickets) {
      if (t.id == id) return t;
    }
    return null;
  }

  static String? validate(String? value, [int minimum = 3]) =>
      (value?.trim().length ?? 0) < minimum
      ? 'Enter at least $minimum characters.'
      : null;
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
    notifyListeners();
    await Future<void>.delayed(delay);
    if (_disposed) return null;
    final now = DateTime.now();
    final result = DriverSupportTicket(
      id: 'DS-${++_sequence}',
      kind: kind,
      topic: topic,
      subject: subject.trim(),
      description: description.trim(),
      createdAt: now,
      reference: reference?.trim(),
      attachment: attachment,
      updates: [
        TicketUpdate(
          TicketStatus.pending,
          'Submitted successfully. Awaiting admin review.',
          now,
        ),
      ],
    );
    _tickets.insert(0, result);
    submitting = false;
    notifyListeners();
    return result;
  }

  void simulateReply(String id, TicketStatus status) {
    final index = _tickets.indexWhere((t) => t.id == id);
    if (index < 0) return;
    final t = _tickets[index];
    if ([
      TicketStatus.approved,
      TicketStatus.rejected,
      TicketStatus.resolved,
    ].contains(t.status)) {
      return;
    }
    final allowed = t.kind == DriverTicketKind.serviceRequest
        ? [
            TicketStatus.inProgress,
            TicketStatus.approved,
            TicketStatus.rejected,
          ]
        : [TicketStatus.inProgress, TicketStatus.resolved];
    if (!allowed.contains(status) || t.status == status) return;
    final text = switch (status) {
      TicketStatus.approved =>
        'Your service request has been approved in this demo.',
      TicketStatus.rejected => 'The request needs additional information. Please submit a new request with supporting details.',
      TicketStatus.resolved => 'Your issue has been reviewed and marked resolved. This does not change any payment or payout.',
      _ => 'We are reviewing your request and will update this ticket.',
    };
    _tickets[index] = t.withUpdate(
      TicketUpdate(status, 'Admin (simulated): $text', DateTime.now()),
    );
    notifyListeners();
  }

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

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}

final driverSupport = DriverSupportController();
