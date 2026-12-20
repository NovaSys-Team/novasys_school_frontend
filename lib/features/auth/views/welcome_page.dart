import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../controllers/welcome_controller.dart';
import '../controllers/demo_auth_controller.dart';
import '../models/email_verification.dart';
import '../widgets/novasys_brand.dart';
import '../widgets/welcome_illustration.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  static const _teal = Color(0xFF0C7A70);

  @override
  Widget build(BuildContext context) {
    final controller = WelcomeController(GoRouter.of(context));
    final textTheme = Theme.of(context).textTheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(
                  height: math.max(
                    200.0 + MediaQuery.paddingOf(context).top,
                    math.min(constraints.maxHeight * .62, 560.0),
                  ),
                  width: double.infinity,
                  child: const ColoredBox(
                    color: Color(0xFF0D393A),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        WelcomeIllustration(),
                        SafeArea(
                          bottom: false,
                          minimum: EdgeInsets.fromLTRB(24, 0, 24, 32),
                          child: Align(
                            alignment: AlignmentDirectional.bottomStart,
                            child: NovaSysBrand(compact: true),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(24, 34, 24, 12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Safe rides to school, every day',
                          style: textTheme.headlineLarge?.copyWith(
                            color: const Color(0xFF142F30),
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            height: 1.23,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Track the van live, get boarding and drop-off alerts, '
                          'and manage absences and payments in one place.',
                          style: textTheme.bodyLarge?.copyWith(
                            color: const Color(0xFF506260),
                            fontSize: 15,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (kDebugMode) ...[
                          const Text(
                            'Development only • Mock profiles. Driver '
                            'verification is simulated for UI testing.',
                          ),
                          TextButton(
                            onPressed: () => demoAuth.demoLogin(
                              GoRouter.of(context),
                              ProfileRole.parent,
                            ),
                            child: const Text('Demo Parent Login'),
                          ),
                          TextButton(
                            onPressed: () => demoAuth.demoLogin(
                              GoRouter.of(context),
                              ProfileRole.driver,
                            ),
                            child: const Text('Demo Driver Login'),
                          ),
                        ] else
                          const Text(
                            'Authentication integration is not available '
                            'in this prototype.',
                          ),
                        FilledButton(
                          onPressed: controller.startRegistration,
                          style: FilledButton.styleFrom(
                            backgroundColor: _teal,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                            textStyle: textTheme.titleSmall?.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: const Text(
                            'Get started',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: controller.openLogin,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _teal,
                            side: const BorderSide(color: _teal),
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            textStyle: textTheme.titleSmall?.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: const Text(
                            'I already have an account',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
