// ============================================================================
// ATLAS SEJARAH — data wilayah kerajaan (Cliopatria/Seshat, CC BY 4.0)
// File biner (CLA2) dibuat oleh tools/cliopatria/build_atlas.py lalu diunggah ke
// Storage: lab_assets/sejarah/cliopatria_atlas.bin. Diunduh sekali lewat
// LabAssets (tersimpan di perangkat) dan diurai di isolate.
// ============================================================================

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../lab_assets.dart';

class AtlasPolity {
  final String name, nameEn, wiki;
  final int color, from, to, maxAreaYear;
  final double maxArea; // km²
  const AtlasPolity(this.name, this.nameEn, this.wiki, this.color, this.from, this.to, this.maxArea, this.maxAreaYear);
}

class AtlasShape {
  final int polity, from, to;
  final double minLon, minLat, maxLon, maxLat, labelLon, labelLat, area;

  /// cincin [lon0, lat0, lon1, lat1, …]; [coarse] untuk zoom jauh, [fine] untuk zoom dekat
  final List<Float32List> coarse, fine;
  const AtlasShape(this.polity, this.from, this.to, this.minLon, this.minLat, this.maxLon, this.maxLat, this.labelLon, this.labelLat, this.area, this.coarse, this.fine);

  bool activeAt(double y) => from <= y && y <= to;

  /// Titik di dalam wilayah (aturan genap-ganjil atas semua cincin → lubang ikut benar).
  bool contains(double lon, double lat) {
    if (lon < minLon || lon > maxLon || lat < minLat || lat > maxLat) return false;
    bool inside = false;
    for (final Float32List r in fine) {
      final int n = r.length ~/ 2;
      for (int i = 0, j = n - 1; i < n; j = i++) {
        final double xi = r[i * 2], yi = r[i * 2 + 1], xj = r[j * 2], yj = r[j * 2 + 1];
        if (((yi > lat) != (yj > lat)) && (lon < (xj - xi) * (lat - yi) / ((yj - yi) == 0 ? 1e-12 : (yj - yi)) + xi)) inside = !inside;
      }
    }
    return inside;
  }
}

class AtlasData {
  static const String assetPath = 'sejarah/cliopatria_atlas.bin';
  static const String credit = 'Batas wilayah: Cliopatria (Seshat) · CC BY 4.0';

  final List<AtlasPolity> polities;
  final List<AtlasShape> shapes; // terurut menurut tahun mulai
  final int minYear, maxYear;
  AtlasData(this.polities, this.shapes)
      : minYear = shapes.isEmpty ? 0 : shapes.map((s) => s.from).reduce((a, b) => a < b ? a : b),
        maxYear = shapes.isEmpty ? 0 : shapes.map((s) => s.to).reduce((a, b) => a > b ? a : b);

  /// Indeks bentuk yang aktif pada [year].
  List<int> activeAt(double year) {
    final List<int> out = <int>[];
    for (int i = 0; i < shapes.length; i++) {
      final AtlasShape s = shapes[i];
      if (s.from > year) break; // terurut menurut tahun mulai
      if (s.to >= year) out.add(i);
    }
    return out;
  }

  /// Bentuk teratas di titik lon/lat (yang terkecil = paling spesifik).
  int? pick(double year, double lon, double lat) {
    int? best;
    double bestArea = double.infinity;
    for (final int i in activeAt(year)) {
      final AtlasShape s = shapes[i];
      if (s.area < bestArea && s.contains(lon, lat)) {
        best = i;
        bestArea = s.area;
      }
    }
    return best;
  }

  // ------------------------------------------------------------------ memuat
  static final ValueNotifier<AtlasData?> current = ValueNotifier<AtlasData?>(null);

  /// true bila file belum diunggah ke Storage.
  static final ValueNotifier<bool> missing = ValueNotifier<bool>(false);

  /// Penyebab gagal terakhir (null = tidak gagal) & status sedang memuat.
  static final ValueNotifier<LabAssetError?> failure = ValueNotifier<LabAssetError?>(null);
  static final ValueNotifier<bool> loading = ValueNotifier<bool>(false);
  static Future<AtlasData?>? _loading;

