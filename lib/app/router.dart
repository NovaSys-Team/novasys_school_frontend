import 'package:go_router/go_router.dart';

import '../features/auth/controllers/demo_auth_controller.dart';
import '../features/auth/models/email_verification.dart';
import '../features/auth/views/auth_form_page.dart';
import '../features/auth/views/driver_integration_unavailable_page.dart';
import '../features/auth/views/complete_profile_page.dart';
import '../features/auth/views/forgot_password_page.dart';
import '../features/auth/views/reset_password_page.dart';
import '../features/auth/views/splash_page.dart';
import '../features/auth/views/verify_page.dart';
import '../features/auth/views/welcome_page.dart';
import '../features/more/views/more_page.dart';
import '../features/parent/controllers/attendance_controller.dart';
import '../features/parent/views/absence_recorded_page.dart';
import '../features/parent/views/attendance_page.dart';
import '../features/parent/views/mark_absent_page.dart';
import '../features/parent/views/home_page.dart';
import '../features/parent/views/find_driver_page.dart';
import '../features/parent/views/driver_details_page.dart';
import '../features/parent/views/child_form_page.dart';
import '../features/parent/views/children_page.dart';
import '../features/parent/controllers/student_controller.dart';
import '../features/parent/services/student_api.dart';
import '../features/parent/views/seat_requests_page.dart';
import '../features/parent/widgets/seat_request_form.dart';
import '../features/parent/views/notifications_page.dart';
import '../features/parent/views/trips_page.dart';
import '../features/parent/models/payment.dart';
import '../features/parent/views/payments_page.dart';
import '../features/parent/views/checkout_page.dart';
import '../features/parent/views/payment_receipt_page.dart';
import '../features/parent/views/support_page.dart';
import '../features/parent/views/support_ticket_page.dart';
import '../features/parent/views/support_chat_page.dart';
import '../features/driver/routes.dart';
import '../features/driver/views/driver_account_screen.dart';
import '../features/driver/views/driver_home_screen.dart';
import '../features/driver/views/driver_requests_placeholder.dart';
import '../features/driver/views/driver_shell.dart';
import 'routes.dart';
import 'shell.dart';

