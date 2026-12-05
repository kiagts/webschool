import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/Get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';

import '../../controller/institution_setting_controller.dart';

class AppService {
  /// Offset GMT sekolah dari InstitutionSettingController (default fallback GMT+7 / WIB).
  static int get schoolGmtOffset {
    try {
      if (Get.isRegistered<InstitutionSettingController>()) {
        final settingCtrl = Get.find<InstitutionSettingController>();
        return settingCtrl.schoolSetting.value?.gmtOffset ?? 7;
      }
    } catch (e) {
      debugPrint("Warning: InstitutionSettingController not found, using default GMT+7. Error: $e");
    }
    return 7;
  }

  /// Konversi instant [dateTime] (UTC atau lokal) ke "jam dinding sekolah" (unaware DateTime)
  /// KHUSUS untuk tampilan teks (`DateFormat`) agar jadwal/jam selalu mengikuti timezone sekolah,
  /// tidak bergeser mengikuti timezone perangkat siswa/pengawas.
  /// JANGAN dipakai untuk perhitungan `difference()` / `isBefore()` / `isAfter()` terhadap Timestamp Firestore.
  static DateTime toSchoolTime(DateTime dateTime) {
    final DateTime shifted = dateTime.toUtc().add(Duration(hours: schoolGmtOffset));
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
      shifted.millisecond,
      shifted.microsecond,
    );
  }

  /// - `returnUtc: true`  -> instant absolut (UTC). WAJIB dipakai untuk kalibrasi offset jam
  ///   dan perbandingan dengan Timestamp Firestore (jadwal ujian, startAt/endAt, dll).
  /// - `returnUtc: false` -> angka "jam dinding sekolah" yang ditandai sebagai jam lokal HP.
  ///   HANYA untuk tampilan teks. Jangan dipakai untuk `difference()` / `isBefore()` / `isAfter()`
  ///   karena hasilnya meleset sebesar selisih timezone HP vs sekolah.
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
        return toSchoolTime(parsedDate);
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
