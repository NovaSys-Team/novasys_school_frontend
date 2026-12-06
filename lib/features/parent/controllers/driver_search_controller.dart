import 'package:flutter/foundation.dart';

import '../models/driver_search.dart';
import 'notification_controller.dart';

class DriverSearchController extends ChangeNotifier {
  DriverSearchController({DateTime Function()? clock, this.onAccepted})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final void Function(SeatRequest)? onAccepted;

  static const locations = [
    'Lake Drive, Rajagiriya',
    'Borella, Colombo',
    'Nawala, Sri Jayawardenepura Kotte',
  ];

  static const pickupPins = [
    '42 Lake Drive, Rajagiriya',
    'Borella junction, Colombo',
    'Nawala Road, Sri Jayawardenepura Kotte',
  ];

  static List<String> dropOffPins(String school) => [
    '$school main gate',
    '$school side gate',
  ];

  String get suggestedPickup => pickupPins[locations.indexOf(location)];

  SeatQuote quoteFor(
    SchoolDriver driver, {
    required String school,
    required String pickup,
    required String dropOff,
    required SeatTrip trip,
  }) {
    final schoolDistance = switch (school) {
      'Visakha' => 3.2,
      'Royal' => 3.8,
      'St. Bridget’s' => 4.1,
      'Ananda' => 4.5,
      _ => 5.0,
    };
    final pickupIndex = pickupPins.indexOf(pickup);
    final gateIndex = dropOffPins(school).indexOf(dropOff);
    return SeatQuote(
      kilometres:
          (schoolDistance + pickupIndex * .6 + gateIndex * .4) * trip.legs,
      rate: driver.pricePerKm,
    );
  }

  static const drivers = [
    SchoolDriver(
      id: 'ruwan',
      name: 'Ruwan Jayasinghe',
      vehicle: 'Toyota HiAce',
      registration: 'WP PH-4521',
      extras: 'A/C · Female attendant',
      photos: ['hiace-header', 'hiace-cabin'],
      thumbnail: 'hiace',
      schools: ['Visakha', 'Royal', 'St. Bridget’s'],
      distances: {
        'Lake Drive, Rajagiriya': 1.2,
        'Borella, Colombo': 3.1,
        'Nawala, Sri Jayawardenepura Kotte': 2.8,
      },
      availableSeats: 4,
      pricePerKm: 1200,
      rating: 4.8,
      ratingCount: 126,
      reviews: [
        DriverReview(
          'Parent, Sep 2026',
          5,
          'Always messages if running late. Kids love the attendant.',
        ),
        DriverReview(
          'Parent, Aug 2026',
          5,
          'Our pickup is on time and the van is kept clean.',
        ),
      ],
    ),
    SchoolDriver(
      id: 'dilshan',
      name: 'Dilshan Fernando',
      vehicle: 'Nissan Caravan',
      registration: 'WP PD-3092',
      extras: 'A/C',
      photos: ['caravan', 'caravan-cabin'],
      thumbnail: 'caravan',
      schools: ['Royal', 'Ananda'],
      distances: {
        'Lake Drive, Rajagiriya': 2.0,
        'Borella, Colombo': 1.1,
        'Nawala, Sri Jayawardenepura Kotte': 4.6,
      },
      availableSeats: 2,
      pricePerKm: 1100,
      rating: 0,
      ratingCount: 0,
      reviews: [],
    ),
    SchoolDriver(
      id: 'kumari',
      name: 'Kumari Wickramasinghe',
      vehicle: 'Toyota Coaster',
      registration: 'WP NC-7785',
      extras: 'Female attendant',
      photos: ['coaster', 'coaster-cabin'],
      thumbnail: 'coaster',
      schools: ['Visakha', 'Ananda', 'Devi Balika'],
      distances: {
        'Lake Drive, Rajagiriya': 2.6,
        'Borella, Colombo': 2.3,
        'Nawala, Sri Jayawardenepura Kotte': 1.4,
      },
      availableSeats: 0,
      pricePerKm: 950,
      rating: 4.6,
      ratingCount: 88,
      reviews: [
        DriverReview(
          'Parent, Oct 2026',
          5,
          'The attendant makes pickup easy for our child.',
        ),
      ],
    ),
  ];

  String location = locations.first;
  DriverSort sort = DriverSort.nearest;
  String? school;
  bool seatsOnly = false;
  bool loading = false;
  int _locationRevision = 0;
  final _requests = <SeatRequest>[];
  final _submissions = <(String, String)>{};

  List<String> get schools =>
      drivers.expand((driver) => driver.schools).toSet().toList()..sort();

  SchoolDriver? driverById(String id) {
    for (final driver in drivers) {
      if (driver.id == id) return driver;
    }
    return null;
  }

