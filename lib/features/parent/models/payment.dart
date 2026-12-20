enum PaymentStatus { paid, unpaid, overdue }

enum PaymentMethod {
  card('Debit / credit card'),
  bank('Online banking'),
  wallet('Mobile wallet');

  const PaymentMethod(this.label);
  final String label;
}

class PaymentInvoice {
  const PaymentInvoice({
    required this.id,
    required this.childName,
    required this.billingMonth,
    required this.dueDate,
    required this.amount,
    this.paid = false,
  });

  final String id;
  final String childName;
  final DateTime billingMonth;
  final DateTime dueDate;

  /// Whole LKR for the demo's monthly transport fees.
  final int amount;
  final bool paid;

  PaymentStatus statusAt(DateTime now) => paid
      ? PaymentStatus.paid
      : now.isAfter(
          DateTime(
            dueDate.year,
            dueDate.month,
            dueDate.day + 1,
          ).subtract(const Duration(microseconds: 1)),
        )
      ? PaymentStatus.overdue
      : PaymentStatus.unpaid;

  PaymentInvoice markPaid() => PaymentInvoice(
    id: id,
    childName: childName,
    billingMonth: billingMonth,
    dueDate: dueDate,
    amount: amount,
    paid: true,
  );
}

class PaymentTransaction {
  PaymentTransaction({
    required this.reference,
    required this.paidAt,
    required this.method,
    required this.parentName,
    required List<PaymentInvoice> invoices,
  }) : invoices = List.unmodifiable(invoices);

  final String reference;
  final DateTime paidAt;
  final PaymentMethod method;
  final String parentName;
  final List<PaymentInvoice> invoices;
  String get receiptNumber => 'R-$reference';
  int get amount =>
      invoices.fold(0, (total, invoice) => total + invoice.amount);
}
