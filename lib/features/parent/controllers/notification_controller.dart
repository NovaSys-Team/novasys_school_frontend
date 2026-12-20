import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../auth/controllers/demo_auth_controller.dart';
import '../models/driver_search.dart';
import '../models/parent_notification.dart';
import '../models/payment.dart';
import 'payment_controller.dart';

/// Local inbox. Payment changes are observed once, independently of the view.
class NotificationController extends ChangeNotifier {
  NotificationController({
    required this.payments,
    DateTime Function()? clock,
    bool seedDemo = true,
    this.activeParent,
    this.refreshDelay = const Duration(milliseconds: 600),
  }) : _clock = clock ?? DateTime.now {
    if (seedDemo) _seed();
    _previousStage = payments.stage;
    _syncPayments();
    payments.addListener(_onPaymentChanged);
  }
  final PaymentController payments;
  final DateTime Function() _clock;
  final Duration refreshDelay;
  final String Function()? activeParent;
  final List<ParentNotification> _items = [];
  NotificationCategory? filter;
  bool refreshing = false;
  bool _disposed = false;
  int _failureSequence = 0;
  late PaymentStage _previousStage;
  DateTime get now => _clock();
  List<ParentNotification> get items => List.unmodifiable(
    _items.where(_belongsToParent).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
  );
  List<ParentNotification> get visibleItems =>
      items.where((n) => filter == null || n.category == filter).toList();
  int get unreadCount =>
      _items.where((n) => _belongsToParent(n) && !n.read).length;

  bool _belongsToParent(ParentNotification item) =>
      item.parent == null ||
      item.parent == activeParent?.call().trim().toLowerCase();

  void recordSeatAcceptance(SeatRequest request) {
    _add(
      ParentNotification(
        id: 'seat-${request.parent}-${request.driver.id}',
        title: 'Request accepted',
        message:
            '${request.driver.name} reserved a seat for ${request.details.childName}.',
        createdAt: now,
        category: NotificationCategory.support,
        kind: NotificationKind.accepted,
        parent: request.parent,
        requestDriverId: request.driver.id,
      ),
    );
    notifyListeners();
  }

  NotificationPeriod periodOf(ParentNotification item) {
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(
      item.createdAt.year,
      item.createdAt.month,
      item.createdAt.day,
    );
    if (!day.isBefore(today)) return NotificationPeriod.today;
    if (day == DateTime(today.year, today.month, today.day - 1)) {
      return NotificationPeriod.yesterday;
    }
    return NotificationPeriod.earlier;
  }

  void setFilter(NotificationCategory? value) {
    filter = value;
    notifyListeners();
  }

  void markSeen(String id) {
    final index = _items.indexWhere((n) => n.id == id && _belongsToParent(n));
    if (index < 0 || _items[index].seen) return;
    _items[index] = _items[index].markRead(seen: true);
    notifyListeners();
  }

