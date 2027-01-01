import 'package:flutter/material.dart';

import '../services/child_trip_api.dart';
import '../views/live_map_page.dart';

/// A row on the home screen for each child on a running trip, opening the live
/// map. Takes no space when there is none.
class RunningTrips extends StatefulWidget {
  const RunningTrips({super.key});

  @override
  State<RunningTrips> createState() => _RunningTripsState();
}

class _RunningTripsState extends State<RunningTrips> {
  // Kept here and not in a shared controller, so the next parent to sign in on
  // this phone can never see them.
  List<ChildTrip> _trips = const [];
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _load);
    _load();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final List<ChildTrip> trips;
    try {
      trips = await childTrips.running();
    } on ChildTripException {
      // Home has plenty to show without this row, so a failure stays quiet and
      // is tried again the next time the screen opens.
      return;
    }
    if (mounted) setState(() => _trips = trips);
  }

  Future<void> _open(ChildTrip trip) async {
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(builder: (_) => LiveMapPage(trip: trip)),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final trip in _trips)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: const Icon(Icons.directions_bus_outlined),
              title: const Text('Live map'),
              subtitle: Text('${trip.childName} · ${trip.tripLabel}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(trip),
            ),
          ),
        ),
    ],
  );
}
