enum SupportCategory {
  payment('Payment'),
  driver('Driver & route'),
  pickup('Pickup / drop'),
  account('Account'),
  complaint('Complaint'),
  other('Other');

  const SupportCategory(this.label);
  final String label;
}

enum TicketStatus {
  pending('Pending'),
  inProgress('In progress'),
  resolved('Resolved'),
  approved('Approved'),
  rejected('Rejected');

  const TicketStatus(this.label);
  final String label;
}

enum ServiceType {
  pickup('Pickup/drop-off change'),
  time('Pickup time change'),
  driver('Driver change');

  const ServiceType(this.label);
  final String label;
}

class SupportMessage {
  const SupportMessage(this.text, {this.fromParent = false});
  final String text;
  final bool fromParent;
}

class TicketUpdate {
  const TicketUpdate(this.status, this.text, this.at);
  final TicketStatus status;
  final String text;
  final DateTime at;
}

class SupportTicket {
  SupportTicket({
    required this.id,
    required this.child,
    required this.category,
    required this.subject,
    required this.description,
    required this.createdAt,
    required List<TicketUpdate> updates,
    this.serviceType,
    this.reason,
    this.attachment,
  }) : updates = List.unmodifiable(updates);
  final String id, child, subject, description;
  final SupportCategory category;
  final DateTime createdAt;
  final ServiceType? serviceType;
  final String? reason, attachment;
  final List<TicketUpdate> updates;
  TicketStatus get status => updates.last.status;
  SupportTicket withUpdate(TicketUpdate update) => SupportTicket(
    id: id,
    child: child,
    category: category,
    subject: subject,
    description: description,
    createdAt: createdAt,
    serviceType: serviceType,
    reason: reason,
    attachment: attachment,
    updates: [...updates, update],
  );
}
