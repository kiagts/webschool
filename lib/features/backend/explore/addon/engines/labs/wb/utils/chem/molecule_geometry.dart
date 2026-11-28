// ============================================================================
// MOLECULE GEOMETRY — koordinat 3D bola-dan-batang untuk animasi tingkat partikel
// ----------------------------------------------------------------------------
// Satuan ≈ Ångström. Sumbu y ke ATAS (painter membaliknya untuk layar).
// Molekul umum memakai koordinat eksplisit (sudut VSEPR yang benar);
// senyawa ion dibangun sebagai kisi kecil kation–anion (anion poliatomik utuh);
// logam sebagai gugus atom rapat; sisanya memakai tata letak VSEPR generik.
// Pure Dart.
// ============================================================================

import 'dart:math' as m;

import '../math/subject_data.dart';

class MolAtom {
  final String el;
  double x, y, z;
  final String charge; // label muatan ion, mis. '+', '2+', '−'
  MolAtom(this.el, this.x, this.y, this.z, {this.charge = ''});
  MolAtom copy() => MolAtom(el, x, y, z, charge: charge);
}

class MolBond {
  final int a, b, order;
  const MolBond(this.a, this.b, [this.order = 1]);
}

class MolModel {
  final String formula;
  final List<MolAtom> atoms;
  final List<MolBond> bonds;
  final bool ionic;
  final bool metallic;
  MolModel(this.formula, this.atoms, this.bonds, {this.ionic = false, this.metallic = false}) {
    _center();
  }

  void _center() {
    if (atoms.isEmpty) return;
    double cx = 0, cy = 0, cz = 0;
    for (final MolAtom a in atoms) {
      cx += a.x;
      cy += a.y;
      cz += a.z;
    }
    cx /= atoms.length;
    cy /= atoms.length;
    cz /= atoms.length;
    for (final MolAtom a in atoms) {
      a.x -= cx;
      a.y -= cy;
      a.z -= cz;
    }
  }

  /// Jari-jari pembungkus (untuk tata letak).
  double get radius {
    double r = 0.6;
    for (final MolAtom a in atoms) {
      r = m.max(r, m.sqrt(a.x * a.x + a.y * a.y + a.z * a.z) + AtomStyle.radius(a.el));
    }
    return r;
  }
}

class AtomStyle {
  static const Map<String, int> cpk = {
    'H': 0xFFF1F5F9,
    'C': 0xFF374151,
    'N': 0xFF3B82F6,
    'O': 0xFFEF4444,
    'F': 0xFF86EFAC,
    'Cl': 0xFF22C55E,
    'Br': 0xFF9F1239,
    'I': 0xFF7E22CE,
    'S': 0xFFFACC15,
    'P': 0xFFF97316,
    'Na': 0xFFA855F7,
    'K': 0xFF8B5CF6,
    'Li': 0xFFC084FC,
    'Mg': 0xFF15803D,
    'Ca': 0xFF65A30D,
    'Ba': 0xFF16A34A,
    'Al': 0xFFCBD5E1,
    'Zn': 0xFF7C8CA3,
    'Fe': 0xFFC2410C,
    'Cu': 0xFFC2703D,
    'Ag': 0xFFD1D5DB,
    'Au': 0xFFEAB308,
    'Pb': 0xFF4B5563,
    'Mn': 0xFF9CA3AF,
    'Ar': 0xFF22D3EE,
  };

  static const Map<String, double> _r = {'H': 0.32, 'C': 0.55, 'N': 0.52, 'O': 0.5, 'F': 0.48, 'Cl': 0.72, 'Br': 0.8, 'I': 0.92, 'S': 0.7, 'P': 0.7, 'Na': 0.85, 'K': 0.95, 'Li': 0.7, 'Mg': 0.78, 'Ca': 0.88, 'Ba': 0.95, 'Al': 0.75, 'Zn': 0.7, 'Fe': 0.72, 'Cu': 0.7, 'Ag': 0.78, 'Au': 0.78, 'Pb': 0.85, 'Mn': 0.72, 'Ar': 0.7};

  static int color(String el) => cpk[el] ?? 0xFFEC4899;
  static double radius(String el) => _r[el] ?? 0.65;
}

class MoleculeGeometry {
  static final Map<String, MolModel> _cache = <String, MolModel>{};

