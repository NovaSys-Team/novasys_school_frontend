import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../models/driver_search.dart';
import 'payment_widgets.dart';

class AttendanceScaffold extends StatelessWidget {
  const AttendanceScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.actions,
    this.plain = false,
  });

  final String title;
  final Widget body;
  final Widget? subtitle;
  final Widget? actions;
  final bool plain;

  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: Builder(
      builder: (context) {
        final theme = Theme.of(context);
        final background = plain
            ? theme.colorScheme.surface
            : theme.scaffoldBackgroundColor;
        return Scaffold(
          backgroundColor: background,
          appBar: AppBar(
            backgroundColor: background,
            toolbarHeight: 76,
            leadingWidth: 66,
            leading: Padding(
              padding: const EdgeInsets.only(left: 20),
              child: Center(
                child: IconButton.outlined(
                  tooltip: 'Back',
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(46),
                    backgroundColor: theme.colorScheme.surface,
                    side: BorderSide(color: theme.colorScheme.outlineVariant),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go(AppRoutes.home);
                    }
                  },
                  icon: const Icon(Icons.chevron_left),
                ),
              ),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(title), ?subtitle],
            ),
          ),
          body: SafeArea(
            top: false,
            bottom: actions == null,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: body,
              ),
            ),
          ),
          bottomNavigationBar: actions == null
              ? null
              : SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  child: Align(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: actions,
                    ),
                  ),
                ),
        );
      },
    ),
  );
}

class AttendanceChoice extends StatelessWidget {
  const AttendanceChoice({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
    this.solid = false,
  });

  final bool selected;
  final VoidCallback? onTap;
  final Widget child;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: Material(
        color: selected
            ? (solid ? scheme.onSurface : scheme.primaryContainer)
            : onTap == null
            ? scheme.surfaceContainerLow
            : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: child),
      ),
    );
  }
}

Widget attendanceText(BuildContext context, String text) =>
    Text(text, style: Theme.of(context).textTheme.bodySmall);

String attendanceDriverName(SeatRequest assignment) =>
    assignment.driver.name.split(' ').first;
