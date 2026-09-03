import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:skulhub/constans/app_constants.dart';

class ApiHelper {
  static Future<String?> getVideoDuration({String? videoUrl}) async {
    const apiKey = youtubeApiKey;
    String? response;

    try {
      String? videoId = convertYoutubeUrlToId(videoUrl ?? '');
      var data = await http.get(Uri.parse('https://www.googleapis.com/youtube/v3/videos?id=$videoId&part=snippet,contentDetails&key=$apiKey'));
      if (data.statusCode == 200) {
        var jom = json.decode(data.body);
        //var title = jom['items'][0]['snippet']['title'];
        var duration = jom['items'][0]['contentDetails']['duration'];
        response = videoDuration(Duration(seconds: convertTime(duration)));
      }
    } on Exception {
      response = null;
    } catch (error) {
      response = null;
    }
    return response;
  }

  static String? convertYoutubeUrlToId(String url, {bool trimWhitespaces = true}) {
    if (!url.contains("http") && (url.length == 11)) return url;
    if (trimWhitespaces) url = url.trim();

    for (var exp in [
      RegExp(r"^https:\/\/(?:www\.|m\.)?youtube\.com\/watch\?v=([_\-a-zA-Z0-9]{11}).*$"),
      RegExp(r"^https:\/\/(?:music\.)?youtube\.com\/watch\?v=([_\-a-zA-Z0-9]{11}).*$"),
      RegExp(r"^https:\/\/(?:www\.|m\.)?youtube\.com\/shorts\/([_\-a-zA-Z0-9]{11}).*$"),
      RegExp(r"^https:\/\/(?:www\.|m\.)?youtube(?:-nocookie)?\.com\/embed\/([_\-a-zA-Z0-9]{11}).*$"),
      RegExp(r"^https:\/\/youtu\.be\/([_\-a-zA-Z0-9]{11}).*$"),
    ]) {
      Match? match = exp.firstMatch(url);
      if (match != null && match.groupCount >= 1) return match.group(1);
    }

    return null;
  }

  static String getYoutubeThumbnail({
    required String videoId,
    String quality = 'sddefault',
    bool webp = true,
  }) => webp ? 'https://i3.ytimg.com/vi_webp/$videoId/$quality.webp' : 'https://i3.ytimg.com/vi/$videoId/$quality.jpg';

  static int convertTime(String duration) {
    RegExp regex = RegExp(r'(\d+)');
    List<String> a = regex.allMatches(duration).map((e) => e.group(0)!).toList();

    if (duration.contains('M') && !duration.contains('H') && !duration.contains('S')) {
      a = ["0", a[0], "0"];
    }

    if (duration.contains('H') && !duration.contains('M')) {
      a = [a[0], "0", a[1]];
    }
    if (duration.contains('H') && !duration.contains('M') && !duration.contains('S')) {
      a = [a[0], "0", "0"];
    }

    int seconds = 0;

    if (a.length == 3) {
      seconds = seconds + int.parse(a[0]) * 3600;
      seconds = seconds + int.parse(a[1]) * 60;
      seconds = seconds + int.parse(a[2]);
    }

    if (a.length == 2) {
      seconds = seconds + int.parse(a[0]) * 60;
      seconds = seconds + int.parse(a[1]);
    }

    if (a.length == 1) {
      seconds = seconds + int.parse(a[0]);
    }
    return seconds;
  }

  static String videoDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds";
  }

  static Duration parseDuration(String s) {
    int hours = 0;
    int minutes = 0;
    int micros;
    List<String> parts = s.split(':');
    if (parts.length > 2) {
      hours = int.parse(parts[parts.length - 3]);
    }
    if (parts.length > 1) {
      minutes = int.parse(parts[parts.length - 2]);
    }
    micros = (double.parse(parts[parts.length - 1]) * 1000000).round();
    return Duration(hours: hours, minutes: minutes, microseconds: micros);
  }
}
