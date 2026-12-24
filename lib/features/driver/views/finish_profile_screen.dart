import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/routes.dart';
import '../../../core/api/api_config.dart';
import '../controllers/profile_setup_controller.dart';
import '../widgets/setup_step_header.dart';
import '../widgets/setup_form_card.dart';

class FinishProfileScreen extends StatefulWidget {
  const FinishProfileScreen({super.key});

  @override
  State<FinishProfileScreen> createState() => _FinishProfileScreenState();
}

class _FinishProfileScreenState extends State<FinishProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => profileSetup.fetchProfile(),
    );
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
                      currentStep: 0,
                      totalSteps: 4,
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
                            value: p.firstName,
                          ),
                          SetupFormField(label: 'Last name', value: p.lastName),
                          SetupFormField(
                            label: 'Phone number',
                            value: p.phone,
                            icon: Icons.phone_outlined,
                          ),
                          SetupFormField(
                            label: 'Email',
                            value: p.email,
                            icon: Icons.email_outlined,
                          ),
                          SetupFormField(label: 'NIC number', value: p.nic),
                          SetupFormField(
                            label: 'Licence number',
                            value: p.licenseNo,
                          ),
                          SetupFormField(
                            label: 'Address',
                            value: p.address,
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
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE5F6EC),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_circle,
                                      size: 14,
                                      color: Color(0xFF157A40),
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Verified',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF157A40),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          SetupFormField(label: 'Bank name', value: p.bankName),
                          SetupFormField(label: 'Branch', value: p.bankBranch),
                          SetupFormField(
                            label: 'Account number',
                            value: p.accountNumber,
                          ),
                          SetupFormField(
                            label: 'Account holder',
                            value: p.accountHolder,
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
                        onPressed: profileSetup.agreedToTerms
                            ? () => context.push(AppRoutes.driverVehicleSetup)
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
                        onTap: () {
                          if (context.canPop()) {
                            context.pop();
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
}
