import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/routes.dart';
import '../../auth/controllers/demo_auth_controller.dart';
import '../controllers/driver_search_controller.dart';
import '../controllers/student_controller.dart';
import '../models/driver_search.dart';
import '../services/road_route_api.dart';
import '../services/student_api.dart';
import '../views/seat_location_page.dart';
import 'driver_search_widgets.dart';
import 'home_route_card.dart';
import 'payment_widgets.dart';

class SeatRequestForm extends StatelessWidget {
  const SeatRequestForm({super.key, required this.driverId});

  final String driverId;

  @override
  Widget build(BuildContext context) {
    final driver = parentDriverSearch.driverById(driverId);
    return PaymentTheme(
      child: driver == null
          ? Scaffold(
              appBar: AppBar(
                title: const Text('Request a seat'),
                leading: const RequestBackButton(),
              ),
              body: const Center(child: Text('This driver is unavailable.')),
            )
          : _RequestFields(driver: driver, parent: demoAuth.email),
    );
  }
}

class _RequestFields extends StatefulWidget {
  const _RequestFields({required this.driver, required this.parent});

  final SchoolDriver driver;
  final String parent;

  @override
  State<_RequestFields> createState() => _RequestFieldsState();
}

class _RequestFieldsState extends State<_RequestFields> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  int? _grade;
  late String _school = widget.driver.schools.first;

  /// Null until the parent places the pin or picks a saved child: a home is
  /// never guessed.
  SeatLocation? _pickup;
  late SeatLocation _dropOff = parentDriverSearch.defaultDropOff(_school);
  SeatTrip _trip = SeatTrip.bothWays;
  MemoryImage? _photoPreview;
  bool _sending = false;
  String? _error;

  /// The parent's saved children, read fresh for whoever is signed in.
  List<Child> _children = const [];

  /// The saved child this request is for, or null for a new one.
  Child? _child;

  /// True while the saved child's own school is used. It becomes false when
  /// the parent chooses a school, or this driver does not go to theirs.
  bool _keepsSchool = false;
  bool _schoolChosen = false;

  /// Why this request cannot be sent yet: the van does not go to the saved
  /// child's school, and the parent has not chosen another one.
  String? get _schoolProblem => _child == null || _keepsSchool || _schoolChosen
      ? null
      : '${widget.driver.name} does not go to ${_child!.school}. '
            'Choose another driver, or another school.';

  /// The driver's name for [school]: "Visakha" serves "Visakha Vidyalaya".
  String? _servedSchool(String school) {
    final name = school.trim().toLowerCase();
    for (final served in widget.driver.schools) {
      final short = served.toLowerCase();
      if (name == short || name.startsWith('$short ')) return served;
    }
    return null;
  }

  /// The road from the pickup point to the school, or why there is none.
  RoadRoute? _route;
  String? _routeProblem;

  /// Counts the lookups, so a slow answer for an old pin is ignored.
  int _routeLookup = 0;

  Future<void> _findRoute() async {
    final lookup = ++_routeLookup;
    final pickup = _pickup;
    setState(() {
      _route = null;
      _routeProblem = null;
    });
    if (pickup == null) return;
    RoadRoute? route;
    String? problem;
    try {
      route = await roadRoutes.find(pickup.point, _dropOff.point);
    } on RoadRouteException catch (error) {
      problem = error.message;
    }
    if (!mounted || lookup != _routeLookup) return;
    setState(() {
      _route = route;
      _routeProblem = problem;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadChildren());
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _loadChildren() async {
    await parentStudents.reload();
    if (mounted) setState(() => _children = parentStudents.children);
  }

  /// Fills the form from a saved child, or empties it for a new one.
  void _choose(Child? child) {
    final served = child == null ? null : _servedSchool(child.school);
    setState(() {
      _child = child;
      _keepsSchool = served != null;
      _schoolChosen = false;
      _error = null;
      _name.text = child?.fullName ?? '';
      _grade = child?.grade;
      _pickup = child == null
          ? null
          : SeatLocation(
              child.pickupAddress,
              LatLng(child.pickupLatitude, child.pickupLongitude),
            );
      _school = served ?? widget.driver.schools.first;
      _dropOff = child == null || served == null
          ? parentDriverSearch.defaultDropOff(_school)
          : SeatLocation(
              child.dropoffAddress,
              LatLng(child.dropoffLatitude, child.dropoffLongitude),
            );
    });
    _findRoute();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pickup = _pickup;
    final quote = pickup == null
        ? null
        : parentDriverSearch.quoteFor(
            widget.driver,
            school: _school,
            pickup: pickup.address,
            dropOff: _dropOff.address,
            pickupLocation: pickup,
            dropOffLocation: _dropOff,
            trip: _trip,
            roadKilometres: _route?.kilometres,
          );
    final blocked = parentDriverSearch.requestError(
      widget.driver,
      widget.parent,
    );
    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.colorScheme.surface,
        leading: const RequestBackButton(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Request to ${widget.driver.name}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            Text('Your child’s details', style: theme.textTheme.bodySmall),
          ],
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Form(
          key: _form,
          child: DriverSearchBody(
            children: [
              if (_children.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final child in _children)
                      ChoiceChip(
                        label: Text(child.fullName),
                        selected: _child?.id == child.id,
                        onSelected: _sending ? null : (_) => _choose(child),
                      ),
                    ChoiceChip(
                      label: const Text('New child'),
                      selected: _child == null,
                      onSelected: _sending ? null : (_) => _choose(null),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(64, 64),
                      padding: const EdgeInsets.all(8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _sending ? null : _selectPhoto,
                    child: _photoPreview == null
                        ? const Column(
                            children: [
                              Icon(Icons.photo_camera_outlined, size: 20),
                              Text('Photo'),
                            ],
                          )
                        : CircleAvatar(
                            radius: 22,
                            backgroundImage: _photoPreview,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _name,
                      decoration: _field('Child’s name'),
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      enabled: !_sending,
                      validator: SeatRequestDetails.requiredField,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      key: ValueKey('grade-${_child?.id}'),
                      decoration: _field('Grade'),
                      initialValue: _grade,
                      isExpanded: true,
                      items: [
                        for (var grade = 1; grade <= 13; grade++)
                          DropdownMenuItem(
                            value: grade,
                            child: Text('Grade $grade'),
                          ),
                      ],
                      validator: (grade) => grade == null ? 'Required' : null,
                      onChanged: _sending
                          ? null
                          : (value) => setState(() => _grade = value),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('school-${_child?.id}'),
                      decoration: _field('School'),
                      initialValue: _school,
                      isExpanded: true,
                      items: [
                        for (final school in widget.driver.schools)
                          DropdownMenuItem(
                            value: school,
                            child: Text(
                              school,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _sending
                          ? null
                          : (value) {
                              if (value == null) return;
                              setState(() {
                                _school = value;
                                _schoolChosen = true;
                                _keepsSchool = false;
                                _error = null;
                                _dropOff = parentDriverSearch.defaultDropOff(
                                  value,
                                );
                              });
                              _findRoute();
                            },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              PaymentCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      color: pickup == null
                          ? theme.colorScheme.outlineVariant
                          : paymentCoral,
                      size: 34,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pickup & drop-off point',
                            style: theme.textTheme.bodySmall,
                          ),
                          Text(
                            pickup?.address ?? 'Set your home pickup point',
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            'Drop-off: ${_dropOff.address}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _sending ? null : _editPins,
                      child: Text(pickup == null ? 'Set pin' : 'Edit pin'),
                    ),
                  ],
                ),
              ),
              if (pickup != null) ...[
                const SizedBox(height: 12),
                HomeRouteCard(
                  home: pickup.point,
                  school: _dropOff.point,
                  route: _route,
                  message: _routeProblem,
                  onRetry: _findRoute,
                ),
              ],
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      for (final trip in SeatTrip.values)
                        Expanded(
                          child: Semantics(
                            selected: trip == _trip,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: theme.colorScheme.onSurface,
                                backgroundColor: trip == _trip
                                    ? theme.colorScheme.surface
                                    : null,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: _sending
                                  ? null
                                  : () => setState(() => _trip = trip),
                              child: Text(
                                trip.label,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _FeeCard(
                school: _school,
                trip: _trip,
                quote: quote,
                roadKilometres: _route?.kilometres,
              ),
              if ((_schoolProblem ?? _error ?? blocked) case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    error,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              if (parentDriverSearch.requestFor(widget.driver, widget.parent) !=
                  null)
                TextButton(
                  onPressed: () => context.pushReplacement(
                    '${AppRoutes.seatRequests}/${widget.driver.id}',
                  ),
                  child: const Text('View request status'),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: RequestFooter(
        children: [
          FilledButton(
            onPressed: _sending || blocked != null || _schoolProblem != null
                ? null
                : _submit,
            child: _sending
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: 'Sending request',
                    ),
                  )
                : const Text('Send request'),
          ),
        ],
      ),
    );
  }

  InputDecoration _field(String label) {
    final colors = Theme.of(context).colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: colors.surface,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: colors.primary),
      ),
    );
  }

  Future<void> _selectPhoto() async {
    try {
      final bytes = await demoAuth.pickProfilePhoto(ImageSource.gallery);
      if (bytes == null || !mounted) return;
      setState(() {
        _photoPreview = MemoryImage(bytes);
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not open the selected photo.');
      }
    }
  }

  Future<void> _editPins() async {
    FocusScope.of(context).unfocus();
    final result = await Navigator.of(context).push<SeatLocations>(
      MaterialPageRoute<SeatLocations>(
        builder: (_) => SeatLocationPage(
          school: _school,
          pickupIsSuggestion: _pickup == null,
          initial: (
            pickup: _pickup ?? parentDriverSearch.suggestedPickupLocation,
            dropOff: _dropOff,
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _pickup = result.pickup;
      _dropOff = result.dropOff;
      _error = null;
    });
    _findRoute();
  }

  Future<void> _submit() async {
    if (_sending || !_form.currentState!.validate()) return;
    final pickup = _pickup;
    if (pickup == null) {
      setState(() => _error = 'Set your home pickup point first.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    // The child and their pickup point are saved first: the van needs them.
    final notSaved = await _saveChild(pickup);
    if (!mounted) return;
    if (notSaved != null) {
      setState(() {
        _sending = false;
        _error = notSaved;
      });
      return;
    }
    final error = await parentDriverSearch.submit(
      widget.driver,
      widget.parent,
      SeatRequestDetails(
        childName: _name.text.trim(),
        grade: _grade!,
        school: _school,
        pickup: pickup.address,
        dropOff: _dropOff.address,
        pickupLocation: pickup,
        dropOffLocation: _dropOff,
        trip: _trip,
        photo: _photoPreview?.bytes,
        roadKilometres: _route?.kilometres,
      ),
    );
    if (!mounted) return;
    if (error == null) {
      context.pushReplacement('${AppRoutes.seatRequests}/${widget.driver.id}');
    } else {
      setState(() {
        _sending = false;
        _error = error;
      });
    }
  }

  /// Saves the child and their pickup point to the backend. Returns null when
  /// saved, or the backend's message.
  ///
  /// A name the parent has already saved updates that child, so trying again
  /// after a failure never adds the same child twice.
  Future<String?> _saveChild(SeatLocation pickup) async {
    await parentStudents.reload();
    if (parentStudents.error case final message?) return message;

    final name = _name.text.trim();
    Child? saved;
    for (final child in parentStudents.children) {
      final match = _child == null
          ? child.fullName.trim().toLowerCase() == name.toLowerCase()
          : child.id == _child!.id;
      if (match) saved = child;
    }

    final details = ChildDetails(
      fullName: name,
      school: _keepsSchool ? _child!.school : _school,
      grade: _grade!,
      pickupAddress: pickup.address,
      pickupLatitude: pickup.point.latitude,
      pickupLongitude: pickup.point.longitude,
      dropoffAddress: _dropOff.address,
      dropoffLatitude: _dropOff.point.latitude,
      dropoffLongitude: _dropOff.point.longitude,
      // This form does not ask about health, so what is saved must stay.
      healthNote: saved?.healthNote,
    );
    return saved == null
        ? parentStudents.add(details)
        : parentStudents.edit(saved.id, details);
  }
}

class _FeeCard extends StatelessWidget {
  const _FeeCard({
    required this.school,
    required this.trip,
    required this.quote,
    this.roadKilometres,
  });

  final String school;
  final SeatTrip trip;

  /// One way by road, once it is known.
  final double? roadKilometres;

  /// Null until the pickup point is set: the fee depends on the distance.
  final SeatQuote? quote;

  @override
  Widget build(BuildContext context) {
    final quote = this.quote;
    if (quote == null) {
      return const DecoratedBox(
        decoration: BoxDecoration(
          color: Color(0xFF0D3939),
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Set the pickup point to see your monthly fee.',
            style: TextStyle(color: Color(0xFFD2E7E4), fontSize: 14),
          ),
        ),
      );
    }
    final distance = '${quote.kilometres.toStringAsFixed(1)} km';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF0D3939),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DefaultTextStyle(
          style: const TextStyle(
            color: Color(0xFFD2E7E4),
            fontSize: 14,
            height: 1.4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 16,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text('Home → $school'),
                  Text(
                    roadKilometres == null
                        ? distance
                        : '${roadKilometres!.toStringAsFixed(1)} km each way',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '$distance × ${requestMoney(quote.rate)} per km · ${trip.label}',
              ),
              const Divider(color: Color(0xFF39605D)),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'Monthly fee',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      requestMoney(quote.monthlyFee),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
