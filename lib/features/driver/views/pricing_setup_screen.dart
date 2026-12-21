import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../controllers/profile_setup_controller.dart';
import '../widgets/driver_widgets.dart';
import '../widgets/setup_step_header.dart';

class PricingSetupScreen extends StatefulWidget {
  const PricingSetupScreen({super.key});

  @override
  State<PricingSetupScreen> createState() => _PricingSetupScreenState();
}

class _PricingSetupScreenState extends State<PricingSetupScreen> {
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);
  static const _border = Color(0xFFDCE5E3);

  final _price = TextEditingController(
    text: _format(profileSetup.pricing.pricePerKm),
  );

  static String _format(int amount) => amount == 0 ? '' : driverNumber(amount);

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.driverVehicleSetup);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: ListenableBuilder(
        listenable: profileSetup,
        builder: (context, _) {
          final price = profileSetup.pricing.pricePerKm;
          return Column(
            children: [
              _centered(_header(), top: 12, bottom: 14),
              const Divider(height: 1, thickness: 1, color: _border),
              Expanded(
                child: SingleChildScrollView(
                  child: _centered(_content(price), top: 20, bottom: 24),
                ),
              ),
              const Divider(height: 1, thickness: 1, color: Color(0xFFEEF2F1)),
              _centered(_buttons(price), top: 14, bottom: 14),
            ],
          );
        },
      ),
    ),
  );

  Widget _centered(
    Widget child, {
    required double top,
    required double bottom,
  }) => Padding(
    padding: EdgeInsets.fromLTRB(20, top, 20, bottom),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );

  Widget _header() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SetupStepHeader(
        currentStep: 1,
        totalSteps: 4,
        onFinishLater: () {
          if (context.canPop()) context.pop();
        },
      ),
      const SizedBox(height: 14),
      const Text(
        'Your price',
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: _ink,
        ),
      ),
    ],
  );

  Widget _content(int price) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Your price per km (home → school, monthly)',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: _ink,
        ),
      ),
      const SizedBox(height: 8),
      _priceInput(),
      const SizedBox(height: 16),
      _suggestion(),
      const SizedBox(height: 14),
      _preview(price),
      const SizedBox(height: 16),
      const Text(
        'NovaSys keeps a 5% service fee. You can change your price once a '
        'month; existing students keep their price until the next term.',
        style: TextStyle(fontSize: 12, color: _muted, height: 1.5),
      ),
    ],
  );

  Widget _priceInput() => Container(
    height: 62,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
    foregroundDecoration: BoxDecoration(
      border: Border.all(color: _teal, width: 1.6),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: 58,
          alignment: Alignment.center,
          color: const Color(0xFFF4F8F7),
          child: const Text(
            'LKR',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: TextField(
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(5),
                  TextInputFormatter.withFunction((_, value) {
                    final text = _format(int.tryParse(value.text) ?? 0);
                    return TextEditingValue(
                      text: text,
                      selection: TextSelection.collapsed(offset: text.length),
                    );
                  }),
                ],
                onChanged: (text) => profileSetup.setPricePerKm(
                  int.tryParse(text.replaceAll(',', '')) ?? 0,
                ),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
                decoration: const InputDecoration.collapsed(hintText: '0'),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _suggestion() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFE6F5F3),
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Text(
      'Suggested: drivers near Rajagiriya charge LKR 950 – 1,300 per km.',
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        height: 1.45,
        color: Color(0xFF0A6A60),
      ),
    ),
  );

  Widget _preview(int price) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF0B3B3A),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'WHAT PARENTS WILL SEE',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF9FD8CF),
          ),
        ),
        const SizedBox(height: 4),
        _previewRow('Child 3 km away', _monthly(price * 3)),
        _previewRow('Child 6.4 km away', _monthly((price * 6.4).round())),
        _previewRow(
          'Morning or afternoon only',
          '60% of full fee',
          secondary: true,
        ),
      ],
    ),
  );

  String _monthly(int amount) => '${driverMoney(amount)} / month';

  Widget _previewRow(String label, String value, {bool secondary = false}) {
    final style = TextStyle(
      fontSize: secondary ? 13 : 14,
      color: secondary ? const Color(0xFFCDE7E2) : Colors.white,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 8),
          Text(
            value,
            style: secondary
                ? style
                : style.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _buttons(int price) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    const textStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
    return Row(
      children: [
        Expanded(
          flex: 118,
          child: SizedBox(
            height: 54,
            child: OutlinedButton(
              onPressed: _back,
              style: OutlinedButton.styleFrom(
                foregroundColor: _ink,
                side: const BorderSide(color: _border),
                shape: shape,
              ),
              child: const Text('Back', style: textStyle),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 222,
          child: SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: price > 0
                  ? () => context.push(AppRoutes.driverSchoolsSetup)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _teal,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: shape,
              ),
              child: const Text('Next', style: textStyle),
            ),
          ),
        ),
      ],
    );
  }
}
