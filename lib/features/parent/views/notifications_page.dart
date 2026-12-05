import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/notification_controller.dart';
import '../models/parent_notification.dart';
import '../widgets/notification_card.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key, this.controller});
  final NotificationController? controller;
  @override
  Widget build(BuildContext context) {
    final c = controller ?? parentNotifications;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Column(
        children: [
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final category in <NotificationCategory?>[
                  null,
                  ...NotificationCategory.values,
                ])
                  ChoiceChip(
                    label: Text(switch (category) {
                      null => 'All',
                      NotificationCategory.trips => 'Trips',
                      NotificationCategory.payments => 'Payments',
                      NotificationCategory.support => 'Support',
                    }),
                    selected: c.filter == category,
                    onSelected: (_) => c.setFilter(category),
                    showCheckmark: false,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.standard,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 6,
                    ),
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    selectedColor: Theme.of(context).colorScheme.onSurface,
                    side: BorderSide(
                      color: c.filter == category
                          ? Colors.transparent
                          : Theme.of(context).colorScheme.outlineVariant,
                      width: .8,
                    ),
                    shape: const StadiumBorder(),
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.filter == category
                          ? Theme.of(context).colorScheme.surface
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: c.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (c.visibleItems.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 72,
                                horizontal: 20,
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.notifications_none,
                                    size: 42,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                  const SizedBox(height: 16),
                                  const Text(
                                    'No notifications',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    c.filter == null
                                        ? 'You’re all caught up. Pull down to refresh.'
                                        : 'No ${c.filter!.name} notifications yet. Pull down to refresh.',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          for (final period in NotificationPeriod.values)
                            if (c.visibleItems.any(
                              (n) => c.periodOf(n) == period,
                            )) ...[
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 4,
                                  bottom: 8,
                                ),
                                child: Text(
                                  switch (period) {
                                    NotificationPeriod.today => 'TODAY',
                                    NotificationPeriod.yesterday => 'YESTERDAY',
                                    NotificationPeriod.earlier => 'EARLIER',
                                  },
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ),
                              for (final item in c.visibleItems.where(
                                (n) => c.periodOf(n) == period,
                              ))
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: NotificationCard(
                                    item: item,
                                    time: _time(item, period),
                                    onOpen: () =>
                                        c.open(GoRouter.of(context), item),
                                    onSeen: () => c.markSeen(item.id),
                                  ),
                                ),
                              const SizedBox(height: 8),
                            ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _time(ParentNotification item, NotificationPeriod period) =>
      period == NotificationPeriod.earlier
      ? '${item.createdAt.day}/${item.createdAt.month}'
      : '${item.createdAt.hour.toString().padLeft(2, '0')}:${item.createdAt.minute.toString().padLeft(2, '0')}';
}
