import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import 'models/driver_support.dart';
import 'views/verify_documents_screen.dart';
import 'views/verify_under_review_screen.dart';
import 'views/verify_approved_screen.dart';
import 'views/verify_rejected_screen.dart';
import 'views/driver_payments_page.dart';
import 'views/driver_payout_page.dart';
import 'views/driver_support_page.dart';
import 'views/driver_ticket_page.dart';
import 'views/driver_documents_screen.dart';
import 'views/driver_price_route_screen.dart';
import 'views/driver_vehicle_screen.dart';
import 'views/finish_profile_screen.dart';
import 'views/vehicle_setup_screen.dart';
import 'views/pricing_setup_screen.dart';
import 'views/schools_route_setup_screen.dart';
import 'views/home_point_setup_screen.dart';

final driverRoutes = <RouteBase>[
  GoRoute(
    path: AppRoutes.driverFinishProfile,
    builder: (context, state) => const FinishProfileScreen(),
  ),
  GoRoute(
    path: AppRoutes.driverVehicle,
    builder: (context, state) => const DriverVehicleScreen(),
  ),
  GoRoute(
    path: AppRoutes.driverPriceRoute,
    builder: (context, state) => const DriverPriceRouteScreen(),
  ),
  GoRoute(
    path: AppRoutes.driverDocuments,
    builder: (context, state) => const DriverDocumentsScreen(),
  ),
  GoRoute(
    path: AppRoutes.driverVehicleSetup,
    builder: (context, state) => const VehicleSetupScreen(),
  ),
  GoRoute(
    path: AppRoutes.driverPricingSetup,
    builder: (context, state) => const PricingSetupScreen(),
  ),
  GoRoute(
    path: AppRoutes.driverSchoolsSetup,
    builder: (context, state) => const SchoolsRouteSetupScreen(),
  ),
  GoRoute(
    path: AppRoutes.driverHomePoint,
    builder: (context, state) => const HomePointSetupScreen(),
  ),
  GoRoute(
    path: AppRoutes.driverVerifyDocuments,
    builder: (context, state) => const VerifyDocumentsScreen(),
    routes: [
      GoRoute(
        path: 'review',
        builder: (context, state) => const VerifyUnderReviewScreen(),
      ),
      GoRoute(
        path: 'approved',
        builder: (context, state) => const VerifyApprovedScreen(),
      ),
      GoRoute(
        path: 'rejected',
        builder: (context, state) => const VerifyRejectedScreen(),
      ),
    ],
  ),
  GoRoute(
    path: AppRoutes.driverPayments,
    builder: (context, state) => const DriverPaymentsPage(),
    routes: [
      GoRoute(
        path: 'bank',
        builder: (context, state) => const DriverBankPage(),
      ),
      GoRoute(
        path: 'payouts/:id',
        builder: (context, state) =>
            DriverPayoutPage(id: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'statement',
            builder: (context, state) => DriverPayoutPage(
              id: state.pathParameters['id']!,
              statement: true,
            ),
          ),
        ],
      ),
    ],
  ),
  GoRoute(
    path: AppRoutes.driverSupport,
    builder: (context, state) => const DriverSupportPage(),
    routes: [
      GoRoute(
        path: 'new',
        builder: (context, state) => DriverTicketFormPage(
          kind: DriverTicketKind.values.firstWhere(
            (k) => k.name == state.uri.queryParameters['kind'],
            orElse: () => DriverTicketKind.complaint,
          ),
          reference: state.uri.queryParameters['reference'],
          fromChat: state.uri.queryParameters['chat'] == 'true',
        ),
      ),
      GoRoute(
        path: 'tickets',
        builder: (context, state) => const DriverTicketsPage(),
        routes: [
          GoRoute(
            path: ':id',
            builder: (context, state) => DriverTicketPage(
              id: state.pathParameters['id']!,
              submitted: state.uri.queryParameters['submitted'] == 'true',
            ),
          ),
        ],
      ),
    ],
  ),
];