  /// Salinan baru (aman untuk dimodifikasi) model molekul [formula]; null bila tidak bisa digambar.
  static MolModel? build(String formula) {
    if (_nonMolecular.contains(formula) || RegExp(r'[a-z]{2,}').hasMatch(formula)) return null;
    final MolModel? base = _cache[formula] ?? _create(formula);
    if (base == null) return null;
    _cache[formula] = base;
    return MolModel(base.formula, base.atoms.map((a) => a.copy()).toList(), base.bonds, ionic: base.ionic, metallic: base.metallic);
  }

  /// Reagen campuran / nama dagang — tidak punya satu rumus molekul.
  static const Set<String> _nonMolecular = {'PP', 'Benedict', 'Biuret', 'Amilum', 'Protein'};

  static const Set<String> _metals = {'Li', 'Na', 'K', 'Mg', 'Ca', 'Ba', 'Al', 'Zn', 'Fe', 'Cu', 'Ag', 'Au', 'Pb', 'Mn'};

  static MolModel? _create(String f) {
    final _B b = _B(f);
    switch (f) {
      case 'H2':
        return b.a('H', -0.37, 0, 0).a('H', 0.37, 0, 0).bd(0, 1).done();
      case 'O2':
        return b.a('O', -0.6, 0, 0).a('O', 0.6, 0, 0).bd(0, 1, 2).done();
      case 'N2':
        return b.a('N', -0.55, 0, 0).a('N', 0.55, 0, 0).bd(0, 1, 3).done();
      case 'Cl2':
        return b.a('Cl', -1.0, 0, 0).a('Cl', 1.0, 0, 0).bd(0, 1).done();
      case 'I2':
        return b.a('I', -1.33, 0, 0).a('I', 1.33, 0, 0).bd(0, 1).done();
      case 'H2O':
        return b.a('O', 0, 0.12, 0).a('H', -0.76, -0.47, 0).a('H', 0.76, -0.47, 0).bd(0, 1).bd(0, 2).done();
      case 'H2O2':
        return b.a('O', -0.73, 0, 0).a('O', 0.73, 0, 0).a('H', -1.0, 0.88, 0.3).a('H', 1.0, 0.88, -0.3).bd(0, 1).bd(0, 2).bd(1, 3).done();
      case 'CO2':
        return b.a('C', 0, 0, 0).a('O', -1.16, 0, 0).a('O', 1.16, 0, 0).bd(0, 1, 2).bd(0, 2, 2).done();
      case 'CO':
        return b.a('C', -0.56, 0, 0).a('O', 0.56, 0, 0).bd(0, 1, 3).done();
      case 'NO':
        return b.a('N', -0.58, 0, 0).a('O', 0.58, 0, 0).bd(0, 1, 2).done();
      case 'NO2':
        return b.a('N', 0, 0.2, 0).a('O', -1.1, -0.27, 0).a('O', 1.1, -0.27, 0).bd(0, 1, 2).bd(0, 2).done();
      case 'SO2':
        return b.a('S', 0, 0.25, 0).a('O', -1.24, -0.5, 0).a('O', 1.24, -0.5, 0).bd(0, 1, 2).bd(0, 2, 2).done();
      case 'H2S':
        return b.a('S', 0, 0.2, 0).a('H', -0.96, -0.75, 0).a('H', 0.96, -0.75, 0).bd(0, 1).bd(0, 2).done();
      case 'HCl':
        return b.a('H', -0.64, 0, 0).a('Cl', 0.64, 0, 0).bd(0, 1).done();
      case 'NH3':
        return b.a('N', 0, 0.3, 0).a('H', 0.94, -0.08, 0).a('H', -0.47, -0.08, 0.81).a('H', -0.47, -0.08, -0.81).bd(0, 1).bd(0, 2).bd(0, 3).done();
      case 'CH4':
        const double t = 1.09 / 1.732;
        return b.a('C', 0, 0, 0).a('H', t, t, t).a('H', t, -t, -t).a('H', -t, t, -t).a('H', -t, -t, t).bd(0, 1).bd(0, 2).bd(0, 3).bd(0, 4).done();
      case 'H2CO3':
        return b.a('C', 0, 0, 0).a('O', 0, 1.22, 0).a('O', -1.1, -0.62, 0).a('O', 1.1, -0.62, 0).a('H', -1.95, -0.15, 0).a('H', 1.95, -0.15, 0).bd(0, 1, 2).bd(0, 2).bd(0, 3).bd(2, 4).bd(3, 5).done();
      case 'H2SO4':
        return b.a('S', 0, 0, 0).a('O', 0.85, 0.85, 0.6).a('O', -0.85, 0.85, -0.6).a('O', 0.85, -0.85, -0.6).a('O', -0.85, -0.85, 0.6).a('H', 1.7, -1.3, -0.6).a('H', -1.7, -1.3, 0.6).bd(0, 1, 2).bd(0, 2, 2).bd(0, 3).bd(0, 4).bd(3, 5).bd(4, 6).done();
      case 'H2SO3':
        return b.a('S', 0, 0.2, 0).a('O', 0, 1.6, 0).a('O', -1.25, -0.5, 0.3).a('O', 1.25, -0.5, -0.3).a('H', -2.05, 0.0, 0.3).a('H', 2.05, 0.0, -0.3).bd(0, 1, 2).bd(0, 2).bd(0, 3).bd(2, 4).bd(3, 5).done();
      case 'HNO3':
        return b.a('N', 0, 0, 0).a('O', 0, 1.2, 0).a('O', -1.07, -0.6, 0).a('O', 1.07, -0.6, 0).a('H', 1.9, -0.1, 0).bd(0, 1, 2).bd(0, 2).bd(0, 3).bd(3, 4).done();
      case 'C2H5OH':
        return b
            .a('C', -1.2, -0.2, 0)
            .a('C', 0.3, 0.25, 0)
            .a('O', 1.2, -0.8, 0)
            .a('H', 2.05, -0.4, 0)
            .a('H', -1.85, 0.68, 0)
            .a('H', -1.35, -0.8, 0.9)
            .a('H', -1.35, -0.8, -0.9)
            .a('H', 0.45, 0.9, 0.88)
            .a('H', 0.45, 0.9, -0.88)
            .bd(0, 1)
            .bd(1, 2)
            .bd(2, 3)
            .bd(0, 4)
            .bd(0, 5)
            .bd(0, 6)
            .bd(1, 7)
            .bd(1, 8)
            .done();
      case 'CH3COOH':
        return b.a('C', -1.3, 0, 0).a('C', 0.2, 0, 0).a('O', 0.85, 1.05, 0).a('O', 0.85, -1.15, 0).a('H', 1.8, -1.0, 0).a('H', -1.7, 1.0, 0).a('H', -1.65, -0.5, 0.88).a('H', -1.65, -0.5, -0.88).bd(0, 1).bd(1, 2, 2).bd(1, 3).bd(3, 4).bd(0, 5).bd(0, 6).bd(0, 7).done();
      case 'C3H8':
        b.a('C', -1.27, -0.25, 0).a('C', 0, 0.45, 0).a('C', 1.27, -0.25, 0);
        b.a('H', -2.15, 0.4, 0).a('H', -1.3, -0.9, 0.88).a('H', -1.3, -0.9, -0.88);
        b.a('H', 0, 1.1, 0.88).a('H', 0, 1.1, -0.88);
        b.a('H', 2.15, 0.4, 0).a('H', 1.3, -0.9, 0.88).a('H', 1.3, -0.9, -0.88);
        b.bd(0, 1).bd(1, 2).bd(0, 3).bd(0, 4).bd(0, 5).bd(1, 6).bd(1, 7).bd(2, 8).bd(2, 9).bd(2, 10);
        return b.done();
      case 'C6H12O6':
        // cincin piranosa yang disederhanakan: 5 C + 1 O, gugus OH ke luar
        for (int i = 0; i < 6; i++) {
          final double ang = i * m.pi / 3;
          b.a(i == 5 ? 'O' : 'C', 1.45 * m.cos(ang), 1.45 * m.sin(ang), (i.isEven ? 0.25 : -0.25));
        }
        for (int i = 0; i < 6; i++) {
          b.bd(i, (i + 1) % 6);
        }
        // C1–C4 membawa gugus OH; C5 membawa gugus CH2OH (C6) → C6H12O6 tepat
        for (int i = 0; i < 5; i++) {
          final double ang = i * m.pi / 3;
          final double cs = m.cos(ang), sn = m.sin(ang);
          final double zs = i.isEven ? 1.0 : -1.0;
          final int h2 = b.n;
          b.a('H', 1.75 * m.cos(ang - 0.6), 1.75 * m.sin(ang - 0.6), -0.75 * zs);
          b.bd(i, h2);
          if (i < 4) {
            final int o = b.n;
            b.a('O', 2.75 * cs, 2.75 * sn, 0.7 * zs);
            b.bd(i, o);
            final int h = b.n;
            b.a('H', 3.5 * m.cos(ang + 0.25), 3.5 * m.sin(ang + 0.25), 1.1 * zs);
            b.bd(o, h);
          } else {
            final int c6 = b.n;
            b.a('C', 2.8 * cs, 2.8 * sn, 0.6 * zs);
            b.bd(i, c6);
            final int o6 = b.n;
            b.a('O', 4.0 * cs, 4.0 * sn, 0.2 * zs);
            b.bd(c6, o6);
            final int ho = b.n;
            b.a('H', 4.7 * m.cos(ang + 0.2), 4.7 * m.sin(ang + 0.2), 0.4 * zs);
            b.bd(o6, ho);
            final int ha = b.n;
            b.a('H', 2.9 * m.cos(ang - 0.35), 2.9 * m.sin(ang - 0.35), 1.5 * zs);
            b.bd(c6, ha);
            final int hb = b.n;
            b.a('H', 2.9 * m.cos(ang + 0.35), 2.9 * m.sin(ang + 0.35), -0.4 * zs);
            b.bd(c6, hb);
          }
        }
        return b.done();
      case 'C':
        return b.a('C', 0, 0, 0).done(metallic: true);
      case 'S':
        // ditulis "S" pada persamaan → satu atom (agar animasi atom setara)
        return b.a('S', 0, 0, 0).done();
      case 'Ar':
        return b.a('Ar', 0, 0, 0).done();
    }
    if (_metals.contains(f)) {
      // logam ditulis sebagai satu atom pada persamaan → satu bola logam
      return b.a(f, 0, 0, 0).done(metallic: true);
    }
    final MolModel? ion = _ionic(f);
    if (ion != null) return ion;
    return _generic(f);
  }

