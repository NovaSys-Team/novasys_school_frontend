import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/routes.dart';
import '../../auth/controllers/demo_auth_controller.dart';
import '../controllers/driver_search_controller.dart';
import '../models/driver_search.dart';
import 'driver_search_widgets.dart';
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
  String _child = '';
  int? _grade;
  late String _school = widget.driver.schools.first;
  late String _pickup = parentDriverSearch.suggestedPickup;
  late String _dropOff = DriverSearchController.dropOffPins(_school).first;
  SeatTrip _trip = SeatTrip.bothWays;
  MemoryImage? _photoPreview;
  bool _sending = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quote = parentDriverSearch.quoteFor(
      widget.driver,
      school: _school,
      pickup: _pickup,
      dropOff: _dropOff,
      trip: _trip,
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
                      decoration: _field('Child’s name'),
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      enabled: !_sending,
                      validator: SeatRequestDetails.requiredField,
                      onSaved: (value) => _child = value!.trim(),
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
                                _dropOff = DriverSearchController.dropOffPins(
                                  value,
                                ).first;
                              });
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
                    const Icon(
                      Icons.location_on,
                      color: paymentCoral,
                      size: 34,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pickup & drop-off points',
                            style: theme.textTheme.bodySmall,
                          ),
                          Text(_pickup, style: theme.textTheme.titleMedium),
                          Text(_dropOff, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _sending ? null : _editPins,
                      child: const Text('Edit pin'),
                    ),
                  ],
                ),
              ),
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
              _FeeCard(school: _school, trip: _trip, quote: quote),
              if ((_error ?? blocked) case final error?)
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
            onPressed: _sending || blocked != null ? null : _submit,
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
    var pickup = _pickup;
    var dropOff = _dropOff;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Edit pins'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(labelText: 'Pickup point'),
                  initialValue: pickup,
                  isExpanded: true,
                  items: [
                    for (final pin in DriverSearchController.pickupPins)
                      DropdownMenuItem(
                        value: pin,
                        child: Text(pin, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (value) => update(() => pickup = value ?? pickup),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(
                    labelText: 'Drop-off point',
                  ),
                  initialValue: dropOff,
                  isExpanded: true,
                  items: [
                    for (final pin in DriverSearchController.dropOffPins(
                      _school,
                    ))
                      DropdownMenuItem(
                        value: pin,
                        child: Text(pin, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (value) =>
                      update(() => dropOff = value ?? dropOff),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save pins'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    setState(() {
      _pickup = pickup;
      _dropOff = dropOff;
    });
  }

  Future<void> _submit() async {
    if (_sending || !_form.currentState!.validate()) return;
    _form.currentState!.save();
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    final error = await parentDriverSearch.submit(
      widget.driver,
      widget.parent,
      SeatRequestDetails(
        childName: _child,
        grade: _grade!,
        school: _school,
        pickup: _pickup,
        dropOff: _dropOff,
        trip: _trip,
        photo: _photoPreview?.bytes,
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
}

class _FeeCard extends StatelessWidget {
  const _FeeCard({
    required this.school,
    required this.trip,
    required this.quote,
  });

  final String school;
  final SeatTrip trip;
  final SeatQuote quote;

  @override
  Widget build(BuildContext context) {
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
                children: [Text('Home → $school'), Text(distance)],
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
