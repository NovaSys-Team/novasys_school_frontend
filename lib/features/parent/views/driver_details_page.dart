import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../auth/controllers/demo_auth_controller.dart';
import '../controllers/attendance_controller.dart';
import '../controllers/driver_search_controller.dart';
import '../models/driver_search.dart';
import '../widgets/driver_search_widgets.dart';
import '../widgets/payment_widgets.dart';

class DriverDetailsPage extends StatelessWidget {
  const DriverDetailsPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: ListenableBuilder(
      listenable: Listenable.merge([parentDriverSearch, parentAttendance]),
      builder: (context, _) {
        final driver = parentDriverSearch.driverById(id);
        if (driver == null) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Driver details'),
              leading: const _BackToFind(),
            ),
            body: const Center(child: Text('This driver is unavailable.')),
          );
        }
        return _DriverProfile(driver: driver);
      },
    ),
  );
}

class _DriverProfile extends StatelessWidget {
  const _DriverProfile({required this.driver});

  final SchoolDriver driver;

  @override
  Widget build(BuildContext context) {
    final controller = parentDriverSearch;
    final parent = demoAuth.email;
    final existing = controller.requestFor(driver, parent);
    final error = controller.requestError(driver, parent);
    final newReviews = parentAttendance.publishedReviews(driver.id).toList();
    final reviews = [...newReviews, ...driver.reviews];
    final ratingCount = driver.ratingCount + newReviews.length;
    final rating = newReviews.isEmpty
        ? driver.rating
        : (driver.rating * driver.ratingCount +
                  newReviews.fold<int>(
                    0,
                    (sum, review) => sum + review.rating,
                  )) /
              ratingCount;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          children: [
            _VehicleGallery(driver: driver),
            Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 600),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        DriverInitials(driver: driver, radius: 26),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                driver.name,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    ratingCount == 0
                                        ? 'New · no reviews'
                                        : '★ ${rating.toStringAsFixed(1)} · $ratingCount reviews',
                                  ),
                                  if (driver.verified)
                                    const VerifiedDriverBadge(),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _Stat(
                            value: '${controller.seatsLeft(driver)}',
                            label: 'Seats left',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _Stat(
                            value:
                                '${controller.distance(driver).toStringAsFixed(1)} km',
                            label: 'From you',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _Stat(
                            value: driverPrice(driver),
                            label: 'LKR per km',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    PaymentCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Column(
                        children: [
                          PaymentDetail(
                            'Vehicle',
                            '${driver.vehicle} · ${driver.registration}',
                          ),
                          PaymentDetail('Schools', driver.schools.join(', ')),
                          PaymentDetail('Extras', driver.extras),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (reviews.isEmpty)
                      const PaymentCard(child: Text('No reviews yet'))
                    else
                      for (final review in reviews)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: PaymentCard(
                            padding: const EdgeInsets.all(14),
                            child: Text(
                              '${review.comment.isEmpty ? '' : '“${review.comment}”\n'}'
                              '${'★' * review.rating} · ${review.author}',
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: FilledButton(
              onPressed: existing != null
                  ? () => context.push('${AppRoutes.seatRequests}/${driver.id}')
                  : error == null && !controller.isSubmitting(driver, parent)
                  ? () => context.push(
                      '${AppRoutes.findDriver}/driver/${driver.id}/request',
                    )
                  : null,
              child: Text(
                existing != null
                    ? 'View request status'
                    : error != null
                    ? 'Vehicle fully booked'
                    : 'Request a seat',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => PaymentCard(
    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}

class _VehicleGallery extends StatefulWidget {
  const _VehicleGallery({required this.driver});

  final SchoolDriver driver;

  @override
  State<_VehicleGallery> createState() => _VehicleGalleryState();
}

class _VehicleGalleryState extends State<_VehicleGallery> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final driver = widget.driver;
    return ColoredBox(
      color: vehicleBackdrop(driver),
      child: SizedBox(
        height: 200,
        child: Stack(
          children: [
            PageView.builder(
              controller: _pages,
              onPageChanged: (index) => setState(() => _index = index),
              itemCount: driver.photos.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 58, 20, 1),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Image.asset(
                    'assets/parent/${driver.photos[index]}.png',
                    width: 280,
                    fit: BoxFit.contain,
                    semanticLabel: index == 0
                        ? '${driver.vehicle} side view'
                        : '${driver.vehicle} cabin close-up',
                  ),
                ),
              ),
            ),
            const Positioned(top: 16, left: 16, child: _BackToFind()),
            Positioned(
              top: 10,
              right: 16,
              child: TextButton(
                onPressed: () => _pages.animateToPage(
                  (_index + 1) % driver.photos.length,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOut,
                ),
                child: DriverMetric(
                  '${_index + 1} / ${driver.photos.length} photos',
                  background: const Color(0xFF405B59),
                  foreground: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackToFind extends StatelessWidget {
  const _BackToFind();

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: 'Back to Find',
    onPressed: () {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.findDriver);
      }
    },
    icon: const Icon(Icons.chevron_left),
  );
}
