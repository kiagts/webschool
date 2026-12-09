import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

@JS('fetch')
external JSPromise<_FetchResponse> _fetch(JSString url);

extension type _FetchHeaders._(JSObject _h) implements JSObject {
  external String? get(String name);
}

extension type _ReadChunk._(JSObject _c) implements JSObject {
  external bool get done;
  external JSUint8Array? get value;
}

extension type _StreamReader._(JSObject _r) implements JSObject {
  external JSPromise<_ReadChunk> read();
  external JSPromise<JSAny?> cancel();
}

extension type _ReadableStream._(JSObject _s) implements JSObject {
  external _StreamReader getReader();
}

extension type _FetchResponse._(JSObject _r) implements JSObject {
  external bool get ok;
  external int get status;
  external _FetchHeaders get headers;
  external _ReadableStream? get body;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

Future<Uint8List> netBytes(
  String url, {
  Duration timeout = const Duration(seconds: 60),
  int? maxSize,
  void Function(double p)? onProgress,
}) async {
  final DateTime deadline = DateTime.now().add(timeout);
  Duration left() {
    final Duration d = deadline.difference(DateTime.now());
    if (d.isNegative || d == Duration.zero) {
      throw TimeoutException('Unduhan melebihi batas waktu', timeout);
    }
    return d;
  }

  onProgress?.call(0.01);
  final _FetchResponse r = await _fetch(url.toJS).toDart.timeout(left());
  if (!r.ok) throw Exception('HTTP ${r.status}');
  final int total = int.tryParse(r.headers.get('content-length') ?? '') ?? -1;
  if (maxSize != null && total > maxSize) {
    throw Exception('Ukuran berkas melebihi batas');
  }
  final _ReadableStream? body = r.body;
  if (body == null) {
    final JSArrayBuffer b = await r.arrayBuffer().toDart.timeout(left());
    final Uint8List bytes = b.toDart.asUint8List();
    if (maxSize != null && bytes.length > maxSize) {
      throw Exception('Ukuran berkas melebihi batas');
    }
    onProgress?.call(1.0);
    return bytes;
  }
  final _StreamReader reader = body.getReader();
  final BytesBuilder builder = BytesBuilder(copy: false);
  int loaded = 0;
  double last = -1;
  bool finished = false;
  void emit(double p) {
    if (onProgress == null) return;
    final double c = p.clamp(0.01, 0.99);
    if (c - last >= 0.01) {
      last = c;
      onProgress(c);
    }
  }

  try {
    while (true) {
      final _ReadChunk chunk = await reader.read().toDart.timeout(left());
      if (chunk.done) {
        finished = true;
        break;
      }
      final JSUint8Array? arr = chunk.value;
      if (arr == null) continue;
      final Uint8List bytes = arr.toDart;
      loaded += bytes.length;
      if (maxSize != null && loaded > maxSize) {
        throw Exception('Ukuran berkas melebihi batas');
      }
      builder.add(bytes);
      if (total > 0) {
        emit(loaded / total);
      } else {
        emit((1 - math.exp(-loaded / (1.5 * 1024 * 1024))).clamp(0.01, 0.92));
      }
    }
  } finally {
    if (!finished) {
      try {
        await reader.cancel().toDart;
      } catch (_) {}
    }
  }
  onProgress?.call(1.0);
  return builder.takeBytes();
}
