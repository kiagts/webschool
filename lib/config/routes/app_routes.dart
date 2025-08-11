import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/features/backend/dashboard/dashboard_wrapper.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/shared_components/error_screen.dart';
import 'package:skulhub/wrapper/backend/backend_wrapper.dart';

/// GoRouter configuration
class AppRoutes {
  static final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
  static final GlobalKey<NavigatorState> backendNavigatorKey = GlobalKey<NavigatorState>();

  static final GoRouter router = GoRouter(
    routerNeglect: true,
    initialLocation: AppUrl.dashboard,
    navigatorKey: rootNavigatorKey,
    errorPageBuilder: (context, state) {
      return MaterialPage(key: state.pageKey, child: ErrorScreen());
    },
    routes: <RouteBase>[
      ShellRoute(
        navigatorKey: backendNavigatorKey,
        builder: (context, state, child) => BackendWrapper(state: state, child: child),
        routes: <RouteBase>[
          GoRoute(path: AppUrl.dashboard, builder: (context, state) => const DashboardWrapper()),
        ],
      ),
    ],
  );
}