  /// Muat sekali; bila sebelumnya gagal, panggilan berikutnya mencoba lagi.
  static Future<AtlasData?> ensure() {
    final AtlasData? d = current.value;
    if (d != null) return Future<AtlasData?>.value(d);
    return _loading ??= _load(again: false);
  }

  /// Dipakai tombol "Coba lagi": ambil ulang file dari server.
  static Future<AtlasData?> retry() {
    final AtlasData? d = current.value;
    if (d != null) return Future<AtlasData?>.value(d);
    return _loading ??= _load(again: true);
  }

  static Future<AtlasData?> _load({required bool again}) async {
    loading.value = true;
    failure.value = null;
    try {
      final Uint8List? b = again ? await LabAssets.retry(assetPath) : await LabAssets.get(assetPath);
      if (b == null || b.length < 12) {
        final LabAssetError e = LabAssets.errorOf(assetPath) ?? LabAssetError.other;
        missing.value = e == LabAssetError.missing;
        failure.value = e;
        return null;
      }
      final AtlasData d = await compute(parse, b);
      missing.value = false;
      current.value = d;
      return d;
    } catch (e) {
      debugPrint('Atlas: $e');
      failure.value = LabAssetError.other;
      return null;
    } finally {
      loading.value = false;
      _loading = null;
    }
  }

  /// Pengurai format CLA2 (lihat build_atlas.py). Dipanggil di isolate.
  static AtlasData parse(Uint8List b) {
    final ByteData d = ByteData.sublistView(b);
    if (b.length < 8 || b[0] != 0x43 || b[1] != 0x4C || b[2] != 0x41 || b[3] != 0x32) throw const FormatException('Bukan file atlas CLA2');
    int o = 4;
    int u16() {
      final int v = d.getUint16(o, Endian.little);
      o += 2;
      return v;
    }

    int i16() {
      final int v = d.getInt16(o, Endian.little);
      o += 2;
      return v;
    }

    int u32() {
      final int v = d.getUint32(o, Endian.little);
      o += 4;
      return v;
    }

    double f32() {
      final double v = d.getFloat32(o, Endian.little);
      o += 4;
      return v;
    }

    int vi() {
      int v = 0, shift = 0, x;
      do {
        x = b[o++];
        v |= (x & 0x7F) << shift;
        shift += 7;
      } while ((x & 0x80) != 0);
      return v;
    }

    // zigzag tanpa operasi bit: di web, `^`/`&` menghasilkan bilangan 32-bit TANPA tanda,
    // sehingga selisih negatif berubah menjadi angka raksasa.
    int zz(int v) => v.isEven ? v ~/ 2 : -((v + 1) ~/ 2);

    String str() {
      final int n = u16();
      final String s = utf8.decode(b.sublist(o, o + n), allowMalformed: true);
      o += n;
      return s;
    }

    final int np = u32();
    final List<AtlasPolity> ps = <AtlasPolity>[];
    for (int i = 0; i < np; i++) {
      final String name = str(), en = str(), wiki = str();
      final int color = u32(), from = i16(), to = i16();
      final double maxA = f32();
      final int maxY = i16();
      ps.add(AtlasPolity(name, en, wiki, color, from, to, maxA, maxY));
    }
    // tabel garis bersama
    const double kLon = 180 / 32767, kLat = 90 / 32767;
    final int nr = u32();
    u32(); // panjang blok garis (byte)
    final List<Float32List> rings = List<Float32List>.filled(nr, Float32List(0));
    for (int r = 0; r < nr; r++) {
      final int n = vi();
      final Float32List pts = Float32List(n * 2);
      int x = 0, y = 0;
      for (int k = 0; k < n; k++) {
        x += zz(vi());
        y += zz(vi());
        pts[k * 2] = x * kLon;
        pts[k * 2 + 1] = y * kLat;
      }
      rings[r] = pts;
    }
    final int ns = u32();
    final List<AtlasShape> ss = <AtlasShape>[];
    for (int i = 0; i < ns; i++) {
      final int p = u32(), from = i16(), to = i16();
      final double x0 = f32(), y0 = f32(), x1 = f32(), y1 = f32();
      final double lx = f32(), ly = f32(), area = f32();
      final int len = u16(), end = o + len;
      final List<List<Float32List>> lods = <List<Float32List>>[];
      while (o < end) {
        final int c = vi();
        lods.add([for (int k = 0; k < c; k++) rings[vi()]]);
      }
      o = end;
      final List<Float32List> coarse = lods.isNotEmpty ? lods.first : const <Float32List>[];
      final List<Float32List> fine = lods.length > 1 ? lods[1] : coarse;
      ss.add(AtlasShape(p, from, to, x0, y0, x1, y1, lx, ly, area, coarse, fine));
    }
    return AtlasData(ps, ss);
  }
}

