// backend_wrapper.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/controller/notification_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/controllers/classroom_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/bottom_navigation.dart';
import 'package:skulhub/shared_components/backend/sidebar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import 'backend_appbar.dart';

class BackendWrapper extends StatefulWidget {
  final Widget child;
  final GoRouterState state;

  const BackendWrapper({
    super.key,
    required this.state,
    required this.child,
  });

  @override
  State<BackendWrapper> createState() => _BackendWrapperState();
}

class _BackendWrapperState extends State<BackendWrapper> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final learningCenterController = Get.put<LearningCenterController>(LearningCenterController());
  final NotificationController notificationController = Get.put(NotificationController());
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();

  final GlobalController globalController = Get.find<GlobalController>();
  final userController = Get.find<UserController>();

  bool isResume = true;
  bool isInactive = false;
  bool isDetached = false;

  late final AnimationController _bottomNavAnimController;
  late final Animation<double> _bottomNavCurvedAnim;

  // Akumulator jarak scroll vertikal agar scroll horizontal / sentuhan miring
  // tidak pernah memicu hide/show secara tidak sengaja
  double _accumulatedVerticalDelta = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Get.lazyPut(() => ForumController());
    Get.lazyPut(() => ClassroomController(context: context));

    _bottomNavAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 240),
      value: 1.0,
    );

    _bottomNavCurvedAnim = CurvedAnimation(
      parent: _bottomNavAnimController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didUpdateWidget(covariant BackendWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Pastikan BottomNavigation otomatis tampil kembali saat berpindah rute halaman
    if (oldWidget.state.uri.toString() != widget.state.uri.toString()) {
      _accumulatedVerticalDelta = 0.0;
      if (!_bottomNavAnimController.isCompleted) {
        _bottomNavAnimController.forward();
      }
    }
  }

  @override
  void dispose() {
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

  bool _handleScrollNotification(ScrollNotification notification, bool isMobile) {
    if (!isMobile) return false;

    // 1. Abaikan 100% semua scroll horizontal (tabel, filter chip, list kartu horizontal, dll.)
    if (notification.metrics.axis != Axis.vertical) {
      return false;
    }

    // 2. Jika posisi scroll berada di paling atas halaman, selalu tampilkan Bottom Navigation
    if (notification.metrics.pixels <= 10.0) {
      _accumulatedVerticalDelta = 0.0;
      if (!_bottomNavAnimController.isCompleted && _bottomNavAnimController.status != AnimationStatus.forward) {
        _bottomNavAnimController.forward();
      }
      return false;
    }

    // 3. Hanya proses perubahan jarak vertikal nyata (ScrollUpdateNotification)
    if (notification is ScrollUpdateNotification) {
      final double delta = notification.scrollDelta ?? 0.0;
      if (delta == 0.0) return false;

      // Reset akumulator jika arah scroll vertikal berbalik
      if ((delta > 0 && _accumulatedVerticalDelta < 0) || (delta < 0 && _accumulatedVerticalDelta > 0)) {
        _accumulatedVerticalDelta = 0.0;
      }

      _accumulatedVerticalDelta += delta;

      // Scroll ke bawah lebih dari 18px -> Sembunyikan BottomNavigation dengan mulus
      if (_accumulatedVerticalDelta > 18.0) {
        _accumulatedVerticalDelta = 0.0;
        if (_bottomNavAnimController.isCompleted || _bottomNavAnimController.status == AnimationStatus.forward) {
          _bottomNavAnimController.reverse();
        }
      }
      // Scroll ke atas lebih dari 12px -> Munculkan kembali BottomNavigation dengan mulus
      else if (_accumulatedVerticalDelta < -12.0) {
        _accumulatedVerticalDelta = 0.0;
        if (_bottomNavAnimController.isDismissed || _bottomNavAnimController.status == AnimationStatus.reverse) {
          _bottomNavAnimController.forward();
        }
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (userController.userData.value == null) {
      Future.microtask(() => context.go(AppUrl.login));
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final String currentPath = widget.state.uri.toString();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: isDark ? theme.cardColor : Colors.white,
        systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        key: globalController.scaffoldKey,
        backgroundColor: isDesktop ? theme.scaffoldBackgroundColor : theme.cardColor,
        drawer: isDesktop
            ? null
            : Drawer(
                width: 276,
                backgroundColor: theme.cardColor,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                child: SafeArea(
                  child: Sidebar(
                    currentLocation: currentPath,
                    insideDrawer: true,
                  ),
                ),
              ),
        appBar: BackendAppBar(currentLocation: currentPath),
        body: Padding(
          padding: EdgeInsets.only(top: isDesktop ? 8 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isDesktop) Sidebar(currentLocation: currentPath),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: isDesktop ? 8 : 0),
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (notification) => _handleScrollNotification(notification, isMobile),
                    child: widget.child,
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: isMobile
            ? SizeTransition(
                sizeFactor: _bottomNavCurvedAnim,
                axisAlignment: -1.0,
                child: FadeTransition(
                  opacity: _bottomNavCurvedAnim,
                  child: BottomNavigation(currentLocation: currentPath),
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}
