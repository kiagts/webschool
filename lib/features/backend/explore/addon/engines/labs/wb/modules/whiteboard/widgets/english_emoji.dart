// ============================================================================
// LAB BAHASA INGGRIS — GAMBAR EMOJI 3D (Microsoft Fluent Emoji, MIT)
// Satu paket `lab_assets/english/emoji_pack.bin` (dibuat tools/fluent_emoji/
// build_pack.py). Diunduh sekali lalu tersimpan di perangkat. Bila paket belum
// ada / gagal, emoji biasa dari font perangkat tetap dipakai.
// ============================================================================

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../lab_assets.dart';

class EnEmojiPack {
  static const String rel = 'english/emoji_pack.bin';

  /// Naik setiap kali paket selesai dimuat / gambar selesai diurai (untuk painter).
  static final ValueNotifier<int> version = ValueNotifier<int>(0);

  static Map<String, MemoryImage>? _imgs;
  static final Map<String, ui.Image> _decoded = <String, ui.Image>{};
  static final Set<String> _decoding = <String>{};
  static bool _loading = false, _tried = false;

  static bool get ready => _imgs != null;
  static String norm(String g) => g.replaceAll('️', '');

  /// Mulai memuat paket (aman dipanggil berkali-kali).
  static Future<void> ensure() async {
    if (_imgs != null || _loading) return;
    _loading = true;
    try {
      final Uint8List? b = await LabAssets.get(rel);
      if (b != null) {
        _imgs = _parse(b);
        version.value++;
      }
    } catch (e) {
      debugPrint('[EnEmojiPack] $e');
    } finally {
      _loading = false;
      _tried = true;
    }
  }

  /// Coba lagi setelah gagal (mis. tadinya offline).
  static Future<void> retry() async {
    if (_imgs != null || _loading) return;
    if (_tried) await LabAssets.retry(rel);
    return ensure();
  }

  static Map<String, MemoryImage> _parse(Uint8List b) {
    final ByteData d = ByteData.sublistView(b);
    if (b.length < 6 || utf8.decode(b.sublist(0, 4)) != 'EMJ1') throw const FormatException('bukan paket emoji');
    final int n = d.getUint16(4, Endian.little);
    int p = 6;
    final Map<String, MemoryImage> m = <String, MemoryImage>{};
    for (int i = 0; i < n; i++) {
      final int kl = b[p];
      final String key = utf8.decode(b.sublist(p + 1, p + 1 + kl));
      p += 1 + kl;
      final int off = d.getUint32(p, Endian.little), len = d.getUint32(p + 4, Endian.little);
      p += 8;
      if (off + len <= b.length) m[key] = MemoryImage(Uint8List.sublistView(b, off, off + len));
    }
    return m;
  }

  /// Gambar untuk widget (null = belum ada → pakai emoji teks).
  static ImageProvider? of(String glyph) => _imgs?[norm(glyph)];

  /// Gambar terurai untuk CustomPainter; memicu penguraian bila belum.
  static ui.Image? image(String glyph) {
    final String k = norm(glyph);
    final ui.Image? hit = _decoded[k];
    if (hit != null) return hit;
    final MemoryImage? mi = _imgs?[k];
    if (mi == null || _decoding.contains(k)) return null;
    _decoding.add(k);
    ui
        .instantiateImageCodec(mi.bytes)
        .then((c) => c.getNextFrame())
        .then((f) {
          _decoded[k] = f.image;
          version.value++;
        })
        .catchError((Object _) {})
        .whenComplete(() => _decoding.remove(k));
    return null;
  }

  static final Map<String, TextPainter> _text = <String, TextPainter>{};

  /// Gambar emoji di kanvas (gambar 3D bila ada, jika tidak teks emoji).
  static void paint(Canvas c, String glyph, Offset center, double size, {double opacity = 1, double rotation = 0}) {
    if (opacity <= 0.01) return;
    final ui.Image? img = image(glyph);
    c.save();
    c.translate(center.dx, center.dy);
    if (rotation != 0) c.rotate(rotation);
    if (img != null) {
      final Paint p = Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, opacity);
      c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), Rect.fromCenter(center: Offset.zero, width: size, height: size), p);
    } else {
      final TextPainter tp = _text[glyph] ??= (TextPainter(
        text: TextSpan(text: glyph, style: const TextStyle(fontSize: 64)),
        textDirection: TextDirection.ltr,
      )..layout());
      final double k = size / 76;
      c.scale(k);
      if (opacity < 1) c.saveLayer(Rect.fromCenter(center: Offset.zero, width: 140, height: 140), Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
      tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      if (opacity < 1) c.restore();
    }
    c.restore();
  }
}

