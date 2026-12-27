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

  // Suggestions only. The driver picks one or types their own, and sets
  // their own arrival and leaving times either way: two drivers serving the
  // same school do not reach it at the same minute.
  static const _schoolSuggestions = [
    'Visakha Vidyalaya',
    'Royal College',
    'St. Bridget\u2019s Convent',
    'Ananda College',
    'Devi Balika',
  ];

  static const _areaSuggestions = [
    'Rajagiriya',
    'Nawala',
    'Kotte',
    'Battaramulla',
    'Nugegoda',
  ];

  Future<void> _addSchool(BuildContext context) async {
    final added = profileSetup.route.schools.map((s) => s.name).toSet();
    final name = await _pickName(context, 'Add school', [
      for (final option in _schoolSuggestions)
        if (!added.contains(option)) option,
    ], 'Type a school name');
    if (name == null || !context.mounted) return;
    final times = await _askTimes(context, name);
    if (times == null) return;
    await profileSetup.addSchool(
      SchoolEntry(name: name, arriveAt: times.$1, leaveAt: times.$2),
    );
  }

  Future<void> _addArea(BuildContext context) async {
    final added = profileSetup.route.areas.toSet();
    final area = await _pickName(context, 'Add area', [
      for (final option in _areaSuggestions)
        if (!added.contains(option)) option,
    ], 'Type an area name');
    if (area != null) await profileSetup.addArea(area);
  }

  /// Offers [suggestions], plus a way to type a name that is not among them.
  /// Returns null if the driver backs out. The sheet pops an empty string to
  /// mean "let me type my own", which a real name never is.
  Future<String?> _pickName(
    BuildContext context,
    String title,
    List<String> suggestions,
    String customLabel,
  ) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
            ),
            for (final option in suggestions)
              ListTile(
                title: Text(option),
                onTap: () => Navigator.of(sheetContext).pop(option),
              ),
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: _teal),
              title: Text(
                customLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _teal,
                ),
              ),
              onTap: () => Navigator.of(sheetContext).pop(''),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return null;
    if (picked.isNotEmpty) return picked;
    if (!context.mounted) return null;
    return _askName(context, customLabel);
  }

  /// Deliberately has no TextEditingController. One owned here would have to
  /// be disposed after showDialog returns, which is while the dialog's route
  /// is still tearing down, and disposing a controller whose field is still
  /// mounted trips a framework assertion. Reading the text through onChanged
  /// avoids owning anything that needs disposing.
  Future<String?> _askName(BuildContext context, String label) {
    var typed = '';
    String? cleaned(String value) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(label),
        content: TextField(
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Name'),
          onChanged: (value) => typed = value,
          onSubmitted: (value) =>
              Navigator.of(dialogContext).pop(cleaned(value)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(cleaned(typed)),
            child: const Text('Next'),
          ),
        ],
      ),
    );
  }

  /// Asks when this driver reaches [school] and when they leave it. Returns
  /// (arrive, leave) as HH:mm, or null if they back out.
  Future<(String, String)?> _askTimes(
    BuildContext context,
    String school,
  ) async {
    var arrive = const TimeOfDay(hour: 7, minute: 0);
    var leave = const TimeOfDay(hour: 13, minute: 30);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (builderContext, setDialogState) => AlertDialog(
          title: Text(school),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _timeRow('Arrive at', arrive, () async {
                final picked = await showTimePicker(
                  context: builderContext,
                  initialTime: arrive,
                );
                if (picked != null) setDialogState(() => arrive = picked);
              }),
              const SizedBox(height: 4),
              _timeRow('Leave at', leave, () async {
                final picked = await showTimePicker(
                  context: builderContext,
                  initialTime: leave,
                );
                if (picked != null) setDialogState(() => leave = picked);
              }),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return null;
    return (_hhmm(arrive), _hhmm(leave));
  }

  /// 24-hour HH:mm, which is what the backend stores and the cards show.
  static String _hhmm(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  Widget _timeRow(String label, TimeOfDay value, VoidCallback onTap) => Row(
    children: [
      Expanded(
        child: Text(label, style: const TextStyle(fontSize: 15, color: _ink)),
      ),
      TextButton(
        onPressed: onTap,
        child: Text(
          _hhmm(value),
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _teal,
          ),
        ),
      ),
    ],
  );
}
