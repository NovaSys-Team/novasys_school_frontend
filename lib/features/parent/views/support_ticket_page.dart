import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/support_controller.dart';
import '../models/support.dart';
import '../widgets/payment_widgets.dart';
import '../widgets/support_widgets.dart';

class SupportFormPage extends StatefulWidget {
  const SupportFormPage({
    super.key,
    this.service = false,
    this.fromChat = false,
  });
  final bool service, fromChat;
  @override
  State<SupportFormPage> createState() => _SupportFormPageState();
}

class _SupportFormPageState extends State<SupportFormPage> {
  final form = GlobalKey<FormState>();
  final subject = TextEditingController();
  final details = TextEditingController();
  final reason = TextEditingController();
  String? child, attachment;
  SupportCategory? category;
  ServiceType type = ServiceType.pickup;
  @override
  void initState() {
    super.initState();
    if (widget.fromChat) {
      subject.text = 'Assistant follow-up';
      details.text = parentSupport.transcript;
      category = SupportCategory.other;
    }
  }

  @override
  void dispose() {
    subject.dispose();
    details.dispose();
    reason.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final ticket = await parentSupport.submit(
      child: child!,
      category: widget.service
          ? (type == ServiceType.driver
                ? SupportCategory.driver
                : SupportCategory.pickup)
          : category!,
      subject: widget.service ? type.label : subject.text,
      description: details.text,
      serviceType: widget.service ? type : null,
      reason: widget.service ? reason.text : null,
      attachment: attachment,
    );
    if (widget.fromChat && ticket != null) {
      parentSupport.linkConversation(ticket.id);
    }
    if (!mounted || ticket == null) return;
    context.replace('${AppRoutes.support}/tickets/${ticket.id}?submitted=true');
  }