  double distance(SchoolDriver driver) => driver.distances[location]!;

  int seatsLeft(SchoolDriver driver) =>
      driver.availableSeats -
      _requests
          .where(
            (request) =>
                request.driver.id == driver.id &&
                request.status == SeatRequestStatus.accepted,
          )
          .length;

  List<SchoolDriver> get results =>
      drivers
          .where(
            (driver) =>
                driver.verified &&
                (school == null || driver.schools.contains(school)) &&
                (!seatsOnly || seatsLeft(driver) > 0),
          )
          .toList()
        ..sort((a, b) {
          final order = switch (sort) {
            DriverSort.nearest => distance(a).compareTo(distance(b)),
            DriverSort.topRated => b.rating.compareTo(a.rating),
            DriverSort.lowestPrice => a.pricePerKm.compareTo(b.pricePerKm),
          };
          return order == 0 ? a.id.compareTo(b.id) : order;
        });

  Future<void> selectLocation(String value) async {
    if (value == location || !locations.contains(value)) return;
    final revision = ++_locationRevision;
    location = value;
    loading = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (revision != _locationRevision) return;
    loading = false;
    notifyListeners();
  }

  void setSort(DriverSort value) {
    sort = value;
    notifyListeners();
  }

  void setFilters({String? school, bool seatsOnly = false}) {
    this.school = school;
    this.seatsOnly = seatsOnly;
    notifyListeners();
  }

  List<SeatRequest> requestsFor(String parent) => _requests
      .where((request) => request.parent == _parentKey(parent))
      .toList()
      .reversed
      .toList();

  Iterable<SeatRequest> assignmentsFor(String parent) =>
      requestsFor(parent)
          .where((request) => request.status == SeatRequestStatus.accepted);

  SeatRequest? requestFor(SchoolDriver driver, String parent) {
    final owner = _parentKey(parent);
    for (final request in _requests) {
      if (request.driver.id == driver.id && request.parent == owner) {
        return request;
      }
    }
    return null;
  }

  String? requestError(SchoolDriver driver, String parent) {
    if (requestFor(driver, parent) != null) {
      return 'You already requested a seat with this driver.';
    }
    if (seatsLeft(driver) <= 0) return 'This vehicle is fully booked.';
    return null;
  }

  bool isSubmitting(SchoolDriver driver, String parent) =>
      _submissions.contains((_parentKey(parent), driver.id));

  String _parentKey(String email) => email.trim().toLowerCase();

  Future<String?> submit(
    SchoolDriver driver,
    String parent,
    SeatRequestDetails details,
  ) async {
    final owner = _parentKey(parent);
    if (!driver.verified || !drivers.contains(driver) || owner.isEmpty) {
      return 'This driver is unavailable.';
    }
    if (SeatRequestDetails.requiredField(details.childName) != null ||
        details.grade < 1 ||
        details.grade > 13 ||
        !driver.schools.contains(details.school) ||
        !pickupPins.contains(details.pickup) ||
        !dropOffPins(details.school).contains(details.dropOff)) {
      return 'Complete the child and trip details.';
    }
    final error = requestError(driver, parent);
    if (error != null) return error;
    final key = (owner, driver.id);
    if (!_submissions.add(key)) return 'Your request is already being sent.';
    notifyListeners();
    try {
      await Future<void>.delayed(const Duration(milliseconds: 450));
      final latestError = requestError(driver, parent);
      if (latestError != null) return latestError;
      _requests.add(
        SeatRequest(
          driver: driver,
          details: details,
          parent: owner,
          quote: quoteFor(
            driver,
            school: details.school,
            pickup: details.pickup,
            dropOff: details.dropOff,
            trip: details.trip,
          ),
        ),
      );
      return null;
    } finally {
      _submissions.remove(key);
      notifyListeners();
    }
  }

  bool cancel(SeatRequest request) {
    if (request.status != SeatRequestStatus.pending ||
        !_requests.remove(request)) {
      return false;
    }
    notifyListeners();
    return true;
  }

  String? simulateAcceptance(SeatRequest request) {
    if (!_requests.contains(request) ||
        request.status != SeatRequestStatus.pending) {
      return 'This request is no longer pending.';
    }
    if (seatsLeft(request.driver) <= 0) return 'This vehicle is fully booked.';
    final now = _clock();
    request.startsOn = DateTime(now.year, now.month, now.day + 8 - now.weekday);
    request.status = SeatRequestStatus.accepted;
    notifyListeners();
    onAccepted?.call(request);
    return null;
  }
}

final parentDriverSearch = DriverSearchController(
  onAccepted: parentNotifications.recordSeatAcceptance,
);
