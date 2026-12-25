import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/student_api.dart';

/// The parent's own children, backed by the real NovaSys backend.
///
/// The list screen reads [children] inside its build method, so what the
/// backend sent is cached here and handed back without waiting. The first read
/// starts the load, and the screen repaints when the answer arrives - the same
/// arrangement as [PaymentController].
class StudentController extends ChangeNotifier {
  StudentController({StudentApi? api}) : api = api ?? StudentApi();

  /// The backend client. Settable so a test can put a fake in its place
  /// without replacing the controller the screens are already listening to,
  /// the same way parentPayments.api works.
  StudentApi api;

  List<Child> _children = [];

  bool loading = false;

  /// The backend's own words when a load failed, or null.
  String? error;

  /// True while an add, edit or remove is in flight, so a form can disable
  /// itself and show a spinner.
  bool saving = false;

  int _generation = 0;
  bool _disposed = false;

  /// True once a load has been started, so a failed one is not retried on
  /// every repaint.
  bool _attempted = false;

  /// The load already running, if there is one.
  Future<void>? _inFlight;

  List<Child> get children {
    _ensureLoaded();
    return List.unmodifiable(_children);
  }

  /// True when the backend has answered and the parent has nobody yet. False
  /// while loading or after a failure, so the screen does not flash the empty
  /// state before the real answer arrives.
  bool get isEmpty => _attempted && !loading && error == null && _children.isEmpty;

  /// Forgets everything on screen and fetches it again.
  void reset() {
    _generation++;
    _children = [];
    loading = false;
    saving = false;
    error = null;
    _attempted = false;
    // Anything still in flight belongs to the state just thrown away.
    _inFlight = null;
    notifyListeners();
  }

  /// Loads the parent's children.
  ///
  /// When a load is already running this JOINS it instead of returning early,
  /// so awaiting reload() always waits for an answer.
  Future<void> reload() {
    final running = _inFlight;
    if (running != null) return running;

    late final Future<void> run;
    run = _load().whenComplete(() {
      if (identical(_inFlight, run)) _inFlight = null;
    });
    _inFlight = run;
    return run;
  }

  Future<void> _load() async {
    final generation = ++_generation;
    _attempted = true;
    loading = true;
    error = null;

    // A screen may ask for data while it is painting, and notifying listeners
    // during a build is not allowed, so the first repaint waits for the frame
    // in progress to finish.
    await Future<void>.delayed(Duration.zero);
    if (_stale(generation)) return;
    notifyListeners();

    try {
      final rows = await api.children();
      if (_stale(generation)) return;
      _children = rows;
    } on StudentApiException catch (failure) {
      if (_stale(generation)) return;
      // The backend's own words, so the screen can show what really went wrong.
      error = failure.message;
      _children = [];
    }

    loading = false;
    notifyListeners();
  }

  /// Adds a child. Returns null on success, or the backend's message.
  Future<String?> add(ChildDetails details) =>
      _save(() => api.add(details));

  /// Edits a child. Returns null on success, or the backend's message.
  Future<String?> edit(int id, ChildDetails details) =>
      _save(() => api.edit(id, details));

  /// Removes a child from the parent's list. Returns null on success, or the
  /// backend's message.
  ///
  /// The backend keeps the row and only marks it inactive, so nothing that
  /// already refers to the child breaks. It simply stops being listed.
  Future<String?> remove(int id) => _save(() => api.remove(id));

  /// Runs one write, then loads the list again so the screen shows what the
  /// backend now holds rather than a guess.
  Future<String?> _save(Future<void> Function() write) async {
    if (saving) return null;
    saving = true;
    notifyListeners();
    try {
      await write();
    } on StudentApiException catch (failure) {
      saving = false;
      notifyListeners();
      return failure.message;
    }
    saving = false;
    // Drop any earlier failure: the list is about to be read fresh.
    _attempted = false;
    notifyListeners();
    await reload();
    return null;
  }

  bool _stale(int generation) => _disposed || generation != _generation;

  void _ensureLoaded() {
    if (_disposed || _attempted || loading) return;
    unawaited(reload());
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The instance every "my children" screen reads. It is a plain variable, not
/// a final one, so a test can put a controller built on a fake API in its
/// place.
StudentController parentStudents = StudentController();
