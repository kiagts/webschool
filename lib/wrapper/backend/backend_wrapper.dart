import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/bottom_navigation.dart';
import 'package:skulhub/shared_components/backend/sidebar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/global_controller.dart';

class BackendWrapper extends StatelessWidget {
  final Widget child;
  final GoRouterState state;
  const BackendWrapper({super.key, required this.state, required this.child});

  @override
  Widget build(BuildContext context) {
    GlobalController globalController = Get.find<GlobalController>();
    final userController = Get.find<UserController>();

    /// 🔹 cek login
    if (userController.userData.value == null) {
      Future.microtask(() => context.go("/login"));
      return const SizedBox.shrink();
    }

    return Obx(
      () => Scaffold(
        key: globalController.scaffoldKey,
        drawer: (ResponsiveBuilder.isDesktop(context))
            ? null
            : Drawer(
                child: Padding(
                  padding: const EdgeInsets.only(top: kSpacing),
                  child: Sidebar(
                    currentLocation: state.uri.toString(),
                    insideDrawer: true,
                  ),
                ),
              ),
        body: ResponsiveBuilder(
          mobileBuilder: (context, constraints) => child,
          tabletBuilder: (context, constraints) => child,
          desktopBuilder: (context, constraints) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 300,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(kBorderRadius),
                      child: Sidebar(
                        currentLocation: state.uri.toString(),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 10, 10, 0),
                    child: child,
                  ),
                ),
              ],
            );
          },
        ),
        extendBody: true,
        bottomNavigationBar: globalController.hideBottomNavbar.value || (ResponsiveBuilder.isDesktop(context))
            ? null
            : BottomNavigation(
                currentLocation: state.uri.toString(),
              ),
      ),
    );
  }
}
