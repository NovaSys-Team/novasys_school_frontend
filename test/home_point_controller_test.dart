import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:novasys_school_frontend/features/driver/controllers/home_point_controller.dart';
import 'package:novasys_school_frontend/features/driver/services/home_point_api.dart';

import 'support/fake_home_point_api.dart';

void main() {
  HomePointController build(FakeHomePointApi api, {String? Function()? token}) {
    return HomePointController(
      api: api,
      tokenProvider: token ?? () => 'test-token',
    );
  }

  test('load with nothing saved falls back to Colombo', () async {
    final api = FakeHomePointApi();
    final controller = build(api);

    await controller.load();

    expect(controller.latitude, HomePointController.defaultLatitude);
    expect(controller.longitude, HomePointController.defaultLongitude);
    expect(controller.latitude, 6.9271);
    expect(controller.longitude, 79.8612);
    expect(controller.address, isNull);
    expect(controller.hasSaved, isFalse);
    expect(controller.loaded, isTrue);
    expect(controller.error, isNull);
  });

  test('load copies the saved point', () async {
    final api = FakeHomePointApi()
      ..stored = HomePointData(
        latitude: 7.1234,
        longitude: 80.5678,
        address: '42 Mock Lane, Kandy',
        updatedAt: DateTime(2026, 11, 1),
      );
    final controller = build(api);

    await controller.load();

    expect(controller.latitude, 7.1234);
    expect(controller.longitude, 80.5678);
    expect(controller.address, '42 Mock Lane, Kandy');
    expect(controller.hasSaved, isTrue);
    expect(controller.error, isNull);
  });

  test('load keeps the pin when the backend refuses', () async {
    final api = FakeHomePointApi()
      ..failWith = HomePointApiException(
        'Complete verification first.',
        statusCode: 403,
      );
    final controller = build(api);

    final startLat = controller.latitude;
    final startLng = controller.longitude;

    await controller.load();

    expect(controller.error, 'Complete verification first.');
    expect(controller.loaded, isTrue);
    expect(controller.latitude, startLat);
    expect(controller.longitude, startLng);
  });

  test('load with no token stops before touching the api', () async {
    final api = FakeHomePointApi();
    var apiCalled = false;
    // Trip wire: if the controller called the fake it would throw.
    api.failWith = HomePointApiException('should not be called');
    final controller = HomePointController(
      api: api,
      tokenProvider: () {
        apiCalled = true; // tokenProvider is the only thing allowed to run.
        return null;
      },
    );

    await controller.load();

    expect(apiCalled, isTrue);
    expect(controller.error, 'Please sign in again.');
    expect(api.saveCalls, 0);
  });

  test('moveTo updates coordinates and clears the address', () async {
    final api = FakeHomePointApi()
      ..stored = const HomePointData(
        latitude: 6.9,
        longitude: 79.9,
        address: 'Old address',
      );
    final controller = build(api);
    await controller.load();
    expect(controller.address, 'Old address');

    controller.moveTo(7.0, 80.0);

    expect(controller.latitude, 7.0);
    expect(controller.longitude, 80.0);
    expect(controller.address, isNull);
  });

  test('save sends the current pin and reports success', () async {
    final api = FakeHomePointApi();
    final controller = build(api);
    await controller.load();

    controller.moveTo(6.95, 79.87);

    final ok = await controller.save();

    expect(ok, isTrue);
    expect(api.saveCalls, 1);
    expect(api.lastSavedLatitude, 6.95);
    expect(api.lastSavedLongitude, 79.87);
    expect(api.lastSavedAddress, isNull);
    expect(controller.hasSaved, isTrue);
    expect(controller.saving, isFalse);
  });

  test('save failure keeps the pin and surfaces the backend message',
      () async {
    final api = FakeHomePointApi();
    final controller = build(api);
    await controller.load();

    controller.moveTo(6.5, 80.1);
    api.failWith = HomePointApiException(
      'Complete verification first.',
      statusCode: 403,
    );

    final ok = await controller.save();

    expect(ok, isFalse);
    expect(controller.error, 'Complete verification first.');
    expect(controller.latitude, 6.5);
    expect(controller.longitude, 80.1);
  });

  test('a second tap while save is in flight is ignored', () async {
    final api = FakeHomePointApi()..holdSave = Completer<void>();
    final controller = build(api);
    await controller.load();

    final first = controller.save();
    // The first call has entered the api and is waiting on holdSave; a
    // second tap should see saving == true and bail out.
    final secondResult = await controller.save();

    expect(secondResult, isFalse);
    expect(api.saveCalls, 1);

    api.holdSave!.complete();
    expect(await first, isTrue);
    expect(api.saveCalls, 1);
  });

  test('an unexpected exception shows the generic save error', () async {
    final api = _ThrowingSaveApi();
    final controller = build(api);
    await controller.load();

    final ok = await controller.save();

    expect(ok, isFalse);
    expect(
      controller.error,
      'Could not save your home point. Please try again.',
    );
  });

  test('coordinatesLabel formats to five decimals', () {
    final api = FakeHomePointApi();
    final controller = build(api);

    controller.moveTo(6.9094, 79.894);

    expect(controller.coordinatesLabel, '6.90940, 79.89400');
  });
}

/// A fake whose [saveHomePoint] throws a plain, non-API exception, so the
/// controller's "any other exception" branch is exercised.
class _ThrowingSaveApi extends FakeHomePointApi {
  @override
  Future<HomePointData> saveHomePoint({
    required String token,
    required double latitude,
    required double longitude,
    String? address,
  }) async {
    throw StateError('boom');
  }
}
