# CLAUDE.md — novasys_school_frontend

Team notes for AI coding assistants working on this Flutter app. Committed to
the shared branch. Per-person preferences live in `CLAUDE.local.md`, which is
ignored. If anything here disagrees with the code, trust the code and tell the
author.

## 1. Hard rules

- Never run a git command that writes: `commit`, `push`, `pull`, `merge`,
  `rebase`, `reset`, `checkout` of a branch, force push, `stash`. Read-only
  git is fine: `status`, `log`, `diff`, `branch`, `blame`, `fetch`.
- Never work on `main` or `dev` directly. Changes go on a feature branch and
  into a pull request.
- Never add a `Co-Authored-By:` line or any "Generated with ..." / "🤖" line
  anywhere. Commit messages must look like a human wrote them.
- Never change a file in another member's module without asking its owner
  first (see section 2).
- Never claim something works unless `flutter test` or the app actually ran.
  Report failures and anything that could not be tested.
- Never change a screen's design, layout, wording or colours unless the owner
  asks for it. Fixing a bug is fine; an unrequested redesign is not.
- Never add a dependency to `pubspec.yaml` without asking.
- Never delete a test. If a test needs to change, change it and say why.

## 2. Who owns what

Modules live under `lib/features/`. Ask the owner before changing a file in
their folder. Admin is **not** in this repo — it is Thymeleaf in the backend
repo (Kavindu).

- **Payment screens — Yasiru.** Parent side: `lib/features/parent/views/payments_page.dart`,
  `checkout_page.dart`, `payment_receipt_page.dart`, `payment_result_page.dart`,
  with their controller, model, service and widgets
  (`lib/features/parent/controllers/payment_controller.dart`,
  `.../models/payment.dart`, `.../services/payment_api.dart`,
  `.../widgets/payment_widgets.dart`). Driver side:
  `lib/features/driver/views/driver_payments_page.dart`,
  `driver_payout_page.dart`,
  `lib/features/driver/controllers/driver_payment_controller.dart`,
  `.../models/driver_payment.dart`, `.../services/driver_payment_api.dart`.
- **Support / complaint screens — Yasiru.** Parent side:
  `lib/features/parent/views/support_page.dart`, `support_ticket_page.dart`,
  `support_chat_page.dart`,
  `.../controllers/support_controller.dart`, `.../models/support.dart`,
  `.../services/support_api.dart`, `.../widgets/support_widgets.dart`. Driver
  side: `lib/features/driver/views/driver_support_page.dart`,
  `driver_ticket_page.dart`,
  `.../controllers/driver_support_controller.dart`,
  `.../models/driver_support.dart`, `.../services/driver_support_api.dart`.
- **Auth, parent profile and students — Vishmi.** `lib/features/auth/`
  (sign-in, sign-up, Google, forgot/reset password, token store, splash), plus
  `lib/features/parent/services/student_api.dart`,
  `.../controllers/student_controller.dart`, `.../views/children_page.dart`,
  `.../views/child_form_page.dart`, `.../widgets/child_widgets.dart`.
- **Driver profile, vehicle, verification, setup — Samani.** Everything in
  `lib/features/driver/` **except** the payment and support files listed as
  Yasiru's above. Covers `lib/features/driver/controllers/profile_setup_controller.dart`,
  `verification_controller.dart`; `.../models/profile_setup.dart`,
  `verification.dart`; `.../services/driver_api.dart`; and the setup / verify
  views and widgets.
- **Tracking, routes, find-driver, trips, attendance — Chamika.**
  `lib/features/parent/controllers/driver_search_controller.dart`,
  `attendance_controller.dart`;
  `.../models/driver_search.dart`, `attendance.dart`;
  `.../views/` — `home_page.dart`, `find_driver_page.dart`,
  `driver_details_page.dart`, `seat_requests_page.dart`,
  `seat_location_page.dart`, `attendance_page.dart`, `mark_absent_page.dart`,
  `absence_recorded_page.dart`, `trips_page.dart`;
  `.../widgets/` — `attendance_widgets.dart`, `driver_search_widgets.dart`,
  `seat_request_form.dart`.

## 3. Shared files — ask first

Any of these touches every feature at once.