  @override
  Widget build(BuildContext context) => SupportScaffold(
    title: widget.service ? 'New service request' : 'New complaint',
    body: ListenableBuilder(
      listenable: parentSupport,
      builder: (context, _) => AbsorbPointer(
        absorbing: parentSupport.submitting,
        child: Form(
          key: form,
          child: PaymentBody(
            children: [
              const SizedBox(height: 6),
              Text(
                widget.service
                    ? 'Request a transport change'
                    : 'Tell us what happened',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                widget.service
                    ? 'Changes take effect only after admin approval.'
                    : 'Our support team will review your concern. Required fields are marked *.',
              ),
              DropdownButtonFormField<String>(
                initialValue: child,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Child *'),
                items: [
                  for (final name in SupportController.children)
                    DropdownMenuItem(value: name, child: Text(name)),
                ],
                onChanged: (value) => setState(() => child = value),
                validator: (value) => value == null ? 'Select a child.' : null,
              ),
              if (widget.service)
                DropdownButtonFormField<ServiceType>(
                  initialValue: type,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Request type *',
                  ),
                  items: [
                    for (final item in ServiceType.values)
                      DropdownMenuItem(value: item, child: Text(item.label)),
                  ],
                  onChanged: (value) => setState(() => type = value!),
                )
              else ...[
                DropdownButtonFormField<SupportCategory>(
                  initialValue: category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Category *'),
                  items: [
                    for (final item in SupportCategory.values)
                      DropdownMenuItem(value: item, child: Text(item.label)),
                  ],
                  onChanged: (value) => setState(() => category = value),
                  validator: (value) =>
                      value == null ? 'Select a category.' : null,
                ),
                TextFormField(
                  controller: subject,
                  maxLength: 120,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Subject *'),
                  validator: (v) =>
                      SupportController.requiredField(v, minimum: 3),
                ),
              ],
              TextFormField(
                controller: details,
                minLines: 4,
                maxLines: 10,
                maxLength: widget.fromChat ? null : 2000,
                decoration: InputDecoration(
                  labelText: widget.service
                      ? 'Request details *'
                      : 'Description *',
                  hintText: widget.service
                      ? switch (type) {
                          ServiceType.pickup => 'Current and new pickup/drop-off location, and effective date',
                          ServiceType.time => 'Current and requested pickup time, and effective date',
                          ServiceType.driver => 'Current driver and preferred change, and effective date',
                        }
                      : 'Include the trip date and details of your concern.',
                ),
                validator: (v) =>
                    SupportController.requiredField(v, minimum: 10),
              ),
              if (widget.service)
                TextFormField(
                  controller: reason,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: const InputDecoration(labelText: 'Reason *'),
                  validator: (v) =>
                      SupportController.requiredField(v, minimum: 5),
                ),
              if (!widget.service)
                PaymentCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Attachment (optional)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const Text(
                        'Use a sample attachment for this mock submission.',
                        style: TextStyle(fontSize: 12),
                      ),
                      if (attachment == null)
                        TextButton.icon(
                          onPressed: () => setState(
                            () => attachment = 'trip-photo-demo.jpg',
                          ),
                          icon: const Icon(Icons.attach_file),
                          label: const Text('Attach demo photo'),
                        )
                      else
                        InputChip(
                          label: Text(attachment!),
                          onDeleted: () => setState(() => attachment = null),
                        ),
                    ],
                  ),
                ),
              if (parentSupport.submitting)
                const Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Submitting request',
                  ),
                ),
              SupportAction(
                label: parentSupport.submitting
                    ? 'Submitting…'
                    : 'Submit ${widget.service ? 'request' : 'complaint'}',
                icon: Icons.send_outlined,
                onPressed: parentSupport.submitting ? null : submit,
              ),
              const Text(
                'Mock submission only. No information is sent to an admin.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class SupportTicketPage extends StatelessWidget {
  const SupportTicketPage({
    super.key,
    required this.id,
    this.submitted = false,
  });
  final String id;
  final bool submitted;
  @override
  Widget build(BuildContext context) => SupportScaffold(
    title: 'Ticket details',
    body: ListenableBuilder(
      listenable: parentSupport,
      builder: (context, _) {
        final ticket = parentSupport.ticket(id);
        if (ticket == null) {
          return PaymentBody(
            children: [
              const Text('Ticket not found in this demo session.'),
              TextButton(
                onPressed: () => context.go(AppRoutes.support),
                child: const Text('Back to support'),
              ),
            ],
          );
        }
        final closed = [
          TicketStatus.approved,
          TicketStatus.rejected,
          TicketStatus.resolved,
        ].contains(ticket.status);
        return PaymentBody(
          children: [
            if (submitted)
              PaymentCard(
                tinted: true,
                child: Column(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      color: Theme.of(context).colorScheme.primary,
                      size: 40,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Submitted successfully',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Your ticket ID is #${ticket.id}. Track updates below.',
                    ),
                  ],
                ),
              ),
            PaymentCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '#${ticket.id}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      SupportStatus(ticket.status),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    ticket.subject,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  PaymentDetail('Child', ticket.child),
                  PaymentDetail('Category', ticket.category.label),
                  PaymentDetail('Submitted', paymentDate(ticket.createdAt)),
                  if (ticket.serviceType != null)
                    PaymentDetail('Request', ticket.serviceType!.label),
                  const Divider(),
                  Text(ticket.description),
                  if (ticket.reason != null) ...[
                    const SizedBox(height: 12),
                    Text('Reason: ${ticket.reason}'),
                  ],
                  if (ticket.attachment != null) ...[
                    const Divider(),
                    Row(
                      children: [
                        const Icon(Icons.attach_file),
                        Expanded(
                          child: Text(
                            '${ticket.attachment} (sample attachment)',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Text(
              'Status & admin replies',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            for (final update in ticket.updates)
              PaymentCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SupportStatus(update.status),
                        const SizedBox(width: 12),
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
                      'Demo controls',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const Text(
                      'Preview a simulated admin decision. No live admin is connected.',
                    ),
                    const SizedBox(height: 10),
                    if (ticket.serviceType != null)
                      Wrap(
                        spacing: 12,
                        children: [
                          OutlinedButton(
                            onPressed: () => parentSupport.simulateReply(
                              id,
                              TicketStatus.approved,
                            ),
                            child: const Text('Simulate approval'),
                          ),
                          OutlinedButton(
                            onPressed: () => parentSupport.simulateReply(
                              id,
                              TicketStatus.rejected,
                            ),
                            child: const Text('Simulate rejection'),
                          ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 12,
                        children: [
                          if (ticket.status == TicketStatus.pending)
                            OutlinedButton(
                              onPressed: () => parentSupport.simulateReply(
                                id,
                                TicketStatus.inProgress,
                              ),
                              child: const Text('Simulate admin reply'),
                            ),
                          OutlinedButton(
                            onPressed: () => parentSupport.simulateReply(
                              id,
                              TicketStatus.resolved,
                            ),
                            child: const Text('Simulate resolution'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            TextButton(
              onPressed: () => context.go(AppRoutes.support),
              child: const Text('Back to My tickets'),
            ),
          ],
        );
      },
    ),
  );
}
