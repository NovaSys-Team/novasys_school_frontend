import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../../core/widgets/pin_map.dart';
import '../controllers/driver_search_controller.dart';
import '../models/driver_search.dart';
import '../widgets/payment_widgets.dart';

/// Where the van picks a child up, on the same map as the driver's home
/// point: the parent drags the map under the pin and may name the address.
/// The drop-off is the child's school.
///
/// The school's place is fixed when the app knows the school. For any other
/// school the parent can put it right, because the van's route needs it.
class SeatLocationPage extends StatefulWidget {
  const SeatLocationPage({
    super.key,
    required this.school,
    required this.initial,
    this.pickupIsSuggestion = false,
  });

  final String school;
  final SeatLocations initial;

  /// True when [initial]'s pickup is only somewhere to open the map. The pin
  /// then starts where the parent is, and they must move it or be located
  /// before confirming, so a made-up address is never saved as a home.
  final bool pickupIsSuggestion;

  @override
  State<SeatLocationPage> createState() => _SeatLocationPageState();
}

class _SeatLocationPageState extends State<SeatLocationPage> {
  static const _teal = Color(0xFF0A7C70);
  static const _coral = Color(0xFFB64A34);

  final _map = MapController();
  final _mapKey = GlobalKey<PinMapState>();
  late SeatLocation? _pickup = widget.pickupIsSuggestion
      ? null
      : widget.initial.pickup;
  late SeatLocation _dropOff = widget.initial.dropOff;
  late final _address = TextEditingController(text: _realAddress(_pickup));

  /// Set once the parent types an address, so moving the pin keeps it.
  bool _addressTyped = false;

  /// True while the pin stands for the school instead of the home.
  bool _placingSchool = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startWhereTheyAre());
  }

  @override
  void dispose() {
    _address.dispose();
    _map.dispose();
    super.dispose();
  }

  /// Shows the location dot. With no home yet, the pin also starts there,
  /// unless the parent has already moved it.
  Future<void> _startWhereTheyAre() async {
    final here = await _mapKey.currentState?.locate();
    if (!mounted || here == null) return;
    if (_pickup == null && !_placingSchool) _mapKey.currentState?.moveTo(here);
  }

  static String _realAddress(SeatLocation? location) =>
      location == null || DriverSearchController.isCoordinates(location.address)
      ? ''
      : location.address;

  void _moved(LatLng point) {
    if (_placingSchool) {
      setState(() => _dropOff = SeatLocation(_dropOff.address, point));
      return;
    }
    final location = parentDriverSearch.locationAt(point, widget.school);
    setState(() {
      _pickup = location;
      if (!_addressTyped) _address.text = _realAddress(location);
    });
  }

  /// Gives the pin to the school, or back to the home.
  void _toggleSchool() {
    setState(() => _placingSchool = !_placingSchool);
    final target = _placingSchool
        ? _dropOff.point
        : (_pickup ?? widget.initial.pickup).point;
    _map.move(target, _map.camera.zoom);
  }

  void _confirm() {
    final pickup = _pickup;
    if (pickup == null) return;
    final typed = _address.text.trim();
    Navigator.pop<SeatLocations>(context, (
      pickup: typed.isEmpty
          ? parentDriverSearch.locationAt(pickup.point, widget.school)
          : SeatLocation(typed, pickup.point),
      dropOff: _dropOff,
    ));
  }

  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Pickup point'), toolbarHeight: 60),
        body: Column(
          children: [
            Expanded(
              child: PinMap(
                key: _mapKey,
                controller: _map,
                initialCentre: widget.initial.pickup.point,
                onMoved: _moved,
                pin: _placingSchool ? PinMapPin.school : PinMapPin.home,
                placed: _placingSchool || _pickup != null,
                hint: _placingSchool
                    ? 'Drag the map to place the school'
                    : 'Drag the map to move the pin',
                markers: [
                  if (!_placingSchool)
                    _marker(_dropOff, 'Drop-off', Icons.school, _coral)
                  else if (_pickup case final pickup?)
                    _marker(pickup, 'Pickup', Icons.home, _teal),
                ],
              ),
            ),
            _card(Theme.of(context)),
          ],
        ),
      ),
    ),
  );

  Widget _card(ThemeData theme) => Material(
    color: theme.colorScheme.surface,
    child: SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _pickup == null
                      ? 'Drag the map to put the pin on your home.'
                      : 'The van picks your child up here.',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _address,
                  maxLength: 255,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Home address (optional)',
                    hintText: 'For example 42 Lake Drive, Rajagiriya',
                    counterText: '',
                    prefixIcon: const Icon(Icons.home_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onChanged: (value) => _addressTyped = value.trim().isNotEmpty,
                ),
                const SizedBox(height: 8),
                _schoolRow(theme),
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _pickup == null ? null : _confirm,
                        child: const Text(
                          'Confirm location',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  /// The drop-off, which is the school. It can be moved only when the app
  /// does not know where the school is.
  Widget _schoolRow(ThemeData theme) {
    final school = widget.school.trim();
    final known = parentDriverSearch.knowsSchool(school);
    return Row(
      children: [
        const Icon(Icons.school, size: 20, color: _coral),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            known
                ? 'Drop-off: ${_dropOff.address}'
                : 'Drop-off: ${school.isEmpty ? 'the school' : school}. '
                      'Check that its place on the map is right.',
            style: theme.textTheme.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (!known)
          TextButton(
            onPressed: _toggleSchool,
            child: Text(_placingSchool ? 'Done' : 'Move school'),
          ),
      ],
    );
  }

  Marker _marker(
    SeatLocation location,
    String label,
    IconData icon,
    Color color,
  ) => Marker(
    point: location.point,
    width: 36,
    height: 36,
    child: IgnorePointer(
      child: Tooltip(
        message: '$label: ${location.address}',
        child: CircleAvatar(
          backgroundColor: Colors.white,
          child: CircleAvatar(
            radius: 15,
            backgroundColor: color,
            foregroundColor: Colors.white,
            child: Icon(icon, size: 18),
          ),
        ),
      ),
    ),
  );
}