  // --------------------------------------------------------------------------
  // senyawa ion: kation + anion (anion poliatomik utuh)
  static const List<String> _anions = ['CH3COO', 'HCO3', 'NO3', 'SO4', 'SO3', 'CO3', 'PO4', 'OH', 'Cl', 'Br', 'I', 'S', 'O'];
  static const Map<String, int> _anCharge = {'CH3COO': 1, 'HCO3': 1, 'NO3': 1, 'SO4': 2, 'SO3': 2, 'CO3': 2, 'PO4': 3, 'OH': 1, 'Cl': 1, 'Br': 1, 'I': 1, 'S': 2, 'O': 2};

  static MolModel? _ionic(String f) {
    final RegExpMatch? mc = RegExp(r'^(\(NH4\)(\d*)|NH4|([A-Z][a-z]?)(\d*))(.*)$').firstMatch(f);
    if (mc == null) return null;
    String cat;
    int nCat;
    if (mc.group(1)!.startsWith('(NH4)')) {
      cat = 'NH4';
      nCat = int.tryParse(mc.group(2) ?? '') ?? 1;
    } else if (mc.group(1) == 'NH4') {
      cat = 'NH4';
      nCat = 1;
    } else {
      cat = mc.group(3)!;
      nCat = int.tryParse(mc.group(4) ?? '') ?? 1;
    }
    if (cat != 'NH4' && !_metals.contains(cat)) return null;
    final String rest = mc.group(5)!;
    if (rest.isEmpty) return null;
    String? an;
    int nAn = 1;
    final RegExpMatch? par = RegExp(r'^\(([A-Za-z0-9]+)\)(\d+)$').firstMatch(rest);
    if (par != null) {
      an = par.group(1);
      nAn = int.parse(par.group(2)!);
    } else {
      for (final String k in _anions) {
        if (rest == k) {
          an = k;
          break;
        }
        if (rest.startsWith(k) && RegExp(r'^\d+$').hasMatch(rest.substring(k.length))) {
          an = k;
          nAn = int.parse(rest.substring(k.length));
          break;
        }
      }
    }
    if (an == null || !_anCharge.containsKey(an)) return null;
    if (nCat * nAn > 12) return null;
    final int qa = _anCharge[an]!;
    final int qc = (qa * nAn) ~/ nCat;
    final _B b = _B(f);
    // susun ion berselang-seling pada lingkaran/kisi
    final int total = nCat + nAn;
    final List<String> order = <String>[];
    int ic = 0, ia = 0;
    while (ic < nCat || ia < nAn) {
      if (ic < nCat) {
        order.add('c');
        ic++;
      }
      if (ia < nAn) {
        order.add('a');
        ia++;
      }
    }
    final double ring = total <= 2 ? 1.35 : 1.25 + 0.45 * total / 2;
    for (int i = 0; i < order.length; i++) {
      final double ang = total <= 2 ? (i == 0 ? m.pi : 0) : 2 * m.pi * i / total;
      final double cx = ring * m.cos(ang), cy = ring * m.sin(ang) * 0.85, cz = total > 2 ? 0.35 * m.sin(ang * 2) : 0;
      if (order[i] == 'c') {
        if (cat == 'NH4') {
          _ammonium(b, cx, cy, cz);
        } else {
          b.a(cat, cx, cy, cz, charge: qc == 1 ? '+' : '$qc+');
        }
      } else {
        _anionGroup(b, an, cx, cy, cz, qa);
      }
    }
    return b.done(ionic: true);
  }

