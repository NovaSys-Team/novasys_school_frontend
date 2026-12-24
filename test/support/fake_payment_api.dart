import 'package:novasys_school_frontend/features/parent/controllers/payment_controller.dart';
import 'package:novasys_school_frontend/features/parent/services/payment_api.dart';

/// Puts a fresh controller, backed by a fresh [FakePaymentApi], in place of the
/// global one every parent payment screen reads, and waits for it to load.
///
/// [payDelay] is how long pay() takes to answer. A widget test that wants to
/// see the "Processing payment…" spinner needs one; a plain controller test
/// does not. Everything else answers at once, so a test never waits.
Future<FakePaymentApi> useFakePayments({
  DateTime? today,
  Duration payDelay = Duration.zero,
}) async {
  final api = FakePaymentApi(today: today)..payDelay = payDelay;
  parentPayments.api = api;
  parentPayments.clock = () => api.today;
  parentPayments.resetDemo();
  await parentPayments.reload();
  return api;
}

/// A stand-in for the backend in parent payment tests.
///
/// It answers like the real `/api/parent/payments/**` endpoints, including the
/// shape that matters most: ONE invoice per parent per month with one LINE per
/// child, and ONE due date for the whole invoice.
///
/// The seeded data is the figures the parent screens were built against:
/// Amaya Perera LKR 8,500 and Nethum Perera LKR 7,500, so LKR 16,000 a month,
/// with three months already paid.
class FakePaymentApi extends PaymentApi {
  FakePaymentApi({DateTime? today}) : today = today ?? DateTime(2026, 12, 5) {
    reset();
  }

  /// The day the fake "server" thinks it is. Tests hand the same one to the
  /// controller's clock.
  final DateTime today;

  /// How long pay() takes to answer. Only the checkout spinner needs this;
  /// every other call answers at once so tests never wait on a clock.
  Duration payDelay = Duration.zero;

  /// Invoices the parent has, newest month first.
  final storedInvoices = <InvoiceData>[];

  /// Confirmed payments, newest first, and their receipts by reference.
  final storedPayments = <PaymentRecord>[];
  final receipts = <String, Receipt>{};

  /// Every pay() call, in order.
  final payCalls = <({int invoiceId, String method, bool simulateFailure})>[];

  /// When set, every call fails with this.
  PaymentApiException? failure;

  /// The name the backend puts on a receipt.
  String parentName = 'Demo Parent';

  static const _children = [
    (id: 1, name: 'Amaya Perera', amount: 8500.0),
    (id: 2, name: 'Nethum Perera', amount: 7500.0),
  ];

  /// How many days from [today] the unpaid invoice falls due. Negative means it
  /// is already overdue, which is the seeded default.
  int dueInDays = -4;

  /// Builds the seeded months: one unpaid invoice for the current month and
  /// three paid ones before it.
  void reset() {
    storedInvoices.clear();
    storedPayments.clear();
    receipts.clear();
    payCalls.clear();

    final month = DateTime(today.year, today.month);
    storedInvoices.add(
      _invoice(
        id: 101,
        month: month,
        dueDate: today.add(Duration(days: dueInDays)),
        status: 'PENDING',
        amountPaid: 0,
      ),
    );

    for (var offset = 1; offset <= 3; offset++) {
      final past = DateTime(today.year, today.month - offset);
      final invoice = _invoice(
        id: 101 + offset,
        month: past,
        dueDate: DateTime(past.year, past.month, 10),
        status: 'PAID',
        amountPaid: _total,
      );
      storedInvoices.add(invoice);
      _recordPayment(
        invoice: invoice,
        reference: 'PAY-${past.year}${past.month.toString().padLeft(2, '0')}',
        paidAt: DateTime(past.year, past.month, 5, 9, 30),
        method: 'CARD',
      );
    }
  }

  static double get _total =>
      _children.fold(0.0, (sum, child) => sum + child.amount);