export 'routes.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: AppRoutes.root,
  refreshListenable: demoAuth,
  redirect: (context, state) {
    final path = state.uri.path;
    final driver = path == '/driver' || path.startsWith('/driver/');
    final parent = [
      AppRoutes.home,
      AppRoutes.findDriver,
      AppRoutes.trips,
      AppRoutes.notifications,
      AppRoutes.more,
      AppRoutes.payments,
      AppRoutes.support,
      AppRoutes.children,
    ].any((root) => path == root || path.startsWith('$root/'));
    if (!driver && !parent) return null;
    if (!demoAuth.hasSession) return AppRoutes.welcome;
    if (driver && !demoAuth.canAccessDriver) return demoAuth.landingRoute;
    if (parent && demoAuth.role != ProfileRole.parent) {
      return demoAuth.landingRoute;
    }
    return null;
  },
  routes: [
    GoRoute(
      path: AppRoutes.driverUnavailable,
      builder: (context, state) => const DriverIntegrationUnavailablePage(),
    ),
    ...driverRoutes,
    GoRoute(
      path: AppRoutes.root,
      builder: (context, state) => const SplashPage(),
    ),
    GoRoute(
      path: AppRoutes.welcome,
      builder: (context, state) => const WelcomePage(),
    ),
    GoRoute(
      path: AppRoutes.signup,
      builder: (context, state) => const AuthFormPage(isSignup: true),
    ),
    GoRoute(
      path: AppRoutes.login,
      builder: (context, state) => const AuthFormPage(isSignup: false),
    ),
    GoRoute(
      path: AppRoutes.verify,
      redirect: (context, state) =>
          state.extra is EmailVerification ? null : AppRoutes.welcome,
      builder: (context, state) =>
          VerifyPage(details: state.extra! as EmailVerification),
    ),
    GoRoute(
      path: AppRoutes.completeProfile,
      redirect: (context, state) => switch (state.extra) {
        EmailVerification(purpose: EmailVerificationPurpose.registration) =>
          null,
        _ => AppRoutes.signup,
      },
      builder: (context, state) =>
          CompleteProfilePage(details: state.extra! as EmailVerification),
    ),
    GoRoute(
      path: AppRoutes.forgotPassword,
      builder: (context, state) => const ForgotPasswordPage(),
    ),
    GoRoute(
      path: AppRoutes.resetPassword,
      redirect: (context, state) =>
          state.extra is PasswordResetCode ? null : AppRoutes.forgotPassword,
      builder: (context, state) =>
          ResetPasswordPage(details: state.extra! as PasswordResetCode),
    ),
    GoRoute(
      path: AppRoutes.children,
      builder: (context, state) => const ChildrenPage(),
    ),
    GoRoute(
      path: AppRoutes.addChild,
      builder: (context, state) => const ChildFormPage(),
    ),
    GoRoute(
      path: '${AppRoutes.children}/:id/edit',
      // Reading children here also starts the first load. A link to a child
      // this parent does not have falls back to the list.
      redirect: (context, state) =>
          _childOf(state.pathParameters['id']) == null
          ? AppRoutes.children
          : null,
      builder: (context, state) =>
          ChildFormPage(child: _childOf(state.pathParameters['id'])),
    ),
    GoRoute(
      path: AppRoutes.seatRequests,
      builder: (context, state) => const SeatRequestsPage(),
    ),
    GoRoute(
      path: '${AppRoutes.seatRequests}/:id',
      builder: (context, state) =>
          SeatRequestsPage(driverId: state.pathParameters['id']),
    ),
    GoRoute(
      path: '${AppRoutes.findDriver}/driver/:id/request',
      builder: (context, state) =>
          SeatRequestForm(driverId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '${AppRoutes.findDriver}/driver/:id',
      builder: (context, state) =>
          DriverDetailsPage(id: state.pathParameters['id']!),
    ),
    GoRoute(
      path: AppRoutes.checkout,
      builder: (context, state) => const CheckoutPage(),
    ),
    GoRoute(
      path: AppRoutes.receipt,
      redirect: (context, state) =>
          state.extra is PaymentTransaction ? null : AppRoutes.payments,
      builder: (context, state) =>
          PaymentReceiptPage(payment: state.extra! as PaymentTransaction),
    ),
    GoRoute(
      path: AppRoutes.support,
      builder: (context, state) => const SupportPage(),
      routes: [
        GoRoute(
          path: 'complaint',
          builder: (context, state) => SupportFormPage(
            fromChat: state.uri.queryParameters['chat'] == 'true',
          ),
        ),
        GoRoute(
          path: 'service',
          builder: (context, state) => const SupportFormPage(service: true),
        ),
        GoRoute(
          path: 'chat',
          builder: (context, state) => const SupportChatPage(),
        ),
        GoRoute(
          path: 'tickets/:id',
          builder: (context, state) => SupportTicketPage(
            id: state.pathParameters['id']!,
            submitted: state.uri.queryParameters['submitted'] == 'true',
          ),
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.markAbsent,
      builder: (context, state) => const MarkAbsentPage(),
    ),
    GoRoute(
      path: '${AppRoutes.absenceRecorded}/:id',
      builder: (context, state) {
        final record = parentAttendance.receiptFor(
          int.tryParse(state.pathParameters['id'] ?? ''),
          demoAuth.email,
        );
        return record == null
            ? AbsenceFailedPage(
                reason: 'This confirmation is unavailable in the current demo session.',
                onRetry: () => context.go(AppRoutes.markAbsent),
              )
            : AbsenceRecordedPage(record: record);
      },
    ),
    GoRoute(
      path: AppRoutes.attendance,
      builder: (context, state) => const AttendancePage(),
    ),
    ShellRoute(
      builder: (context, state, child) =>
          DriverShell(location: state.uri.path, child: child),
      routes: [
        GoRoute(
          path: AppRoutes.driverHome,
          builder: (context, state) => const DriverHomeScreen(),
        ),
        GoRoute(
          path: AppRoutes.driverRequests,
          builder: (context, state) => const DriverRequestsPlaceholder(),
        ),
        // Account is tab 3 of DriverShell, so it belongs inside the shell.
        // Declared outside it, the screen had to draw its own bar, which is
        // the older Material one and not the bar the other tabs use.
        GoRoute(
          path: AppRoutes.driverAccount,
          builder: (context, state) => const DriverAccountScreen(),
        ),
      ],
    ),
    ShellRoute(
      builder: (context, state, child) =>
          AppShell(location: state.uri.path, child: child),
      routes: [
        GoRoute(
          path: AppRoutes.payments,
          builder: (context, state) => const PaymentsPage(),
        ),
        GoRoute(
          path: AppRoutes.home,
          builder: (context, state) => const HomePage(),
        ),
        GoRoute(
          path: AppRoutes.findDriver,
          builder: (context, state) => const FindDriverPage(),
        ),
        GoRoute(
          path: AppRoutes.trips,
          builder: (context, state) => const TripsPage(),
        ),
        GoRoute(
          path: AppRoutes.notifications,
          builder: (context, state) => const NotificationsPage(),
        ),
        GoRoute(
          path: AppRoutes.more,
          builder: (context, state) => const MorePage(),
        ),
      ],
    ),
  ],
);

/// The loaded child with this id, or null when the parent has no such child.
Child? _childOf(String? rawId) {
  final id = int.tryParse(rawId ?? '');
  if (id == null) return null;
  for (final child in parentStudents.children) {
    if (child.id == id) return child;
  }
  return null;
}
