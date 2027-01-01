import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/routes.dart';
import '../../auth/widgets/busy_label.dart';
import '../controllers/driver_search_controller.dart';
import '../controllers/student_controller.dart';
import '../models/driver_search.dart';
import '../services/student_api.dart';
import '../widgets/child_widgets.dart';
import '../widgets/driver_search_widgets.dart';
import '../widgets/payment_widgets.dart';
import 'seat_location_page.dart';

/// Asks the parent for the pickup and drop-off points, starting from [start].
/// Returns null when they back out.
///
/// This is the seat request flow's own map picker - the very same screen, not a
/// second one. A widget test drives it with counted pumps rather than
/// pumpAndSettle, because it draws live map tiles.
Future<SeatLocations?> openSeatLocationPicker(
  BuildContext context,
  String school,
  SeatLocations start,
) => Navigator.of(context).push<SeatLocations>(
  MaterialPageRoute<SeatLocations>(
    builder: (_) => SeatLocationPage(school: school, initial: start),
  ),
);

/// Adds a child, or edits one the parent already has.
///
/// One screen in two modes: [child] is null when adding. The fields and their
/// layout follow SeatRequestForm so the two read as the same app, and the
/// pickup and drop-off pins are set with the very same [SeatLocationPage].
class ChildFormPage extends StatelessWidget {
  const ChildFormPage({super.key, this.child});

  /// The child being edited, or null when adding a new one.
  final Child? child;

  @override
  Widget build(BuildContext context) =>
      PaymentTheme(child: _ChildFields(child: child));
}

class _ChildFields extends StatefulWidget {
  const _ChildFields({this.child});

  final Child? child;

  @override
  State<_ChildFields> createState() => _ChildFieldsState();
}

