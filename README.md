# Novasys School Frontend

A Flutter MVC UI prototype for Parent and Driver payments/support on Android
and iOS. Both roles use `lib/main.dart` (`flutter run`).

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

State lives in memory and resets when the app restarts. Protected routes require
a debug mock session and enforce role isolation, including nested direct links.
This is not a production authentication system. Profile/release builds cannot
use these mock sessions to access either module.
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

## Driver navigation integration

In debug builds, Welcome offers **Demo Parent Login** and **Demo Driver Login**.
These create fictional in-memory profiles. Only Demo Driver Login simulates a
verified Driver for UI testing; email-code entry and Driver profile completion
do not grant Driver access. Payments includes **My payouts**, bank details and
payout statements. Payments has no logout or support shortcut. `main_driver.dart` is only a compatibility alias for
the same main application and cannot skip the route guards.

Missing dependencies: this checkout has no real authentication provider, Driver
verification/registration/approval service, authoritative Driver status, or
Driver dashboard. Production Driver access therefore remains blocked. The
owning member must supply the authenticated role and successful verification
and approval result before real access can be connected to these routes. Do
not treat the local email-code format check or a selected role as approval.
No replacement verification, Today, Requests or Account features are included.
All existing validation and email preview steps are retained.

### D13 Account handoff

The real Driver Account screen is not present in this checkout. Its owner can wire
its existing **Help & support** row with:

```dart
onTap: () => context.push(AppRoutes.driverSupport),
```

Import `package:go_router/go_router.dart` and the shared `app/routes.dart`.
The existing `/driver/support` route is registered through `main.dart` and uses
the same Driver access guard as Payments. Pushing preserves Account on the
navigation stack so Support's Back button returns there. No Account screen or
verification process is implemented by this change.

Payments remains connected to the **Payments** bottom navigation tab. Today
and Requests are disabled until their owning modules are integrated.
In debug builds only, **Account** opens `/driver/account`, a clearly labelled
placeholder containing only **Help & support**. This pushes `/driver/support`
so Back returns to Account. There is no Support shortcut on Payments.
The Account placeholder route is not registered in profile/release builds and
the tab remains disabled there. The existing Driver access guard applies.
To integrate the real Account view, replace the debug-only route builder in
`lib/features/driver/routes.dart`, remove `DebugDriverAccountPage`, and enable
its navigation destination when the owning module is ready. Real verified access still depends on the
missing authentication and Driver approval integration described above.
