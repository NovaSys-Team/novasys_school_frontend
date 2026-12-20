import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../parent/widgets/payment_widgets.dart';
import '../../parent/widgets/support_widgets.dart' show SupportStatus;
import '../controllers/driver_support_controller.dart';
import '../models/driver_support.dart';
import '../widgets/driver_widgets.dart';

class DriverTicketFormPage extends StatefulWidget {
  const DriverTicketFormPage({
    super.key,
    this.kind = DriverTicketKind.complaint,
    this.reference,
    this.fromChat = false,
  });
  final DriverTicketKind kind;
  final String? reference;
  final bool fromChat;
  @override
  State<DriverTicketFormPage> createState() => _DriverTicketFormPageState();
}

class _DriverTicketFormPageState extends State<DriverTicketFormPage> {
  final form = GlobalKey<FormState>();
  final subject = TextEditingController();
  final details = TextEditingController();
  late final TextEditingController reference;
  late DriverTicketKind kind;
  DriverHelpTopic? topic;
  String? attachment;
  @override
  void initState() {
    super.initState();
    kind = widget.kind;
    reference = TextEditingController(text: widget.reference);
    if (kind == DriverTicketKind.paymentIssue) topic = DriverHelpTopic.payments;
    if (kind == DriverTicketKind.payoutIssue) topic = DriverHelpTopic.payouts;
    if (widget.reference != null) {
      subject.text = '${kindLabel(kind)} · ${widget.reference}';
    }
    if (widget.fromChat) {
      subject.text = 'Assistant follow-up';
      details.text = driverSupport.transcript;
      topic = DriverHelpTopic.other;
    }
  }

  @override
  void dispose() {
    subject.dispose();
    details.dispose();
    reference.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final ticket = await driverSupport.submit(
      kind: kind,
      topic: topic!,
      subject: subject.text,
      description: details.text,
      reference: reference.text,
      attachment: attachment,
    );
    if (!mounted || ticket == null) return;
    context.replace('${AppRoutes.driverTickets}/${ticket.id}?submitted=true');
  }

