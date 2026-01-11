import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lottie/lottie.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/firebase_messaging_service.dart';
import 'package:skulhub/utils/services/local_notification_service.dart';
import 'package:skulhub/utils/services/web_service.dart';
import 'package:universal_platform/universal_platform.dart';
import '../reference/reference.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class GlobalWrapper extends StatefulWidget {
  final Widget child;
  const GlobalWrapper({super.key, required this.child});

  @override
  State<GlobalWrapper> createState() => _GlobalWrapperState();
}

class _GlobalWrapperState extends State<GlobalWrapper> {
  Rxn<UserModel> user = Get.find<UserController>().userData;
  final FirestoreReferences _dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  final TextEditingController codeText = TextEditingController();
  final ThemeController themeController = Get.find<ThemeController>();
  bool _isConnecting = false;

  @override
  void initState() {
    super.initState();
    themeController.loadTheme(context);

    // Configure notification navigation
    if (UniversalPlatform.isMobile) {
      try {
        FirebaseMessagingService().configureNavigation(context);
        LocalNotificationService.getBackgroundNotification(context);
      } catch (e, stackTrace) {
        if (kDebugMode) {
          print('Failed to configure notification navigation: $e\n$stackTrace');
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notification services unavailable. Please check your settings.')),
        );
      }
    }

    // Update title, favicon, and manifest for web
    if (kIsWeb) {
      if (institutionSettingController.schoolSetting.value?.id != null) {
        WebService().updatePageTitleFaviconAndManifest(institutionSettingController.schoolSetting.value);
      }
      ever(institutionSettingController.schoolSetting, (sc) {
        if (sc != null) WebService().updatePageTitleFaviconAndManifest(institutionSettingController.schoolSetting.value);
      });
    }
  }

  Widget noSchoolIdWidget() => kIsWeb
      ? Scaffold(
          body: Center(child: Image.asset('assets/images/raster/404.png')),
        )
      : setUrlWidget();

  Widget setUrlWidget() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.cardColor,
      // SafeArea ensures content doesn't overlap with notches or status bars
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 1. Engaging Visual
                Lottie.asset(
                  'assets/lottie/welcome.json',
                  height: 220,
                  repeat: true,
                ),
                const SizedBox(height: 20),

                // 2. Clear Headline and Subtitle
                Text(
                  "Find Your School",
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Please enter your school's unique ID (NPSN etc).",
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 32),

                // 3. Modernized Input Field
                TextField(
                  controller: codeText,
                  style: AppDecoration.inputTextStyle(context),
                  decoration: AppDecoration.customInputDecoration(context, hintText: 'Enter your school unique ID'),
                ),
                const SizedBox(height: 24),

                // 4. Primary Action Button
                SizedBox(
                  width: double.infinity,
                  height: 45,
                  child: DynamicButton(
                    isLoading: _isConnecting,
                    onTap: _isConnecting
                        ? null
                        : () async {
                            String code = codeText.text.trim();
                            if (code.isNotEmpty) {
                              setState(() => _isConnecting = true); // Start Loading
                              try {
                                QuerySnapshot querySnapshot = await _dbRefs.schoolsRef.where('institution_code', isEqualTo: code).limit(1).get();

                                if (querySnapshot.size > 0) {
                                  String schoolId = querySnapshot.docs.first.id;
                                  String schoolDomain = InstitutionSettingModel.fromFirestore(querySnapshot.docs.first).domain ?? defaultDomain;

                                  await _dbRefs.setSchoolId(schoolId, schoolDomain);
                                } else {
                                  _showErrorSnackBar('No school found for: $code');
                                }
                              } catch (e) {
                                _showErrorSnackBar('Connection failed: $e');
                              } finally {
                                if (mounted) setState(() => _isConnecting = false); // Stop Loading
                              }
                            }
                          },
                    builder: (isHovered) => Text(
                      AppHelper.translate('connect_now').toTitleCase(),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Helper method for consistent error messages
  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.redAccent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => !_dbRefs.isInitialized.value
          ? Scaffold(
              body: const LoadingAnimationWidget(),
              backgroundColor: Theme.of(context).cardColor,
            )
          : (_dbRefs.schoolId.value == null ? noSchoolIdWidget() : widget.child),
    );
  }
}
