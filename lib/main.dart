import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_preview/device_preview.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_fullscreen/flutter_fullscreen.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/school_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:url_strategy/url_strategy.dart';
import 'config/language/language.dart';
import 'controller/global_controller.dart';
import 'controller/theme_controller.dart';
import 'reference/firebase_default_platform.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setPathUrlStrategy();
  await EasyLocalization.ensureInitialized();
  await FullScreen.ensureInitialized();

  //Firebase Setting
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
  //Go Router Setting
  GoRouter.optionURLReflectsImperativeAPIs = true;

  FirestoreReferences dbRef = Get.put(FirestoreReferences(), permanent: true);
  await dbRef.init();
  Get.put(ThemeController(), permanent: true);
  Get.put(GlobalController(), permanent: true);
  Get.put(SchoolSettingController(), permanent: true);
  Get.put(UserController(), permanent: true);

  EasyLocalization.logger.enableBuildModes = [];

  // runApp(MyApp());

  runApp(
    DevicePreview(
      enabled: !kReleaseMode && kIsWeb,
      builder: (context) => EasyLocalization(
        supportedLocales: Language.supportedLocales(),
        saveLocale: true,
        path: 'assets/languages',
        useFallbackTranslations: true,
        fallbackLocale: const Locale('en'),
        child: const MyApp(),
      ), // Wrap your app
    ),

    // DevicePreview(
    //   enabled: !kReleaseMode,
    //   builder: (context) => MyApp(), // Wrap your app
    // ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final themeController = Get.find<ThemeController>();
      return MaterialApp.router(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: [FlutterQuillLocalizations.delegate, ...context.localizationDelegates],
        supportedLocales: context.supportedLocales,
        locale: context.locale,
        theme: themeController.theme, // Reactive theme
        routerConfig: AppRoutes.router,
      );
    });
  }
}
