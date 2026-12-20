import 'package:flutter/material.dart';

import '../../../core/widgets/wireframe_panel.dart';
import '../../auth/controllers/demo_auth_controller.dart';
import '../controllers/driver_search_controller.dart';
import '../widgets/driver_search_widgets.dart';
import '../widgets/payment_widgets.dart';

class TripsPage extends StatelessWidget {
  const TripsPage({super.key});

  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: ListenableBuilder(
      listenable: parentDriverSearch,
      builder: (context, _) {
        final assignments = parentDriverSearch.assignmentsFor(demoAuth.email);
        return DriverSearchBody(
          children: [
            if (assignments.isEmpty)
              const WireframePanel(
                icon: Icons.route_outlined,
                title: 'No demo trips yet',
                message:
                    'Upcoming trips and transport history will appear here.',
              ),
            for (final assignment in assignments)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: WireframePanel(
                  icon: Icons.directions_bus_outlined,
                  title:
                      '${assignment.details.childName} · ${assignment.driver.name}',
                  message:
                      '${assignment.details.trip.label}\n'
                      'Starts ${MaterialLocalizations.of(context).formatFullDate(assignment.startsOn!)}\n'
                      '${assignment.details.pickup} → ${assignment.details.dropOff}',
                ),
              ),
          ],
        );
      },
    ),
  );
}