/// Segmen linimasa: zaman sejarah manusia (atlas) & zaman geologi (waktu dalam).
/// Tiap segmen mendapat lebar yang sama; di dalam segmen tahun berjalan linear.
class AtlasEra {
  final String name, short;
  final double from, to;
  final int color;
  const AtlasEra(this.name, this.short, this.from, this.to, this.color);

  static const List<AtlasEra> human = [
    AtlasEra('Zaman Kuno', 'ZAMAN KUNO', -3400, -500, 0xFFF59E0B),
    AtlasEra('Zaman Klasik', 'KLASIK', -500, 500, 0xFF14B8A6),
    AtlasEra('Abad Pertengahan', 'ABAD PERTENGAHAN', 500, 1500, 0xFF8B5CF6),
    AtlasEra('Awal Modern', 'AWAL MODERN', 1500, 1800, 0xFFF43F5E),
    AtlasEra('Era Modern', 'MODERN', 1800, 2025, 0xFF3B82F6),
  ];

  static const List<AtlasEra> deep = [
    AtlasEra('Hadean', 'HADEAN', -4.6e9, -4.0e9, 0xFFEF4444),
    AtlasEra('Arkean', 'ARKEAN', -4.0e9, -2.5e9, 0xFFF97316),
    AtlasEra('Proterozoikum', 'PROTEROZOIKUM', -2.5e9, -538.8e6, 0xFFEAB308),
    AtlasEra('Paleozoikum', 'PALEOZOIKUM', -538.8e6, -251.9e6, 0xFF22C55E),
    AtlasEra('Mesozoikum', 'MESOZOIKUM', -251.9e6, -66e6, 0xFF14B8A6),
    AtlasEra('Kenozoikum', 'KENOZOIKUM', -66e6, -2.58e6, 0xFF3B82F6),
    AtlasEra('Zaman Es (Pleistosen)', 'PLEISTOSEN', -2.58e6, -11700, 0xFF8B5CF6),
    AtlasEra('Holosen', 'HOLOSEN', -11700, 2025, 0xFFEC4899),
  ];

  static AtlasEra of(double year, [List<AtlasEra> segs = human]) {
    for (final AtlasEra e in segs) {
      if (year < e.to) return e;
    }
    return segs.last;
  }

  /// tahun → posisi 0..1 (setiap zaman mendapat lebar yang sama)
  static double xOf(double year, [List<AtlasEra> segs = human]) {
    final double y = year.clamp(segs.first.from, segs.last.to);
    for (int i = 0; i < segs.length; i++) {
      final AtlasEra e = segs[i];
      if (y <= e.to || i == segs.length - 1) return (i + (y - e.from) / (e.to - e.from)) / segs.length;
    }
    return 1;
  }

  static double yearAt(double x, [List<AtlasEra> segs = human]) {
    final double f = x.clamp(0.0, 1.0) * segs.length;
    final int i = f.floor().clamp(0, segs.length - 1);
    final AtlasEra e = segs[i];
    return e.from + (e.to - e.from) * (f - i).clamp(0.0, 1.0);
  }
}