  static void _ammonium(_B b, double x, double y, double z) {
    final int c = b.n;
    b.a('N', x, y, z, charge: '+');
    const double t = 1.02 / 1.732;
    b.a('H', x + t, y + t, z + t).a('H', x + t, y - t, z - t).a('H', x - t, y + t, z - t).a('H', x - t, y - t, z + t);
    for (int i = 1; i <= 4; i++) {
      b.bd(c, c + i);
    }
  }

  static void _anionGroup(_B b, String an, double x, double y, double z, int q) {
    final String ch = q == 1 ? '−' : '$q−';
    final int c = b.n;
    switch (an) {
      case 'SO4':
      case 'PO4':
        b.a(an[0], x, y, z, charge: ch);
        const double t = 1.5 / 1.732;
        b.a('O', x + t, y + t, z + t).a('O', x + t, y - t, z - t).a('O', x - t, y + t, z - t).a('O', x - t, y - t, z + t);
        for (int i = 1; i <= 4; i++) {
          b.bd(c, c + i, i <= 2 ? 2 : 1);
        }
        return;
      case 'NO3':
      case 'CO3':
      case 'HCO3':
        b.a(an == 'NO3' ? 'N' : 'C', x, y, z, charge: ch);
        for (int i = 0; i < 3; i++) {
          final double ang = m.pi / 2 + 2 * m.pi * i / 3;
          b.a('O', x + 1.25 * m.cos(ang), y + 1.25 * m.sin(ang), z);
          b.bd(c, c + 1 + i, i == 0 ? 2 : 1);
        }
        if (an == 'HCO3') {
          b.a('H', x + 1.25 * m.cos(m.pi / 2 + 2 * m.pi / 3) - 0.6, y + 1.25 * m.sin(m.pi / 2 + 2 * m.pi / 3) - 0.75, z);
          b.bd(c + 2, c + 4);
        }
        return;
      case 'SO3':
        b.a('S', x, y, z, charge: ch);
        for (int i = 0; i < 3; i++) {
          final double ang = m.pi / 2 + 2 * m.pi * i / 3;
          b.a('O', x + 1.3 * m.cos(ang), y + 1.3 * m.sin(ang), z - 0.5);
          b.bd(c, c + 1 + i);
        }
        return;
      case 'OH':
        b.a('O', x, y, z, charge: ch).a('H', x + 0.75, y + 0.55, z);
        b.bd(c, c + 1);
        return;
      case 'CH3COO':
        b.a('C', x - 0.75, y, z).a('C', x + 0.75, y, z, charge: ch).a('O', x + 1.45, y + 1.0, z).a('O', x + 1.45, y - 1.0, z);
        b.a('H', x - 1.2, y + 0.9, z).a('H', x - 1.2, y - 0.5, z + 0.85).a('H', x - 1.2, y - 0.5, z - 0.85);
        b.bd(c, c + 1).bd(c + 1, c + 2, 2).bd(c + 1, c + 3).bd(c, c + 4).bd(c, c + 5).bd(c, c + 6);
        return;
      default:
        b.a(an, x, y, z, charge: ch);
    }
  }

