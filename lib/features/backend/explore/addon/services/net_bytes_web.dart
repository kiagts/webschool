import 'dart:js_interop';
import 'dart:typed_data';

@JS('fetch')
external JSPromise<_FetchResponse> _fetch(JSString url);

extension type _FetchResponse._(JSObject _r) implements JSObject {
  external bool get ok;
  external int get status;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

Future<Uint8List> netBytes(String url, {Duration timeout = const Duration(seconds: 60)}) async {
  final _FetchResponse r = await _fetch(url.toJS).toDart.timeout(timeout);
  if (!r.ok) throw Exception('HTTP ${r.status}');
  final JSArrayBuffer b = await r.arrayBuffer().toDart.timeout(timeout);
  return b.toDart.asUint8List();
}
