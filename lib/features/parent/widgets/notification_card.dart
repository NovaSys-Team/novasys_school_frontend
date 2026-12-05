import 'package:flutter/material.dart';

import '../models/parent_notification.dart';

class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.item,
    required this.time,
    required this.onOpen,
    required this.onSeen,
  });
  final ParentNotification item;
  final String time;
  final VoidCallback onOpen;
  final VoidCallback onSeen;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final green = switch (item.kind) {
      NotificationKind.home ||
      NotificationKind.school ||
      NotificationKind.accepted ||
      NotificationKind.paymentSuccess => true,
      _ => false,
    };
    final failure =
        item.kind == NotificationKind.paymentFailure ||
        item.kind == NotificationKind.paymentOverdue;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final icon = switch (item.kind) {
      NotificationKind.home => Icons.home_outlined,
      NotificationKind.school => Icons.account_balance_outlined,
      NotificationKind.approaching => Icons.location_on_outlined,
      NotificationKind.paymentSuccess => Icons.receipt_long_outlined,
      NotificationKind.paymentFailure => Icons.close,
      NotificationKind.paymentDue ||
      NotificationKind.paymentOverdue => Icons.schedule,
      _ => Icons.check,
    };
    return Semantics(
      label: item.read ? 'Read notification' : 'Unread notification',
      child: Material(
        color: item.read
            ? Color.alphaBlend(
                scheme.primary.withValues(alpha: .025),
                scheme.surface,
              )
            : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant, width: .7),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: dark
                        ? scheme.primaryContainer
                        : failure
                        ? const Color(0xFFFFEDE7)
                        : green
                        ? const Color(0xFFE5F5EC)
                        : const Color(0xFFE4F4F2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    icon,
                    size: 21,
                    color: dark
                        ? scheme.primary
                        : failure
                        ? const Color(0xFFCE462D)
                        : green
                        ? const Color(0xFF008849)
                        : const Color(0xFF008C80),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.3,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            time,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (!item.read) ...[
                            const SizedBox(width: 12),
                            const Padding(
                              padding: EdgeInsets.only(top: 4),
                              child: Icon(
                                Icons.circle,
                                size: 9,
                                color: Color(0xFFF26444),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.message,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (item.requiresAcknowledgement && !item.seen) ...[
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: onSeen,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 32),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            side: BorderSide(
                              color: scheme.primary.withValues(alpha: .7),
                              width: .8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            textStyle: TextStyle(
                              fontFamily: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.fontFamily,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Mark as seen'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