/// Emoji 3D (atau emoji teks bila paket belum ada).
class EnEmoji extends StatelessWidget {
  final String glyph;
  final double size;
  const EnEmoji(this.glyph, {super.key, this.size = 40});
  @override
  Widget build(BuildContext context) {
    EnEmojiPack.ensure();
    return ValueListenableBuilder<int>(
      valueListenable: EnEmojiPack.version,
      builder: (_, __, ___) {
        final ImageProvider? img = EnEmojiPack.of(glyph);
        if (img == null) {
          return SizedBox(
            width: size,
            height: size,
            child: Center(
              child: Text(glyph, style: TextStyle(fontSize: size * 0.8, height: 1)),
            ),
          );
        }
        return Image(image: img, width: size, height: size, filterQuality: FilterQuality.medium, gaplessPlayback: true);
      },
    );
  }
}

// ============================================================================
// GAMBAR KATA DARI PAKET JSON ("image": "assets/x.png" atau URL)
// Engine materi mendaftarkan [bytesOf] (aset paket). Bila gambar tidak ada,
// otomatis kembali ke emoji 3D.
// ============================================================================
class EnPictures {
  /// Diisi engine materi: byte aset paket untuk path relatif (null = tidak ada).
  static Uint8List? Function(String path)? bytesOf;

  static final Map<String, ImageProvider> _prov = <String, ImageProvider>{};
  static final Map<String, ui.Image> _decoded = <String, ui.Image>{};
  static final Set<String> _decoding = <String>{};

  static ImageProvider? provider(String? path) {
    if (path == null || path.isEmpty) return null;
    final ImageProvider? hit = _prov[path];
    if (hit != null) return hit;
    ImageProvider? p;
    if (path.startsWith('http')) {
      p = NetworkImage(path);
    } else {
      final Uint8List? b = bytesOf?.call(path);
      if (b != null) p = MemoryImage(b);
    }
    if (p != null) _prov[path] = p;
    return p;
  }

  /// Gambar terurai untuk painter (hanya aset paket; URL lewat widget saja).
  static ui.Image? image(String? path) {
    if (path == null || path.isEmpty || path.startsWith('http')) return null;
    final ui.Image? hit = _decoded[path];
    if (hit != null) return hit;
    if (_decoding.contains(path)) return null;
    final Uint8List? b = bytesOf?.call(path);
    if (b == null) return null;
    _decoding.add(path);
    ui
        .instantiateImageCodec(b, targetWidth: 192)
        .then((c) => c.getNextFrame())
        .then((f) {
          _decoded[path] = f.image;
          EnEmojiPack.version.value++;
        })
        .catchError((Object _) {})
        .whenComplete(() => _decoding.remove(path));
    return null;
  }

  /// Bersihkan saat engine ditutup (paket lain tidak tercampur).
  static void reset() {
    bytesOf = null;
    _prov.clear();
    _decoded.clear();
  }
}

/// Gambar sebuah kata: gambar paket bila ada, jika tidak emoji 3D.
class EnPic extends StatelessWidget {
  final String emoji;
  final String? image;
  final double size;
  const EnPic({super.key, required this.emoji, this.image, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final ImageProvider? p = EnPictures.provider(image);
    if (p == null) return EnEmoji(emoji.isEmpty ? '🖼️' : emoji, size: size);
    return Image(
      image: p,
      width: size,
      height: size,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => EnEmoji(emoji.isEmpty ? '🖼️' : emoji, size: size),
    );
  }

  /// Gambar di kanvas (game): gambar paket → emoji 3D → emoji teks.
  static void paint(Canvas c, String emoji, String? image, Offset center, double size, {double opacity = 1, double rotation = 0}) {
    final ui.Image? img = EnPictures.image(image);
    if (img == null) {
      EnEmojiPack.paint(c, emoji.isEmpty ? '🖼️' : emoji, center, size, opacity: opacity, rotation: rotation);
      return;
    }
    c.save();
    c.translate(center.dx, center.dy);
    if (rotation != 0) c.rotate(rotation);
    final double k = size / math.max(img.width, img.height);
    final Rect dst = Rect.fromCenter(center: Offset.zero, width: img.width * k, height: img.height * k);
    c.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, opacity),
    );
    c.restore();
  }
}
