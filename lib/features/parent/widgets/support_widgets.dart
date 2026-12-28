import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../models/support.dart';
import 'payment_widgets.dart';

class SupportScaffold extends StatelessWidget {
  const SupportScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.bottom,
    this.header = false,
  });
  final String title;
  final String? subtitle;
  final Widget body;
  final Widget? bottom;
  final bool header;
  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(
          backgroundColor: header
              ? const Color(0xFF0B3B3A)
              : Theme.of(context).colorScheme.surface,
          foregroundColor: header ? Colors.white : null,
          toolbarHeight: 72,
          leadingWidth: 68,
          leading: Padding(
            padding: const EdgeInsets.all(12),
            child: IconButton.outlined(
              tooltip: 'Back',
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.more),
              icon: const Icon(Icons.chevron_left),
              style: IconButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          title: header
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: subtitle == null ? 20 : 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                  ],
                ),
        ),
        body: SafeArea(top: false, child: body),
        bottomNavigationBar: bottom == null
            ? null
            : SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: bottom,
                ),
              ),
      ),
    ),
  );
}

class SupportStatus extends StatelessWidget {
  const SupportStatus(this.status, {super.key});
  final TicketStatus status;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final good =
        status == TicketStatus.resolved || status == TicketStatus.approved;
    final rejected = status == TicketStatus.rejected;
    final color = rejected
        ? (dark ? Colors.red.shade200 : Colors.red.shade800)
        : good
        ? (dark ? Colors.green.shade200 : Colors.green.shade800)
        : (dark ? Colors.amber.shade200 : Colors.brown.shade700);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// The "we are fetching your tickets" card.
///
/// It stands in for the "No tickets found" card while the first load is still
/// running, so an empty inbox and an unfinished fetch no longer look alike. It
/// is the same [PaymentCard] the empty state uses, with the same column of
/// icon-sized marker and text.
class SupportLoading extends StatelessWidget {
  const SupportLoading(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => PaymentCard(
    child: Column(
      children: [
        const SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label),
      ],
    ),
  );
}

/// The box at the foot of a ticket's timeline, for answering the admin.
///
/// One widget serves the parent ticket page and the driver ticket page: both
/// show the same timeline and both post to the same endpoint, so both get the
/// same box. [onSend] is the controller's reply(), which answers null when the
/// message was stored and the backend's own words when it was not.
///
/// The caller decides whether to show this at all. Neither page shows it on a
/// ticket that is resolved, approved or rejected: there is nothing left to
/// answer.
class SupportReplyBox extends StatefulWidget {
  const SupportReplyBox({super.key, required this.onSend});

  /// Returns null on success, or a message to show.
  final Future<String?> Function(String text) onSend;

  /// The longest message the backend accepts, in characters.
  static const limit = 2000;

  @override
  State<SupportReplyBox> createState() => _SupportReplyBoxState();
}

class _SupportReplyBoxState extends State<SupportReplyBox> {
  final input = TextEditingController();
  bool sending = false;
  String? error;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (sending || text.isEmpty) return;
    setState(() {
      sending = true;
      error = null;
    });
    final failure = await widget.onSend(text);
    if (!mounted) return;
    setState(() {
      sending = false;
      error = failure;
      if (failure == null) input.clear();
    });
    if (failure == null && mounted) FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) => PaymentCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Reply to support',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        TextField(
          controller: input,
          minLines: 2,
          maxLines: 5,
          maxLength: SupportReplyBox.limit,
          enabled: !sending,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Your message',
            hintText: 'Add anything the admin should know.',
          ),
        ),
        SupportAction(
          label: sending ? 'Sending…' : 'Send reply',
          icon: Icons.send_outlined,
          onPressed: sending || input.text.trim().isEmpty ? null : send,
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(error!, style: const TextStyle(fontSize: 12)),
          ),
      ],
    ),
  );
}

class SupportAction extends StatelessWidget {
  const SupportAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.add,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    icon: Icon(icon, size: 20),
    label: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
  );
}
