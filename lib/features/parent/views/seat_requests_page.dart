import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../auth/controllers/demo_auth_controller.dart';
import '../controllers/driver_search_controller.dart';
import '../models/driver_search.dart';
import '../widgets/driver_search_widgets.dart';
import '../widgets/payment_widgets.dart';

class SeatRequestsPage extends StatelessWidget {
  const SeatRequestsPage({super.key, this.driverId});

  final String? driverId;

  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: ListenableBuilder(
      listenable: parentDriverSearch,
      builder: (context, _) {
        final requests = parentDriverSearch.requestsFor(demoAuth.email);
        if (driverId != null) {
          final driver = parentDriverSearch.driverById(driverId!);
          final request = driver == null
              ? null
              : parentDriverSearch.requestFor(driver, demoAuth.email);
          if (request != null) return _RequestStatus(request: request);
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Seat requests'),
            leading: const RequestBackButton(),
          ),
          body: SafeArea(
            child: DriverSearchBody(
              children: [
                if (requests.isEmpty)
                  PaymentCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('You haven’t requested a seat yet.'),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => context.go(AppRoutes.findDriver),
                          child: const Text('Find driver'),
                        ),
                      ],
                    ),
                  ),
                for (final request in requests)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      child: ListTile(
                        title: Text(request.driver.name),
                        subtitle: Text(
                          '${request.details.childName} · ${request.status.label}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(
                          '${AppRoutes.seatRequests}/${request.driver.id}',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _RequestStatus extends StatelessWidget {
  const _RequestStatus({required this.request});

  final SeatRequest request;

  @override
  Widget build(BuildContext context) {
    final accepted = request.status == SeatRequestStatus.accepted;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = accepted
        ? (dark ? const Color(0xFF82D8A8) : const Color(0xFF117A49))
        : (dark ? const Color(0xFFF6CE79) : const Color(0xFF875500));
    final badge = accepted
        ? (dark ? const Color(0xFF1D4434) : const Color(0xFFE2F4EB))
        : (dark ? const Color(0xFF47371B) : const Color(0xFFFFF2D8));
    final child = request.details.childName;
    final driver = request.driver.name;
    final startsOn = request.startsOn;
    final date = startsOn == null
        ? null
        : MaterialLocalizations.of(context).formatFullDate(startsOn);
    return Scaffold(
      appBar: AppBar(
        leading: const RequestBackButton(close: true),
        toolbarHeight: 66,
      ),
      body: SafeArea(
        bottom: false,
        child: DriverSearchBody(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: accent.withValues(alpha: .5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DriverMetric(
                    accepted ? 'ACCEPTED' : 'PENDING',
                    background: badge,
                    foreground: accent,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 25,
                        backgroundColor: const Color(0xFFFFD2C5),
                        foregroundColor: const Color(0xFF0D3939),
                        foregroundImage: request.details.photo == null
                            ? null
                            : MemoryImage(request.details.photo!),
                        child: Text(child.characters.first.toUpperCase()),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$child → $driver',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${request.details.trip.label} · ${requestMoney(request.quote.monthlyFee)}/month',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    accepted
                        ? '$driver accepted. A seat is reserved for $child starting $date. You can now track every trip.'
                        : 'Waiting for $driver to review. A seat is not reserved until the driver accepts. We’ll notify you.',
                  ),
                  const SizedBox(height: 12),
                  _ProgressStep(
                    'Request sent',
                    icon: Icons.check_circle,
                    color: colors.primary,
                  ),
                  _ProgressStep(
                    'Driver reviews',
                    icon: accepted ? Icons.check_circle : Icons.circle_outlined,
                    color: accepted ? colors.primary : accent,
                  ),
                  _ProgressStep(
                    'Accepted · seat reserved',
                    icon: accepted ? Icons.check_circle : Icons.circle_outlined,
                    color: accepted ? accent : colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: RequestFooter(
        children: [
          if (accepted)
            FilledButton(
              onPressed: () => context.go(AppRoutes.home),
              child: const Text('Go to home'),
            )
          else ...[
            if (kDebugMode)
              OutlinedButton(
                onPressed: () {
                  final error = parentDriverSearch.simulateAcceptance(request);
                  if (error != null) _showMessage(context, error);
                },
                child: const Text('Demo: driver accepts'),
              ),
            TextButton(
              onPressed: () {
                if (!parentDriverSearch.cancel(request)) return;
                _showMessage(context, 'Request cancelled.');
                closeRequestPage(context);
              },
              style: TextButton.styleFrom(foregroundColor: colors.error),
              child: const Text('Cancel request'),
            ),
          ],
        ],
      ),
    );
  }

  void _showMessage(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
}

class _ProgressStep extends StatelessWidget {
  const _ProgressStep(this.label, {required this.icon, required this.color});

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
