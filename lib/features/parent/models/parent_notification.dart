import 'payment.dart';

enum NotificationCategory { trips, payments, support }

enum NotificationKind {
  home,
  pickup,
  school,
  boarded,
  approaching,
  accepted,
  paymentSuccess,
  paymentFailure,
  paymentDue,
  paymentOverdue,
}

enum NotificationPeriod { today, yesterday, earlier }

class ParentNotification {
  const ParentNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    required this.category,
    required this.kind,
    this.read = false,
    this.seen = false,
    this.requiresAcknowledgement = false,
    this.receipt,
    this.invoiceId,
    this.parent,
    this.requestDriverId,
  });
  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final NotificationCategory category;
  final NotificationKind kind;
  final bool read;
  final bool seen;
  final bool requiresAcknowledgement;
  final PaymentTransaction? receipt;
  final String? invoiceId;
  final String? parent;
  final String? requestDriverId;
  ParentNotification markRead({bool? seen}) => ParentNotification(
    id: id,
    title: title,
    message: message,
    createdAt: createdAt,
    category: category,
    kind: kind,
    read: true,
    seen: seen ?? this.seen,
    requiresAcknowledgement: requiresAcknowledgement,
    receipt: receipt,
    invoiceId: invoiceId,
    parent: parent,
    requestDriverId: requestDriverId,
  );
}
