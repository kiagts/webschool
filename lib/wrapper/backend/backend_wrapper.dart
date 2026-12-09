// backend_wrapper.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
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
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();

  final GlobalController globalController = Get.find<GlobalController>();
  final UserController userController = Get.find<UserController>();

  bool isResume = true;
  bool isInactive = false;
  bool isDetached = false;

  late final AnimationController _bottomNavAnimController;
  late final Animation<double> _bottomNavCurvedAnim;
  late final Animation<Offset> _bottomNavSlideAnim;

  // Akumulator jarak scroll vertikal agar scroll horizontal / sentuhan miring
  // tidak pernah memicu hide/show secara tidak sengaja
  double _accumulatedVerticalDelta = 0.0;

  // Ambang batas jarak scroll (hysteresis) untuk mencegah osilasi/kedipan
  static const double _hideScrollThreshold = 24.0;
  static const double _showScrollThreshold = -16.0;
  static const double _topSnapThreshold = 10.0;
  static const double _minScrollableExtent = 48.0;

  void _initBackendControllers() {
    // Controller global (Forum) selalu tersedia untuk semua user termasuk Public User
    if (!Get.isRegistered<ForumController>()) {
      Get.lazyPut<ForumController>(() => ForumController(), fenix: true);
    }

    // Controller khusus sekolah hanya diinisialisasi jika user terhubung ke sekolah
    if (firestoreRefs.hasSchool && !userController.isPublic) {
      if (!Get.isRegistered<LearningCenterController>()) {
        Get.put<LearningCenterController>(LearningCenterController());
      }
      if (!Get.isRegistered<NotificationController>()) {
        Get.put<NotificationController>(NotificationController());
      }
      if (!Get.isRegistered<ClassroomController>()) {
        Get.lazyPut<ClassroomController>(() => ClassroomController(), fenix: true);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initBackendControllers();

    _bottomNavAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 220),
      value: 1.0,
    );

    _bottomNavCurvedAnim = CurvedAnimation(
      parent: _bottomNavAnimController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    _bottomNavSlideAnim = Tween<Offset>(
      begin: const Offset(0.0, 1.0),
      end: Offset.zero,
    ).animate(_bottomNavCurvedAnim);
  }

  @override
  void didUpdateWidget(covariant BackendWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Pastikan BottomNavigation otomatis tampil kembali saat berpindah rute halaman
    if (oldWidget.state.uri.toString() != widget.state.uri.toString()) {
      _accumulatedVerticalDelta = 0.0;
      _showBottomNav();
    }
  }

  @override
  void dispose() {
    _bottomNavAnimController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Hanya hapus controller beserta fenix builder-nya jika user benar-benar sudah logout,
      // agar saat BackendWrapper hanya ter-rebuild di tengah sesi aktif, controller baru tidak ikut terhapus.
      if (userController.userData.value == null) {
        if (Get.isRegistered<ForumController>()) {
          Get.delete<ForumController>(force: true);
        }
        if (Get.isRegistered<LearningCenterController>()) {
          Get.delete<LearningCenterController>(force: true);
        }
        if (Get.isRegistered<ClassroomController>()) {
          Get.delete<ClassroomController>(force: true);
        }
        if (Get.isRegistered<NotificationController>()) {
          Get.delete<NotificationController>(force: true);
        }
      }
    });
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final bool newResume = state == AppLifecycleState.resumed;
    final bool newInactive = state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.hidden;
    final bool newDetached = state == AppLifecycleState.detached;

    final String userId = userController.userData.value?.id ?? fiEqualSafety;

    if (newResume) {
      firestoreRefs.userRef.doc(userId).set({
        'online': true,
        'last_activity': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    if ((newInactive && isInactive != newInactive) || (newDetached && isDetached != newDetached)) {
      firestoreRefs.userRef.doc(userId).set({
        'online': false,
        'last_activity': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    isResume = newResume;
    isInactive = newInactive;
    isDetached = newDetached;
  }

  void _showBottomNav() {
    if (!_bottomNavAnimController.isCompleted && _bottomNavAnimController.status != AnimationStatus.forward) {
      _bottomNavAnimController.forward();
    }
  }

  void _hideBottomNav() {
    if (_bottomNavAnimController.isCompleted || _bottomNavAnimController.status == AnimationStatus.forward) {
      _bottomNavAnimController.reverse();
    }
  }

  bool _handleScrollNotification(
    ScrollNotification notification,
    bool isMobile,
  ) {
    if (!isMobile) return false;

    // 1. Hanya proses scroll dari scrollable utama (depth == 0) dan vertikal.
    //    Ini mencegah nested ListView/SingleChildScrollView/tabel di dalam halaman
    //    memicu buka-tutup BottomNavigation secara acak.
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }

    final ScrollMetrics metrics = notification.metrics;

    // 2. Jika berada di paling atas halaman, selalu tampilkan BottomNavigation.
    if (metrics.pixels <= _topSnapThreshold) {
      _accumulatedVerticalDelta = 0.0;
      _showBottomNav();
      return false;
    }

    // 3. Jika konten halaman terlalu pendek untuk di-scroll secara bermakna,
    //    jangan pernah sembunyikan BottomNavigation.
    if (metrics.maxScrollExtent < _minScrollableExtent) {
      _accumulatedVerticalDelta = 0.0;
      _showBottomNav();
      return false;
    }

    // 4. Abaikan efek pantulan (overscroll / BouncingScrollPhysics) di ujung atas/bawah
    //    agar pantulan balik tidak terbaca sebagai scroll ke arah berlawanan.
    if (metrics.outOfRange) {
      _accumulatedVerticalDelta = 0.0;
      return false;
    }

    // 5. Hanya proses perubahan jarak vertikal nyata (ScrollUpdateNotification)
    if (notification is ScrollUpdateNotification) {
      final double delta = notification.scrollDelta ?? 0.0;
      if (delta == 0.0) return false;

      // Reset akumulator jika arah scroll vertikal berbalik
      if ((delta > 0 && _accumulatedVerticalDelta < 0) || (delta < 0 && _accumulatedVerticalDelta > 0)) {
        _accumulatedVerticalDelta = 0.0;
      }

      _accumulatedVerticalDelta += delta;

      // Scroll ke bawah melewati batas -> Sembunyikan BottomNavigation
      if (_accumulatedVerticalDelta > _hideScrollThreshold) {
        _accumulatedVerticalDelta = 0.0;
        _hideBottomNav();
      }
      // Scroll ke atas melewati batas -> Munculkan kembali BottomNavigation
      else if (_accumulatedVerticalDelta < _showScrollThreshold) {
        _accumulatedVerticalDelta = 0.0;
        _showBottomNav();
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (userController.userData.value == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.go(AppUrl.login);
        }
      });
      return const SizedBox.shrink();
    }

    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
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
        // extendBody menjaga tinggi viewport body tetap konstan 100% saat
        // BottomNavigation beranimasi, sehingga tidak ada relayout / kedipan.
        extendBody: isMobile,
        backgroundColor: isDesktop ? theme.scaffoldBackgroundColor : theme.cardColor,
        drawer: isDesktop
            ? null
            : Drawer(
                width: 276,
                backgroundColor: theme.cardColor,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.zero,
                ),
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
            ? RepaintBoundary(
                child: ClipRect(
                  child: SlideTransition(
                    position: _bottomNavSlideAnim,
                    child: FadeTransition(
                      opacity: _bottomNavCurvedAnim,
                      child: BottomNavigation(currentLocation: currentPath),
                    ),
                  ),
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}
