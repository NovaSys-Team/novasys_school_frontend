import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/student_controller.dart';
import '../services/student_api.dart';
import '../widgets/child_widgets.dart';
import '../widgets/driver_search_widgets.dart';
import '../widgets/payment_widgets.dart';

/// The parent's children: every child they have added, with the school, the
/// grade and a marker when the child has a health note a driver must read.
///
/// Pull down to load the list again.
class ChildrenPage extends StatelessWidget {
  const ChildrenPage({super.key});

  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: ListenableBuilder(
      listenable: parentStudents,
      builder: (context, _) => _build(context),
    ),
  );

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    // Reading this starts the first load.
    final children = parentStudents.children;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.colorScheme.surface,
        toolbarHeight: 66,
        titleSpacing: 20,
        leading: const ChildBackButton(),
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            'My children',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: parentStudents.reload,
          child: DriverSearchBody(
            children: [
              if (parentStudents.loading && children.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Loading your children',
                    ),
                  ),
                )
              else if (parentStudents.error case final message?)
                _Problem(message: message)
              else if (parentStudents.isEmpty)
                const _NoChildren()
              else ...[
                Text(
                  children.length == 1
                      ? '1 child'
                      : '${children.length} children',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                for (final child in children)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ChildCard(child: child),
                  ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: children.isEmpty
          ? null
          : RequestFooter(
              children: [
                FilledButton.icon(
                  onPressed: parentStudents.saving
                      ? null
                      : () => context.push(AppRoutes.addChild),
                  icon: const Icon(Icons.add),
                  label: const Text('Add a child'),
                ),
              ],
            ),
    );
  }
}

/// One child in the list. Tapping it opens the edit screen.
class _ChildCard extends StatelessWidget {
  const _ChildCard({required this.child});

  final Child child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final where = [
      if (child.gradeLabel.isNotEmpty) child.gradeLabel,
      if (child.school.trim().isNotEmpty) child.school,
    ].join(' · ');
    return PaymentCard(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(AppRoutes.editChild(child.id)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  foregroundColor: theme.colorScheme.primary,
                  child: Text(
                    child.initial,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        child.fullName,
                        style: theme.textTheme.titleMedium,
                      ),
                      if (where.isNotEmpty)
                        Text(where, style: theme.textTheme.bodySmall),
                      Text(
                        child.pickupAddress,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (child.hasHealthNote)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: HealthNoteChip(),
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when the parent has not added anybody yet.
class _NoChildren extends StatelessWidget {
  const _NoChildren();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: theme.colorScheme.primaryContainer,
            foregroundColor: theme.colorScheme.primary,
            child: const Icon(Icons.child_care_outlined, size: 32),
          ),
          const SizedBox(height: 16),
          Text(
            'No children yet',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Add your child once, and you can request a seat, '
            'mark them absent and follow their trips.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => context.push(AppRoutes.addChild),
            icon: const Icon(Icons.add),
            label: const Text('Add a child'),
          ),
        ],
      ),
    );
  }
}

/// Shown when the backend could not be read. The message is the backend's own.
class _Problem extends StatelessWidget {
  const _Problem({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Icon(
            Icons.cloud_off_outlined,
            size: 42,
            color: theme.colorScheme.error,
          ),
          const SizedBox(height: 14),
          Text(
            'Could not load your children',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: parentStudents.reload,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}
