import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controllers/driver_search_controller.dart';
import '../models/driver_search.dart';
import '../widgets/payment_widgets.dart';

class SeatLocationPage extends StatefulWidget {
  const SeatLocationPage({
    super.key,
    required this.school,
    required this.initial,
  });

  final String school;
  final SeatLocations initial;

  @override
  State<SeatLocationPage> createState() => _SeatLocationPageState();
}

class _SeatLocationPageState extends State<SeatLocationPage> {
  static const _tileUrl = String.fromEnvironment(
    'NOVA_MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  final _map = MapController();
  final _search = TextEditingController();
  late SeatLocation _pickup = widget.initial.pickup;
  late SeatLocation _dropOff = widget.initial.dropOff;
  bool _editPickup = true;
  bool _locating = false;
  bool _tileLoaded = false;
  bool _tileFailed = false;
  int _tileRevision = 0;
  String? _locationMessage;
  List<SeatLocation> _results = const [];

  @override
  void dispose() {
    _search.dispose();
    _map.dispose();
    super.dispose();
  }

  void _select(
    SeatLocation location, {
    required bool pickup,
    bool recenter = false,
  }) {
    if (!location.isValid) return;
    FocusScope.of(context).unfocus();
    _search.clear();
    setState(() {
      if (pickup) {
        _pickup = location;
      } else {
        _dropOff = location;
      }
      _locationMessage = null;
      _results = const [];
    });
    if (recenter) _map.move(location.point, 16);
  }

  Future<void> _useCurrentLocation() async {
    final pickup = _editPickup;
    setState(() {
      _locating = true;
      _locationMessage = null;
    });
    try {
      final location = await parentDriverSearch.currentSeatLocation(
        widget.school,
      );
      if (!mounted) return;
      if (location != null && location.isValid) {
        _select(location, pickup: pickup, recenter: true);
        return;
      }
    } catch (_) {
      // Manual placement remains available if the browser or OS denies access.
    } finally {
      if (mounted) setState(() => _locating = false);
    }
    if (mounted) {
      setState(
        () => _locationMessage =
            'Current location is unavailable. Tap the map to place a pin.',
      );
    }
  }

  void _tileStatus(int revision, {required bool failed}) {
    if (failed ? _tileFailed : _tileLoaded) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || revision != _tileRevision) return;
      if (failed ? _tileFailed : _tileLoaded) return;
      setState(() {
        if (failed) {
          _tileFailed = true;
        } else {
          _tileLoaded = true;
        }
      });
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => PaymentTheme(
    child: Builder(
      builder: (context) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final dark = theme.brightness == Brightness.dark;
        final revision = _tileRevision;
        final selected = _editPickup ? _pickup : _dropOff;
        return Scaffold(
          resizeToAvoidBottomInset: false,
          appBar: AppBar(title: const Text('Edit pins'), toolbarHeight: 60),
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 650),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _search,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search demo addresses',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onChanged: (value) => setState(() {
                          _results = parentDriverSearch.searchSeatLocations(
                            value,
                            widget.school,
                          );
                        }),
                        onSubmitted: (_) {
                          if (_results.isNotEmpty) {
                            _select(
                              _results.first,
                              pickup: _editPickup,
                              recenter: true,
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('Pickup'),
                            selected: _editPickup,
                            onSelected: (_) =>
                                setState(() => _editPickup = true),
                          ),
                          ChoiceChip(
                            label: const Text('Drop-off'),
                            selected: !_editPickup,
                            onSelected: (_) =>
                                setState(() => _editPickup = false),
                          ),
                        ],
                      ),
                      Text(
                        'Tap the map to place the ${_editPickup ? 'pickup' : 'drop-off'} pin.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              FlutterMap(
                                key: const Key('seat-location-map'),
                                mapController: _map,
                                options: MapOptions(
                                  initialCameraFit: CameraFit.coordinates(
                                    coordinates: [
                                      widget.initial.pickup.point,
                                      widget.initial.dropOff.point,
                                    ],
                                    padding: const EdgeInsets.all(47),
                                    maxZoom: 16,
                                  ),
                                  minZoom: 3,
                                  maxZoom: 19,
                                  backgroundColor:
                                      colors.surfaceContainerHighest,
                                  interactionOptions: const InteractionOptions(
                                    flags:
                                        InteractiveFlag.all &
                                        ~InteractiveFlag.rotate,
                                  ),
                                  onTap: (_, point) => _select(
                                    parentDriverSearch.locationAt(
                                      point,
                                      widget.school,
                                    ),
                                    pickup: _editPickup,
                                  ),
                                ),
                                children: [
                                  TileLayer(
                                    key: ValueKey(revision),
                                    urlTemplate: _tileUrl,
                                    userAgentPackageName:
                                        'com.example.novasys_school_frontend',
                                    panBuffer: 0,
                                    maxNativeZoom: 19,
                                    evictErrorTileStrategy:
                                        EvictErrorTileStrategy.dispose,
                                    errorTileCallback: (_, _, _) =>
                                        _tileStatus(revision, failed: true),
                                    tileBuilder: (context, child, tile) {
                                      if (tile.imageInfo != null &&
                                          !tile.loadError) {
                                        _tileStatus(revision, failed: false);
                                      }
                                      return dark
                                          ? darkModeTilesContainerBuilder(
                                              context,
                                              child,
                                            )
                                          : child;
                                    },
                                  ),
                                  MarkerLayer(
                                    markers: [
                                      _marker(
                                        _pickup,
                                        'Pickup',
                                        'P',
                                        const Color(0xFF087C72),
                                      ),
                                      _marker(
                                        _dropOff,
                                        'Drop-off',
                                        'D',
                                        const Color(0xFFB64A34),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              Positioned(
                                right: 8,
                                bottom: 34,
                                child: Column(
                                  children: [
                                    _mapButton(
                                      'Zoom in',
                                      Icons.add,
                                      () => _zoom(1),
                                    ),
                                    _mapButton(
                                      'Zoom out',
                                      Icons.remove,
                                      () => _zoom(-1),
                                    ),
                                    _mapButton(
                                      'Current location',
                                      Icons.my_location,
                                      _locating ? null : _useCurrentLocation,
                                    ),
                                  ],
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Material(
                                  color: colors.surface,
                                  child: InkWell(
                                    onTap: () => launchUrl(
                                      Uri.https(
                                        'www.openstreetmap.org',
                                        '/copyright',
                                      ),
                                    ),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 5,
                                      ),
                                      child: Text(
                                        '© OpenStreetMap contributors',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (_search.text.trim().isNotEmpty)
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  right: 8,
                                  child: Material(
                                    color: colors.surface,
                                    borderRadius: BorderRadius.circular(12),
                                    elevation: 2,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxHeight: 130,
                                      ),
                                      child: _results.isEmpty
                                          ? ListTile(
                                              dense: true,
                                              title: const Text(
                                                'Use text as pin address',
                                              ),
                                              subtitle: const Text(
                                                'Keeps the current pin position',
                                              ),
                                              onTap: () => _select(
                                                SeatLocation(
                                                  _search.text.trim(),
                                                  selected.point,
                                                ),
                                                pickup: _editPickup,
                                              ),
                                            )
                                          : ListView(
                                              shrinkWrap: true,
                                              children: [
                                                for (final result in _results)
                                                  ListTile(
                                                    dense: true,
                                                    title: Text(result.address),
                                                    onTap: () => _select(
                                                      result,
                                                      pickup: _editPickup,
                                                      recenter: true,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                    ),
                                  ),
                                )
                              else if (_locating || _tileFailed || !_tileLoaded)
                                Positioned(
                                  left: 8,
                                  top: 8,
                                  right: 8,
                                  child: Material(
                                    color: colors.surface,
                                    borderRadius: BorderRadius.circular(12),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.all(9),
                                            child: Text(
                                              _locating
                                                  ? 'Finding your location…'
                                                  : _tileFailed
                                                  ? 'Some map tiles are unavailable.'
                                                  : 'Loading map…',
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ),
                                        ),
                                        if (_tileFailed && !_locating)
                                          TextButton(
                                            onPressed: () => setState(() {
                                              _tileRevision++;
                                              _tileFailed = false;
                                              _tileLoaded = false;
                                            }),
                                            child: const Text('Retry'),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _locationMessage ??
                            '${_editPickup ? 'Pickup' : 'Drop-off'}: ${selected.address}',
                        style: theme.textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Align(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 618),
                child: Row(
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop<SeatLocations>(context, (
                          pickup: _pickup,
                          dropOff: _dropOff,
                        )),
                        child: const Text(
                          'Confirm location',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _mapButton(String tooltip, IconData icon, VoidCallback? onPressed) =>
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: IconButton.filledTonal(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon),
        ),
      );

  void _zoom(int step) {
    final camera = _map.camera;
    _map.move(camera.center, (camera.zoom + step).clamp(3.0, 19.0));
  }

  Marker _marker(
    SeatLocation location,
    String label,
    String glyph,
    Color color,
  ) => Marker(
    point: location.point,
    width: 32,
    height: 32,
    alignment: Alignment.topCenter,
    child: IgnorePointer(
      child: Tooltip(
        message: '$label: ${location.address}',
        child: CircleAvatar(
          backgroundColor: Colors.white,
          child: CircleAvatar(
            radius: 13,
            backgroundColor: color,
            foregroundColor: Colors.white,
            child: Text(
              glyph,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    ),
  );
}