  // --------------------------------------------------------------------------
  // tata letak generik (VSEPR sederhana di sekitar atom pusat terberat)
  static MolModel? _generic(String f) {
    Map<String, int> counts;
    try {
      counts = ChemistryData.parseFormula(f);
    } catch (_) {
      return null;
    }
    counts.remove('+');
    final int total = counts.values.fold(0, (s, v) => s + v);
    if (total == 0 || total > 30) return null;
    final _B b = _B(f);
    final List<String> heavy = <String>[];
    final List<String> hs = <String>[];
    counts.forEach((el, n) {
      for (int i = 0; i < n; i++) {
        (el == 'H' ? hs : heavy).add(el);
      }
    });
    if (heavy.isEmpty) {
      for (int i = 0; i < hs.length; i++) {
        b.a('H', i * 0.74, 0, 0);
        if (i > 0) b.bd(i - 1, i);
      }
      return b.done();
    }
    heavy.sort((x, y) => (ChemistryData.bySymbol[y]?.mass ?? 0).compareTo(ChemistryData.bySymbol[x]?.mass ?? 0));
    final String center = heavy.removeAt(0);
    b.a(center, 0, 0, 0);
    final List<List<double>> dirs = _vsepr(heavy.length);
    final List<int> ligIdx = <int>[];
    for (int i = 0; i < heavy.length; i++) {
      final List<double> d = dirs[i];
      final int idx = b.n;
      b.a(heavy[i], d[0] * 1.45, d[1] * 1.45, d[2] * 1.45);
      b.bd(0, idx);
      ligIdx.add(idx);
    }
    // hidrogen menempel pada ligan (O–H) bila ada, jika tidak pada pusat
    for (int i = 0; i < hs.length; i++) {
      final int idx = b.n;
      if (ligIdx.isNotEmpty) {
        final int host = ligIdx[i % ligIdx.length];
        final MolAtom h = b.atoms[host];
        final double len = m.sqrt(h.x * h.x + h.y * h.y + h.z * h.z).clamp(0.1, 9.0).toDouble();
        b.a('H', h.x + h.x / len * 0.95, h.y + h.y / len * 0.95 + (i.isEven ? 0.3 : -0.3), h.z + h.z / len * 0.95);
        b.bd(host, idx);
      } else {
        final List<double> d = _vsepr(hs.length)[i];
        b.a('H', d[0] * 1.05, d[1] * 1.05, d[2] * 1.05);
        b.bd(0, idx);
      }
    }
    return b.done();
  }

