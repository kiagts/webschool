import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_preview/device_preview.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fullscreen/flutter_fullscreen.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_messaging_service.dart';
import 'package:skulhub/utils/services/local_notification_service.dart';
import 'package:universal_platform/universal_platform.dart';
import 'package:url_strategy/url_strategy.dart';

import 'config/language/language.dart';
import 'config/themes/scroll_beahaviour.dart';
import 'controller/global_controller.dart';
import 'controller/theme_controller.dart';
import 'firebase_options.dart';

final GlobalKey<ScaffoldMessengerState> globalMessengerKey = GlobalKey<ScaffoldMessengerState>();

void main() async {
  // Menghapus WidgetsFlutterBinding.ensureInitialized();
  // Gunakan DevicePreview.enable() yang sudah mencakup fungsi ensureInitialized.
  // if (kDebugMode && kIsWeb) {
  //   DevicePreview.enable();
  // } else {
  WidgetsFlutterBinding.ensureInitialized();
  //}

  setPathUrlStrategy();
  await EasyLocalization.ensureInitialized();
  await FullScreen.ensureInitialized();

  if (UniversalPlatform.isAndroid) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  // Initialize Firebase with retry logic
  await initializeFirebaseWithRetry();

  // Set up GoRouter
  GoRouter.optionURLReflectsImperativeAPIs = true;

  // Initialize notification services
  if (UniversalPlatform.isMobile) {
    try {
      // Initialize LocalNotificationService first
      await LocalNotificationService.initialize();

      // Set Firebase background message handler
      FirebaseMessaging.onBackgroundMessage(FirebaseMessagingService.firebaseMessagingBackgroundHandler);

      // Initialize FirebaseMessagingService (core setup, no context)
      await FirebaseMessagingService().initializeWithoutContext();
    } catch (e, stackTrace) {
      if (kDebugMode) {
        print('Failed to initialize notification services: $e\n$stackTrace');
      }
    }
  }

  // Initialize Firestore settings
  // FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);

  // Initialize GetX controllers
  FirestoreReferences dbRef = Get.put(FirestoreReferences(), permanent: true);
  await dbRef.init();
  Get.put(ThemeController(), permanent: true);
  Get.put(GlobalController(), permanent: true);
  Get.put(InstitutionSettingController(), permanent: true);
  Get.put(UserController(), permanent: true);

  EasyLocalization.logger.enableBuildModes = [];

  runApp(
    // Wrap the entire app in DevicePreview
    DevicePreview(
      //enabled: false,
      enabled: !kReleaseMode && kIsWeb, // Automatically disables in production/release mode
      builder: (context) => EasyLocalization(
        supportedLocales: Language.supportedLocales(),
        saveLocale: true,
        path: 'assets/languages',
        useFallbackTranslations: true,
        fallbackLocale: const Locale('en'),
        child: const MyApp(),
      ),
    ),
  );
}

/// Initializes Firebase with retry logic
Future<void> initializeFirebaseWithRetry({int retryCount = 3, Duration retryDelay = const Duration(seconds: 2)}) async {
  for (var attempt = 1; attempt <= retryCount; attempt++) {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      if (kDebugMode) {
        print('Firebase initialized successfully');
      }
      return;
    } catch (e) {
      if (kDebugMode) {
        print('Firebase initialization attempt $attempt/$retryCount failed: $e');
      }
      if (attempt == retryCount) rethrow;
      await Future.delayed(retryDelay);
    }
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    rebuildAllChildren(context);
    return Obx(() {
      final themeController = Get.find<ThemeController>();
      final bool isDark = themeController.isDark.value;
      final Color navBarBgColor = isDark ? const Color(0xFF262837) : Colors.white;

      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: navBarBgColor,
          systemNavigationBarDividerColor: isDark ? const Color(0xFF1F212C) : Colors.grey.shade200,
          systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        ),
        child: MaterialApp.router(
          scrollBehavior: CustomScrollBehavior(),
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: globalMessengerKey,
          localizationsDelegates: [FlutterQuillLocalizations.delegate, ...context.localizationDelegates],
          supportedLocales: context.supportedLocales,
          locale: context.locale,
          theme: themeController.theme,
          routerConfig: AppRoutes.router,
          builder: (context, child) {
            final Widget content = child ?? const SizedBox.shrink();
            // Global bottom SafeArea pada Android (terutama Android 15+ edge-to-edge):
            // Menjaga seluruh BottomNavigationBar, BottomSheet, Modal, dan FAB selalu berada
            // di atas Android system navigation bar tanpa double-padding & tanpa ganggu keyboard.
            if (UniversalPlatform.isAndroid) {
              return ColoredBox(
                color: navBarBgColor,
                child: SafeArea(
                  top: false,
                  left: false,
                  right: false,
                  bottom: true,
                  child: ColoredBox(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child: content,
                  ),
                ),
              );
            }
            return ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: content,
            );
          },
        ),
      );
    });
  }

  void rebuildAllChildren(BuildContext context) {
    void rebuild(Element el) {
      el.markNeedsBuild();
      el.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }
}