  void markAllRead() {
    if (unreadCount == 0) return;
    for (var i = 0; i < _items.length; i++) {
      if (_belongsToParent(_items[i])) _items[i] = _items[i].markRead();
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    if (refreshing) return;
    refreshing = true;
    notifyListeners();
    await Future<void>.delayed(refreshDelay);
    if (_disposed) return;
    _syncPayments();
    refreshing = false;
    notifyListeners();
  }

  void open(GoRouter router, ParentNotification item) {
    if (!_belongsToParent(item)) return;
    markSeen(item.id);
    if (item.requestDriverId case final driverId?) {
      router.push<void>('${AppRoutes.seatRequests}/$driverId');
      return;
    }
    if (item.receipt case final receipt?) {
      payments.openReceipt(router, receipt);
      return;
    }
    if (item.category == NotificationCategory.payments) {
      if (item.kind == NotificationKind.paymentFailure &&
          payments.beginCheckout()) {
        router.push<void>(AppRoutes.checkout);
      } else {
        router.go(AppRoutes.payments);
      }
    } else if (item.category == NotificationCategory.trips) {
      router.go(AppRoutes.trips);
    }
  }

  void _add(ParentNotification item) {
    if (!_items.any((n) => n.id == item.id)) _items.add(item);
  }

  void _onPaymentChanged() {
    _syncPayments();
    notifyListeners();
  }

  void _syncPayments() {
    for (final transaction in payments.history) {
      _add(
        ParentNotification(
          id: 'paid-${transaction.reference}',
          title: 'Payment confirmed',
          message:
              'LKR ${transaction.amount.toStringAsFixed(2)} received. Your receipt is ready.',
          createdAt: transaction.paidAt,
          category: NotificationCategory.payments,
          kind: NotificationKind.paymentSuccess,
          receipt: transaction,
          read: transaction.reference.startsWith('DEMO-HISTORY-'),
        ),
      );
    }
    if (payments.stage == PaymentStage.failed &&
        _previousStage != PaymentStage.failed) {
      _add(
        ParentNotification(
          id: 'failed-${++_failureSequence}',
          title: 'Payment failed',
          message: 'No money was taken. Try again or choose another method.',
          createdAt: now,
          category: NotificationCategory.payments,
          kind: NotificationKind.paymentFailure,
        ),
      );
    }
    _previousStage = payments.stage;
    final activeReminderIds = <String>{};
    for (final invoice in payments.invoices.where((i) => !i.paid)) {
      final status = invoice.statusAt(now);
      final days = DateTime(
        invoice.dueDate.year,
        invoice.dueDate.month,
        invoice.dueDate.day,
      ).difference(DateTime(now.year, now.month, now.day)).inDays;
      if (status != PaymentStatus.overdue && days > 7) continue;
      final overdue = status == PaymentStatus.overdue;
      final id = '${overdue ? 'overdue' : 'due'}-${invoice.id}';
      activeReminderIds.add(id);
      _add(
        ParentNotification(
          id: id,
          title: overdue ? 'Payment overdue' : 'Payment due soon',
          message:
              '${invoice.childName} · LKR ${invoice.amount.toStringAsFixed(2)} · Due ${invoice.dueDate.day}/${invoice.dueDate.month}/${invoice.dueDate.year}.',
          createdAt: DateTime(now.year, now.month, now.day),
          category: NotificationCategory.payments,
          kind: overdue
              ? NotificationKind.paymentOverdue
              : NotificationKind.paymentDue,
          invoiceId: invoice.id,
        ),
      );
    }
    _items.removeWhere(
      (n) => n.invoiceId != null && !activeReminderIds.contains(n.id),
    );
  }

  void _seed() {
    final today = DateTime(now.year, now.month, now.day);
    // Relative demo times ensure the sample inbox remains useful on any date.
    final samples = [
      (
        'Sanuli dropped at home',
        'Handed to Nadeesha (you)',
        NotificationKind.home,
        false,
      ),
      (
        'Sanuli picked up from school',
        'Visakha Vidyalaya gate 2 · on the bus',
        NotificationKind.pickup,
        true,
      ),
      (
        'Sanuli dropped at school',
        'Visakha Vidyalaya · confirmed by Ruwan',
        NotificationKind.school,
        false,
      ),
      (
        'Sanuli boarded the bus',
        'Home pickup · Lake Drive',
        NotificationKind.boarded,
        true,
      ),
      (
        'Bus is 3 minutes away',
        'Please have Sanuli ready at the gate.',
        NotificationKind.approaching,
        false,
      ),
    ];
    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      final candidate = now.subtract(Duration(minutes: i * 22 + 1));
      _add(
        ParentNotification(
          id: 'trip-$i',
          title: s.$1,
          message: s.$2,
          createdAt: candidate.isBefore(today) ? today : candidate,
          category: NotificationCategory.trips,
          kind: s.$3,
          read: i >= 2,
          requiresAcknowledgement: s.$4,
        ),
      );
    }
    _add(
      ParentNotification(
        id: 'yesterday',
        title: 'Afternoon trip completed',
        message: 'Sanuli arrived home safely.',
        createdAt: DateTime(today.year, today.month, today.day - 1, 14, 17),
        category: NotificationCategory.trips,
        kind: NotificationKind.home,
        read: true,
      ),
    );
    _add(
      ParentNotification(
        id: 'support-accepted',
        title: 'Request accepted',
        message: 'Ruwan accepted Sanuli. Your seat is reserved.',
        createdAt: DateTime(today.year, today.month, today.day - 3, 9),
        category: NotificationCategory.support,
        kind: NotificationKind.accepted,
        read: true,
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    payments.removeListener(_onPaymentChanged);
    super.dispose();
  }
}

final parentNotifications = NotificationController(
  payments: parentPayments,
  activeParent: () => demoAuth.email,
);
