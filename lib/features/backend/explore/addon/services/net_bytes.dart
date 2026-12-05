// Unduh byte dari URL — aman untuk web & HP.
// Di web `NetworkAssetBundle` tidak bisa dipakai (butuh dart:io), jadi web
// memakai fetch() peramban; HP/desktop tetap memakai NetworkAssetBundle.
export 'net_bytes_io.dart' if (dart.library.js_interop) 'net_bytes_web.dart';
