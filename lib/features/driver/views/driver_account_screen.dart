import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../auth/controllers/demo_auth_controller.dart';
import '../controllers/driver_payment_controller.dart';
import '../controllers/profile_setup_controller.dart';
import '../controllers/verification_controller.dart';
import '../models/driver_payment.dart';
import '../models/profile_setup.dart';
import '../models/verification.dart';

/// D13 Account screen: profile summary, the setup work a driver has done,
/// settings, support links and sign-out.
///
/// It is tab 3 of [DriverShell], so the shell draws the bottom bar and this
/// screen does not.
class DriverAccountScreen extends StatefulWidget {
  const DriverAccountScreen({super.key});

  @override
  State<DriverAccountScreen> createState() => _DriverAccountScreenState();
}

class _DriverAccountScreenState extends State<DriverAccountScreen> {
  // Colour tokens from the D13 spec.
  static const _bg = Color(0xFFF4F8F7);
  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);
  static const _avatarBg = Color(0xFFCFE8E4);
  static const _avatarInk = Color(0xFF0B3B3A);
  static const _tile = Color(0xFFEEF2F1);
  static const _signOut = Color(0xFFC62A2F);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (profileSetup.profile.fullName.isEmpty) profileSetup.fetchProfile();
      verificationController.fetchStatus();
      if (profileSetup.vehicle.plateNumber.isEmpty) profileSetup.fetchVehicle();
      if (profileSetup.pricing.pricePerKm == 0) profileSetup.fetchPricing();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    body: SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([profileSetup, verificationController]),
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Account',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 16),
              _profileCard(context),
              const SizedBox(height: 16),
              _myWorkCard(context),
              const SizedBox(height: 16),
              _settingsCard(context),
              const SizedBox(height: 16),
              _supportCard(context),
              const SizedBox(height: 20),
              _signOutButton(context),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _profileCard(BuildContext context) {
    final profile = profileSetup.profile;
    final name = profile.fullName.isEmpty ? 'Driver' : profile.fullName;
    final verification = _verificationText(verificationController.status);
    final subtitle = profile.phone.isEmpty
        ? verification
        : '${profile.phone} · $verification';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _avatar(profile),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: _muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => context.push(AppRoutes.driverFinishProfile),
            borderRadius: BorderRadius.circular(8),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                'Edit',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _teal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatar(DriverProfile profile) => SizedBox(
    width: 72,
    height: 72,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CircleAvatar(
            backgroundColor: _avatarBg,
            child: Text(
              _initials(profile),
              style: const TextStyle(
                color: _avatarInk,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: _teal,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: const Icon(
              Icons.airport_shuttle,
              color: Colors.white,
              size: 14,
            ),
          ),
        ),
      ],
    ),
  );

  String _initials(DriverProfile p) {
    final f = p.firstName.trim();
    final l = p.lastName.trim();
    if (f.isNotEmpty && l.isNotEmpty) return '${f[0]}${l[0]}'.toUpperCase();
    if (f.isNotEmpty) return f[0].toUpperCase();
    if (l.isNotEmpty) return l[0].toUpperCase();
    return 'D';
  }

  String _verificationText(VerificationStatus s) => switch (s) {
    VerificationStatus.approved => 'Verified driver',
    VerificationStatus.underReview => 'Verification in review',
    VerificationStatus.rejected => 'Verification rejected',
    VerificationStatus.draft => 'Not verified yet',
  };

  // ── Cards ──────────────────────────────────────────────────────────────

  Widget _card({String? label, required List<Widget> rows}) => Container(
    padding: const EdgeInsets.symmetric(vertical: 4),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: _muted,
              ),
            ),
          ),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.only(left: 64, right: 16),
              child: Divider(height: 1, thickness: 1, color: _tile),
            ),
          rows[i],
        ],
      ],
    ),
  );

  /// One tappable row: icon tile, label, optional right-aligned value, chevron.
  Widget _row({
    required IconData icon,
    required String label,
    String? value,
    Widget? trailing,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _tile,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: _ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
          if (value != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                value,
                style: const TextStyle(fontSize: 13, color: _muted),
              ),
            ),
          ?trailing,
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, size: 16, color: _muted),
        ],
      ),
    ),
  );

  Widget _myWorkCard(BuildContext context) => _card(
    label: 'MY WORK',
    rows: [
      _row(
        icon: Icons.directions_bus_outlined,
        label: 'My vehicle',
        value: _orNotSet(profileSetup.vehicle.plateNumber),
        onTap: () => context.push(AppRoutes.driverVehicleSetup),
      ),
      _row(
        icon: Icons.route_outlined,
        label: 'Price & route',
        value: _priceText(profileSetup.pricing.pricePerKm),
        onTap: () => context.push(AppRoutes.driverPricingSetup),
      ),
      _row(
        icon: Icons.shield_outlined,
        label: 'Documents',
        value: _documentsText(verificationController.status),
        onTap: () => context.push(AppRoutes.driverVerifyDocuments),
      ),
      _row(
        icon: Icons.account_balance_outlined,
        label: 'Payout bank',
        value: _bankText(driverPayments.bank),
        onTap: () => context.push(AppRoutes.driverBank),
      ),
    ],
  );

  Widget _settingsCard(BuildContext context) => _card(
    rows: [
      _row(
        icon: Icons.settings_outlined,
        label: 'Account settings',
        // No settings screen exists yet. An row that taps into silence reads
        // as a broken app, so say what is actually going on.
        onTap: () => _notBuilt(context, 'Account settings'),
      ),
      _themeRow(context),
    ],
  );

  /// The design has a Light/Dark switch, but dark mode is not implemented and
  /// would change every screen in the app, not just the driver section. So the
  /// control renders with Light selected and says so when Dark is tapped,
  /// rather than quietly doing nothing.
  Widget _themeRow(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: _tile,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.dark_mode_outlined, size: 18, color: _ink),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'Theme',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: _tile,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              _themeChip(context, 'Light', selected: true),
              _themeChip(context, 'Dark', selected: false),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _themeChip(
    BuildContext context,
    String text, {
    required bool selected,
  }) => GestureDetector(
    onTap: selected
        ? null
        : () => _say(context, "Dark mode isn't available yet."),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: selected ? _ink : _muted,
        ),
      ),
    ),
  );

  Widget _supportCard(BuildContext context) => _card(
    rows: [
      _row(
        icon: Icons.chat_bubble_outline,
        label: 'Help & support',
        onTap: () => context.push(AppRoutes.driverSupport),
      ),
      _row(
        icon: Icons.description_outlined,
        label: 'Terms & conditions',
        onTap: () => _notBuilt(context, 'Terms & conditions'),
      ),
      _row(
        icon: Icons.privacy_tip_outlined,
        label: 'Privacy policy',
        onTap: () => _notBuilt(context, 'Privacy policy'),
      ),
    ],
  );

  Widget _signOutButton(BuildContext context) => Center(
    child: TextButton(
      onPressed: () => _confirmSignOut(context),
      child: const Text(
        'Sign out',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: _signOut,
        ),
      ),
    ),
  );

  // ── Helpers ────────────────────────────────────────────────────────────

  Future<void> _confirmSignOut(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text("You'll need to sign in again."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Sign out',
              style: TextStyle(color: _signOut),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await demoAuth.signOut();
  }

  void _notBuilt(BuildContext context, String what) =>
      _say(context, "$what isn't built yet.");

  void _say(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));

  /// Nothing saved yet reads as "Not set yet", never as a blank or a guess.
  static String _orNotSet(String value) =>
      value.trim().isEmpty ? 'Not set yet' : value.trim();

  static String _priceText(int pricePerKm) =>
      pricePerKm <= 0 ? 'Not set yet' : 'LKR ${_thousands(pricePerKm)}/km';

  static String _thousands(int n) {
    final digits = n.toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }

  static String _documentsText(VerificationStatus s) => switch (s) {
    VerificationStatus.approved => 'Verified',
    VerificationStatus.underReview => 'In review',
    VerificationStatus.rejected => 'Rejected',
    VerificationStatus.draft => 'Not submitted',
  };

  static String _bankText(DriverBank bank) =>
      bank.name.trim().isEmpty || bank.lastFour.trim().isEmpty
      ? 'Not set yet'
      : '${bank.name.trim()} ••${bank.lastFour.trim()}';
}
