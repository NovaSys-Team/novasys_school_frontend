import '../../parent/models/support.dart' show TicketStatus, TicketUpdate;
export '../../parent/models/support.dart' show TicketStatus, TicketUpdate;

enum DriverTicketKind { complaint, serviceRequest, paymentIssue, payoutIssue }

enum DriverHelpTopic {
  payments,
  payouts,
  fitnessCertificate,
  route,
  absence,
  other,
}

class DriverChatMessage {
  const DriverChatMessage(this.text, {this.isDriver = false});
  final String text;
  final bool isDriver;
}

class DriverSupportTicket {
  DriverSupportTicket({
    required this.id,
    required this.kind,
    required this.topic,
    required this.subject,
    required this.description,
    required this.createdAt,
    required List<TicketUpdate> updates,
    this.reference,
    this.attachment,
  }) : updates = List.unmodifiable(updates);
  final String id, subject, description;
  final String? reference, attachment;
  final DriverTicketKind kind;
  final DriverHelpTopic topic;
  final DateTime createdAt;
  final List<TicketUpdate> updates;
  TicketStatus get status => updates.last.status;
  DriverSupportTicket withUpdate(TicketUpdate update) => DriverSupportTicket(
    id: id,
    kind: kind,
    topic: topic,
    subject: subject,
    description: description,
    createdAt: createdAt,
    reference: reference,
    attachment: attachment,
    updates: [...updates, update],
  );
}
