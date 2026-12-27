import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/routes.dart';
import '../../../core/api/api_config.dart';
import '../controllers/profile_setup_controller.dart';
import '../widgets/dashed_border_painter.dart';
import '../widgets/setup_form_card.dart';
import '../widgets/setup_step_header.dart';

class VehicleSetupScreen extends StatefulWidget {
  const VehicleSetupScreen({super.key});

  @override
  State<VehicleSetupScreen> createState() => _VehicleSetupScreenState();
}

class _VehicleSetupScreenState extends State<VehicleSetupScreen> {
  static const _bg = Color(0xFFF4F8F7);
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);

  final _picker = ImagePicker();

  final _make = TextEditingController();
  final _model = TextEditingController();
  final _year = TextEditingController();
  final _plate = TextEditingController();
  final _seats = TextEditingController();

  late final List<TextEditingController> _fields = [
    _make,
    _model,
    _year,
    _plate,
    _seats,
  ];

  @override
  void initState() {
    super.initState();
    // Fill the fields after the vehicle has arrived, not during a build: the
    // first build runs before the fetch starts, so seeding there would copy
    // an empty vehicle and then never correct itself.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await profileSetup.fetchVehicle();
      if (!mounted) return;
      final v = profileSetup.vehicle;
      _make.text = v.make;
      _model.text = v.model;
      _year.text = v.year;
      _plate.text = v.plateNumber;
      if (v.seatCapacity > 0) _seats.text = '${v.seatCapacity}';
    });
  }

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _pickVehiclePhoto(String label) async {
    final messenger = ScaffoldMessenger.of(context);
    // Photos attach to a vehicle, so the backend refuses them until one
    // exists. Say so here instead of letting the upload fail quietly.
    if (!profileSetup.vehicleSaved) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Add your vehicle details and tap Next first.'),
        ),
      );
      return;
    }
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final ok = await profileSetup.uploadVehiclePhoto(label, file);
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '$label photo uploaded'
              : profileSetup.error ?? 'Could not upload the photo.',
        ),
      ),
    );
  }

  Future<void> _saveAndContinue() async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final seats = int.tryParse(_seats.text.trim()) ?? 0;
    if (_make.text.trim().isEmpty ||
        _model.text.trim().isEmpty ||
        _year.text.trim().isEmpty ||
        _plate.text.trim().isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Make, model, year and number plate are required.'),
        ),
      );
      return;
    }
    // The backend accepts 6 to 40 seats. Catching it here keeps the driver
    // from losing the form to a validation error.
    if (seats < 6 || seats > 40) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Student seats must be between 6 and 40.')),
      );
      return;
    }
    final saved = await profileSetup.saveVehicle(
      profileSetup.vehicle.copyWith(
        make: _make.text.trim(),
        model: _model.text.trim(),
        year: _year.text.trim(),
        plateNumber: _plate.text.trim(),
        seatCapacity: seats,
        acAvailable: profileSetup.airConditioned,
        femaleAttendant: profileSetup.femaleAttendant,
      ),
    );
    if (!mounted) return;
    if (!saved) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(profileSetup.error ?? 'Could not save your vehicle.'),
        ),
      );
      return;
    }
    router.push(AppRoutes.driverPricingSetup);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    body: SafeArea(
      child: ListenableBuilder(
        listenable: profileSetup,
        builder: (context, _) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SetupStepHeader(
                      currentStep: 0,
                      totalSteps: 4,
                      onBack: () {
                        if (context.canPop()) context.pop();
                      },
                      onFinishLater: () {
                        if (context.canPop()) context.pop();
                      },
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Your vehicle',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Vehicle photos (parents see these)',
                      style: TextStyle(fontSize: 13, color: _muted),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final (i, label)
                            in ProfileSetupController
                                .vehiclePhotoLabels
                                .indexed) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(child: _photoSlot(label)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    _fieldRow(
                      _field('Make', _make, hint: 'Toyota'),
                      _field('Model', _model, hint: 'Hiace'),
                    ),
                    const SizedBox(height: 12),
                    _fieldRow(
                      _field(
                        'Year',
                        _year,
                        hint: '2018',
                        keyboard: TextInputType.number,
                      ),
                      _field('Number plate', _plate, hint: 'ABC-1234'),
                    ),
                    const SizedBox(height: 12),
                    _fieldRow(
                      _field(
                        'Student seats',
                        _seats,
                        hint: '6 to 40',
                        keyboard: TextInputType.number,
                      ),
                      const SizedBox.shrink(),
                    ),
                    const SizedBox(height: 12),
                    _toggleRow(
                      'Air conditioned',
                      profileSetup.airConditioned,
                      profileSetup.toggleAirConditioned,
                    ),
                    const SizedBox(height: 12),
                    _toggleRow(
                      'Female attendant on board',
                      profileSetup.femaleAttendant,
                      profileSetup.toggleFemaleAttendant,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 54,
                      child: ElevatedButton(
                        onPressed: profileSetup.busy ? null : _saveAndContinue,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _teal,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Next',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _photoSlot(String label) {
    final uploaded = profileSetup.hasVehiclePhoto(label);
    final photoUrl = profileSetup.vehiclePhotoUrl(label);
    final hasImage = uploaded && photoUrl != null && photoUrl.isNotEmpty;
    final slot = Container(
      decoration: uploaded
          ? BoxDecoration(
              color: const Color(0xFFCFE8E4),
              borderRadius: BorderRadius.circular(12),
            )
          : null,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(4),
      child: hasImage
          ? ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                '${ApiConfig.baseUrl}$photoUrl',
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (_, _, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check, size: 20, color: _teal),
                    Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _teal)),
                  ],
                ),
              ),
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: uploaded
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check, size: 20, color: _teal),
                        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _teal)),
                      ],
                    )
                  : Text('+ $label', style: const TextStyle(fontSize: 12, color: _muted)),
            ),
    );
    return Semantics(
      button: true,
      label: '$label photo, ${uploaded ? 'added' : 'not added'}',
      excludeSemantics: true,
      onTap: () => _pickVehiclePhoto(label),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pickVehiclePhoto(label),
        child: AspectRatio(
          aspectRatio: 1,
          child: uploaded
              ? slot
              : CustomPaint(
                  painter: const DashedBorderPainter(
                    color: Color(0xFF9AABA8),
                    radius: 12,
                  ),
                  child: slot,
                ),
        ),
      ),
    );
  }

  Widget _fieldRow(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: left),
      const SizedBox(width: 12),
      Expanded(child: right),
    ],
  );

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    TextInputType? keyboard,
  }) => SetupFormCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: _muted)),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType: keyboard,
          maxLines: 1,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
          decoration: InputDecoration(
            isDense: true,
            border: InputBorder.none,
            contentPadding: EdgeInsets.zero,
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              color: Color(0xFF9AAAA8),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _toggleRow(String label, bool value, VoidCallback onTap) => Semantics(
    checked: value,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SetupFormCard(
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
              ),
            ),
            Icon(
              value ? Icons.check_box : Icons.check_box_outline_blank,
              color: value ? _teal : _muted,
            ),
          ],
        ),
      ),
    ),
  );
}
