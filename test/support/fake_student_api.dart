import 'package:novasys_school_frontend/features/parent/controllers/student_controller.dart';
import 'package:novasys_school_frontend/features/parent/services/student_api.dart';

/// Puts a fresh controller, backed by a fresh [FakeStudentApi], in place of the
/// global one every "my children" screen reads, and waits for it to load.
///
/// CALL THIS FROM setUp, or from a plain test() - NEVER from inside a
/// testWidgets body. StudentController._load awaits Future.delayed(zero) so it
/// can notify its listeners after the frame in progress, and inside testWidgets
/// a real timer only fires while the test pumps. Awaiting the load before the
/// first pump therefore waits for a timer that nothing will ever advance, and
/// the test hangs until the ten minute timeout. setUp runs outside that fake
/// clock, so the timer fires normally there - which is why the payment tests
/// build their fake in setUp as well.
///
/// [delay] is how long a write takes to answer. A widget test that wants to see
/// the "Adding…" spinner needs one; a plain controller test does not.
/// [failure] makes the first load fail, for the error state.
Future<FakeStudentApi> useFakeStudents({
  bool seed = true,
  Duration delay = Duration.zero,
  StudentApiException? failure,
}) async {
  final api = FakeStudentApi(seed: seed)
    ..delay = delay
    ..failure = failure;
  parentStudents.api = api;
  parentStudents.reset();
  await parentStudents.reload();
  return api;
}

/// A stand-in for the backend in "my children" tests.
///
/// It answers like the real `/api/parent/students` endpoints, including the two
/// behaviours that matter: a child of another parent is reported as 404 exactly
/// like one that does not exist, and DELETE is a SOFT delete - the row stays in
/// [rows] and only stops being listed.
class FakeStudentApi extends StudentApi {
  FakeStudentApi({bool seed = true}) {
    if (seed) {
      rows.addAll([
        _make(
          id: 1,
          fullName: 'Sanuli Perera',
          school: 'Visakha',
          grade: 5,
          healthNote: 'Peanut allergy',
        ),
        _make(
          id: 2,
          fullName: 'Kavin Perera',
          school: 'Royal',
          grade: 2,
        ),
      ]);
      _nextId = 3;
    }
  }

  /// Every row the "server" holds, removed ones included, so a test can prove
  /// a soft delete kept the record.
  final rows = <Child>[];

  /// Every write, in order.
  final addCalls = <ChildDetails>[];
  final editCalls = <({int id, ChildDetails details})>[];
  final removeCalls = <int>[];

  /// When set, every call fails with this.
  StudentApiException? failure;

  /// How long each call takes to answer.
  Duration delay = Duration.zero;

  int _nextId = 1;

  static Child _make({
    required int id,
    required String fullName,
    required String school,
    required int grade,
    String? healthNote,
    bool active = true,
  }) => Child(
    id: id,
    fullName: fullName,
    school: school,
    grade: grade,
    pickupAddress: '42 Lake Drive, Rajagiriya',
    pickupLatitude: 6.90616,
    pickupLongitude: 79.90425,
    dropoffAddress: '$school main gate',
    dropoffLatitude: 6.89535,
    dropoffLongitude: 79.85631,
    healthNote: healthNote,
    active: active,
    createdAt: DateTime(2026, 12, 1),
  );

  Child _fromDetails(int id, ChildDetails details, {bool active = true}) {
    final note = (details.healthNote ?? '').trim();
    return Child(
      id: id,
      fullName: details.fullName.trim(),
      school: details.school.trim(),
      grade: details.grade,
      pickupAddress: details.pickupAddress.trim(),
      pickupLatitude: details.pickupLatitude,
      pickupLongitude: details.pickupLongitude,
      dropoffAddress: details.dropoffAddress.trim(),
      dropoffLatitude: details.dropoffLatitude,
      dropoffLongitude: details.dropoffLongitude,
      healthNote: note.isEmpty ? null : note,
      active: active,
      createdAt: DateTime(2026, 12, 1),
    );
  }

  Future<void> _answer() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (failure case final error?) throw error;
  }

  /// The same checks the backend makes, so an error-message test is realistic.
  void _validate(ChildDetails details) {
    final problems = <String>[
      if (details.fullName.trim().isEmpty) 'fullName: Full name is required',
      if (details.fullName.trim().length > 160)
        'fullName: Full name must be at most 160 characters',
      if (details.school.trim().isEmpty) 'school: School is required',
      if (details.grade < 1 || details.grade > 13)
        'grade: Grade must be between 1 and 13',
      if ((details.healthNote ?? '').trim().length > 500)
        'healthNote: Health note must be at most 500 characters',
    ]..sort();
    if (problems.isNotEmpty) {
      throw StudentApiException(problems.join('; '), statusCode: 400);
    }
  }

  int _indexOfActive(int id) =>
      rows.indexWhere((row) => row.id == id && row.active);

  @override
  Future<List<Child>> children() async {
    await _answer();
    return [
      for (final row in rows)
        if (row.active) row,
    ];
  }

  @override
  Future<Child> child(int id) async {
    await _answer();
    final index = _indexOfActive(id);
    if (index < 0) {
      throw StudentApiException('That child was not found.', statusCode: 404);
    }
    return rows[index];
  }

  @override
  Future<Child> add(ChildDetails details) async {
    await _answer();
    _validate(details);
    addCalls.add(details);
    final child = _fromDetails(_nextId++, details);
    rows.add(child);
    return child;
  }

  @override
  Future<Child> edit(int id, ChildDetails details) async {
    await _answer();
    _validate(details);
    final index = _indexOfActive(id);
    if (index < 0) {
      throw StudentApiException('That child was not found.', statusCode: 404);
    }
    editCalls.add((id: id, details: details));
    final child = _fromDetails(id, details);
    rows[index] = child;
    return child;
  }

  @override
  Future<void> remove(int id) async {
    await _answer();
    final index = _indexOfActive(id);
    if (index < 0) {
      throw StudentApiException('That child was not found.', statusCode: 404);
    }
    removeCalls.add(id);
    // A SOFT delete, like the backend: the row stays, only the flag changes.
    final row = rows[index];
    rows[index] = _make(
      id: row.id,
      fullName: row.fullName,
      school: row.school,
      grade: row.grade ?? 1,
      healthNote: row.healthNote,
      active: false,
    );
  }
}
