import 'dart:typed_data';

import 'package:latlong2/latlong.dart';

enum DriverSort {
  nearest('Nearest'),
  topRated('Top rated'),
  lowestPrice('Lowest price');

  const DriverSort(this.label);
  final String label;
}

enum SeatTrip {
  bothWays('Both trips', 2),
  morning('Morning', 1),
  afternoon('Afternoon', 1);

  const SeatTrip(this.label, this.legs);
  final String label;
  final int legs;
}

enum SeatRequestStatus {
  pending('Pending driver response'),
  accepted('Accepted');

  const SeatRequestStatus(this.label);
  final String label;
}

class DriverReview {
  const DriverReview(this.author, this.rating, this.comment);

  final String author;
  final int rating;
  final String comment;
}

class SchoolDriver {
  const SchoolDriver({
    required this.id,
    required this.name,
    required this.vehicle,
    required this.registration,
    required this.extras,
    required this.photos,
    required this.thumbnail,
    required this.schools,
    required this.distances,
    required this.availableSeats,
    required this.pricePerKm,
    required this.rating,
    required this.ratingCount,
    required this.reviews,
    this.verified = true,
  });

  final String id;
  final String name;
  final String vehicle;
  final String registration;
  final String extras;
  final List<String> photos;
  final String thumbnail;
  final List<String> schools;
  final Map<String, double> distances;
  final int availableSeats;
  final int pricePerKm;
  final double rating;
  final int ratingCount;
  final List<DriverReview> reviews;
  final bool verified;
}

class SeatLocation {
  const SeatLocation(this.address, this.point);

  final String address;
  final LatLng point;

  bool get isValid =>
      address.trim().isNotEmpty &&
      point.latitude.isFinite &&
      point.latitude.abs() <= 85.05112878 &&
      point.longitude.isFinite &&
      point.longitude.abs() <= 180;
}

typedef SeatLocations = ({SeatLocation pickup, SeatLocation dropOff});

class SeatRequestDetails {
  const SeatRequestDetails({
    required this.childName,
    required this.grade,
    required this.school,
    required this.pickup,
    required this.dropOff,
    required this.trip,
    this.pickupLocation,
    this.dropOffLocation,
    this.photo,
    this.roadKilometres,
  });

  final String childName;
  final int grade;
  final String school;
  final String pickup;
  final String dropOff;
  final SeatTrip trip;
  final SeatLocation? pickupLocation;
  final SeatLocation? dropOffLocation;
  final Uint8List? photo;

  /// One way by road from the pickup point to the school, when known.
  final double? roadKilometres;

  static String? requiredField(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;
}

class SeatQuote {
  const SeatQuote({required this.kilometres, required this.rate});

  final double kilometres;
  final int rate;
  int get monthlyFee => (kilometres * rate).round();
}

class SeatRequest {
  SeatRequest({
    required this.driver,
    required this.details,
    required this.parent,
    required this.quote,
  });

  final SchoolDriver driver;
  final SeatRequestDetails details;
  final String parent;
  final SeatQuote quote;
  SeatRequestStatus status = SeatRequestStatus.pending;
  DateTime? startsOn;
}