  static List<List<double>> _vsepr(int n) {
    const double t = 0.57735;
    switch (n) {
      case 0:
        return const [];
      case 1:
        return const [
          [1, 0, 0],
        ];
      case 2:
        return const [
          [-1, 0, 0],
          [1, 0, 0],
        ];
      case 3:
        return const [
          [0, 1, 0],
          [-0.866, -0.5, 0],
          [0.866, -0.5, 0],
        ];
      case 4:
        return const [
          [t, t, t],
          [t, -t, -t],
          [-t, t, -t],
          [-t, -t, t],
        ];
    }
    return List<List<double>>.generate(n, (i) {
      final double ang = 2 * m.pi * i / n;
      return <double>[m.cos(ang), m.sin(ang), (i.isEven ? 0.3 : -0.3)];
    });
  }
}

/// Pembangun ringkas.
class _B {
  final String f;
  final List<MolAtom> atoms = <MolAtom>[];
  final List<MolBond> bonds = <MolBond>[];
  _B(this.f);
  int get n => atoms.length;
  _B a(String el, double x, double y, double z, {String charge = ''}) {
    atoms.add(MolAtom(el, x, y, z, charge: charge));
    return this;
  }

  _B bd(int i, int j, [int order = 1]) {
    bonds.add(MolBond(i, j, order));
    return this;
  }

  MolModel done({bool ionic = false, bool metallic = false}) => MolModel(f, atoms, bonds, ionic: ionic, metallic: metallic);
}
