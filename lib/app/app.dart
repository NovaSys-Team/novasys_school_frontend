import 'package:flutter/material.dart';

import 'messenger.dart';
import 'router.dart';

/// The app's normal (light) theme. The sign-in and sign-up screens always use
/// it, because they are drawn on a white background (see AuthScaffold).
final appLightTheme = ThemeData(
  useMaterial3: true,
  colorScheme: const ColorScheme.light(
    primary: Color(0xFF424242),
    secondary: Color(0xFF616161),
    surface: Color(0xFFFAFAFA),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    border: OutlineInputBorder(),
  ),
);

class StarterApp extends StatelessWidget {
  const StarterApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'School transport prototype',
    debugShowCheckedModeBanner: false,
    scaffoldMessengerKey: appMessenger,
    theme: appLightTheme,
    darkTheme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    routerConfig: appRouter,
  );
}
