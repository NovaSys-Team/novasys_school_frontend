import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/routes.dart';
import '../../../core/api/api_config.dart';
import '../controllers/profile_setup_controller.dart';
import '../models/profile_setup.dart';
import '../widgets/setup_step_header.dart';
import '../widgets/setup_form_card.dart';

class FinishProfileScreen extends StatefulWidget {
  const FinishProfileScreen({super.key});

  @override
  State<FinishProfileScreen> createState() => _FinishProfileScreenState();
}

class _FinishProfileScreenState extends State<FinishProfileScreen> {
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _phone = TextEditingController();
  final _nic = TextEditingController();
  final _licenseNo = TextEditingController();
  final _address = TextEditingController();
  final _bankName = TextEditingController();
  final _bankBranch = TextEditingController();
  final _accountNumber = TextEditingController();
  final _accountHolder = TextEditingController();

  late final List<TextEditingController> _fields = [
    _firstName,
    _lastName,
    _phone,
    _nic,
    _licenseNo,
    _address,
    _bankName,
    _bankBranch,
    _accountNumber,
    _accountHolder,
  ];

  @override
  void initState() {
    super.initState();
    // Fill the fields after the profile has arrived, not during a build: the
    // first build runs before the fetch even starts, so seeding there would
    // copy an empty profile and leave the driver's own name blank. Seeding
    // once, here, also means a later rebuild cannot wipe what they are
    // part-way through typing.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await profileSetup.fetchProfile();
      if (!mounted) return;
      _fill(profileSetup.profile);
    });
  }

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  void _fill(DriverProfile p) {
    _firstName.text = p.firstName;
    _lastName.text = p.lastName;
    _phone.text = p.phone;
    _nic.text = p.nic;
    _licenseNo.text = p.licenseNo;
    _address.text = p.address;
    _bankName.text = p.bankName;
    _bankBranch.text = p.bankBranch;
    _accountNumber.text = p.accountNumber;
    _accountHolder.text = p.accountHolder;
  }

  Future<void> _saveAndContinue() async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    // The backend rejects these three as blank. Say so plainly here, rather
    // than letting it come back as a validation failure.
    if (_firstName.text.trim().isEmpty ||
        _lastName.text.trim().isEmpty ||
        _phone.text.trim().isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('First name, last name and phone number are required.'),
        ),
      );
      return;
    }
    final saved = await profileSetup.saveProfile(
      profileSetup.profile.copyWith(
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
        phone: _phone.text.trim(),
        nic: _nic.text.trim(),
        licenseNo: _licenseNo.text.trim(),
        address: _address.text.trim(),
        bankName: _bankName.text.trim(),
        bankBranch: _bankBranch.text.trim(),
        accountNumber: _accountNumber.text.trim(),
        accountHolder: _accountHolder.text.trim(),
      ),
    );
    if (!mounted) return;
    if (!saved) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(profileSetup.error ?? 'Could not save your profile.'),
        ),
      );
      return;
    }
    router.push(AppRoutes.driverVehicleSetup);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F8F7),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: profileSetup,
        builder: (context, _) {
          final p = profileSetup.profile;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SetupStepHeader(
                      // No step number: the four numbered steps are the
                      // vehicle, the price, the schools and the home point.
                      // Numbering this screen too showed "Step 1 of 4"
                      // twice, here and again on the vehicle screen.
                      onBack: () {
                        if (context.canPop()) {
                          context.pop();
                        }
                      },
                      onFinishLater: () {
                        if (context.canPop()) {
                          context.pop();
                        }
                      },
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Finish your profile',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F2A29),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Review your details before we set up your vehicle and routes.',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF5E6F6D),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Profile photo card
                    GestureDetector(
                      onTap: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final file = await ImagePicker().pickImage(
                          source: ImageSource.gallery,
                        );
                        if (file == null) return;
                        final ok = await profileSetup.uploadProfilePhoto(file);
                        if (ok && mounted) {
                          messenger.showSnackBar(
                            const SnackBar(content: Text('Photo uploaded')),
                          );
                        }
                      },
                      child: SetupFormCard(
                        child: Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: const Color(0xFFCFE8E4),
                                borderRadius: BorderRadius.circular(32),
                              ),
                              child: p.photoUrl != null && p.photoUrl!.isNotEmpty
                                  ? ClipOval(
                                      child: Image.network(
                                        '${ApiConfig.baseUrl}${p.photoUrl}',
                                        width: 64,
                                        height: 64,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => const Icon(
                                          Icons.person,
                                          size: 32,
                                          color: Color(0xFF0A7C70),
                                        ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.person,
                                      size: 32,
                                      color: Color(0xFF0A7C70),
                                    ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.fullName,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F2A29),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    p.photoUrl != null && p.photoUrl!.isNotEmpty
                                        ? 'Change photo'
                                        : 'Upload a photo',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF0A7C70),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF4F8F7),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: const Color(0xFFDCE5E3),
                                ),
                              ),
                              child: const Icon(
                                Icons.camera_alt_outlined,
                                size: 18,
                                color: Color(0xFF5E6F6D),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Personal details
                    SetupFormCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Personal details',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F2A29),
                            ),
                          ),
                          SetupFormField(
                            label: 'First name',
                            controller: _firstName,
                          ),
                          SetupFormField(
                            label: 'Last name',
                            controller: _lastName,
                          ),
                          SetupFormField(
                            label: 'Phone number',
                            controller: _phone,
                            icon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                            hintText: '07X XXX XXXX',
                          ),
                          // Read-only: the email identifies the account and is
                          // set when the driver signs up.
                          SetupFormField(
                            label: 'Email',
                            value: p.email,
                            icon: Icons.email_outlined,
                          ),
                          SetupFormField(
                            label: 'NIC number',
                            controller: _nic,
                            hintText: '200012345678',
                          ),
                          SetupFormField(
                            label: 'Licence number',
                            controller: _licenseNo,
                          ),
                          SetupFormField(
                            label: 'Address',
                            controller: _address,
                            icon: Icons.location_on_outlined,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Bank account
                    SetupFormCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Bank account',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F2A29),
                                  ),
                                ),
                              ),
                              // "Verified" was shown whatever the state, even
                              // with every bank field empty. Nothing verifies
                              // a bank account yet, so report whether the
                              // details have been filled in at all.
                              _bankBadge(
                                _accountNumber.text.trim().isNotEmpty &&
                                    _bankName.text.trim().isNotEmpty,
                              ),
                            ],
                          ),
                          SetupFormField(
                            label: 'Bank name',
                            controller: _bankName,
                          ),
                          SetupFormField(
                            label: 'Branch',
                            controller: _bankBranch,
                          ),
                          SetupFormField(
                            label: 'Account number',
                            controller: _accountNumber,
                            keyboardType: TextInputType.number,
                          ),
                          SetupFormField(
                            label: 'Account holder',
                            controller: _accountHolder,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Terms checkbox
                    GestureDetector(
                      onTap: profileSetup.toggleTerms,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            margin: const EdgeInsets.only(top: 1),
                            decoration: BoxDecoration(
                              color: profileSetup.agreedToTerms
                                  ? const Color(0xFF0A7C70)
                                  : Colors.white,
                              border: Border.all(
                                color: profileSetup.agreedToTerms
                                    ? const Color(0xFF0A7C70)
                                    : const Color(0xFFDCE5E3),
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: profileSetup.agreedToTerms
                                ? const Icon(
                                    Icons.check,
                                    size: 16,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text.rich(
                              TextSpan(
                                text: 'I confirm my details are correct and agree to the ',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF5E6F6D),
                                  height: 1.4,
                                ),
                                children: [
                                  TextSpan(
                                    text: 'Terms of Service',
                                    style: TextStyle(
                                      color: Color(0xFF0A7C70),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  TextSpan(text: '.'),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // CTA button
                    SizedBox(
                      height: 54,
                      child: ElevatedButton(
                        onPressed:
                            profileSetup.agreedToTerms && !profileSetup.busy
                            ? _saveAndContinue
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0A7C70),
                          disabledBackgroundColor: const Color(0xFF0A7C70)
                              .withValues(alpha: 0.4),
                          foregroundColor: Colors.white,
                          disabledForegroundColor: Colors.white70,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Continue to vehicle setup',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Skip link
                    Center(
                      child: GestureDetector(
                        // Going back only works when there is something to go
                        // back to. Opened directly, canPop is false and this
                        // did nothing at all, so send the driver somewhere
                        // definite instead.
                        onTap: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go(AppRoutes.driverVerifyApproved);
                          }
                        },
                        child: const Text(
                          'Skip for now',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF5E6F6D),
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

  /// Says whether the bank details have been entered. Deliberately not
  /// "Verified": nothing checks these against the bank.
  Widget _bankBadge(bool filled) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: filled ? const Color(0xFFE5F6EC) : const Color(0xFFF0F3F2),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          filled ? Icons.check_circle : Icons.info_outline,
          size: 14,
          color: filled ? const Color(0xFF157A40) : const Color(0xFF5E6F6D),
        ),
        const SizedBox(width: 4),
        Text(
          filled ? 'Saved' : 'Not added yet',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: filled ? const Color(0xFF157A40) : const Color(0xFF5E6F6D),
          ),
        ),
      ],
    ),
  );
}
