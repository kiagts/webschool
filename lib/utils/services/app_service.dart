import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/Get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';

import '../../controller/institution_setting_controller.dart';

class AppService {
  static Future<DateTime?> getInternetTime({bool returnUtc = false}) async {
    try {
      var getTime = await getCurrentTime();
      final String utcDatetime = getTime.data;

      // Parse string menjadi objek DateTime dan pastikan format dasarnya adalah UTC
      final DateTime parsedDate = DateTime.parse(utcDatetime).toUtc();

      // Cek parameter: mau dikembalikan sebagai UTC murni atau Waktu Lokal Sekolah?
      if (returnUtc) {
        return parsedDate;
      } else {
        // 1. Ambil GMT offset dari InstitutionSettingController
        int schoolGmtOffset = 7; // Default fallback ke WIB (GMT+7) jika gagal
        try {
          if (Get.isRegistered<InstitutionSettingController>()) {
            final settingCtrl = Get.find<InstitutionSettingController>();
            // Gunakan nilai gmtOffset dari Firestore, default ke 7
            schoolGmtOffset = settingCtrl.schoolSetting.value?.gmtOffset ?? 7;
          }
        } catch (e) {
          debugPrint("Warning: InstitutionSettingController not found, using default GMT+7. Error: $e");
        }

        // 2. Tambahkan offset GMT sekolah ke waktu UTC internet
        final DateTime schoolTimeWithOffset = parsedDate.add(Duration(hours: schoolGmtOffset));

        // 3. Bangun ulang objek DateTime
        // PENTING: Kita membuat ulang DateTime tanpa flag .toUtc() atau .toLocal() perangkat.
        // Ini menghasilkan "unaware" DateTime yang angkanya murni jam sekolah,
        // mencegah Dart/Firestore mengkonversinya ulang berdasarkan zona waktu HP siswa.
        return DateTime(
          schoolTimeWithOffset.year,
          schoolTimeWithOffset.month,
          schoolTimeWithOffset.day,
          schoolTimeWithOffset.hour,
          schoolTimeWithOffset.minute,
          schoolTimeWithOffset.second,
        );
      }
    } catch (e) {
      debugPrint("Error getInternetTime: $e");
      return null;
    }
  }

  static Future<File?> downloadAndCacheFile(String url, String fileName) async {
    Dio dio = Dio();
    Directory cacheDir = await getTemporaryDirectory();
    String filePath = '${cacheDir.path}/$fileName';

    // Check if the file already exists in the cache
    File cachedFile = File(filePath);
    if (await cachedFile.exists()) {
      return cachedFile;
    }

    try {
      await dio.download(url, filePath);
      return File(filePath);
    } catch (error) {
      return null;
    }
  }
}
