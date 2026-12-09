import 'dart:async';
import 'dart:io' hide BytesBuilder;
import 'dart:math' as math;
import 'dart:typed_data';

Future<Uint8List> netBytes(
  String url, {
  Duration timeout = const Duration(seconds: 60),
  int? maxSize,
  void Function(double p)? onProgress,
}) async {
  final HttpClient client = HttpClient();
  try {
    final DateTime deadline = DateTime.now().add(timeout);
    Duration left() {
      final Duration d = deadline.difference(DateTime.now());
      if (d.isNegative || d == Duration.zero) {
        throw TimeoutException('Unduhan melebihi batas waktu', timeout);
      }
      return d;
    }

    final HttpClientRequest req = await client.getUrl(Uri.parse(url)).timeout(left());
    final HttpClientResponse res = await req.close().timeout(left());
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}');
    }
    final int total = res.contentLength;
    if (maxSize != null && total > maxSize) {
      throw Exception('Ukuran berkas melebihi batas');
    }
    final BytesBuilder builder = BytesBuilder(copy: false);
    int loaded = 0;
    double last = -1;
    void emit(double p) {
      if (onProgress == null) return;
      final double c = p.clamp(0.01, 0.99);
      if (c - last >= 0.01) {
        last = c;
        onProgress(c);
      }
    }

    onProgress?.call(0.01);
    await for (final List<int> chunk in res.timeout(timeout)) {
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException('Unduhan melebihi batas waktu', timeout);
      }
      loaded += chunk.length;
      if (maxSize != null && loaded > maxSize) {
        throw Exception('Ukuran berkas melebihi batas');
      }
      builder.add(chunk);
      if (total > 0) {
        emit(loaded / total);
      } else {
        emit((1 - math.exp(-loaded / (1.5 * 1024 * 1024))).clamp(0.01, 0.92));
      }
    }
    onProgress?.call(1.0);
    return builder.takeBytes();
  } finally {
    client.close(force: true);
  }
}
