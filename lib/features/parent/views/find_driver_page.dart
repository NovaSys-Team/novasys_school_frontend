import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/driver_search_controller.dart';
import '../models/driver_search.dart';
import '../widgets/driver_search_widgets.dart';

class FindDriverPage extends StatelessWidget {
  const FindDriverPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: parentDriverSearch,
    builder: (context, _) {
      final controller = parentDriverSearch;
      final theme = Theme.of(context);
      return DriverSearchBody(
        children: [
          Row(
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  padding: EdgeInsets.zero,
                ),
                onPressed: () => context.go(AppRoutes.home),
                child: const Icon(Icons.chevron_left),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Drivers near you',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    InkWell(
                      onTap: () => _selectLocation(context),
                      child: Text.rich(
                        TextSpan(
                          text: '${controller.location} · ',
                          children: [
                            TextSpan(
                              text: 'Change',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Seat requests',
                onPressed: () => context.push(AppRoutes.seatRequests),
                icon: const Icon(Icons.assignment_outlined),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  for (final sort in DriverSort.values)
                    Expanded(
                      child: Semantics(
                        selected: sort == controller.sort,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 6,
                            ),
                            minimumSize: const Size(0, 40),
                            foregroundColor: theme.colorScheme.onSurface,
                            backgroundColor: sort == controller.sort
                                ? theme.colorScheme.surface
                                : null,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => controller.setSort(sort),
                          child: Text(sort.label, textAlign: TextAlign.center),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () => _showFilters(context),
                icon: const Icon(Icons.tune, size: 18),
                label: Text(
                  controller.school == null && !controller.seatsOnly
                      ? 'Filters'
                      : 'Filters applied',
                ),
              ),
              TextButton(
                onPressed: () => context.push(AppRoutes.trips),
                child: const Text('Track trips'),
              ),
            ],
          ),
          if (controller.loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading nearby drivers',
                ),
              ),
            )
          else if (controller.results.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Text('No verified drivers match these filters.'),
                    TextButton(
                      onPressed: () => controller.setFilters(),
                      child: const Text('Clear filters'),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final driver in controller.results)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _DriverCard(driver: driver),
              ),
        ],
      );
    },
  );

  Future<void> _selectLocation(BuildContext context) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Choose your location'),
        children: [
          for (final location in DriverSearchController.locations)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, location),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(location),
              ),
            ),
        ],
      ),
    );
    if (selected != null) await parentDriverSearch.selectLocation(selected);
  }

  Future<void> _showFilters(BuildContext context) async {
    final controller = parentDriverSearch;
    var school = controller.school ?? '';
    var seats = controller.seatsOnly;
    final apply = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Filter drivers'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: school,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'School'),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('All schools'),
                    ),
                    for (final name in controller.schools)
                      DropdownMenuItem(value: name, child: Text(name)),
                  ],
                  onChanged: (value) => setState(() => school = value ?? ''),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Available seats only'),
                  value: seats,
                  onChanged: (value) => setState(() => seats = value),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Apply filters'),
            ),
          ],
        ),
      ),
    );
    if (apply == true) {
      controller.setFilters(
        school: school.isEmpty ? null : school,
        seatsOnly: seats,
      );
    }
  }
}

class _DriverCard extends StatelessWidget {
  const _DriverCard({required this.driver});

  final SchoolDriver driver;

  @override
  Widget build(BuildContext context) {
    final controller = parentDriverSearch;
    final theme = Theme.of(context);
    final seats = controller.seatsLeft(driver);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            context.push('${AppRoutes.findDriver}/driver/${driver.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: vehicleBackdrop(driver),
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  SizedBox(
                    height: 104,
                    width: double.infinity,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Image.asset(
                        'assets/parent/${driver.thumbnail}.png',
                        height: 73,
                        semanticLabel: driver.vehicle,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 10,
                    right: 10,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 6,
                      runSpacing: 3,
                      children: [
                        DriverMetric(
                          driver.extras.contains('A/C')
                              ? '${driver.vehicle} · A/C'
                              : driver.vehicle,
                          background: const Color(0xFF405B59),
                          foreground: Colors.white,
                        ),
                        DriverMetric(
                          driver.ratingCount == 0
                              ? 'New · no reviews'
                              : '★ ${driver.rating} (${driver.ratingCount})',
                          background: Colors.white,
                          foreground: const Color(0xFF0F2A29),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      DriverInitials(driver: driver),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          driver.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.verified,
                        semanticLabel: 'Verified',
                        color: theme.colorScheme.primary,
                        size: 17,
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 7,
                    runSpacing: 5,
                    children: [
                      DriverMetric(
                        '${controller.distance(driver).toStringAsFixed(1)} km away',
                      ),
                      DriverMetric(
                        seats == 0 ? 'Full' : '$seats seats left',
                        background: seats == 0
                            ? theme.colorScheme.errorContainer
                            : theme.colorScheme.primaryContainer,
                        foreground: seats == 0
                            ? theme.colorScheme.onErrorContainer
                            : theme.colorScheme.onPrimaryContainer,
                      ),
                      DriverMetric('LKR ${driverPrice(driver)}/km'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
