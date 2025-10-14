import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/controller/notification_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/controllers/classroom_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_controller.dart';
import 'package:skulhub/shared_components/backend/bottom_navigation.dart';
import 'package:skulhub/shared_components/backend/sidebar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/global_controller.dart';

class BackendWrapper extends StatefulWidget {
  final Widget child;
  final GoRouterState state;
  const BackendWrapper({super.key, required this.state, required this.child});

  @override
  State<BackendWrapper> createState() => _BackendWrapperState();
}

class _BackendWrapperState extends State<BackendWrapper> {
  final learningCenterController = Get.put<LearningCenterController>(LearningCenterController());
  final NotificationController notificationController = Get.put(NotificationController());

  GlobalController globalController = Get.find<GlobalController>();
  final userController = Get.find<UserController>();

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    //Lazy put of ForumController for better experiences
    Get.lazyPut(() => ForumController());
    Get.lazyPut(() => ClassroomController(context: context));
  }

  @override
  void dispose() {
    // TODO: implement dispose
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<ForumController>();
      Get.delete<LearningCenterController>();
      Get.delete<ClassroomController>();
      Get.delete<NotificationController>();
    });
  }

  @override
  Widget build(BuildContext context) {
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
                    currentLocation: widget.state.uri.toString(),
                    insideDrawer: true,
                  ),
                ),
              ),
        body: ResponsiveBuilder(
          mobileBuilder: (context, constraints) => widget.child,
          tabletBuilder: (context, constraints) => widget.child,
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
                        currentLocation: widget.state.uri.toString(),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 10, 10, 0),
                    child: widget.child,
                  ),
                ),
              ],
            );
          },
        ),
        extendBody: true,
        bottomNavigationBar: globalController.hideBottomNavbar.value || (ResponsiveBuilder.isDesktop(context)) ? null : BottomNavigation(currentLocation: widget.state.uri.toString()),
      ),
    );
  }
}