class _ChildFieldsState extends State<_ChildFields> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.child?.fullName ?? '');
  late final _school = TextEditingController(text: widget.child?.school ?? '');
  late final _healthNote = TextEditingController(
    text: widget.child?.healthNote ?? '',
  );

  late int? _grade = widget.child?.grade;

  /// Null until the parent has set the points. For a child being edited they
  /// come from what the backend already holds.
  late SeatLocation? _pickup = _locationOf(
    widget.child?.pickupAddress,
    widget.child?.pickupLatitude,
    widget.child?.pickupLongitude,
  );
  late SeatLocation? _dropOff = _locationOf(
    widget.child?.dropoffAddress,
    widget.child?.dropoffLatitude,
    widget.child?.dropoffLongitude,
  );

  bool _saving = false;
  String? _error;

  bool get _editing => widget.child != null;

  @override
  void dispose() {
    _name.dispose();
    _school.dispose();
    _healthNote.dispose();
    super.dispose();
  }

  static SeatLocation? _locationOf(String? address, double? lat, double? lng) {
    if (address == null || lat == null || lng == null) return null;
    final location = SeatLocation(address, LatLng(lat, lng));
    return location.isValid ? location : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pinsSet = _pickup != null && _dropOff != null;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.colorScheme.surface,
        leading: const ChildBackButton(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _editing ? 'Edit child' : 'Add a child',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              _editing ? 'Update your child’s details' : 'Your child’s details',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Form(
          key: _form,
          child: DriverSearchBody(
            children: [
              TextFormField(
                controller: _name,
                decoration: _field('Child’s name'),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                enabled: !_saving,
                maxLength: ChildDetails.maxNameLength,
                validator: _required,
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      decoration: _field('Grade'),
                      initialValue: _grade,
                      isExpanded: true,
                      items: [
                        for (
                          var grade = ChildDetails.minGrade;
                          grade <= ChildDetails.maxGrade;
                          grade++
                        )
                          DropdownMenuItem(
                            value: grade,
                            child: Text('Grade $grade'),
                          ),
                      ],
                      validator: (grade) => grade == null ? 'Required' : null,
                      onChanged: _saving
                          ? null
                          : (value) => setState(() => _grade = value),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _school,
                      decoration: _field('School'),
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      enabled: !_saving,
                      maxLength: ChildDetails.maxSchoolLength,
                      validator: _required,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              PaymentCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      color: pinsSet
                          ? paymentCoral
                          : theme.colorScheme.outlineVariant,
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
                          if (pinsSet) ...[
                            Text(
                              _pickup!.address,
                              style: theme.textTheme.titleMedium,
                            ),
                            Text(
                              _dropOff!.address,
                              style: theme.textTheme.bodySmall,
                            ),
                          ] else
                            Text(
                              'Not set yet',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _saving ? null : _editPins,
                      child: Text(pinsSet ? 'Edit pin' : 'Set pins'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _healthNote,
                decoration: _field('Health note (optional)').copyWith(
                  helperText:
                      'Allergies, medication, anything the driver should know',
                  helperMaxLines: 2,
                  alignLabelWithHint: true,
                ),
                enabled: !_saving,
                maxLines: 4,
                maxLength: ChildDetails.maxHealthNoteLength,
                textCapitalization: TextCapitalization.sentences,
              ),
              if (_error case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    message,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              if (_editing)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextButton.icon(
                    onPressed: _saving ? null : _confirmRemove,
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove this child'),
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: RequestFooter(
        children: [
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: BusyLabel(
              busy: _saving,
              label: _editing ? 'Save changes' : 'Add child',
              busyLabel: _editing ? 'Saving…' : 'Adding…',
            ),
          ),
        ],
      ),
    );
  }

  /// Same field decoration as SeatRequestForm, so the forms match.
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

  static String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;

  /// Opens the very same map picker the seat request flow uses.
  ///
  /// With no pins yet it opens centred on the suggested pickup point and the
  /// school's gate, purely as a starting position: nothing is saved until the
  /// parent confirms in the picker.
  Future<void> _editPins() async {
    FocusScope.of(context).unfocus();
    final school = _school.text.trim();
    final start = (
      pickup: _pickup ?? parentDriverSearch.suggestedPickupLocation,
      dropOff: _dropOff ?? parentDriverSearch.defaultDropOff(school),
    );
    final result = await openSeatLocationPicker(context, school, start);
    if (!mounted || result == null) return;
    setState(() {
      _pickup = result.pickup;
      _dropOff = result.dropOff;
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    final pickup = _pickup;
    final dropOff = _dropOff;
    if (pickup == null || dropOff == null) {
      setState(() => _error = 'Set the pickup and drop-off points.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });

    final details = ChildDetails(
      fullName: _name.text,
      school: _school.text,
      grade: _grade!,
      pickupAddress: pickup.address,
      pickupLatitude: pickup.point.latitude,
      pickupLongitude: pickup.point.longitude,
      dropoffAddress: dropOff.address,
      dropoffLatitude: dropOff.point.latitude,
      dropoffLongitude: dropOff.point.longitude,
      healthNote: _healthNote.text,
    );

    final child = widget.child;
    final failure = child == null
        ? await parentStudents.add(details)
        : await parentStudents.edit(child.id, details);

    if (!mounted) return;
    if (failure != null) {
      // The backend's own words, for example a field it refused.
      setState(() {
        _saving = false;
        _error = failure;
      });
      return;
    }
    _leave(child == null ? 'Child added.' : 'Changes saved.');
  }

  /// Asks before removing, and says plainly what removing does.
  Future<void> _confirmRemove() async {
    final child = widget.child;
    if (child == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Remove this child?'),
        content: Text(
          '${child.fullName} will be removed from your list of children. '
          'You will no longer be able to request a seat or mark them absent.\n\n'
          'Past trips and invoices are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialog).colorScheme.error,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    final failure = await parentStudents.remove(child.id);
    if (!mounted) return;
    if (failure != null) {
      setState(() {
        _saving = false;
        _error = failure;
      });
      return;
    }
    _leave('${child.fullName} was removed.');
  }

  /// Goes back to the list and says what happened.
  void _leave(String message) {
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(AppRoutes.children);
    }
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }
}
