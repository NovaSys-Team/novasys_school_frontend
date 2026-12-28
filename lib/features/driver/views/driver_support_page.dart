import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/driver_support_controller.dart';
import '../widgets/driver_widgets.dart';

class DriverSupportPage extends StatefulWidget {
  const DriverSupportPage({super.key});
  @override
  State<DriverSupportPage> createState() => _DriverSupportPageState();
}

class _DriverSupportPageState extends State<DriverSupportPage> {
  late final TextEditingController input;
  final scroll = ScrollController();
  int messageCount = 0;
  @override
  void initState() {
    super.initState();
    input = TextEditingController(text: driverSupport.draft);
    driverSupport.addListener(changed);
  }

  void changed() {
    if (messageCount == driverSupport.messages.length) return;
    messageCount = driverSupport.messages.length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // hasClients alone is not enough: the chat screen stays mounted under
      // the ticket screens, and a ticket load now notifies this listener while
      // this list is off screen and has never been laid out. Reading
      // maxScrollExtent then throws, so the dimensions are checked too.
      if (mounted && scroll.hasClients && scroll.position.hasContentDimensions) {
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    driverSupport.removeListener(changed);
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void send([String? question]) {
    final value = question ?? input.text;
    if (value.trim().isEmpty || driverSupport.replying) return;
    input.clear();
    driverSupport.send(value);
    setState(() {});
  }

  void demo(BuildContext context, bool microphone) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        microphone ? 'Microphone · demo mode' : 'Phone support · demo mode',
      ),
      content: Text(
        microphone
            ? 'Voice recording is not connected. No audio is recorded. Type an absence request or create a service request instead.'
            : 'Phone support is not connected. No call will be placed. Use the simulated admin queue or submit a support ticket.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Got it'),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: driverSupport,
    builder: (context, _) {
      final c = driverSupport;
      return DriverScaffold(
        title: c.waiting ? 'Waiting for admin' : 'Help & assistant',
        support: true,
        navigation: true,
        subtitle: c.waiting
            ? 'Demo queue · Position ${c.queuePosition}'
            : 'Instant answers · admin when needed',
        actions: [
          Builder(
            builder: (context) => Padding(
              padding: const EdgeInsets.only(right: 16),
              child: IconButton.filledTonal(
                tooltip: 'Phone support (demo)',
                style: IconButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => demo(context, false),
                icon: const Icon(Icons.phone_outlined, size: 21),
              ),
            ),
          ),
        ],
        body: Builder(
          builder: (context) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      controller: scroll,
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (var i = 0; i < c.messages.length; i++) ...[
                          Align(
                            alignment: c.messages[i].isDriver
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: .94,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: c.messages[i].isDriver
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(context).colorScheme.surface,
                                  borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(
                                      c.messages[i].isDriver ? 18 : 4,
                                    ),
                                    topRight: const Radius.circular(18),
                                    bottomLeft: const Radius.circular(18),
                                    bottomRight: const Radius.circular(18),
                                  ),
                                ),
                                child: Text(
                                  c.messages[i].text,
                                  style: TextStyle(
                                    color: c.messages[i].isDriver
                                        ? Theme.of(context)
                                              .colorScheme
                                              .onPrimary
                                        : Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (i == 0) ...[
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final q
                                    in DriverSupportController.quickQuestions)
                                  ActionChip(
                                    label: Text(q),
                                    onPressed: c.replying
                                        ? null
                                        : () => send(q),
                                    shape: const StadiumBorder(),
                                    side: BorderSide(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                      width: .7,
                                    ),
                                    backgroundColor: Theme.of(context)
                                        .colorScheme
                                        .surface,
                                    labelStyle: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ActionChip(
                                  label: const Text('Talk to admin'),
                                  onPressed: c.waiting || c.adminJoined
                                      ? null
                                      : c.joinQueue,
                                  shape: const StadiumBorder(),
                                  side: BorderSide(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    width: .7,
                                  ),
                                  backgroundColor: Theme.of(context)
                                      .colorScheme
                                      .surface,
                                  labelStyle: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            Wrap(
                              spacing: 8,
                              children: [
                                TextButton(
                                  onPressed: () =>
                                      context.push(AppRoutes.driverTickets),
                                  child: const Text('My tickets'),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'New support request',
                                  onSelected: (kind) => context.push(
                                    '${AppRoutes.driverSupportNew}?kind=$kind',
                                  ),
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'complaint',
                                      child: Text('New complaint'),
                                    ),
                                    PopupMenuItem(
                                      value: 'serviceRequest',
                                      child: Text('New service request'),
                                    ),
                                    PopupMenuItem(
                                      value: 'paymentIssue',
                                      child: Text('Payment issue'),
                                    ),
                                    PopupMenuItem(
                                      value: 'payoutIssue',
                                      child: Text('Payout issue'),
                                    ),
                                  ],
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      vertical: 14,
                                      horizontal: 8,
                                    ),
                                    child: Text('New request +'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                        if (c.replying)
                          const Row(
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(width: 12),
                              Expanded(child: Text('Assistant is typing…')),
                            ],
                          ),
                        if (c.waiting)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .tertiaryContainer,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              children: [
                                const Text(
                                  'You’re in the queue · an admin will join soon',
                                  textAlign: TextAlign.center,
                                ),
                                Text(
                                  'Position ${c.queuePosition} · simulated waiting',
                                ),
                                TextButton(
                                  onPressed: c.leaveQueue,
                                  child: const Text('Leave queue'),
                                ),
                              ],
                            ),
                          ),
                        if (c.messages.length > 1)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => context.push(
                                '${AppRoutes.driverSupportNew}?chat=true',
                              ),
                              icon: const Icon(
                                Icons.confirmation_number_outlined,
                              ),
                              label: const Text('Create ticket from chat'),
                            ),
                          ),
                        const SizedBox(height: 14),
                        const Text(
                          'Demo assistant • No live admin, voice recording or calls.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    color: Theme.of(context).colorScheme.surface,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: input,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.send,
                            onChanged: (value) {
                              c.draft = value;
                              setState(() {});
                            },
                            onSubmitted: (_) => send(),
                            decoration: InputDecoration(
                              hintText: 'Type a question…',
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (input.text.trim().isNotEmpty)
                          IconButton.filled(
                            tooltip: 'Send message',
                            onPressed: c.replying ? null : send,
                            icon: const Icon(Icons.send_outlined),
                          ),
                        IconButton.filled(
                          tooltip: 'Microphone (demo)',
                          onPressed: () => demo(context, true),
                          icon: const Icon(Icons.mic_none, size: 26),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
