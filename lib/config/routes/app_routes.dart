import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/features/backend/dashboard/dashboard_wrapper.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/features/backend/forum/views/forum_detail_screen.dart';
import 'package:skulhub/features/backend/forum/views/forum_screen.dart';
import 'package:skulhub/features/backend/forum/views/my_post_screen.dart';
import 'package:skulhub/features/backend/forum/views/tag_post_screen.dart';
import 'package:skulhub/features/login_screen.dart';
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
          GoRoute(
            path: AppUrl.forum,
            builder: (context, state) => ForumScreen(),
            routes: [
              GoRoute(
                path: 'details',
                parentNavigatorKey: rootNavigatorKey,
                builder: (context, state) {
                  final String? id = state.uri.queryParameters['id'];
                  return ForumDetailScreen(postId: id ?? '', key: Key(id ?? ''));
                },
              ),
              GoRoute(
                path: 'tags',
                parentNavigatorKey: rootNavigatorKey,
                builder: (context, state) {
                  final String? tag = state.uri.queryParameters['value'];
                  return TagPostScreen(tag: tag ?? '', key: Key(tag ?? ''));
                },
              ),
              GoRoute(
                path: 'my-posts',
                parentNavigatorKey: rootNavigatorKey,
                builder: (context, state) {
                  return MyPostScreen();
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(path: AppUrl.login, builder: (context, state) => LoginScreen()),
    ],
  );

  static void goBack({String? backRoute, required BuildContext context}) {
    if (GoRouter.of(context).canPop()) {
      context.pop();
    } else {
      context.go(backRoute ?? '/');
    }
  }
}

Future pushScreen({required BuildContext context, required Widget widget}) async {
  return Navigator.of(context).push(
    PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => widget,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 1.0);
        const end = Offset.zero;
        const curve = Curves.easeInOut;
        var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        return SlideTransition(position: animation.drive(tween), child: child);
      },
    ),
  );
}

Future pushGlobalScreen({required Widget widget}) async {
  final navigator = AppRoutes.rootNavigatorKey.currentState;

  if (navigator == null) return null;
  return navigator.push(
    PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => widget,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 1.0);
        const end = Offset.zero;
        const curve = Curves.easeInOut;
        var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        return SlideTransition(position: animation.drive(tween), child: child);
      },
    ),
  );
}
