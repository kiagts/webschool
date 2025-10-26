import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lottie/lottie.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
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
  final TextEditingController urlText = TextEditingController();
  final ThemeController themeController = Get.find<ThemeController>();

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

  Widget noSchoolIdWidget() => kIsWeb ? Scaffold(body: Center(child: Image.asset('assets/images/raster/404.png'))) : setUrlWidget();

  Widget setUrlWidget() => Scaffold(
    backgroundColor: Theme.of(context).cardColor,
    body: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
          Lottie.asset('assets/lottie/community.json'),
          TextField(
            controller: urlText,
            style: AppDecoration.inputTextStyle(context),
            decoration: AppDecoration.customInputDecoration(
              context,
              prefixIcon: Padding(
                padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 4),
                child: Text(
                  'https://',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 15),
          DynamicButton(
            onTap: () async {
              String url = urlText.text;
              if (url.isNotEmpty) {
                try {
                  String domain = url.toLowerCase().trim();
                  QuerySnapshot querySnapshot = await _dbRefs.schoolsRef.where('domain', isEqualTo: domain).limit(1).get();
                  if (querySnapshot.size > 0) {
                    String schoolId = querySnapshot.docs.first.id;
                    await _dbRefs.setSchoolId(schoolId, domain);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('No school found for domain: $domain')),
                    );
                  }
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Invalid URL: $e')),
                  );
                }
              }
            },
            builder: (isHovered) => Text(
              AppHelper.translate('submit').toTitleCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    ),
  );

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
