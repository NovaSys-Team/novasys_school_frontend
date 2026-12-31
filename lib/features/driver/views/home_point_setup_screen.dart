import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../../app/routes.dart';
import '../../../core/widgets/pin_map.dart';
import '../controllers/home_point_controller.dart';
import '../controllers/profile_setup_controller.dart';
import '../widgets/setup_page.dart';

class HomePointSetupScreen extends StatefulWidget {
  const HomePointSetupScreen({super.key});

  @override
  State<HomePointSetupScreen> createState() => _HomePointSetupScreenState();
}

class _HomePointSetupScreenState extends State<HomePointSetupScreen> {
  static const _ink = Color(0xFF0F2A29);
  static const _teal = Color(0xFF0A7C70);
  static const _border = Color(0xFFDCE5E3);

  final MapController _map = MapController();

  /// True only when fetching the saved point failed, so "Try again" reloads.
  /// A failed save must not offer it: reloading could reset the pin the
  /// driver just placed back to the default.
  bool _loadFailed = false;

  /// Set once the driver drags the map, so a late GPS fix never yanks the
  /// pin away from a spot they chose.
  bool _driverMovedPin = false;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Fetch the saved point after the first frame so the controller does
    // not notify listeners while the tree is still building. Then find the
    // phone: a driver with no saved point starts with the pin where they are.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _load();
      await _startWhereTheDriverIs();
    });
  }

  /// Shows the location dot. A driver with no saved point also starts with
  /// the pin there, unless they have already moved it.
  Future<void> _startWhereTheDriverIs() async {
    final here = await _mapKey.currentState?.locate();
    if (!mounted || here == null) return;
    if (!homePointController.hasSaved && !_loadFailed && !_driverMovedPin) {
      _mapKey.currentState?.moveTo(here);
    }
  }

  Future<void> _load() async {
    await homePointController.load();
    if (!mounted) return;
    setState(() => _loadFailed = homePointController.error != null);
    _map.move(
      LatLng(homePointController.latitude, homePointController.longitude),
      15,
    );
  }

  /// True while the map fills the whole screen for precise placement.
  bool _fullScreen = false;

  /// Keeps the one map (its camera and location dot) alive when it moves between
  /// the small box and the full-screen view.
  final _mapKey = GlobalKey<PinMapState>();

  void _setFullScreen(bool value) => setState(() => _fullScreen = value);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: homePointController,
    builder: (context, _) => PopScope(
      // In full screen, the system back button only closes full screen.
      canPop: !_fullScreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _fullScreen) _setFullScreen(false);
      },
      child: _fullScreen ? _fullScreenView() : _setupView(context),
    ),
  );

  Widget _setupView(BuildContext context) {
    final busy = homePointController.loading || homePointController.saving;
    return SetupPage(
      currentStep: 3,
      title: 'Your home point',
      nextLabel: homePointController.saving ? 'Saving…' : 'Finish setup',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.driverSchoolsSetup);
        }
      },
      onNext: busy ? null : () => _finish(context),
      onFinishLater: () {
        if (context.canPop()) context.pop();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Where your van starts each morning and parks after the '
            'afternoon trip. It’s used to plan your route and is never '
            'shown to parents.',
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: Color(0xFF4A5D5B),
            ),
          ),
          const SizedBox(height: 16),
          _mapBox(),
          const SizedBox(height: 16),
          const Text(
            'Address',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: Text(
              homePointController.address ??
                  'Pin: ${homePointController.coordinatesLabel}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
          if (homePointController.error != null) ...[
            const SizedBox(height: 10),
            Text(
              homePointController.error!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFFC0392B),
              ),
            ),
            if (_loadFailed)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _load,
                  child: const Text('Try again'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// The map filling the screen, with a card to confirm the spot.
  Widget _fullScreenView() => Scaffold(
    body: Stack(
      children: [
        Positioned.fill(child: _pinMap(fullScreen: true)),
        Positioned(left: 0, right: 0, bottom: 0, child: _confirmCard()),
      ],
    ),
  );

  Widget _confirmCard() => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 12)],
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Your home point',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Drag the map to put the pin where your van parks.',
              style: TextStyle(fontSize: 13, color: Color(0xFF4A5D5B)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.location_on, color: _teal, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    homePointController.address ??
                        'Pin: ${homePointController.coordinatesLabel}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _teal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () => _setFullScreen(false),
                child: const Text(
                  'Use this spot',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// The small map in the setup page.
  Widget _mapBox() => SizedBox(
    height: 380,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: _pinMap(fullScreen: false),
    ),
  );

  /// The one map, shared by the small box and full screen.
  Widget _pinMap({required bool fullScreen}) => PinMap(
    key: _mapKey,
    controller: _map,
    initialCentre: LatLng(
      homePointController.latitude,
      homePointController.longitude,
    ),
    onMoved: (point) {
      _driverMovedPin = true;
      homePointController.moveTo(point.latitude, point.longitude);
    },
    hint: fullScreen ? null : 'Drag the map to move the pin',
    // While loading or saving, a drag would be overwritten by the loaded
    // point, or would leave the map showing a different spot from the one
    // being saved.
    busy: homePointController.loading || homePointController.saving,
    fullScreen: fullScreen,
    onFullScreen: _setFullScreen,
    // In full screen the buttons sit above the confirm card.
    buttonsBottom: fullScreen ? 250 : 12,
  );

  Future<void> _finish(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);

    final saved = await homePointController.save();
    if (!saved) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            homePointController.error ?? 'Could not save your home point.',
          ),
        ),
      );
      return;
    }

    final ok = await profileSetup.completeSetup();
    if (!mounted) return;
    messenger.hideCurrentSnackBar();
    if (ok) {
      if (context.mounted) context.go(AppRoutes.driverHome);
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(profileSetup.error ?? 'Could not mark setup complete.'),
      ),
    );
  }
}
