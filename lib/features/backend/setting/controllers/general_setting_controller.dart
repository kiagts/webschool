import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class GeneralSettingController extends GetxController {
  final BuildContext context;
  GeneralSettingController({required this.context});

  final formKey = GlobalKey<FormBuilderState>();
  final isLoading = true.obs;
  final isSaving = false.obs;

  /// Tab pengelompokan halaman General Setting agar tidak perlu scroll panjang:
  /// `'identity'` (Identitas & Akademik) | `'point_policy'` (Sistem Poin & Disiplin) | `'contact_social'` (Kontak & Media Sosial)
  final activeTab = 'identity'.obs;

  final nameController = TextEditingController();
  final logoController = TextEditingController();
  final textLogoController = TextEditingController();
  final backgroundImageController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final addressController = TextEditingController();
  final descriptionController = TextEditingController();
  final gptApiKeyController = TextEditingController();
  final whatsappUrlController = TextEditingController();
  final facebookUrlController = TextEditingController();
  final instagramUrlController = TextEditingController();
  final youtubeUrlController = TextEditingController();
  final institutionIdController = TextEditingController();
  final logoImage = Rxn<XFile>();
  final textLogoImage = Rxn<XFile>();
  final backgroundImage = Rxn<XFile>();

  final runningYears = <String>[].obs;
  final selectedRunningYear = Rxn<String>();
  final selectedSemester = Rxn<String>();
  final semestersList = ['Odd', 'Even'].obs;
  final selectedType = Rxn<String>();

  final supportsDualPaths = false.obs;
  final allowStudentViewMark = false.obs;

  // === Dynamic Timezone ===
  final selectedGmtOffset = Rxn<int>();
  final selectedTimezoneName = Rxn<String>();

  // === Global Student Point & Discipline Policy ===
  final enableStudentPointSystem = true.obs;
  final pointCalculationMode = 'separate'.obs; // 'separate' | 'net_offset' | 'credit_score'
  final initialCreditScoreCtrl = TextEditingController(text: '100.0');
  final warningThresholdCtrl = TextEditingController(text: '25.0');
  final sp1ThresholdCtrl = TextEditingController(text: '50.0');
  final sp2ThresholdCtrl = TextEditingController(text: '75.0');
  final sp3ThresholdCtrl = TextEditingController(text: '100.0');
  final rewardTier1ThresholdCtrl = TextEditingController(text: '50.0');
  final rewardTier2ThresholdCtrl = TextEditingController(text: '100.0');

  final List<Map<String, dynamic>> timezoneList = [
    {'name': 'GMT-11:00 (Pago Pago, Midway)', 'offset': -11},
    {'name': 'GMT-10:00 (Honolulu, Hawaii)', 'offset': -10},
    {'name': 'GMT-09:00 (Anchorage, Alaska)', 'offset': -9},
    {'name': 'GMT-08:00 (Los Angeles, Vancouver, Tijuana)', 'offset': -8},
    {'name': 'GMT-07:00 (Denver, Phoenix, Edmonton)', 'offset': -7},
    {'name': 'GMT-06:00 (Chicago, Mexico City, Guatemala)', 'offset': -6},
    {'name': 'GMT-05:00 (New York, Lima, Bogota, Toronto)', 'offset': -5},
    {'name': 'GMT-04:00 (Santiago, Caracas, La Paz)', 'offset': -4},
    {'name': 'GMT-03:00 (Buenos Aires, Sao Paulo, Greenland)', 'offset': -3},
    {'name': 'GMT-02:00 (Mid-Atlantic, Fernando de Noronha)', 'offset': -2},
    {'name': 'GMT-01:00 (Azores, Cape Verde Islands)', 'offset': -1},
    {'name': 'GMT+00:00 (London, Dublin, Lisbon, Casablanca)', 'offset': 0},
    {'name': 'GMT+01:00 (Paris, Berlin, Rome, Amsterdam, Madrid)', 'offset': 1},
    {'name': 'GMT+02:00 (Cairo, Johannesburg, Athens, Jerusalem)', 'offset': 2},
    {'name': 'GMT+03:00 (Moscow, Riyadh, Baghdad, Nairobi)', 'offset': 3},
    {'name': 'GMT+04:00 (Dubai, Baku, Tbilisi, Yerevan)', 'offset': 4},
    {'name': 'GMT+05:00 (Karachi, Tashkent, Islamabad)', 'offset': 5},
    {'name': 'GMT+05:30 (Mumbai, New Delhi, Colombo)', 'offset': 5},
    {'name': 'GMT+06:00 (Dhaka, Almaty, Astana)', 'offset': 6},
    {'name': 'WIB - GMT+07:00 (Jakarta, Bangkok, Hanoi, Western Indonesia)', 'offset': 7},
    {'name': 'WITA - GMT+08:00 (Makassar, Bali, Singapore, Kuala Lumpur, Central Indonesia)', 'offset': 8},
    {'name': 'WIT - GMT+09:00 (Jayapura, Tokyo, Seoul, Eastern Indonesia)', 'offset': 9},
    {'name': 'GMT+10:00 (Sydney, Melbourne, Vladivostok, Brisbane)', 'offset': 10},
    {'name': 'GMT+11:00 (Solomon Islands, New Caledonia, Magadan)', 'offset': 11},
    {'name': 'GMT+12:00 (Auckland, Fiji, Marshall Islands)', 'offset': 12},
    {'name': 'GMT+13:00 (Samoa, Tokelau, Tonga)', 'offset': 13},
  ];

  final firstLoading = RxBool(true);

  final dbRefs = Get.find<FirestoreReferences>();
  StreamSubscription? _settingSubscription;

  final logo192Url = Rxn<String>();
  final logo512Url = Rxn<String>();

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    _fetchSettings();
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -4; i <= 4; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      runningYears.add('$startYear-$endYear');
    }
  }

  void _fetchSettings() {
    _settingSubscription?.cancel();
    _settingSubscription = dbRefs.settingRef.snapshots().listen(
      (snapshot) {
        if (snapshot.exists) {
          final settings = InstitutionSettingModel.fromFirestore(snapshot);
          nameController.text = settings.name ?? '';
          logoController.text = settings.logo ?? '';
          textLogoController.text = settings.textLogo ?? '';
          backgroundImageController.text = settings.backgroundImage ?? '';
          emailController.text = settings.email ?? '';
          phoneController.text = settings.phone ?? '';
          addressController.text = settings.address ?? '';
          descriptionController.text = settings.description ?? '';
          institutionIdController.text = settings.institutionCode ?? '';
          gptApiKeyController.text = settings.gptApiKey ?? '';
          whatsappUrlController.text = settings.whatsappUrl ?? '';
          facebookUrlController.text = settings.facebookUrl ?? '';
          instagramUrlController.text = settings.instagramUrl ?? '';
          youtubeUrlController.text = settings.youtubeUrl ?? '';

          selectedRunningYear.value = settings.runningYear;
          selectedSemester.value = settings.semester;
          selectedType.value = settings.type;
          supportsDualPaths.value = settings.supportsDualPaths ?? false;
          allowStudentViewMark.value = settings.allowStudentViewMark ?? false;
          logo192Url.value = settings.logo192;
          logo512Url.value = settings.logo192 != null ? settings.logo512 : null;

          selectedGmtOffset.value = settings.gmtOffset ?? 7;
          selectedTimezoneName.value = settings.timezoneName ?? 'WIB - GMT+07:00 (Jakarta, Bangkok, Hanoi, Western Indonesia)';

          final pCfg = settings.pointPolicyConfig;
          enableStudentPointSystem.value = pCfg.enableStudentPointSystem;
          pointCalculationMode.value = pCfg.pointCalculationMode;
          initialCreditScoreCtrl.text = pCfg.initialCreditScore.toStringAsFixed(1);
          warningThresholdCtrl.text = pCfg.warningThreshold.toStringAsFixed(1);
          sp1ThresholdCtrl.text = pCfg.sp1Threshold.toStringAsFixed(1);
          sp2ThresholdCtrl.text = pCfg.sp2Threshold.toStringAsFixed(1);
          sp3ThresholdCtrl.text = pCfg.sp3Threshold.toStringAsFixed(1);
          rewardTier1ThresholdCtrl.text = pCfg.rewardTier1Threshold.toStringAsFixed(1);
          rewardTier2ThresholdCtrl.text = pCfg.rewardTier2Threshold.toStringAsFixed(1);
        }
        firstLoading.value = false;
        isLoading.value = false;
      },
      onError: (e) {
        debugPrint('Error fetching school settings: $e');
        AppSnackbar.error(context, AppHelper.translate('error_fetching_settings'));
        isLoading.value = false;
      },
    );
  }

  Future<void> save({required BuildContext context}) async {
    final formState = formKey.currentState;
    if (formState != null && !formState.validate()) {
      // Arahkan otomatis ke tab yang memiliki field wajib yang belum valid
      if (nameController.text.trim().isEmpty || selectedType.value == null || selectedRunningYear.value == null || selectedSemester.value == null || selectedGmtOffset.value == null) {
        activeTab.value = 'identity';
      } else if (emailController.text.trim().isEmpty || phoneController.text.trim().isEmpty || addressController.text.trim().isEmpty) {
        activeTab.value = 'contact_social';
      }
      return;
    }
    if (isSaving.value) return;

    isSaving.value = true;
    try {
      String? logoUrl = logoController.text;
      String? textLogoUrl = textLogoController.text;
      String? backgroundImageUrl = backgroundImageController.text;

      String? newLogo192Url = logo192Url.value;
      String? newLogo512Url = logo512Url.value;

      if (logoImage.value != null) {
        String? oldLogoUrl = logoController.text;
        String? oldLogo192Url = logo192Url.value;
        String? oldLogo512Url = logo512Url.value;

        logoUrl = await _uploadImage(logoImage.value!, 'logo');

        final bytes192 = await StorageService.generateSquareIcon(logoImage.value!, 192);
        final bytes512 = await StorageService.generateSquareIcon(logoImage.value!, 512);

        if (bytes192 != null) {
          String path = '${dbRefs.schoolId}/school_settings/${DateTime.now().millisecondsSinceEpoch}_logo_192.png';
          final task = await StorageService.uploadBytes(path: path, bytes: bytes192);
          if (task != null) newLogo192Url = await task.ref.getDownloadURL();
        }

        if (bytes512 != null) {
          String path = '${dbRefs.schoolId}/school_settings/${DateTime.now().millisecondsSinceEpoch}_logo_512.png';
          final task = await StorageService.uploadBytes(path: path, bytes: bytes512);
          if (task != null) newLogo512Url = await task.ref.getDownloadURL();
        }

        await StorageService.deleteFileByUrl(oldLogoUrl);
        await StorageService.deleteFileByUrl(oldLogo192Url);
        await StorageService.deleteFileByUrl(oldLogo512Url);
      }

      if (textLogoImage.value != null) {
        String? oldTextLogoUrl = textLogoController.text;
        textLogoUrl = await _uploadImage(textLogoImage.value!, 'text_logo');
        await StorageService.deleteFileByUrl(oldTextLogoUrl);
      }

      if (backgroundImage.value != null) {
        String? oldBackgroundUrl = backgroundImageController.text;
        backgroundImageUrl = await _uploadImage(backgroundImage.value!, 'background');
        await StorageService.deleteFileByUrl(oldBackgroundUrl);
      }

      double parsePt(TextEditingController c, double fallback) => double.tryParse(c.text.trim().replaceAll(',', '.')) ?? fallback;

      final compiledPointPolicy = GlobalPointPolicyConfig(
        enableStudentPointSystem: enableStudentPointSystem.value,
        pointCalculationMode: pointCalculationMode.value,
        initialCreditScore: parsePt(initialCreditScoreCtrl, 100.0),
        warningThreshold: parsePt(warningThresholdCtrl, 25.0),
        sp1Threshold: parsePt(sp1ThresholdCtrl, 50.0),
        sp2Threshold: parsePt(sp2ThresholdCtrl, 75.0),
        sp3Threshold: parsePt(sp3ThresholdCtrl, 100.0),
        rewardTier1Threshold: parsePt(rewardTier1ThresholdCtrl, 50.0),
        rewardTier2Threshold: parsePt(rewardTier2ThresholdCtrl, 100.0),
      );

      final settings = InstitutionSettingModel(
        id: dbRefs.settingRef.id,
        name: nameController.text,
        logo: logoUrl,
        logo192: newLogo192Url,
        logo512: newLogo512Url,
        textLogo: textLogoUrl,
        backgroundImage: backgroundImageUrl,
        email: emailController.text,
        phone: phoneController.text,
        address: addressController.text,
        description: descriptionController.text,
        runningYear: selectedRunningYear.value,
        semester: selectedSemester.value,
        gptApiKey: gptApiKeyController.text,
        type: selectedType.value,
        supportsDualPaths: supportsDualPaths.value,
        allowStudentViewMark: allowStudentViewMark.value,
        whatsappUrl: whatsappUrlController.text,
        facebookUrl: facebookUrlController.text,
        instagramUrl: instagramUrlController.text,
        youtubeUrl: youtubeUrlController.text,
        gmtOffset: selectedGmtOffset.value,
        timezoneName: selectedTimezoneName.value,
        pointPolicyConfig: compiledPointPolicy,
      );

      await dbRefs.settingRef.set(settings.toFirestore(exceptNull: true), SetOptions(merge: true));
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('settings_saved'));
      }
    } catch (e) {
      debugPrint('Error saving settings: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_saving_settings'));
      }
    } finally {
      isSaving.value = false;
    }
  }

  Future<String> _uploadImage(XFile image, String type) async {
    String fileName = '${DateTime.now().millisecondsSinceEpoch}_$type.png';
    String uploadPath = '${dbRefs.schoolId}/school_settings/$fileName';
    final task = await StorageService.uploadFile(file: image, path: uploadPath, contentType: 'image/png');
    return task != null ? await task.ref.getDownloadURL() : '';
  }

  @override
  void onClose() {
    _settingSubscription?.cancel();
    initialCreditScoreCtrl.dispose();
    warningThresholdCtrl.dispose();
    sp1ThresholdCtrl.dispose();
    sp2ThresholdCtrl.dispose();
    sp3ThresholdCtrl.dispose();
    rewardTier1ThresholdCtrl.dispose();
    rewardTier2ThresholdCtrl.dispose();
    super.onClose();
  }
}
