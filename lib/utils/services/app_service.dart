import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';

class AppService {
  static Future<DateTime?> getInternetTime({bool returnUtc = false}) async {
    try {
      var getTime = await getCurrentTime();
      final String utcDatetime = getTime.data;

      // Parse string menjadi objek DateTime
      final DateTime parsedDate = DateTime.parse(utcDatetime);

      // Cek parameter: mau dikembalikan sebagai UTC atau Lokal?
      if (returnUtc) {
        return parsedDate.toUtc();
      } else {
        return parsedDate.toLocal();
      }
    } catch (e) {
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
