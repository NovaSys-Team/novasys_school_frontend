import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/support_controller.dart';
import '../models/support.dart';
import '../widgets/payment_widgets.dart';
import '../widgets/support_widgets.dart';

class SupportPage extends StatefulWidget {
  const SupportPage({super.key});
  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  String query = '';
  SupportCategory? category;
  TicketStatus? status;
  static const icons = [
    Icons.credit_card,
    Icons.directions_bus_outlined,
    Icons.location_on_outlined,
    Icons.person_outline,
    Icons.warning_amber_rounded,
    Icons.chat_bubble_outline,
  ];
  @override
  Widget build(BuildContext context) => SupportScaffold(
    title: 'Help & support',
    header: true,
    bottom: SupportAction(
      label: 'Ask the assistant',
      icon: Icons.chat_bubble_outline,
      onPressed: () => context.push(AppRoutes.supportChat),
    ),
    body: ListenableBuilder(
      listenable: parentSupport,
      builder: (context, _) {
        final tickets = parentSupport.filtered(
          query: query,
          category: category,
          status: status,
        );
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Container(
                color: const Color(0xFF0B3B3A),
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Help & support',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          onChanged: (value) => setState(() => query = value),
                          decoration: InputDecoration(
                            hintText: 'Search e.g. change pickup point',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            filled: true,
                            fillColor: Theme.of(context).colorScheme.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) => Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final item in SupportCategory.values)
                                SizedBox(
                                  width: (constraints.maxWidth - 20) / 3,
                                  child: Material(
                                    color: category == item
                                        ? Theme.of(context)
                                              .colorScheme
                                              .primaryContainer
                                        : Theme.of(context).colorScheme.surface,
                                    borderRadius: BorderRadius.circular(18),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () => setState(
                                        () => category = category == item
                                            ? null
                                            : item,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                          horizontal: 5,
                                        ),
                                        child: Column(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primary
                                                    .withValues(alpha: .09),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Icon(
                                                icons[item.index],
                                                size: 20,
                                                color:
                                                    item ==
                                                        SupportCategory
                                                            .complaint
                                                    ? Colors.redAccent
                                                    : Theme.of(context)
                                                          .colorScheme
                                                          .primary,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                item.label,
                                                maxLines: 1,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'My tickets',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  context.push(AppRoutes.supportComplaint),
                              child: const Text('New complaint', maxLines: 1),
                            ),
                          ],
                        ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: const Text('All'),
                                  selected: status == null,
                                  onSelected: (_) =>
                                      setState(() => status = null),
                                ),
                              ),
                              for (final item in TicketStatus.values)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    label: Text(item.label),
                                    selected: status == item,
                                    onSelected: (_) => setState(
                                      () =>
                                          status = status == item ? null : item,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (category != null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: InputChip(
                              label: Text(category!.label),
                              onDeleted: () => setState(() => category = null),
                            ),
                          ),
                        const SizedBox(height: 10),
                        if (tickets.isEmpty)
                          parentSupport.loading
                              ? const SupportLoading('Loading your tickets…')
                              : const PaymentCard(
                                  child: Column(
                                    children: [
                                      Icon(Icons.inbox_outlined, size: 36),
                                      SizedBox(height: 8),
                                      Text('No tickets found'),
                                      Text(
                                        'Try another search or create a new request.',
                                      ),
                                    ],
                                  ),
                                ),
                        for (final ticket in tickets)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => context.push(
                                '${AppRoutes.support}/tickets/${ticket.id}',
                              ),
                              child: PaymentCard(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '#${ticket.id} · ${ticket.category.label}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        SupportStatus(ticket.status),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      ticket.subject,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Opened ${paymentDate(ticket.createdAt)} · ${ticket.updates.length > 1 ? 'Admin replied' : 'Awaiting review'}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              context.push(AppRoutes.supportService),
                          icon: const Icon(Icons.add),
                          label: const Text('New service request', maxLines: 1),
                        ),
                        Text(
                          parentSupport.error ??
                              'Your tickets and the admin replies to them come from the NovaSys support team.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
