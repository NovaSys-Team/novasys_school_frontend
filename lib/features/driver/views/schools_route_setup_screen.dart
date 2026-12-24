import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/profile_setup_controller.dart';
import '../models/profile_setup.dart';
import '../widgets/dashed_border_painter.dart';
import '../widgets/setup_page.dart';

class SchoolsRouteSetupScreen extends StatefulWidget {
  const SchoolsRouteSetupScreen({super.key});

  @override
  State<SchoolsRouteSetupScreen> createState() =>
      _SchoolsRouteSetupScreenState();
}

class _SchoolsRouteSetupScreenState extends State<SchoolsRouteSetupScreen> {
  static const _bg = Color(0xFFF4F8F7);
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);
  static const _pin = Color(0xFF0B3B3A);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      profileSetup.fetchSchools();
      profileSetup.fetchAreas();
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: profileSetup,
    builder: (context, _) {
      final route = profileSetup.route;
      final ready = route.schools.isNotEmpty && route.areas.isNotEmpty;
      return SetupPage(
        currentStep: 2,
        title: 'Schools & route',
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(AppRoutes.driverPricingSetup);
          }
        },
        onNext: ready ? () => context.push(AppRoutes.driverHomePoint) : null,
        onFinishLater: () {
          if (context.canPop()) context.pop();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionLabel('Schools you drive to'),
            const SizedBox(height: 14),
            for (final school in route.schools) ...[
              _schoolCard(school),
              const SizedBox(height: 14),
            ],
            _addSchoolButton(context),
            const SizedBox(height: 14),
            _sectionLabel('Areas you pick up from'),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final area in route.areas) _areaChip(area),
                _addAreaChip(context),
              ],
            ),
          ],
        ),
      );
    },
  );

  Widget _sectionLabel(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w800,
      color: Color(0xFF4A5D5B),
    ),
  );

  Widget _schoolCard(SchoolEntry school) => Container(
    padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
    decoration: BoxDecoration(
      color: _bg,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.location_on, color: _pin, size: 30),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                school.name,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              Text(
                'Arrive ${school.arriveAt} · leave ${school.leaveAt}',
                style: const TextStyle(fontSize: 13, color: _muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          onPressed: () => profileSetup.removeSchool(school),
          tooltip: 'Remove ${school.name}',
          icon: const Icon(Icons.close, size: 18, color: _muted),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            fixedSize: const Size(36, 36),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _addSchoolButton(BuildContext context) => CustomPaint(
    foregroundPainter: const DashedBorderPainter(color: _teal, radius: 12),
    child: SizedBox(
      height: 48,
      child: TextButton(
        onPressed: () => _addSchool(context),
        style: TextButton.styleFrom(
          foregroundColor: _teal,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text(
          '+ Add school',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    ),
  );

  Widget _areaChip(String area) => InputChip(
    label: Text(area),
    labelStyle: const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: Colors.white,
    ),
    backgroundColor: _ink,
    side: BorderSide.none,
    shape: const StadiumBorder(),
    deleteIcon: const Icon(Icons.close, size: 16),
    deleteIconColor: Colors.white,
    deleteButtonTooltipMessage: 'Remove $area',
    onDeleted: () => profileSetup.removeArea(area),
  );

  Widget _addAreaChip(BuildContext context) => ActionChip(
    label: const Text('+ Add area'),
    labelStyle: const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: _ink,
    ),
    backgroundColor: Colors.white,
    side: const BorderSide(color: Color(0xFFDCE5E3)),
    shape: const StadiumBorder(),
    onPressed: () => _addArea(context),
  );

  // Demo pickers until real school and area search exists.
  Future<void> _addSchool(BuildContext context) async {
    const options = [
      SchoolEntry(
        name: 'Visakha Vidyalaya',
        arriveAt: '07:25',
        leaveAt: '13:40',
      ),
      SchoolEntry(name: 'Royal College', arriveAt: '07:35', leaveAt: '13:30'),
      SchoolEntry(
        name: 'St. Bridget’s Convent',
        arriveAt: '07:20',
        leaveAt: '13:45',
      ),
      SchoolEntry(name: 'Ananda College', arriveAt: '07:15', leaveAt: '13:35'),
      SchoolEntry(name: 'Devi Balika', arriveAt: '07:30', leaveAt: '13:30'),
    ];
    final added = profileSetup.route.schools.map((s) => s.name).toSet();
    final school = await _pick<SchoolEntry>(context, 'Add school', [
      for (final option in options)
        if (!added.contains(option.name)) option,
    ], (option) => option.name);
    if (school != null) profileSetup.addSchool(school);
  }

  Future<void> _addArea(BuildContext context) async {
    const options = [
      'Rajagiriya',
      'Nawala',
      'Kotte',
      'Battaramulla',
      'Nugegoda',
    ];
    final added = profileSetup.route.areas;
    final area = await _pick<String>(context, 'Add area', [
      for (final option in options)
        if (!added.contains(option)) option,
    ], (option) => option);
    if (area != null) profileSetup.addArea(area);
  }

  Future<T?> _pick<T>(
    BuildContext context,
    String title,
    List<T> options,
    String Function(T) label,
  ) => showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, color: _ink),
            ),
          ),
          if (options.isEmpty)
            const ListTile(title: Text('All demo options are added.')),
          for (final option in options)
            ListTile(
              title: Text(label(option)),
              onTap: () => Navigator.of(context).pop(option),
            ),
        ],
      ),
    ),
  );
}