- `lib/app/router.dart` — the single `GoRouter`.
- `lib/app/routes.dart` — route name constants.
- `lib/app/shell.dart` — the bottom-nav shell.
- `lib/app/app.dart`, `lib/app/messenger.dart`.
- `lib/main.dart`, `lib/main_driver.dart`.
- Everything under `lib/core/`:
  - `lib/core/api/api_config.dart` — base URL and Google client ID
    (`--dart-define=NOVA_API_BASE_URL=...`,
    `--dart-define=NOVA_GOOGLE_SERVER_CLIENT_ID=...`).
  - `lib/core/widgets/` — shared widgets (`wireframe_panel.dart`).
- `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`.
- `lib/features/auth/services/token_store.dart` — every feature's API uses it.
- `lib/features/driver/routes.dart` — driver-side route table.
- `lib/features/more/views/more_page.dart` — shared "More" tab.
- `test/support/` — each fake has one owner; ask that person:
  - Yasiru: `fake_payment_api.dart`, `fake_support_api.dart`,
    `fake_driver_payment_api.dart`, `fake_driver_support_api.dart`.
  - Vishmi: `fake_auth_api.dart`, `fake_google_auth.dart`,
    `fake_secure_storage.dart`, `fake_student_api.dart`, and
    `test/flutter_test_config.dart`.
- Anything under `android/`, `ios/`, `web/`, `assets/`, `build/`.

## 4. Architecture and patterns

- **State: `ChangeNotifier` controllers.** Each feature has
  `controllers/<thing>_controller.dart` extending `ChangeNotifier`. Screens
  listen via `AnimatedBuilder` / `ListenableBuilder` and call methods on it.
- **API services are modelled on
  `lib/features/parent/services/payment_api.dart` and
  `lib/features/parent/services/support_api.dart`.** Every new API class has
  the same shape:
  - `Dio` with `baseUrl: ApiConfig.baseUrl`, 10 s connect / 20 s receive,
    JSON content type.
  - Read a `TokenStore` session on every call; missing session → throw a
    `*ApiException` with `statusCode: 401`.
  - Send `Authorization: Bearer <token>`. Catch `DioException`, turn it into
    the module's own `*ApiException` carrying the backend's `message`.
  - `_sendForMap` / `_sendForList` helpers pull the `data` field out of the
    envelope.
  - A matching `*ApiException` with `isNotFound` → `statusCode == 404`.
- **Backend envelope.** Every reply is
  `{ "success": bool, "message": String, "data": Object|List|null, "timestamp": String }`.
  The API layer checks `success == true` and returns just `data`; UI never
  sees the envelope.
- **Send ids, not names.** Every request that references another entity (a
  student, a driver, an invoice, a ticket) sends its numeric id. The backend
  does the lookup; the client never trusts a name.
- **Tests.** Widget and controller tests live in `test/`. Fakes live in
  `test/support/` (e.g. `fake_payment_api.dart`, `fake_support_api.dart`,
  `fake_auth_api.dart`). A controller test pumps a controller with a fake
  API and asserts state transitions; a widget test wraps the screen in a
  `MaterialApp` with the fake controller injected. New tests follow the same
  shape.

## 5. Commands

Always pass the backend URL via `--dart-define`.

```
flutter analyze
flutter test
```

- Chrome, backend on the same machine:
  ```
  flutter run -d chrome --dart-define=NOVA_API_BASE_URL=http://localhost:8080
  ```
- USB-attached Android phone, backend on this laptop — `adb reverse` maps
  `localhost` on the phone to the laptop:
  ```
  adb reverse tcp:8080 tcp:8080
  flutter run --dart-define=NOVA_API_BASE_URL=http://localhost:8080
  ```
- Android emulator — use the emulator's special host address `10.0.2.2`:
  ```
  flutter run -d emulator-5554 --dart-define=NOVA_API_BASE_URL=http://10.0.2.2:8080
  ```
- For Google sign-in also pass
  `--dart-define=NOVA_GOOGLE_SERVER_CLIENT_ID=<client-id>` (same value as
  the backend's `NOVASYS_GOOGLE_CLIENT_ID`).

## 6. Keeping this file current

Update this file when, and only when, one of these changes:

- who owns a package or feature folder
- a file becomes shared between modules
- a new trap is found that would waste someone else's time
- a convention changes (layering, naming, response shape, security)

Do NOT use this file as a work log. Do not add dated entries, task numbers,
finished features or progress notes. It must stay short enough to read in two
minutes, or nobody will read it and it stops working.

Whoever makes the change updates the file in the same pull request.