  InvoiceData _invoice({
    required int id,
    required DateTime month,
    required DateTime dueDate,
    required String status,
    required double amountPaid,
  }) => InvoiceData(
    id: id,
    invoiceNo:
        'INV-${month.year}-${month.month.toString().padLeft(2, '0')}-'
        '${id.toString().padLeft(4, '0')}',
    billingMonth: DateTime(month.year, month.month),
    totalAmount: _total,
    amountPaid: amountPaid,
    dueDate: DateTime(dueDate.year, dueDate.month, dueDate.day),
    status: status,
    lines: [
      for (final child in _children)
        InvoiceLineData(
          studentId: child.id,
          studentName: child.name,
          driverName: 'Ruwan Jayasinghe',
          tripOption: 'BOTH_TRIPS',
          distanceKm: 6.4,
          ratePerKm: 1200,
          amount: child.amount,
        ),
    ],
  );

  void _recordPayment({
    required InvoiceData invoice,
    required String reference,
    required DateTime paidAt,
    required String method,
  }) {
    storedPayments.add(
      PaymentRecord(
        reference: reference,
        receiptNumber: 'R-$reference',
        status: 'CONFIRMED',
        method: method,
        amount: invoice.totalAmount,
        paidAt: paidAt,
        failureReason: null,
        simulated: true,
      ),
    );
    receipts[reference] = Receipt(
      receiptNumber: 'R-$reference',
      reference: reference,
      paidAt: paidAt,
      method: method,
      amount: invoice.totalAmount,
      parentName: parentName,
      invoice: invoice,
    );
  }

  Future<void> _answer({Duration wait = Duration.zero}) async {
    if (wait > Duration.zero) await Future<void>.delayed(wait);
    if (failure case final error?) throw error;
  }

  @override
  Future<PaymentSummary> summary() async {
    await _answer();
    final unpaid = storedInvoices
        .where((invoice) => invoice.status.toUpperCase() != 'PAID')
        .toList();
    // Oldest unpaid first, like the backend: the next one to pay.
    unpaid.sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    final current = unpaid.isEmpty ? null : unpaid.first;
    return PaymentSummary(
      outstanding: unpaid.fold(
        0.0,
        (sum, invoice) => sum + invoice.totalAmount - invoice.amountPaid,
      ),
      currentInvoice: current,
      nearestDueDate: current?.dueDate,
    );
  }

  @override
  Future<List<InvoiceData>> invoices() async {
    await _answer();
    return List.of(storedInvoices);
  }

  @override
  Future<List<PaymentRecord>> history() async {
    await _answer();
    return List.of(storedPayments);
  }

  @override
  Future<PaymentRecord> pay(
    int invoiceId,
    String method, {
    bool simulateFailure = false,
  }) async {
    await _answer(wait: payDelay);
    payCalls.add((
      invoiceId: invoiceId,
      method: method,
      simulateFailure: simulateFailure,
    ));

    final index = storedInvoices.indexWhere(
      (invoice) => invoice.id == invoiceId,
    );
    if (index < 0) {
      throw PaymentApiException('Invoice not found.', statusCode: 404);
    }
    final invoice = storedInvoices[index];
    if (invoice.status.toUpperCase() == 'PAID') {
      throw PaymentApiException(
        'This invoice is already paid.',
        statusCode: 409,
      );
    }

    final reference = 'PAY-${invoice.invoiceNo}-${payCalls.length}';

    if (simulateFailure) {
      // Like the backend: the invoice is left exactly as it was, so the
      // balance stands and the parent can try again.
      return PaymentRecord(
        reference: reference,
        receiptNumber: 'R-$reference',
        status: 'FAILED',
        method: method,
        amount: invoice.totalAmount,
        paidAt: null,
        failureReason: 'Simulated failure requested by the app.',
        simulated: true,
      );
    }

    final paid = _invoice(
      id: invoice.id,
      month: invoice.billingMonth!,
      dueDate: invoice.dueDate!,
      status: 'PAID',
      amountPaid: invoice.totalAmount,
    );
    storedInvoices[index] = paid;
    _recordPayment(
      invoice: paid,
      reference: reference,
      paidAt: today,
      method: method,
    );
    // Newest first.
    final record = storedPayments.removeLast();
    storedPayments.insert(0, record);
    return record;
  }

  @override
  Future<Receipt> receipt(String reference) async {
    await _answer();
    if (receipts[reference] case final found?) return found;
    throw PaymentApiException('Receipt not found.', statusCode: 404);
  }
}
