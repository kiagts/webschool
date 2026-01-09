import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/notification_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/controllers/classroom_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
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

class _BackendWrapperState extends State<BackendWrapper> with WidgetsBindingObserver {
  final learningCenterController = Get.put<LearningCenterController>(LearningCenterController());
  final NotificationController notificationController = Get.put(NotificationController());
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();

  GlobalController globalController = Get.find<GlobalController>();
  final userController = Get.find<UserController>();

  bool isResume = true;
  bool isInactive = false;
  bool isDetached = false;

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    //Lazy put of ForumController for better experiences
    Get.lazyPut(() => ForumController());
    Get.lazyPut(() => ClassroomController(context: context));
  }

  @override
  void dispose() {
    // TODO: implement dispose
    super.dispose();
    WidgetsBinding.instance.removeObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<ForumController>();
      Get.delete<LearningCenterController>();
      Get.delete<ClassroomController>();
      Get.delete<NotificationController>();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    bool newResume = state == AppLifecycleState.resumed;
    bool newInactive = state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.hidden;
    bool newDetached = state == AppLifecycleState.detached;

    if (newResume) {
      firestoreRefs.userRef.doc(userController.userData.value?.id ?? fiEqualSafety).set({
        'online': true,
        'last_activity': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    if ((newInactive && isInactive != newInactive) || (newDetached && isDetached != newDetached)) {
      firestoreRefs.userRef.doc(userController.userData.value?.id ?? fiEqualSafety).set({
        'online': false,
        'last_activity': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    isResume = newResume;
    isInactive = newInactive;
    isDetached = newDetached;
  }

  @override
  Widget build(BuildContext context) {
    /// 🔹 cek login
    if (userController.userData.value == null) {
      Future.microtask(() => context.go(AppUrl.login));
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
            return Padding(
              padding: const EdgeInsets.only(left: 10, right: 10, top: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  SizedBox(
                    width: 300,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(kBorderRadius),
                        child: Sidebar(
                          currentLocation: widget.state.uri.toString(),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: widget.child,
                  ),
                ],
              ),
            );
          },
        ),
        extendBody: true,
        bottomNavigationBar: globalController.hideBottomNavbar.value || (!ResponsiveBuilder.isMobile(context)) ? null : BottomNavigation(currentLocation: widget.state.uri.toString()),
      ),
    );
  }
}