  @override
  Widget build(BuildContext context) => DriverScaffold(
    title: 'New support request',
    body: ListenableBuilder(
      listenable: driverSupport,
      builder: (context, _) => AbsorbPointer(
        absorbing: driverSupport.submitting,
        child: Form(
          key: form,
          child: PaymentBody(
            children: [
              const Text(
                'Tell us how we can help',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const Text(
                'Fields marked * are required. This is a local demo submission.',
              ),
              DropdownButtonFormField<DriverTicketKind>(
                initialValue: kind,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Request type *'),
                items: [
                  for (final k in DriverTicketKind.values)
                    DropdownMenuItem(value: k, child: Text(kindLabel(k))),
                ],
                onChanged: (v) => setState(() {
                  kind = v!;
                  if (kind == DriverTicketKind.paymentIssue) {
                    topic = DriverHelpTopic.payments;
                  }
                  if (kind == DriverTicketKind.payoutIssue) {
                    topic = DriverHelpTopic.payouts;
                  }
                }),
              ),
              DropdownButtonFormField<DriverHelpTopic>(
                key: ValueKey(topic),
                initialValue: topic,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Topic *'),
                items: [
                  for (final t in DriverHelpTopic.values)
                    DropdownMenuItem(value: t, child: Text(topicLabel(t))),
                ],
                onChanged: (v) => setState(() => topic = v),
                validator: (v) => v == null ? 'Select a topic.' : null,
              ),
              TextFormField(
                controller: subject,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Subject *'),
                validator: DriverSupportController.validate,
                textInputAction: TextInputAction.next,
              ),
              TextFormField(
                controller: reference,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Payment / payout / vehicle reference (optional)',
                ),
                textInputAction: TextInputAction.next,
              ),
              TextFormField(
                controller: details,
                minLines: 4,
                maxLines: 10,
                maxLength: widget.fromChat ? null : 2000,
                decoration: const InputDecoration(
                  labelText: 'Details and reason *',
                  hintText: 'Include dates and the change or help you need.',
                ),
                validator: (v) => DriverSupportController.validate(v, 10),
              ),
              PaymentCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Optional attachment'),
                    const Text(
                      'Use a sample document in this demo.',
                      style: TextStyle(fontSize: 12),
                    ),
                    if (attachment == null)
                      TextButton.icon(
                        onPressed: () => setState(
                          () => attachment = 'support-document-demo.pdf',
                        ),
                        icon: const Icon(Icons.attach_file),
                        label: const Text('Attach sample document'),
                      )
                    else
                      InputChip(
                        label: Text(attachment!),
                        onDeleted: () => setState(() => attachment = null),
                      ),
                  ],
                ),
              ),
              if (driverSupport.submitting)
                const Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Submitting ticket',
                  ),
                ),
              FilledButton(
                onPressed: driverSupport.submitting ? null : submit,
                child: Text(
                  driverSupport.submitting ? 'Submitting…' : 'Submit request',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class DriverTicketsPage extends StatefulWidget {
  const DriverTicketsPage({super.key});
  @override
  State<DriverTicketsPage> createState() => _DriverTicketsPageState();
}

class _DriverTicketsPageState extends State<DriverTicketsPage> {
  String query = '';
  TicketStatus? status;
  @override
  Widget build(BuildContext context) => DriverScaffold(
    title: 'My support tickets',
    body: ListenableBuilder(
      listenable: driverSupport,
      builder: (context, _) {
        final tickets = driverSupport.filtered(query, status);
        return PaymentBody(
          children: [
            TextField(
              onChanged: (v) => setState(() => query = v),
              decoration: const InputDecoration(
                hintText: 'Search tickets',
                prefixIcon: Icon(Icons.search),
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
                  for (final s in TicketStatus.values)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        label: Text(s.label),
                        selected: status == s,
                        onSelected: (_) =>
                            setState(() => status = status == s ? null : s),
                      ),
                    ),
                ],
              ),
            ),
            if (tickets.isEmpty)
              const PaymentCard(
                child: Column(
                  children: [
                    Icon(Icons.inbox_outlined, size: 36),
                    Text('No tickets found.'),
                    Text('Try another filter or submit a request.'),
                  ],
                ),
              ),
            for (final t in tickets)
              InkWell(
                onTap: () => context.push('${AppRoutes.driverTickets}/${t.id}'),
                borderRadius: BorderRadius.circular(18),
                child: PaymentCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '#${t.id} · ${kindLabel(t.kind)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          SupportStatus(t.status),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t.subject,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${paymentDate(t.createdAt)} · ${t.updates.length > 1 ? 'Admin replied' : 'Awaiting review'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            FilledButton.icon(
              onPressed: () => context.push(AppRoutes.driverSupportNew),
              icon: const Icon(Icons.add),
              label: const Text('New support request'),
            ),
          ],
        );
      },
    ),
  );
}

class DriverTicketPage extends StatelessWidget {
  const DriverTicketPage({super.key, required this.id, this.submitted = false});
  final String id;
  final bool submitted;
  @override
  Widget build(BuildContext context) => DriverScaffold(
    title: 'Ticket details',
    body: ListenableBuilder(
      listenable: driverSupport,
      builder: (context, _) {
        final t = driverSupport.ticket(id);
        if (t == null) {
          return PaymentBody(
            children: [
              const Text('Ticket not found in this Driver session.'),
              TextButton(
                onPressed: () => context.go(AppRoutes.driverTickets),
                child: const Text('My tickets'),
              ),
            ],
          );
        }
        final closed = [
          TicketStatus.resolved,
          TicketStatus.approved,
          TicketStatus.rejected,
        ].contains(t.status);
        return PaymentBody(
          children: [
            if (submitted)
              PaymentCard(
                tinted: true,
                child: Column(
                  children: [
                    const Icon(Icons.check_circle_outline, size: 40),
                    const Text(
                      'Request submitted',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text('Your ticket ID is #${t.id}.'),
                  ],
                ),
              ),
            PaymentCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('#${t.id}')),
                      SupportStatus(t.status),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    t.subject,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  PaymentDetail('Type', kindLabel(t.kind)),
                  PaymentDetail('Topic', topicLabel(t.topic)),
                  PaymentDetail('Submitted', paymentDate(t.createdAt)),
                  if (t.reference?.isNotEmpty ?? false)
                    PaymentDetail('Reference', t.reference!),
                  const Divider(),
                  Text(t.description),
                  if (t.attachment != null) ...[
                    const Divider(),
                    Text('Sample attachment: ${t.attachment}'),
                  ],
                ],
              ),
            ),
            const Text(
              'Status tracking & admin replies',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            for (final update in t.updates)
              PaymentCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SupportStatus(update.status),
                        Text(
                          paymentDate(update.at),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(update.text),
                  ],
                ),
              ),
            if (!closed)
              PaymentCard(
                tinted: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Simulated admin controls',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const Text(
                      'Local demo only. These actions do not alter payments or live service records.',
                    ),
                    Wrap(
                      spacing: 10,
                      children: [
                        if (t.status == TicketStatus.pending)
                          OutlinedButton(
                            onPressed: () => driverSupport.simulateReply(
                              id,
                              TicketStatus.inProgress,
                            ),
                            child: const Text('Simulate reply'),
                          ),
                        for (final next
                            in t.kind == DriverTicketKind.serviceRequest
                                ? [TicketStatus.approved, TicketStatus.rejected]
                                : [TicketStatus.resolved])
                          OutlinedButton(
                            onPressed: () =>
                                driverSupport.simulateReply(id, next),
                            child: Text('Simulate ${next.label.toLowerCase()}'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            TextButton(
              onPressed: () => context.go(AppRoutes.driverTickets),
              child: const Text('Back to My tickets'),
            ),
          ],
        );
      },
    ),
  );
}
