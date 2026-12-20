import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/support.dart';

class SupportController extends ChangeNotifier {
  SupportController({
    this.delay = const Duration(milliseconds: 650),
    bool seed = true,
  }) {
    if (seed) {
      final now = DateTime.now();
      _tickets.addAll([
        SupportTicket(
          id: 'T-1051',
          child: children.first,
          category: SupportCategory.complaint,
          subject: 'Van arrived 20 min late twice this week',
          description: 'Please review the morning arrival time.',
          createdAt: now.subtract(const Duration(days: 2)),
          updates: [
            TicketUpdate(
              TicketStatus.pending,
              'Complaint submitted.',
              now.subtract(const Duration(days: 2)),
            ),
            TicketUpdate(
              TicketStatus.inProgress,
              'Admin Shehani: We are reviewing the route with the driver. (Simulated reply)',
              now,
            ),
          ],
        ),
        SupportTicket(
          id: 'T-1042',
          child: children.last,
          category: SupportCategory.pickup,
          subject: 'Pickup time change',
          description: 'Please arrange pickup at 7:00 am.',
          serviceType: ServiceType.time,
          reason: 'School timetable changed.',
          createdAt: now.subtract(const Duration(days: 3)),
          updates: [
            TicketUpdate(
              TicketStatus.pending,
              'Request submitted.',
              now.subtract(const Duration(days: 3)),
            ),
            TicketUpdate(
              TicketStatus.approved,
              'Admin: Your pickup time request has been approved. (Simulated reply)',
              now,
            ),
          ],
        ),
      ]);
    }
  }
  static const children = ['Amaya Perera', 'Nethum Perera'];
  static const quickQuestions = [
    'Change pickup point',
    'Payment not showing',
    'Change driver',
  ];
  final Duration delay;
  final List<SupportTicket> _tickets = [];
  final List<SupportMessage> _messages = [
    const SupportMessage(
      'Hi! I’m the NovaSys assistant.\nWhat do you need help with?',
    ),
  ];
  List<SupportTicket> get tickets => List.unmodifiable(_tickets);
  List<SupportMessage> get messages => List.unmodifiable(_messages);
  bool submitting = false,
      replying = false,
      waiting = false,
      adminJoined = false;
  int queuePosition = 0, _sequence = 1051;
  bool _disposed = false;
  Timer? _queueTimer;
  String draft = '';
  String? conversationTicketId;
  List<SupportTicket> filtered({
    String query = '',
    SupportCategory? category,
    TicketStatus? status,
  }) {
    final q = query.trim().toLowerCase();
    return _tickets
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

  SupportTicket? ticket(String id) {
    for (final t in _tickets) {
      if (t.id == id) return t;
    }
    return null;
  }

  static String? requiredField(String? value, {int minimum = 1}) =>
      (value?.trim().length ?? 0) < minimum
      ? 'Enter at least $minimum ${minimum == 1 ? 'character' : 'characters'}.'
      : null;

  Future<SupportTicket?> submit({
    required String child,
    required SupportCategory category,
    required String subject,
    required String description,
    ServiceType? serviceType,
    String? reason,
    String? attachment,
  }) async {
    if (submitting) return null;
    if (!children.contains(child) ||
        requiredField(subject, minimum: 3) != null ||
        requiredField(description, minimum: 10) != null ||
        (serviceType != null && requiredField(reason, minimum: 5) != null)) {
      throw ArgumentError('Complete the required support fields.');
    }
    submitting = true;
    notifyListeners();
    await Future<void>.delayed(delay);
    if (_disposed) return null;
    final now = DateTime.now();
    final result = SupportTicket(
      id: 'T-${++_sequence}',
      child: child,
      category: category,
      subject: subject.trim(),
      description: description.trim(),
      serviceType: serviceType,
      reason: reason?.trim(),
      attachment: attachment,
      createdAt: now,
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
    final allowed = t.serviceType != null
        ? [TicketStatus.approved, TicketStatus.rejected]
        : [TicketStatus.inProgress, TicketStatus.resolved];
    if (!allowed.contains(status) ||
        [
          TicketStatus.approved,
          TicketStatus.rejected,
          TicketStatus.resolved,
        ].contains(t.status)) {
      return;
    }
    final reply = switch (status) {
      TicketStatus.approved => 'Your request has been approved. The transport team will coordinate the change.',
      TicketStatus.rejected => 'The requested change is unavailable on this route. Please submit an alternative time or location.',
      TicketStatus.resolved => 'We have reviewed your concern with the transport team and marked it resolved.',
      _ => 'We are reviewing your concern with the driver and will update this ticket.',
    };
    _tickets[index] = t.withUpdate(
      TicketUpdate(status, 'Admin Shehani (simulated): $reply', DateTime.now()),
    );
    notifyListeners();
  }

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

  @override
  void dispose() {
    _disposed = true;
    _queueTimer?.cancel();
    super.dispose();
  }
}

final parentSupport = SupportController();
