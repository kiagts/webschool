// ============================================================================
// Model 3D heliks ganda DNA (prosedural, tanpa unduhan)
// Dua untai gula-fosfat berpilin kanan dengan alur mayor & minor, manik fosfat,
// dan pasangan basa A–T / G–C sebagai anak tangga. Normal dihitung analitik
// supaya bayangan halus dan sisi belakang tidak terbalik.
// ============================================================================

import 'dart:math' as dm;

import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math_64.dart' as math;

import 'object_3d_models.dart';

class DnaHelixModel {
  static const String _seq = 'ATGCGTACCATGGCTAGCATCG';

  static Object3DElement build({Offset position = const Offset(540, 390)}) {
    const double radius = 34; // jari-jari heliks
    const double rise = 10; // jarak antar pasangan basa
    const double twist = 2 * dm.pi / 10.5; // 10,5 pasang basa per putaran
    const double groove = 2.35; // beda sudut untai B (membentuk alur mayor/minor)
    final int n = _seq.length;
    final double y0 = -(n - 1) * rise / 2;

    math.Vector3 strand(double i, double phase) {
      final double a = i * twist + phase;
      return math.Vector3(radius * dm.cos(a), y0 + i * rise, radius * dm.sin(a));
    }

    // --- dua untai rangka gula-fosfat
    final _Mesh a = _Mesh(), b = _Mesh();
    for (final (_Mesh m, double ph) in [(a, 0.0), (b, groove)]) {
      final List<math.Vector3> path = <math.Vector3>[];
      for (double i = -0.4; i <= n - 1 + 0.4 + 1e-9; i += 0.125) {
        path.add(strand(i, ph));
      }
      m.tube(path, 3.6, segs: 14);
      m.sphere(path.first, 3.6, lat: 8, lon: 14);
      m.sphere(path.last, 3.6, lat: 8, lon: 14);
      for (int i = 0; i < n; i++) {
        m.sphere(strand(i.toDouble(), ph), 5.2, lat: 8, lon: 14); // gugus fosfat
      }
    }

    // --- pasangan basa (setengah anak tangga per basa)
    final Map<String, _Mesh> bases = <String, _Mesh>{'A': _Mesh(), 'T': _Mesh(), 'G': _Mesh(), 'C': _Mesh()};
    const Map<String, String> pair = <String, String>{'A': 'T', 'T': 'A', 'G': 'C', 'C': 'G'};
    for (int i = 0; i < n; i++) {
      final String s1 = _seq[i];
      final String s2 = pair[s1]!;
      final math.Vector3 pA = strand(i.toDouble(), 0);
      final math.Vector3 pB = strand(i.toDouble(), groove);
      final math.Vector3 mid = (pA + pB) * 0.5;
      final math.Vector3 dirA = (mid - pA).normalized();
      final math.Vector3 dirB = (mid - pB).normalized();
      // celah kecil di tengah = ikatan hidrogen
      bases[s1]!.cylinder(pA + dirA * 4.5, mid - dirA * 0.9, 2.7, segs: 12);
      bases[s2]!.cylinder(pB + dirB * 4.5, mid - dirB * 0.9, 2.7, segs: 12);
    }

    final List<SubComponent3D> comps = <SubComponent3D>[
      a.build(
        id: 'dna_strand_a',
        name: 'Untai 5′→3′ (gula-fosfat)',
        system: 'Rangka heliks',
        code: '5′',
        desc: 'Rangka deoksiribosa dan fosfat yang dihubungkan ikatan fosfodiester. Manik besar adalah gugus fosfat.',
        color: const Color(0xFF8EA6CC),
        explode: math.Vector3(-70, 0, 0),
      ),
      b.build(
        id: 'dna_strand_b',
        name: 'Untai 3′→5′ (gula-fosfat)',
        system: 'Rangka heliks',
        code: '3′',
        desc: 'Untai pasangan yang arahnya berlawanan (antiparalel). Jarak kedua untai membentuk alur mayor dan alur minor.',
        color: const Color(0xFFD1AE8E),
        explode: math.Vector3(70, 0, 0),
      ),
      bases['A']!.build(
        id: 'dna_base_a',
        name: 'Adenin (A)',
        system: 'Basa purin',
        code: 'A',
        desc: 'Basa purin (cincin ganda). Selalu berpasangan dengan timin melalui 2 ikatan hidrogen.',
        color: const Color(0xFFE77F7B),
        explode: math.Vector3(-30, 0, 40),
      ),
      bases['T']!.build(
        id: 'dna_base_t',
        name: 'Timin (T)',
        system: 'Basa pirimidin',
        code: 'T',
        desc: 'Basa pirimidin (cincin tunggal). Berpasangan dengan adenin melalui 2 ikatan hidrogen. Pada RNA diganti urasil.',
        color: const Color(0xFFEFC25C),
        explode: math.Vector3(30, 0, 40),
      ),
      bases['G']!.build(
        id: 'dna_base_g',
        name: 'Guanin (G)',
        system: 'Basa purin',
        code: 'G',
        desc: 'Basa purin. Berpasangan dengan sitosin melalui 3 ikatan hidrogen sehingga pasangan G–C lebih kuat.',
        color: const Color(0xFF63BE8C),
        explode: math.Vector3(-30, 0, -40),
      ),
      bases['C']!.build(
        id: 'dna_base_c',
        name: 'Sitosin (C)',
        system: 'Basa pirimidin',
        code: 'C',
        desc: 'Basa pirimidin. Berpasangan dengan guanin melalui 3 ikatan hidrogen.',
        color: const Color(0xFF7D9BEA),
        explode: math.Vector3(30, 0, -40),
      ),
    ];

    return Object3DElement(
      initialName: 'Heliks ganda DNA',
      initialSubtitle: 'Dua untai antiparalel berpilin ke kanan; pasangan basa A–T dan G–C di bagian dalam.',
      initialCategory: 'Biologi Molekuler',
      initialSource: 'builtin://03_dna_double_helix',
      initialComponents: comps,
      initialPosition: position,
      initialRotation: math.Matrix4.identity()
        ..rotateZ(0.32)
        ..rotateX(-0.12)
        ..rotateY(0.5),
    );
  }
}

