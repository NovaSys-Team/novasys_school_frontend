# Novasys School Frontend

A neutral, clickable Flutter UI prototype for the Parent experience on Android
and iOS. Driver screens are not implemented yet.

## Demo flow

Splash -> Welcome -> Create account -> Verify email -> Complete profile -> Home.
The Sign in screen opens Home after local validation. Forgot password opens the
same verification screen in recovery mode, then lets you enter a new password
before returning to Sign in.
The bottom menu opens Home, Trips, Notifications, and More. More includes
**End demo session**, which clears local state and returns to Welcome.

Use fictional details and enter any six digits on the verification screen.
Registration and reset require a password of at least eight characters and
matching confirmation. The resend button restarts a local countdown. Profile
details and an optional locally selected photo are held in memory. No accounts
or passwords are stored, and no verification emails are sent.

State lives in memory and resets when the app restarts. Routes are intentionally
unguarded for UI development; this is not a production authentication system.
Trip, map, and notification panels are explicitly labeled placeholders. No
backend, GPS, payments, or real transport data is connected.

## Organization

- lib/main.dart: application entry point.
- lib/app/: MaterialApp.router, route constants/configuration, bottom-menu shell.
- lib/core/: shared widgets and reserved constants, theme, and utility folders.
- lib/features/auth/: splash, welcome, forms, verification, and a local demo
  controller. Views own text fields; the controller owns demo session state.
- lib/features/parent/views/: Home, Trips, and Notifications wireframes.
- lib/features/more/views/: prototype information and ending the demo session.
- Each feature retains controllers/, models/, repositories/, views/, and widgets/
  directories. Add models and repositories only when needed; no dummy data
  access layer is included. Git does not preserve empty directories.

## Run and verify

Created with Flutter 3.47.7 and Dart 3.13.5.

```sh
flutter pub get
flutter run
dart format lib test
flutter analyze
flutter test
```

Use an Android device or emulator. iOS builds require macOS with Xcode.
Widget tests cover registration validation, verification input and resend,
profile handoff, password recovery, login on a small viewport with keyboard
insets, bottom tabs, and session reset.

The mobile profile photo control uses image_picker for local camera and gallery
selection.
