import 'package:flutter/foundation.dart';

import '../../auth/controllers/demo_auth_controller.dart';
import '../services/home_point_api.dart';

/// State for the driver "home point" screen.
///
/// The screen draws a map pin at ([latitude], [longitude]) and reads
/// [address], [hasSaved], [loading], [saving] and [error] straight inside
/// its build method. The backend call for the current value runs once in
/// [load]; after that the controller holds everything the UI needs and
/// notifies on every change.
///
/// When nothing is saved yet the pin starts over Colombo so the map opens
/// somewhere the driver recognises instead of at the (0, 0) point in the
/// ocean.
class HomePointController extends ChangeNotifier {
  HomePointController({HomePointApi? api, String? Function()? tokenProvider})
    : api = api ?? HomePointApi(),
      _tokenProvider = tokenProvider ?? (() => demoAuth.token);

  /// The backend client. Settable so a test can put a fake in its place
  /// without replacing the controller the screen is already listening to.
  HomePointApi api;

  final String? Function() _tokenProvider;

  /// Default pin when the driver has not saved a home point yet — the
  /// centre of Colombo.
  static const double defaultLatitude = 6.9271;
  static const double defaultLongitude = 79.8612;

  double latitude = defaultLatitude;
  double longitude = defaultLongitude;
  String? address;

  /// True once the backend has confirmed a saved home point for this
  /// driver — either loaded from GET or just stored by [save].
  bool hasSaved = false;

  bool loading = false;
  bool saving = false;

  /// True once [load] has finished at least once, success or failure, so
  /// the screen can tell "still fetching" apart from "nothing saved yet".
  bool loaded = false;

  /// The last message the backend refused a request with, or null when
  /// the screen has nothing to show. Safe to display directly.
  String? error;

  /// The pin's coordinates formatted for the readout under the map, for
  /// example "6.90940, 79.89400".
  String get coordinatesLabel =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

  /// Fetches the saved home point. Called once when the screen opens.
  /// When nothing is saved yet the pin falls back to Colombo so the map
  /// has somewhere sensible to centre on.
  Future<void> load() async {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      error = 'Please sign in again.';
      notifyListeners();
      return;
    }

    loading = true;
    error = null;
    notifyListeners();

    try {
      final saved = await api.getHomePoint(token);
      if (saved != null) {
        latitude = saved.latitude;
        longitude = saved.longitude;
        address = saved.address;
        hasSaved = true;
      } else {
        latitude = defaultLatitude;
        longitude = defaultLongitude;
        address = null;
        hasSaved = false;
      }
    } on HomePointApiException catch (e) {
      error = e.message;
    } finally {
      loading = false;
      loaded = true;
      notifyListeners();
    }
  }

  /// Moves the pin to a new spot. The old address is cleared because it
  /// no longer matches the new coordinates — the screen can look up a
  /// fresh address afterwards if it wants to.
  void moveTo(double latitude, double longitude) {
    this.latitude = latitude;
    this.longitude = longitude;
    address = null;
    notifyListeners();
  }

  /// Sends the current pin to the backend. Returns true on success. A
  /// second tap while the first save is still in flight is ignored.
  Future<bool> save() async {
    if (saving) return false;

    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      error = 'Please sign in again.';
      notifyListeners();
      return false;
    }

    saving = true;
    error = null;
    notifyListeners();

    try {
      final saved = await api.saveHomePoint(
        token: token,
        latitude: latitude,
        longitude: longitude,
        address: address,
      );
      latitude = saved.latitude;
      longitude = saved.longitude;
      address = saved.address;
      hasSaved = true;
      return true;
    } on HomePointApiException catch (e) {
      error = e.message;
      return false;
    } catch (_) {
      error = 'Could not save your home point. Please try again.';
      return false;
    } finally {
      saving = false;
      notifyListeners();
    }
  }
}

/// App-wide instance the home point screen listens to.
final homePointController = HomePointController();