class _Mesh {
  final List<math.Vector3> v = <math.Vector3>[];
  final List<double> n = <double>[];
  final List<List<int>> f = <List<int>>[];

  void _add(math.Vector3 p, math.Vector3 nor) {
    v.add(p);
    n
      ..add(nor.x)
      ..add(nor.y)
      ..add(nor.z);
  }

  void _grid(int base, int rows, int cols) {
    final int stride = cols + 1;
    for (int i = 0; i < rows; i++) {
      for (int j = 0; j < cols; j++) {
        final int i0 = base + i * stride + j;
        final int i1 = i0 + 1;
        final int i2 = i0 + stride + 1;
        final int i3 = i0 + stride;
        f
          ..add(<int>[i0, i1, i2])
          ..add(<int>[i0, i2, i3]);
      }
    }
  }

  /// Pipa mengikuti lintasan (bingkai transport sejajar, tanpa puntiran).
  void tube(List<math.Vector3> path, double r, {int segs = 12}) {
    if (path.length < 2) return;
    final int base = v.length;
    math.Vector3 tangent(int i) => (path[dm.min(i + 1, path.length - 1)] - path[dm.max(i - 1, 0)]).normalized();
    final math.Vector3 t0 = tangent(0);
    math.Vector3 nor = (t0.x.abs() < 0.9 ? math.Vector3(1, 0, 0) : math.Vector3(0, 1, 0)).cross(t0).normalized();
    for (int i = 0; i < path.length; i++) {
      final math.Vector3 t = tangent(i);
      nor = (nor - t * nor.dot(t)).normalized();
      final math.Vector3 bi = t.cross(nor).normalized();
      for (int j = 0; j <= segs; j++) {
        final double ang = j / segs * 2 * dm.pi;
        final math.Vector3 d = nor * dm.cos(ang) + bi * dm.sin(ang);
        _add(path[i] + d * r, d);
      }
    }
    _grid(base, path.length - 1, segs);
  }

  void cylinder(math.Vector3 a, math.Vector3 b, double r, {int segs = 12}) {
    final math.Vector3 axis = (b - a).normalized();
    final math.Vector3 u = (axis.x.abs() < 0.9 ? math.Vector3(1, 0, 0) : math.Vector3(0, 1, 0)).cross(axis).normalized();
    final math.Vector3 w = axis.cross(u).normalized();
    final int base = v.length;
    for (int i = 0; i <= 1; i++) {
      final math.Vector3 c = i == 0 ? a : b;
      for (int j = 0; j <= segs; j++) {
        final double ang = j / segs * 2 * dm.pi;
        final math.Vector3 d = u * dm.cos(ang) + w * dm.sin(ang);
        _add(c + d * r, d);
      }
    }
    _grid(base, 1, segs);
    // tutup ujung berbentuk kubah kecil
    sphere(a, r, lat: 6, lon: segs);
    sphere(b, r, lat: 6, lon: segs);
  }

  void sphere(math.Vector3 c, double r, {int lat = 10, int lon = 16}) {
    final int base = v.length;
    for (int i = 0; i <= lat; i++) {
      final double th = i / lat * dm.pi;
      for (int j = 0; j <= lon; j++) {
        final double ph = j / lon * 2 * dm.pi;
        final math.Vector3 d = math.Vector3(dm.sin(th) * dm.cos(ph), dm.cos(th), dm.sin(th) * dm.sin(ph));
        _add(c + d * r, d);
      }
    }
    _grid(base, lat, lon);
  }

  SubComponent3D build({required String id, required String name, required String system, required String code, required String desc, required Color color, required math.Vector3 explode}) {
    return SubComponent3D(
      id: id,
      initialName: name,
      initialSystem: system,
      initialShortCode: code,
      initialDescription: desc,
      vertices: v,
      faces: f,
      edges: const <List<int>>[],
      explodeDirection: explode,
      initialColor: color,
      customVertexNormals: n,
    );
  }
}
