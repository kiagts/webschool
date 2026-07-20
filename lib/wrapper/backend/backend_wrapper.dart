// backend_wrapper.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'; // Ditambahkan untuk ScrollDirection
import 'package:flutter/services.dart';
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

import 'backend_appbar.dart';

class BackendWrapper extends StatefulWidget {
  final Widget child;
  final GoRouterState state;
  const BackendWrapper({super.key, required this.state, required this.child});

  @override
  State<BackendWrapper> createState() => _BackendWrapperState();
}

// Menambahkan SingleTickerProviderStateMixin untuk animasi
class _BackendWrapperState extends State<BackendWrapper> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final learningCenterController = Get.put<LearningCenterController>(LearningCenterController());
  final NotificationController notificationController = Get.put(NotificationController());
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();

  final GlobalController globalController = Get.find<GlobalController>();
  final userController = Get.find<UserController>();

  bool isResume = true;
  bool isInactive = false;
  bool isDetached = false;

  // Deklarasi Animation Controller untuk Bottom Navigation
  late AnimationController _bottomNavAnimController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Get.lazyPut(() => ForumController());
    Get.lazyPut(() => ClassroomController(context: context));

    // Inisialisasi Animation Controller
    _bottomNavAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300), // Durasi animasi slide
      value: 1.0, // Mulai dengan state 1.0 (Navbar Terlihat)
    );
  }

  @override
  void dispose() {
    // Membuang controller saat widget dihancurkan
    _bottomNavAnimController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<ForumController>();
      Get.delete<LearningCenterController>();
      Get.delete<ClassroomController>();
      Get.delete<NotificationController>();
    });
    super.dispose();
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
    if (userController.userData.value == null) {
      Future.microtask(() => context.go(AppUrl.login));
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final String currentPath = widget.state.uri.toString();

    // Padding Atas disederhanakan murni untuk jarak/ruang nafas[cite: 1]
    final double topPadding = ResponsiveBuilder.isDesktop(context) ? 8 : 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: isDark ? Theme.of(context).cardColor : Colors.transparent,
        systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        key: globalController.scaffoldKey,
        backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).scaffoldBackgroundColor : Theme.of(context).cardColor,
        drawer: ResponsiveBuilder.isDesktop(context)
            ? null
            : Drawer(
                backgroundColor: Theme.of(context).cardColor,
                elevation: 0,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                child: SafeArea(
                  child: Sidebar(
                    currentLocation: currentPath,
                    insideDrawer: true,
                  ),
                ),
              ),

        appBar: const BackendAppBar(),

        body: Stack(
          children: [
            Padding(
              // Hanya menggunakan topPadding karena bottomPadding sudah ditangani oleh animasi SizeTransition
              padding: EdgeInsets.only(top: topPadding),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (ResponsiveBuilder.isDesktop(context)) Sidebar(currentLocation: currentPath),

                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? 8 : 0),
                      // Membungkus widget.child saja agar Sidebar terbebas dari deteksi scroll
                      child: NotificationListener<UserScrollNotification>(
                        onNotification: (UserScrollNotification notification) {
                          // Hanya jalankan logika scroll ini di mobile
                          if (ResponsiveBuilder.isMobile(context)) {
                            if (notification.direction == ScrollDirection.reverse) {
                              // Scroll ke bawah -> Sembunyikan dengan animasi ke bawah
                              if (_bottomNavAnimController.isCompleted) {
                                _bottomNavAnimController.reverse();
                              }
                            } else if (notification.direction == ScrollDirection.forward) {
                              // Scroll ke atas -> Tampilkan dengan animasi ke atas
                              if (_bottomNavAnimController.isDismissed) {
                                _bottomNavAnimController.forward();
                              }
                            }
                          }
                          return false;
                        },
                        child: widget.child,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        // Menggunakan SizeTransition agar terlihat efek animasi meluncur yang mulus (slide)
        bottomNavigationBar: ResponsiveBuilder.isMobile(context)
            ? SizeTransition(
                sizeFactor: _bottomNavAnimController,
                axisAlignment: -1.0, // Memastikan animasi keluar ke bawah dan masuk dari bawah
                child: BottomNavigation(currentLocation: currentPath),
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}
