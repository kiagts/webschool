import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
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
  final selectedSemester = Rxn<String>(); // [ADDED]
  final semestersList = ['Odd', 'Even'].obs; // [ADDED]
  final selectedType = Rxn<String>();

  final supportsDualPaths = false.obs;
  final allowStudentViewMark = false.obs; // [ADDED]

  // === [ADDED FOR DYNAMIC TIMEZONE] ===
  final selectedGmtOffset = Rxn<int>();
  final selectedTimezoneName = Rxn<String>();

  // Daftar lengkap zona waktu dunia (GMT-11 hingga GMT+13)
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
    {'name': 'GMT+05:30 (Mumbai, New Delhi, Colombo)', 'offset': 5}, // Opsi menit jika dibutuhkan di masa depan, saat ini kita fokus integer offset sesuai model
    {'name': 'GMT+06:00 (Dhaka, Almaty, Astana)', 'offset': 6},
    {'name': 'WIB - GMT+07:00 (Jakarta, Bangkok, Hanoi, Western Indonesia)', 'offset': 7},
    {'name': 'WITA - GMT+08:00 (Makassar, Bali, Singapore, Kuala Lumpur, Central Indonesia)', 'offset': 8},
    {'name': 'WIT - GMT+09:00 (Jayapura, Tokyo, Seoul, Eastern Indonesia)', 'offset': 9},
    {'name': 'GMT+10:00 (Sydney, Melbourne, Vladivostok, Brisbane)', 'offset': 10},
    {'name': 'GMT+11:00 (Solomon Islands, New Caledonia, Magadan)', 'offset': 11},
    {'name': 'GMT+12:00 (Auckland, Fiji, Marshall Islands)', 'offset': 12},
    {'name': 'GMT+13:00 (Samoa, Tokelau, Tonga)', 'offset': 13},
  ];
  // ====================================

  final firstLoading = RxBool(true);

  final dbRefs = Get.find<FirestoreReferences>();
  StreamSubscription? _settingSubscription;

  final logo192Url = Rxn<String>(); // [ADDED]
  final logo512Url = Rxn<String>(); // [ADDED]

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
          selectedSemester.value = settings.semester; // [ADDED]
          selectedType.value = settings.type;
          supportsDualPaths.value = settings.supportsDualPaths ?? false;
          allowStudentViewMark.value = settings.allowStudentViewMark ?? false; // [ADDED]
          logo192Url.value = settings.logo192; // [ADDED]
          logo512Url.value = settings.logo512; // [ADDED]

          // Fetch data timezone dari DB
          selectedGmtOffset.value = settings.gmtOffset ?? 7;
          selectedTimezoneName.value = settings.timezoneName ?? 'WIB - GMT+07:00 (Jakarta, Bangkok, Hanoi, Western Indonesia)';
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
    if (!formKey.currentState!.validate()) return;
    if (isSaving.value) return;

    isSaving.value = true;
    try {
      String? logoUrl = logoController.text;
      String? textLogoUrl = textLogoController.text;
      String? backgroundImageUrl = backgroundImageController.text;

      String? newLogo192Url = logo192Url.value;
      String? newLogo512Url = logo512Url.value;

      // 1. Process Logo and PWA Icons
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

      // 2. Process other images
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

      // 3. Save to Firestore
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
        gmtOffset: selectedGmtOffset.value, // [ADDED]
        timezoneName: selectedTimezoneName.value, // [ADDED]
      );

      await dbRefs.settingRef.set(settings.toFirestore(exceptNull: true), SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('settings_saved'));
    } catch (e) {
      debugPrint('Error saving settings: $e');
      AppSnackbar.error(context, AppHelper.translate('error_saving_settings'));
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
    super.onClose();
  }
}
