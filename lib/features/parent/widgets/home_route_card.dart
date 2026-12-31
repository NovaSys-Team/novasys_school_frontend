import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../../core/widgets/route_map.dart';
import '../services/road_route_api.dart';
import 'payment_widgets.dart';

/// The road from a child's home to their school, with its length and driving
/// time. Tapping it opens the map full screen.
class HomeRouteCard extends StatelessWidget {
  const HomeRouteCard({
    super.key,
    required this.home,
    required this.school,
    required this.route,
    required this.message,
    required this.onRetry,
  });

  final LatLng home;
  final LatLng school;

  /// Null while it is being looked up, or when [message] says why not.
  final RoadRoute? route;
  final String? message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final route = this.route;
    if (route == null) {
      return PaymentCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            if (message == null) ...[
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Text(
                message ?? 'Finding the way to school…',
                style: theme.textTheme.bodySmall,
              ),
            ),
            if (message != null)
              TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      );
    }

    return PaymentCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            child: SizedBox(
              height: 190,
              child: RouteMap(points: route.points, home: home, school: school),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                Expanded(child: RouteSummary(route: route)),
                TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          _RoutePage(home: home, school: school, route: route),
                    ),
                  ),
                  child: const Text('View map'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "7.0 km by road" and "About 12 min without traffic".
class RouteSummary extends StatelessWidget {
  const RouteSummary({super.key, required this.route});

  final RoadRoute route;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${route.kilometres.toStringAsFixed(1)} km by road',
          style: theme.textTheme.titleMedium,
        ),
        Text(
          'About ${route.minutes} min without traffic',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _RoutePage extends StatelessWidget {
  const _RoutePage({
    required this.home,
    required this.school,
    required this.route,
  });

  final LatLng home;
  final LatLng school;
  final RoadRoute route;

  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: Scaffold(
      appBar: AppBar(title: const Text('Home to school'), toolbarHeight: 60),
      body: Column(
        children: [
          Expanded(
            child: RouteMap(
              points: route.points,
              home: home,
              school: school,
              interactive: true,
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: RouteSummary(route: route),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
