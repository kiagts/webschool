import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:lottie/lottie.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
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

import '../reference/firebase_reference.dart'; // Ensure this points to your FirestoreReferences file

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

    // --- 1. Notification Setup ---
    if (UniversalPlatform.isMobile) {
      try {
        FirebaseMessagingService().configureNavigation(context);
        LocalNotificationService.getBackgroundNotification(context);
      } catch (e, stackTrace) {
        if (kDebugMode) {
          print('Failed to configure notification navigation: $e\n$stackTrace');
        }
      }
    }

    // --- 2. Initial Web Title Update ---
    if (kIsWeb && institutionSettingController.schoolSetting.value?.id != null) {
      WebService().updatePageTitleFaviconAndManifest(institutionSettingController.schoolSetting.value);
    }

    // --- 3. MAIN LISTENER: React to School Settings Changes ---
    // This runs whenever InstitutionSettingController finishes fetching data.
    ever(institutionSettingController.schoolSetting, (setting) {
      if (setting != null) {
        // A. Update Web Title/Favicon
        if (kIsWeb) {
          WebService().updatePageTitleFaviconAndManifest(setting);
        }

        // B. Save to History (The part you wanted)
        // We ensure we have both the Settings and the School ID
        if (_dbRefs.schoolId.value != null) {
          // Note: Ensure 'saveSchoolToHistory' exists in your FirestoreReferences class
          _dbRefs.saveSchoolToHistory(
            _dbRefs.schoolId.value!,
            setting.domain ?? '',
            setting.name ?? 'Unknown School',
            // Assumes your model has 'institutionCode'. If not, use '' or setting.id
            code: setting.institutionCode,
            logo: setting.logo,
          );
        }
      }
    });
  }

  // --- UI WIDGETS (Unchanged) ---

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
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Lottie.asset(
                  'assets/lottie/welcome.json',
                  height: 220,
                  repeat: true,
                ),
                const SizedBox(height: 20),
                Text(
                  AppHelper.translate("find_your_school"),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Please enter your school's unique ID (NPSN etc).",
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 32),
                TextField(
                  controller: codeText,
                  style: AppDecoration.inputTextStyle(context),
                  decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate("enter_school_unique_id")),
                ),
                const SizedBox(height: 24),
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
                              setState(() => _isConnecting = true);
                              try {
                                print('code $code');

                                QuerySnapshot querySnapshot = await _dbRefs.schoolsRef.where('institution_code', isEqualTo: code).limit(1).get();

                                print(querySnapshot.size);

                                if (querySnapshot.size > 0) {
                                  String schoolId = querySnapshot.docs.first.id;
                                  // We don't strictly need to fetch domain here manually as controller will do it,
                                  // but it's good for the setSchoolId call.
                                  String schoolDomain = InstitutionSettingModel.fromFirestore(querySnapshot.docs.first).domain ?? defaultDomain;

                                  await _dbRefs.setSchoolId(schoolId, schoolDomain);
                                  // The 'ever' listener in initState will now trigger automatically
                                  // once the controller fetches the data!
                                } else {
                                  _showErrorSnackBar('No school found for: $code');
                                }
                              } catch (e) {
                                _showErrorSnackBar('Connection failed: $e');
                              } finally {
                                if (mounted) setState(() => _isConnecting = false);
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
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(child: Divider(color: colorScheme.onSurface.withOpacity(0.12))),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        "or",
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withOpacity(0.5),
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: colorScheme.onSurface.withOpacity(0.12))),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 45,
                  child: OutlinedButton.icon(
                    onPressed: _isConnecting
                        ? null
                        : () async {
                            await _dbRefs.setPublicMode();
                          },
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: theme.primaryColor.withOpacity(0.35)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: Icon(Remix.global_line, size: 18, color: theme.primaryColor),
                    label: Text(
                      "Continue as Public User",
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: theme.primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Access Explore, Courses, Competitions, and Community Forum without a school.",
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: colorScheme.onSurface.withOpacity(0.55),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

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
      () {
        if (!_dbRefs.isInitialized.value) {
          return Scaffold(
            body: const LoadingAnimationWidget(),
            backgroundColor: Theme.of(context).cardColor,
          );
        }

        // Web tetap wajib punya schoolId; Mobile/Desktop boleh schoolId ATAU isPublicMode
        final bool hasAccess = kIsWeb ? _dbRefs.hasSchool : _dbRefs.hasWorkspace;
        return hasAccess ? widget.child : noSchoolIdWidget();
      },
    );
  }
}
