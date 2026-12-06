import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../parent/widgets/payment_widgets.dart';
import '../controllers/driver_payment_controller.dart';
import '../models/driver_payment.dart';
import '../widgets/driver_widgets.dart';

class DriverPaymentsPage extends StatefulWidget {
  const DriverPaymentsPage({super.key});
  @override
  State<DriverPaymentsPage> createState() => _DriverPaymentsPageState();
}

class _DriverPaymentsPageState extends State<DriverPaymentsPage> {
  bool payouts = false, filters = false;
  String query = '';
  String? expanded = 'DP-202610-1';
  StudentPaymentStatus? status;
  final search = TextEditingController();
  final scroll = ScrollController(keepScrollOffset: false);
  @override
  void dispose() {
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> pickMonth(BuildContext themedContext) async {
    var month = driverPayments.month.month;
    var year = driverPayments.month.year;
    final result = await showDialog<DateTime>(
      context: themedContext,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Select month'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: month,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Month'),
                items: [
                  for (var m = 1; m <= 12; m++)
                    DropdownMenuItem(
                      value: m,
                      child: Text(paymentMonths[m - 1]),
                    ),
                ],
                onChanged: (v) => update(() => month = v!),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: year,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Year'),
                items: [
                  for (var y = 2025; y <= 2027; y++)
                    DropdownMenuItem(value: y, child: Text('$y')),
                ],
                onChanged: (v) => update(() => year = v!),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, DateTime(year, month)),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) await driverPayments.selectMonth(result);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: driverPayments,
    builder: (context, _) {
      final c = driverPayments;
      return DriverScaffold(
        title: 'Payments',
        navigation: true,
        actions: [
          Builder(
            builder: (context) => Padding(
              padding: const EdgeInsets.only(right: 16),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => pickMonth(context),
                child: Text(
                  paymentMonth(c.month),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
        body: Builder(
          builder: (context) => _PaymentsBody(
            controller: scroll,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: .04),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    for (final isPayout in [false, true])
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            setState(() => payouts = isPayout);
                            if (scroll.hasClients) scroll.jumpTo(0);
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: payouts == isPayout
                                  ? Theme.of(context).colorScheme.surface
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  isPayout
                                      ? 'My payouts'
                                      : 'Students (${c.students.length})',
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (!payouts)
                      IconButton(
                        tooltip: 'Search & filter',
                        visualDensity: VisualDensity.compact,
                        iconSize: 18,
                        onPressed: () => setState(() => filters = !filters),
                        icon: const Icon(Icons.search),
                      ),
                  ],
                ),
              ),
              if (c.loading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Loading month',
                    ),
                  ),
                )
              else if (payouts) ...[
                if (c.currentPayout case final p?)
                  _PayoutSummary(payout: p)
                else
                  const PaymentCard(
                    child: Text(
                      'No payout for this month. Try June–November 2026.',
                    ),
                  ),
                PaymentCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.account_balance_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.bank.masked,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Text(
                              'Paid on the 5th of every month',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push(AppRoutes.driverBank),
                        child: const Text('Change'),
                      ),
                    ],
                  ),
                ),
                const Text(
                  'Past payouts',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                if (c.history.isEmpty)
                  const PaymentCard(child: Text('No earlier payouts.'))
                else
                  PaymentCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(
                      children: [
                        for (var i = 0; i < c.history.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          InkWell(
                            onTap: () => context.push(
                              '${AppRoutes.driverPayments}/payouts/${c.history[i].id}',
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          paymentMonth(c.history[i].month),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          '${c.history[i].status == DriverPayoutStatus.paid ? 'Received' : 'Attempted'} ${paymentDate(c.history[i].date)} · BOC ••${c.history[i].bank.lastFour}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        driverNumber(c.history[i].net),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      DriverStatus.payout(c.history[i].status),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ] else ...[
                Row(
                  children: [
                    for (final s in StudentPaymentStatus.values) ...[
                      if (s.index > 0) const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() {
                            status = status == s ? null : s;
                            filters = true;
                          }),
                          child: PaymentCard(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${c.count(s)}',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: s == StudentPaymentStatus.paid
                                        ? const Color(0xFF128342)
                                        : s == StudentPaymentStatus.due
                                        ? const Color(0xFF996200)
                                        : const Color(0xFFD32942),
                                  ),
                                ),
                                FittedBox(
                                  child: Text(
                                    s.name[0].toUpperCase() +
                                        s.name.substring(1),
                                    maxLines: 1,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (filters) ...[
                  TextField(
                    controller: search,
                    onChanged: (v) => setState(() => query = v),
                    decoration: InputDecoration(
                      hintText: 'Search student or parent',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          search.clear();
                          setState(() => query = '');
                        },
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('All'),
                          selected: status == null,
                          onSelected: (_) => setState(() => status = null),
                        ),
                        for (final s in StudentPaymentStatus.values)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: ChoiceChip(
                              label: Text(s.name),
                              selected: status == s,
                              onSelected: (_) => setState(
                                () => status = status == s ? null : s,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (c.filtered(query, status).isEmpty)
                  PaymentCard(
                    child: Column(
                      children: [
                        const Icon(Icons.search_off, size: 32),
                        const Text('No student payments found.'),
                        Text(
                          c.students.isEmpty
                              ? 'Student details are available for June-November 2026 in this demo.'
                              : 'Try another search or payment status.',
                        ),
                        if (c.students.isNotEmpty)
                          TextButton(
                            onPressed: () {
                              search.clear();
                              setState(() {
                                query = '';
                                status = null;
                              });
                            },
                            child: const Text('Clear filters'),
                          ),
                      ],
                    ),
                  )
                else
                  PaymentCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(
                      children: [
                        for (final student in c.filtered(query, status))
                          _StudentRow(
                            student: student,
                            expanded: expanded == student.id,
                            onTap: () => setState(
                              () => expanded = expanded == student.id
                                  ? null
                                  : student.id,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
              const Text(
                'Demo records • No real payments or bank transfers.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({
    required this.student,
    required this.expanded,
    required this.onTap,
  });
  final DriverStudentPayment student;
  final bool expanded;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = student;
    final c = driverPayments;
    final label = switch (s.status) {
      StudentPaymentStatus.paid => 'Paid',
      StudentPaymentStatus.due =>
        'Due ${s.dueDate.day} ${paymentMonths[s.dueDate.month - 1].substring(0, 3)}',
      StudentPaymentStatus.overdue =>
        'Overdue ${DriverPaymentController.demoDate.difference(s.dueDate).inDays} days',
    };
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor:
                      Theme.of(context).brightness == Brightness.dark
                      ? Theme.of(context).colorScheme.primaryContainer
                      : const [
                          Color(0xFFE6E1F5),
                          Color(0xFFFFF4DD),
                          Color(0xFFFFD1C2),
                          Color(0xFFCCE8E6),
                        ][(int.parse(s.id.split('-').last) - 1) % 4],
                  child: Text(s.student[0]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.student,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        driverMoney(s.amount),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: DriverStatus(
                        label,
                        good: s.status == StudentPaymentStatus.paid,
                        bad: s.status == StudentPaymentStatus.overdue,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (expanded) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _StudentDetail('Parent', s.parent),
                _StudentDetail(
                  'Distance · trips',
                  '${s.distance.toStringAsFixed(1)} km · ${s.trip}',
                ),
                _StudentDetail(
                  s.status == StudentPaymentStatus.overdue
                      ? 'Was due'
                      : 'Due date',
                  '${s.dueDate.day} ${paymentMonths[s.dueDate.month - 1].substring(0, 3)}${c.reminded(s.id) ? ' · reminder sent' : ''}',
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 4,
                  children: [
                    if (s.status != StudentPaymentStatus.paid)
                      TextButton.icon(
                        style: _compactAction(context),
                        onPressed: c.sending(s.id) || c.reminded(s.id)
                            ? null
                            : () async {
                                final sent = await c.remind(s.id);
                                if (context.mounted && sent) {
                                  driverNotice(
                                    context,
                                    'Demo reminder sent for ${s.student}. No message was sent externally.',
                                  );
                                }
                              },
                        icon: c.sending(s.id)
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.notifications_outlined,
                                size: 18,
                              ),
                        label: Text(
                          c.reminded(s.id) ? 'Reminder sent' : 'Send reminder',
                        ),
                      ),
                    TextButton(
                      style: _compactAction(context),
                      onPressed: () => context.push(
                        Uri(
                          path: AppRoutes.driverSupportNew,
                          queryParameters: {
                            'kind': 'paymentIssue',
                            'reference': s.id,
                          },
                        ).toString(),
                      ),
                      child: const Text('Report issue'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        const Divider(height: 1),
      ],
    );
  }
}

class _PayoutSummary extends StatelessWidget {
  const _PayoutSummary({required this.payout});
  final DriverPayout payout;
  @override
  Widget build(BuildContext context) {
    final p = payout;
    return InkWell(
      onTap: () => context.push('${AppRoutes.driverPayments}/payouts/${p.id}'),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF0B3B3A),
          borderRadius: BorderRadius.circular(22),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(
            color: Color(0xFFD6ECE8),
            fontSize: 13,
            height: 1.3,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${p.status == DriverPayoutStatus.scheduled ? 'Next payout' : 'Payout'} · ${p.date.day} ${paymentMonths[p.date.month - 1].substring(0, 3)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      p.status.name.toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  driverMoney(p.net),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Divider(color: Color(0xFF315957)),
              for (final row in [
                ('Paid by parents (${p.paidCount})', driverNumber(p.earnings)),
                ('NovaSys fee 5%', '− ${driverNumber(p.fee)}'),
                (
                  'Still unpaid (${p.unpaidCount}) · paid later',
                  driverNumber(p.unpaid),
                ),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(child: Text(row.$1)),
                      Text(
                        row.$2,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

ButtonStyle _compactAction(BuildContext context) => TextButton.styleFrom(
  minimumSize: const Size(0, 32),
  padding: const EdgeInsets.symmetric(horizontal: 6),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  textStyle: Theme.of(context).textTheme.bodySmall
      ?.copyWith(fontSize: 11, fontWeight: FontWeight.w600),
);

/// Owns its scroll position instead of inheriting another route's offset.
class _PaymentsBody extends StatelessWidget {
  const _PaymentsBody({required this.controller, required this.children});
  final ScrollController controller;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: controller,
    primary: false,
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final child in children)
              Padding(padding: const EdgeInsets.only(bottom: 14), child: child),
          ],
        ),
      ),
    ),
  );
}

class _StudentDetail extends StatelessWidget {
  const _StudentDetail(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
