import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app.dart';
import '../../../app/routes.dart';

const authTeal = Color(0xFF0A7C70);
const authInk = Color(0xFF0F2A29);
const authMuted = Color(0xFF5E6F6D);
const authBorder = Color(0xFFDCE5E3);
const authTint = Color(0xFFE6F5F3);

class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Always the light theme: these screens have a white background, so with
    // the phone in dark mode the dark theme's pale text would be unreadable.
    final theme = appLightTheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: authBorder),
    );

    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(primary: authTeal),
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: authTeal, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 52),
            shape: shape,
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: SingleChildScrollView(
            // Scrolling must not close the keyboard: with it open, the user
            // needs to scroll down to the fields and buttons below it.
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: IconButton.outlined(
                        tooltip: 'Back',
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(46),
                          foregroundColor: authInk,
                          side: const BorderSide(color: authBorder),
                          shape: shape,
                        ),
                        onPressed: () {
                          final router = GoRouter.of(context);
                          if (router.canPop()) {
                            router.pop();
                          } else {
                            router.go(AppRoutes.welcome);
                          }
                        },
                        icon: const BackButtonIcon(),
                      ),
                    ),
                    const SizedBox(height: 20),
                    child,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthHeading extends StatelessWidget {
  const AuthHeading(this.title, {super.key, this.description, this.icon});

  final String title;
  final String? description;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (icon case final symbol?) ...[
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: authTint,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(symbol, color: authTeal, size: 28),
        ),
        const SizedBox(height: 16),
      ],
      Text(
        title,
        style: Theme.of(context).textTheme.headlineMedium
            ?.copyWith(color: authInk, fontWeight: FontWeight.w700),
      ),
      if (description case final message?) ...[
        const SizedBox(height: 8),
        Text(
          message,
          style: const TextStyle(color: authMuted, fontSize: 15, height: 1.45),
        ),
      ],
    ],
  );
}
