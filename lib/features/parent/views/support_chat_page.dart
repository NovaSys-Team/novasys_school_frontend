import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/support_controller.dart';
import '../widgets/support_widgets.dart';

class SupportChatPage extends StatefulWidget {
  const SupportChatPage({super.key});
  @override
  State<SupportChatPage> createState() => _SupportChatPageState();
}

class _SupportChatPageState extends State<SupportChatPage> {
  late final TextEditingController input;
  final scroll = ScrollController();
  int previousCount = 0;
  @override
  void initState() {
    super.initState();
    input = TextEditingController(text: parentSupport.draft);
    parentSupport.addListener(changed);
  }

  void changed() {
    if (previousCount != parentSupport.messages.length) {
      previousCount = parentSupport.messages.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // hasClients alone is not enough: the chat screen stays mounted under
        // the ticket screens, and a ticket load now notifies this listener while
        // this list is off screen and has never been laid out. Reading
        // maxScrollExtent then throws, so the dimensions are checked too.
        if (mounted &&
            scroll.hasClients &&
            scroll.position.hasContentDimensions) {
          scroll.animateTo(
            scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    parentSupport.removeListener(changed);
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void send([String? question]) {
    final value = question ?? input.text;
    if (value.trim().isEmpty || parentSupport.replying) return;
    input.clear();
    parentSupport.send(value);
  }

  void ticket() {
    final id = parentSupport.conversationTicketId;
    context.push(
      id == null
          ? '${AppRoutes.supportComplaint}?chat=true'
          : '${AppRoutes.support}/tickets/$id',
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: parentSupport,
    builder: (context, _) {
      final c = parentSupport;
      return SupportScaffold(
        title: c.waiting ? 'Waiting for admin' : 'NovaSys assistant',
        subtitle: c.waiting
            ? 'Usually replies during school hours'
            : 'Automated answers · 24/7',
        body: Center(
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
                          alignment: c.messages[i].fromParent
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: .88,
                            child: Align(
                              alignment: c.messages[i].fromParent
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: c.messages[i].fromParent
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(context).colorScheme.surface,
                                  borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(
                                      c.messages[i].fromParent ? 18 : 4,
                                    ),
                                    topRight: Radius.circular(
                                      c.messages[i].fromParent ? 4 : 18,
                                    ),
                                    bottomLeft: const Radius.circular(18),
                                    bottomRight: const Radius.circular(18),
                                  ),
                                ),
                                child: Text(
                                  c.messages[i].text,
                                  style: TextStyle(
                                    color: c.messages[i].fromParent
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
                        ),
                        if (i == 0)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                for (final question
                                    in SupportController.quickQuestions)
                                  ActionChip(
                                    label: Text(question),
                                    onPressed: c.replying
                                        ? null
                                        : () => send(question),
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
                                    shape: const StadiumBorder(),
                                  ),
                              ],
                            ),
                          ),
                      ],
                      if (c.replying)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(width: 10),
                              Expanded(child: Text('Assistant is typing…')),
                            ],
                          ),
                        ),
                      if (c.waiting)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .tertiaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            children: [
                              const Text(
                                'You’re in the queue · an admin will join soon',
                                textAlign: TextAlign.center,
                              ),
                              Text(
                                'Demo queue · Position ${c.queuePosition}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              TextButton(
                                onPressed: c.cancelQueue,
                                child: const Text('Leave queue'),
                              ),
                            ],
                          ),
                        ),
                      if (!c.waiting && !c.adminJoined)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              backgroundColor: const Color(0xFF123130),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: c.joinQueue,
                            child: const Text(
                              'Talk to an admin',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                      if (c.messages.length > 1)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: c.submitting ? null : ticket,
                            icon: const Icon(
                              Icons.confirmation_number_outlined,
                            ),
                            label: Text(
                              c.conversationTicketId == null
                                  ? 'Create support ticket'
                                  : 'View conversation ticket',
                            ),
                          ),
                        ),
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'Demo assistant • Rule-based answers and simulated admin queue.',
                          style: TextStyle(fontSize: 11),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  color: Theme.of(context).colorScheme.surface,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      IconButton.outlined(
                        tooltip: 'Create support ticket',
                        onPressed: ticket,
                        icon: const Icon(Icons.add),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: input,
                          minLines: 1,
                          maxLines: 4,
                          onChanged: (value) => c.draft = value,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => send(),
                          decoration: InputDecoration(
                            hintText: 'Type a message',
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Send message',
                        onPressed: c.replying ? null : send,
                        icon: const Icon(Icons.send_outlined),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
