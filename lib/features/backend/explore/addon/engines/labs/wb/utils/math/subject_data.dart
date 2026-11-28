// ============================================================================
// SUBJECT DATA — data & logika untuk mapel selain matematika
// ----------------------------------------------------------------------------
//  • Kimia  : tabel periodik 118 unsur, konfigurasi elektron, massa molekul relatif,
//             penyetara persamaan reaksi (aljabar rasional / null space)
//  • Fisika : konstanta, kumpulan rumus SMA yang dapat diselesaikan untuk variabel apa pun,
//             resultan vektor
//  • Biologi, Geografi/Sejarah, Bahasa: templat siklus, garis waktu, struktur teks
// Pure Dart.
// ============================================================================

import 'dart:math' as m;

import 'math_engine.dart';

// ----------------------------------------------------------------------------
// KIMIA — TABEL PERIODIK
// ----------------------------------------------------------------------------
class ChemElement {
  final int z;
  final String symbol;
  final String name; // nama Indonesia
  final double mass; // massa atom relatif (Ar)
  final String category;
  const ChemElement(this.z, this.symbol, this.name, this.mass, this.category);

  int get period {
    if (z <= 2) return 1;
    if (z <= 10) return 2;
    if (z <= 18) return 3;
    if (z <= 36) return 4;
    if (z <= 54) return 5;
    if (z <= 86) return 6;
    return 7;
  }

  /// Golongan 1–18 (lantanida/aktinida dikembalikan 3).
  int get group {
    if (z == 1) return 1;
    if (z == 2) return 18;
    final List<int> starts = [3, 11, 19, 37, 55, 87];
    final int p = period;
    final int start = starts[p - 2];
    final int idx = z - start; // 0-based dalam periode
    if (p <= 3) return idx < 2 ? idx + 1 : idx + 11;
    if (p <= 5) return idx + 1;
    // periode 6/7: 2 (s) + 15 (f+d awal) ...
    if (idx < 2) return idx + 1;
    if (idx <= 16) return 3; // La–Lu / Ac–Lr
    return idx - 13;
  }

  bool get isFBlock => (z >= 57 && z <= 71) || (z >= 89 && z <= 103);

  /// Posisi tampilan tabel (baris 0..9, kolom 0..17). Baris 8 & 9 = lantanida & aktinida.
  List<int> get gridPosition {
    if (z >= 57 && z <= 71) return [8, 2 + (z - 57)];
    if (z >= 89 && z <= 103) return [9, 2 + (z - 89)];
    return [period - 1, group - 1];
  }

  String get golonganLabel {
    if (isFBlock) return z < 89 ? 'Lantanida' : 'Aktinida';
    const List<String> roman = ['', 'IA', 'IIA', 'IIIB', 'IVB', 'VB', 'VIB', 'VIIB', 'VIIIB', 'VIIIB', 'VIIIB', 'IB', 'IIB', 'IIIA', 'IVA', 'VA', 'VIA', 'VIIA', 'VIIIA'];
    return '${roman[group]} (gol. $group)';
  }

  /// Konfigurasi elektron (aturan Aufbau + pengecualian umum Cr, Cu, Mo, Ag, Au, dll.)
  String get electronConfiguration => ChemistryData.electronConfiguration(z);

  /// Elektron valensi (untuk unsur golongan utama).
  int? get valenceElectrons {
    final int g = group;
    if (isFBlock) return null;
    if (g <= 2) return g;
    if (g >= 13) return g == 18 ? (z == 2 ? 2 : 8) : g - 10;
    return null;
  }
}

class ChemistryData {
  static const List<ChemElement> elements = [
    ChemElement(1, 'H', 'Hidrogen', 1.008, 'nonlogam'),
    ChemElement(2, 'He', 'Helium', 4.0026, 'gas mulia'),
    ChemElement(3, 'Li', 'Litium', 6.94, 'logam alkali'),
    ChemElement(4, 'Be', 'Berilium', 9.0122, 'logam alkali tanah'),
    ChemElement(5, 'B', 'Boron', 10.81, 'metaloid'),
    ChemElement(6, 'C', 'Karbon', 12.011, 'nonlogam'),
    ChemElement(7, 'N', 'Nitrogen', 14.007, 'nonlogam'),
    ChemElement(8, 'O', 'Oksigen', 15.999, 'nonlogam'),
    ChemElement(9, 'F', 'Fluorin', 18.998, 'halogen'),
    ChemElement(10, 'Ne', 'Neon', 20.180, 'gas mulia'),
    ChemElement(11, 'Na', 'Natrium', 22.990, 'logam alkali'),
    ChemElement(12, 'Mg', 'Magnesium', 24.305, 'logam alkali tanah'),
    ChemElement(13, 'Al', 'Aluminium', 26.982, 'logam pasca-transisi'),
    ChemElement(14, 'Si', 'Silikon', 28.085, 'metaloid'),
    ChemElement(15, 'P', 'Fosfor', 30.974, 'nonlogam'),
    ChemElement(16, 'S', 'Belerang', 32.06, 'nonlogam'),
    ChemElement(17, 'Cl', 'Klorin', 35.45, 'halogen'),
    ChemElement(18, 'Ar', 'Argon', 39.948, 'gas mulia'),
    ChemElement(19, 'K', 'Kalium', 39.098, 'logam alkali'),
    ChemElement(20, 'Ca', 'Kalsium', 40.078, 'logam alkali tanah'),
    ChemElement(21, 'Sc', 'Skandium', 44.956, 'logam transisi'),
    ChemElement(22, 'Ti', 'Titanium', 47.867, 'logam transisi'),
    ChemElement(23, 'V', 'Vanadium', 50.942, 'logam transisi'),
    ChemElement(24, 'Cr', 'Kromium', 51.996, 'logam transisi'),
    ChemElement(25, 'Mn', 'Mangan', 54.938, 'logam transisi'),
    ChemElement(26, 'Fe', 'Besi', 55.845, 'logam transisi'),
    ChemElement(27, 'Co', 'Kobalt', 58.933, 'logam transisi'),
    ChemElement(28, 'Ni', 'Nikel', 58.693, 'logam transisi'),
    ChemElement(29, 'Cu', 'Tembaga', 63.546, 'logam transisi'),
    ChemElement(30, 'Zn', 'Seng', 65.38, 'logam transisi'),
    ChemElement(31, 'Ga', 'Galium', 69.723, 'logam pasca-transisi'),
    ChemElement(32, 'Ge', 'Germanium', 72.630, 'metaloid'),
    ChemElement(33, 'As', 'Arsen', 74.922, 'metaloid'),
    ChemElement(34, 'Se', 'Selenium', 78.971, 'nonlogam'),
    ChemElement(35, 'Br', 'Bromin', 79.904, 'halogen'),
    ChemElement(36, 'Kr', 'Kripton', 83.798, 'gas mulia'),
    ChemElement(37, 'Rb', 'Rubidium', 85.468, 'logam alkali'),
    ChemElement(38, 'Sr', 'Stronsium', 87.62, 'logam alkali tanah'),
    ChemElement(39, 'Y', 'Itrium', 88.906, 'logam transisi'),
    ChemElement(40, 'Zr', 'Zirkonium', 91.224, 'logam transisi'),
    ChemElement(41, 'Nb', 'Niobium', 92.906, 'logam transisi'),
    ChemElement(42, 'Mo', 'Molibdenum', 95.95, 'logam transisi'),
    ChemElement(43, 'Tc', 'Teknesium', 98, 'logam transisi'),
    ChemElement(44, 'Ru', 'Rutenium', 101.07, 'logam transisi'),
    ChemElement(45, 'Rh', 'Rodium', 102.91, 'logam transisi'),
    ChemElement(46, 'Pd', 'Paladium', 106.42, 'logam transisi'),
    ChemElement(47, 'Ag', 'Perak', 107.87, 'logam transisi'),
    ChemElement(48, 'Cd', 'Kadmium', 112.41, 'logam transisi'),
    ChemElement(49, 'In', 'Indium', 114.82, 'logam pasca-transisi'),
    ChemElement(50, 'Sn', 'Timah', 118.71, 'logam pasca-transisi'),
    ChemElement(51, 'Sb', 'Antimon', 121.76, 'metaloid'),
    ChemElement(52, 'Te', 'Telurium', 127.60, 'metaloid'),
    ChemElement(53, 'I', 'Iodin', 126.90, 'halogen'),
    ChemElement(54, 'Xe', 'Xenon', 131.29, 'gas mulia'),
    ChemElement(55, 'Cs', 'Sesium', 132.91, 'logam alkali'),
    ChemElement(56, 'Ba', 'Barium', 137.33, 'logam alkali tanah'),
    ChemElement(57, 'La', 'Lantanum', 138.91, 'lantanida'),
    ChemElement(58, 'Ce', 'Serium', 140.12, 'lantanida'),
    ChemElement(59, 'Pr', 'Praseodimium', 140.91, 'lantanida'),
    ChemElement(60, 'Nd', 'Neodimium', 144.24, 'lantanida'),
    ChemElement(61, 'Pm', 'Prometium', 145, 'lantanida'),
    ChemElement(62, 'Sm', 'Samarium', 150.36, 'lantanida'),
    ChemElement(63, 'Eu', 'Europium', 151.96, 'lantanida'),
    ChemElement(64, 'Gd', 'Gadolinium', 157.25, 'lantanida'),
    ChemElement(65, 'Tb', 'Terbium', 158.93, 'lantanida'),
    ChemElement(66, 'Dy', 'Disprosium', 162.50, 'lantanida'),
    ChemElement(67, 'Ho', 'Holmium', 164.93, 'lantanida'),
    ChemElement(68, 'Er', 'Erbium', 167.26, 'lantanida'),
    ChemElement(69, 'Tm', 'Tulium', 168.93, 'lantanida'),
    ChemElement(70, 'Yb', 'Iterbium', 173.05, 'lantanida'),
    ChemElement(71, 'Lu', 'Lutesium', 174.97, 'lantanida'),
    ChemElement(72, 'Hf', 'Hafnium', 178.49, 'logam transisi'),
    ChemElement(73, 'Ta', 'Tantalum', 180.95, 'logam transisi'),
    ChemElement(74, 'W', 'Wolfram', 183.84, 'logam transisi'),
    ChemElement(75, 'Re', 'Renium', 186.21, 'logam transisi'),
    ChemElement(76, 'Os', 'Osmium', 190.23, 'logam transisi'),
    ChemElement(77, 'Ir', 'Iridium', 192.22, 'logam transisi'),
    ChemElement(78, 'Pt', 'Platina', 195.08, 'logam transisi'),
    ChemElement(79, 'Au', 'Emas', 196.97, 'logam transisi'),
    ChemElement(80, 'Hg', 'Raksa', 200.59, 'logam transisi'),
    ChemElement(81, 'Tl', 'Talium', 204.38, 'logam pasca-transisi'),
    ChemElement(82, 'Pb', 'Timbal', 207.2, 'logam pasca-transisi'),
    ChemElement(83, 'Bi', 'Bismut', 208.98, 'logam pasca-transisi'),
    ChemElement(84, 'Po', 'Polonium', 209, 'logam pasca-transisi'),
    ChemElement(85, 'At', 'Astatin', 210, 'halogen'),
    ChemElement(86, 'Rn', 'Radon', 222, 'gas mulia'),
    ChemElement(87, 'Fr', 'Fransium', 223, 'logam alkali'),
    ChemElement(88, 'Ra', 'Radium', 226, 'logam alkali tanah'),
    ChemElement(89, 'Ac', 'Aktinium', 227, 'aktinida'),
    ChemElement(90, 'Th', 'Torium', 232.04, 'aktinida'),
    ChemElement(91, 'Pa', 'Protaktinium', 231.04, 'aktinida'),
    ChemElement(92, 'U', 'Uranium', 238.03, 'aktinida'),
    ChemElement(93, 'Np', 'Neptunium', 237, 'aktinida'),
    ChemElement(94, 'Pu', 'Plutonium', 244, 'aktinida'),
    ChemElement(95, 'Am', 'Amerisium', 243, 'aktinida'),
    ChemElement(96, 'Cm', 'Kurium', 247, 'aktinida'),
    ChemElement(97, 'Bk', 'Berkelium', 247, 'aktinida'),
    ChemElement(98, 'Cf', 'Kalifornium', 251, 'aktinida'),
    ChemElement(99, 'Es', 'Einsteinium', 252, 'aktinida'),
    ChemElement(100, 'Fm', 'Fermium', 257, 'aktinida'),
    ChemElement(101, 'Md', 'Mendelevium', 258, 'aktinida'),
    ChemElement(102, 'No', 'Nobelium', 259, 'aktinida'),
    ChemElement(103, 'Lr', 'Lawrensium', 266, 'aktinida'),
    ChemElement(104, 'Rf', 'Rutherfordium', 267, 'logam transisi'),
    ChemElement(105, 'Db', 'Dubnium', 268, 'logam transisi'),
    ChemElement(106, 'Sg', 'Seaborgium', 269, 'logam transisi'),
    ChemElement(107, 'Bh', 'Bohrium', 270, 'logam transisi'),
    ChemElement(108, 'Hs', 'Hassium', 277, 'logam transisi'),
    ChemElement(109, 'Mt', 'Meitnerium', 278, 'tidak diketahui'),
    ChemElement(110, 'Ds', 'Darmstadtium', 281, 'tidak diketahui'),
    ChemElement(111, 'Rg', 'Roentgenium', 282, 'tidak diketahui'),
    ChemElement(112, 'Cn', 'Kopernisium', 285, 'logam transisi'),
    ChemElement(113, 'Nh', 'Nihonium', 286, 'tidak diketahui'),
    ChemElement(114, 'Fl', 'Flerovium', 289, 'tidak diketahui'),
    ChemElement(115, 'Mc', 'Moskovium', 290, 'tidak diketahui'),
    ChemElement(116, 'Lv', 'Livermorium', 293, 'tidak diketahui'),
    ChemElement(117, 'Ts', 'Tenesin', 294, 'tidak diketahui'),
    ChemElement(118, 'Og', 'Oganeson', 294, 'tidak diketahui'),
  ];

  static final Map<String, ChemElement> bySymbol = {for (final e in elements) e.symbol: e};

  static ChemElement? byNumber(int z) => (z >= 1 && z <= elements.length) ? elements[z - 1] : null;

  /// Warna kategori untuk tabel (ARGB int, agar tetap pure Dart).
  static const Map<String, int> categoryColors = {
    'nonlogam': 0xFF22C55E,
    'gas mulia': 0xFFA855F7,
    'logam alkali': 0xFFEF4444,
    'logam alkali tanah': 0xFFF97316,
    'metaloid': 0xFF14B8A6,
    'halogen': 0xFF06B6D4,
    'logam transisi': 0xFFF59E0B,
    'logam pasca-transisi': 0xFF64748B,
    'lantanida': 0xFFEC4899,
    'aktinida': 0xFFD946EF,
    'tidak diketahui': 0xFF475569,
  };

  static const List<String> _orbitals = ['1s', '2s', '2p', '3s', '3p', '4s', '3d', '4p', '5s', '4d', '5p', '6s', '4f', '5d', '6p', '7s', '5f', '6d', '7p'];
  static const Map<String, int> _capacity = {'s': 2, 'p': 6, 'd': 10, 'f': 14};
  static const Map<int, String> _exceptions = {
    24: '[Ar] 3d⁵ 4s¹',
    29: '[Ar] 3d¹⁰ 4s¹',
    41: '[Kr] 4d⁴ 5s¹',
    42: '[Kr] 4d⁵ 5s¹',
    44: '[Kr] 4d⁷ 5s¹',
    45: '[Kr] 4d⁸ 5s¹',
    46: '[Kr] 4d¹⁰',
    47: '[Kr] 4d¹⁰ 5s¹',
    57: '[Xe] 5d¹ 6s²',
    58: '[Xe] 4f¹ 5d¹ 6s²',
    64: '[Xe] 4f⁷ 5d¹ 6s²',
    78: '[Xe] 4f¹⁴ 5d⁹ 6s¹',
    79: '[Xe] 4f¹⁴ 5d¹⁰ 6s¹',
    89: '[Rn] 6d¹ 7s²',
    90: '[Rn] 6d² 7s²',
  };

  static String _sup(int n) {
    const String digits = '⁰¹²³⁴⁵⁶⁷⁸⁹';
    return n.toString().split('').map((c) => digits[int.parse(c)]).join();
  }

  static String electronConfiguration(int z, {bool useNobleCore = true}) {
    if (useNobleCore && _exceptions.containsKey(z)) return _exceptions[z]!;
    const List<int> nobles = [2, 10, 18, 36, 54, 86];
    const List<String> nobleSym = ['He', 'Ne', 'Ar', 'Kr', 'Xe', 'Rn'];
    int core = 0;
    String prefix = '';
    if (useNobleCore) {
      for (int i = nobles.length - 1; i >= 0; i--) {
        if (nobles[i] < z) {
          core = nobles[i];
          prefix = '[${nobleSym[i]}] ';
          break;
        }
      }
    }
    int left = z;
    final List<String> parts = <String>[];
    for (final String orb in _orbitals) {
      if (left <= 0) break;
      final int cap = _capacity[orb[1]]!;
      final int put = m.min(cap, left);
      left -= put;
      parts.add('$orb${_sup(put)}');
    }
    if (core == 0) return parts.join(' ');
    // buang orbital yang sudah tercakup inti gas mulia
    int coreLeft = core;
    int skip = 0;
    for (final String orb in _orbitals) {
      if (coreLeft <= 0) break;
      coreLeft -= _capacity[orb[1]]!;
      skip++;
    }
    return prefix + parts.skip(skip).join(' ');
  }

  // --------------------------------------------------------------------------
  // RUMUS KIMIA & MASSA MOLEKUL RELATIF
  // --------------------------------------------------------------------------
  /// Mengurai rumus kimia menjadi jumlah atom per unsur. Mendukung kurung, hidrat (·5H2O), dan muatan (^2+, ^-).
  /// Muatan disimpan dengan kunci "+".
  static Map<String, int> parseFormula(String raw) {
    String s = raw.trim().replaceAll(' ', '');
    s = s.replaceAll('₀', '0').replaceAll('₁', '1').replaceAll('₂', '2').replaceAll('₃', '3').replaceAll('₄', '4').replaceAll('₅', '5').replaceAll('₆', '6').replaceAll('₇', '7').replaceAll('₈', '8').replaceAll('₉', '9');
    int charge = 0;
    final RegExpMatch? chargeMatch = RegExp(r'(\^?\{?([0-9]*)([+-])\}?|[⁺⁻][⁰¹²³⁴⁵⁶⁷⁸⁹]*|[⁰¹²³⁴⁵⁶⁷⁸⁹]+[⁺⁻])$').firstMatch(s);
    if (chargeMatch != null && chargeMatch.start > 0) {
      String cs = chargeMatch.group(0)!;
      const String supDigits = '⁰¹²³⁴⁵⁶⁷⁸⁹';
      cs = cs.split('').map((c) {
        final int i = supDigits.indexOf(c);
        if (i >= 0) return '$i';
        if (c == '⁺') return '+';
        if (c == '⁻') return '-';
        return c;
      }).join();
      cs = cs.replaceAll('^', '').replaceAll('{', '').replaceAll('}', '');
      final String digits = cs.replaceAll(RegExp(r'[+-]'), '');
      final int mag = digits.isEmpty ? 1 : int.parse(digits);
      charge = cs.contains('-') ? -mag : mag;
      // hanya anggap muatan bila sebelumnya diawali '^' atau simbol superskrip,
      // atau tanda +/- berada paling akhir (mis. "Na+", "SO4^2-")
      s = s.substring(0, chargeMatch.start);
    }
    final Map<String, int> out = <String, int>{};
    for (final String part in s.split(RegExp(r'[·•*.]'))) {
      if (part.isEmpty) continue;
      final RegExpMatch? lead = RegExp(r'^(\d+)').firstMatch(part);
      final int mult = lead != null ? int.parse(lead.group(1)!) : 1;
      final String body = lead != null ? part.substring(lead.end) : part;
      final Map<String, int> counts = _parseGroup(body, 0, body.length);
      counts.forEach((k, v) => out[k] = (out[k] ?? 0) + v * mult);
    }
    if (charge != 0) out['+'] = charge;
    return out;
  }

  static Map<String, int> _parseGroup(String s, int start, int end) {
    final Map<String, int> out = <String, int>{};
    int i = start;
    while (i < end) {
      final String ch = s[i];
      if (ch == '(' || ch == '[') {
        int depth = 1;
        int j = i + 1;
        while (j < end && depth > 0) {
          if (s[j] == '(' || s[j] == '[') depth++;
          if (s[j] == ')' || s[j] == ']') depth--;
          j++;
        }
        final Map<String, int> inner = _parseGroup(s, i + 1, j - 1);
        int k = j;
        while (k < end && _isDigit(s[k])) {
          k++;
        }
        final int mult = k > j ? int.parse(s.substring(j, k)) : 1;
        inner.forEach((key, v) => out[key] = (out[key] ?? 0) + v * mult);
        i = k;
        continue;
      }
      if (_isUpper(ch)) {
        int j = i + 1;
        while (j < end && _isLower(s[j])) {
          j++;
        }
        final String sym = s.substring(i, j);
        if (!bySymbol.containsKey(sym)) {
          throw FormatException('Unsur "$sym" tidak dikenal');
        }
        int k = j;
        while (k < end && _isDigit(s[k])) {
          k++;
        }
        final int cnt = k > j ? int.parse(s.substring(j, k)) : 1;
        out[sym] = (out[sym] ?? 0) + cnt;
        i = k;
        continue;
      }
      if (ch == 'e') {
        // elektron pada setengah reaksi redoks
        out['+'] = (out['+'] ?? 0) - 1;
        i++;
        continue;
      }
      throw FormatException('Karakter "$ch" tidak valid pada rumus kimia');
    }
    return out;
  }

  static bool _isUpper(String c) => c.codeUnitAt(0) >= 65 && c.codeUnitAt(0) <= 90;
  static bool _isLower(String c) => c.codeUnitAt(0) >= 97 && c.codeUnitAt(0) <= 122;
  static bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;

  /// Massa molekul relatif (Mr).
  static double molarMass(String formula) {
    final Map<String, int> counts = parseFormula(formula);
    double sum = 0;
    counts.forEach((sym, n) {
      if (sym == '+') return;
      sum += (bySymbol[sym]?.mass ?? 0) * n;
    });
    return sum;
  }

  /// Rincian perhitungan Mr, mis. "H2O: 2×1.008 + 1×15.999 = 18.015"
  static String molarMassSteps(String formula) {
    final Map<String, int> counts = parseFormula(formula);
    final List<String> parts = <String>[];
    double sum = 0;
    counts.forEach((sym, n) {
      if (sym == '+') return;
      final double ar = bySymbol[sym]!.mass;
      parts.add('$n × ${MathFormat.num(ar, digits: 3)} ($sym)');
      sum += ar * n;
    });
    return 'Mr ${prettyFormula(formula)} = ${parts.join(' + ')} = ${MathFormat.num(sum, digits: 3)} g/mol';
  }

  /// "H2SO4" -> "H₂SO₄", "Fe^3+" -> "Fe³⁺"
  static String prettyFormula(String f) {
    const String sub = '₀₁₂₃₄₅₆₇₈₉';
    const String sup = '⁰¹²³⁴⁵⁶⁷⁸⁹';
    String s = f.trim();
    // muatan
    s = s.replaceAllMapped(RegExp(r'\^\{?(\d*)([+-])\}?$'), (mm) {
      final String d = mm.group(1)!.split('').map((c) => sup[int.parse(c)]).join();
      return d + (mm.group(2) == '+' ? '⁺' : '⁻');
    });
    final StringBuffer b = StringBuffer();
    bool leading = true;
    for (int i = 0; i < s.length; i++) {
      final String c = s[i];
      if (_isDigit(c) && !leading) {
        b.write(sub[int.parse(c)]);
      } else {
        b.write(c);
      }
      if (!_isDigit(c)) leading = c == '·' || c == '*' || c == '•';
      if (c == '·' || c == '*' || c == '•') leading = true;
    }
    return b.toString().replaceAll('*', '·');
  }
}

// ----------------------------------------------------------------------------
// KIMIA — PENYETARA REAKSI
// ----------------------------------------------------------------------------
class BalanceResult {
  final List<String> reactants;
  final List<String> products;
  final List<int> coefficients;
  final String balanced; // dengan subskrip Unicode
  final String? error;
  final List<String> notes;
  const BalanceResult({this.reactants = const [], this.products = const [], this.coefficients = const [], this.balanced = '', this.error, this.notes = const []});
}

class ChemicalBalancer {
  /// Contoh: "Fe + O2 -> Fe2O3", "C3H8 + O2 = CO2 + H2O", "MnO4^- + Fe^2+ + H^+ -> Mn^2+ + Fe^3+ + H2O"
  static BalanceResult balance(String equation) {
    final String eq = equation.replaceAll('⟶', '->').replaceAll('→', '->').replaceAll('⇌', '->').replaceAll('⇄', '->').replaceAll('<->', '->').replaceAll('=>', '->');
    List<String> sides = eq.split('->');
    if (sides.length != 2) sides = eq.split('=');
    if (sides.length != 2) return const BalanceResult(error: 'Tulis reaksi dengan tanda "->" atau "=", contoh: H2 + O2 -> H2O');

    List<String> splitSpecies(String side) {
      return side.split(RegExp(r'\s+\+\s+|(?<![\^+\-{])\+(?=\s*[A-Z(\[0-9e])')).map((t) => t.trim()).where((t) => t.isNotEmpty).map((t) => t.replaceFirst(RegExp(r'^\d+\s*(?=[A-Z(\[])'), '')).toList();
    }

    final List<String> left = splitSpecies(sides[0]);
    final List<String> right = splitSpecies(sides[1]);
    if (left.isEmpty || right.isEmpty) return const BalanceResult(error: 'Ruas kiri dan kanan tidak boleh kosong');
    final List<String> species = [...left, ...right];
    final List<Map<String, int>> parsed = <Map<String, int>>[];
    try {
      for (final String sp in species) {
        parsed.add(ChemistryData.parseFormula(sp));
      }
    } on FormatException catch (ex) {
      return BalanceResult(error: ex.message);
    }
    final Set<String> keys = <String>{};
    for (final Map<String, int> p in parsed) {
      keys.addAll(p.keys);
    }
    final List<String> elems = keys.toList()..sort();
    final List<List<Fraction>> mtx = <List<Fraction>>[];
    for (final String el in elems) {
      mtx.add(List<Fraction>.generate(species.length, (j) {
        final int c = parsed[j][el] ?? 0;
        return Fraction.fromInt(j < left.length ? c : -c);
      }));
    }
    final List<List<Fraction>> basis = RationalLinearAlgebra.nullSpace(mtx);
    if (basis.isEmpty) return const BalanceResult(error: 'Reaksi tidak dapat disetarakan (periksa rumus zat)');
    final List<String> notes = <String>[];
    List<int>? coeffs;
    if (basis.length == 1) {
      coeffs = RationalLinearAlgebra.toSmallestIntegers(basis.first);
    } else {
      notes.add('Ada lebih dari satu cara menyetarakan; ditampilkan salah satu kombinasi.');
      List<Fraction> sum = List<Fraction>.filled(species.length, Fraction.zero);
      for (final List<Fraction> v in basis) {
        sum = List<Fraction>.generate(species.length, (i) => sum[i] + v[i]);
      }
      coeffs = RationalLinearAlgebra.toSmallestIntegers(sum);
    }
    if (coeffs == null) return const BalanceResult(error: 'Tidak ditemukan koefisien bulat positif — mungkin ada zat yang salah sisi');
    final List<int> co = coeffs;
    String fmt(int i) => '${co[i] == 1 ? '' : co[i]}${ChemistryData.prettyFormula(species[i])}';
    final String l = List<String>.generate(left.length, fmt).join(' + ');
    final String r = List<String>.generate(right.length, (k) => fmt(left.length + k)).join(' + ');
    // verifikasi jumlah atom
    for (final String el in elems) {
      int sumL = 0, sumR = 0;
      for (int j = 0; j < species.length; j++) {
        final int c = (parsed[j][el] ?? 0) * co[j];
        if (j < left.length) {
          sumL += c;
        } else {
          sumR += c;
        }
      }
      notes.add(el == '+' ? 'Muatan: $sumL = $sumR' : '$el: $sumL = $sumR');
    }
    return BalanceResult(reactants: left, products: right, coefficients: co, balanced: '$l → $r', notes: notes);
  }
}

// ----------------------------------------------------------------------------
// FISIKA
// ----------------------------------------------------------------------------
class PhysicsConstant {
  final String symbol;
  final String name;
  final double value;
  final String unit;
  const PhysicsConstant(this.symbol, this.name, this.value, this.unit);
}

class PhysicsFormula {
  final String id;
  final String category;
  final String title;
  final String equation; // dalam sintaks MathEngine, variabel multi-huruf didaftarkan di [variables]
  final Map<String, String> variables; // nama -> "keterangan (satuan)"
  final bool degrees;
  const PhysicsFormula(this.id, this.category, this.title, this.equation, this.variables, {this.degrees = false});
}

class PhysicsSolveResult {
  final String variable;
  final List<double> values;
  final String? error;
  final String substitution;
  const PhysicsSolveResult(this.variable, this.values, {this.error, this.substitution = ''});
}

class PhysicsData {
  static const List<PhysicsConstant> constants = [
    PhysicsConstant('g', 'Percepatan gravitasi bumi (standar)', 9.80665, 'm/s²'),
    PhysicsConstant('c', 'Kecepatan cahaya dalam vakum', 299792458, 'm/s'),
    PhysicsConstant('G', 'Konstanta gravitasi umum', 6.6743e-11, 'N·m²/kg²'),
    PhysicsConstant('k', 'Konstanta Coulomb', 8.9875517923e9, 'N·m²/C²'),
    PhysicsConstant('e', 'Muatan elementer', 1.602176634e-19, 'C'),
    PhysicsConstant('mₑ', 'Massa elektron', 9.1093837e-31, 'kg'),
    PhysicsConstant('mₚ', 'Massa proton', 1.67262192e-27, 'kg'),
    PhysicsConstant('h', 'Konstanta Planck', 6.62607015e-34, 'J·s'),
    PhysicsConstant('N_A', 'Bilangan Avogadro', 6.02214076e23, '/mol'),
    PhysicsConstant('R', 'Konstanta gas umum', 8.314462618, 'J/(mol·K)'),
    PhysicsConstant('k_B', 'Konstanta Boltzmann', 1.380649e-23, 'J/K'),
    PhysicsConstant('σ', 'Konstanta Stefan–Boltzmann', 5.670374419e-8, 'W/(m²·K⁴)'),
    PhysicsConstant('ε₀', 'Permitivitas vakum', 8.8541878128e-12, 'F/m'),
    PhysicsConstant('μ₀', 'Permeabilitas vakum', 1.25663706212e-6, 'N/A²'),
  ];

  static const List<PhysicsFormula> formulas = [
    PhysicsFormula('glb', 'Kinematika', 'Gerak lurus beraturan', 's = v*t', {'s': 'jarak (m)', 'v': 'kecepatan (m/s)', 't': 'waktu (s)'}),
    PhysicsFormula('glbb_v', 'Kinematika', 'GLBB: kecepatan akhir', 'vt = v0 + a*t', {'vt': 'kecepatan akhir (m/s)', 'v0': 'kecepatan awal (m/s)', 'a': 'percepatan (m/s²)', 't': 'waktu (s)'}),
    PhysicsFormula('glbb_s', 'Kinematika', 'GLBB: perpindahan', 's = v0*t + 0.5*a*t^2', {'s': 'perpindahan (m)', 'v0': 'kecepatan awal (m/s)', 'a': 'percepatan (m/s²)', 't': 'waktu (s)'}),
    PhysicsFormula('glbb_v2', 'Kinematika', 'GLBB tanpa waktu', 'vt^2 = v0^2 + 2*a*s', {'vt': 'kecepatan akhir (m/s)', 'v0': 'kecepatan awal (m/s)', 'a': 'percepatan (m/s²)', 's': 'perpindahan (m)'}),
    PhysicsFormula('jatuh', 'Kinematika', 'Gerak jatuh bebas', 'h = 0.5*g*t^2', {'h': 'ketinggian (m)', 'g': 'gravitasi (m/s²)', 't': 'waktu jatuh (s)'}),
    PhysicsFormula('parabola_r', 'Kinematika', 'Gerak parabola: jarak terjauh', 'R = v0^2*sin(2*theta)/g', {'R': 'jarak mendatar (m)', 'v0': 'kecepatan awal (m/s)', 'theta': 'sudut elevasi (°)', 'g': 'gravitasi (m/s²)'}, degrees: true),
    PhysicsFormula('parabola_h', 'Kinematika', 'Gerak parabola: tinggi maksimum', 'H = v0^2*sin(theta)^2/(2*g)', {'H': 'tinggi maksimum (m)', 'v0': 'kecepatan awal (m/s)', 'theta': 'sudut elevasi (°)', 'g': 'gravitasi (m/s²)'}, degrees: true),
    PhysicsFormula('newton2', 'Dinamika', 'Hukum II Newton', 'F = m*a', {'F': 'gaya (N)', 'm': 'massa (kg)', 'a': 'percepatan (m/s²)'}),
    PhysicsFormula('berat', 'Dinamika', 'Gaya berat', 'W = m*g', {'W': 'berat (N)', 'm': 'massa (kg)', 'g': 'gravitasi (m/s²)'}),
    PhysicsFormula('gesek', 'Dinamika', 'Gaya gesek', 'f = mu*N', {'f': 'gaya gesek (N)', 'mu': 'koefisien gesek', 'N': 'gaya normal (N)'}),
    PhysicsFormula('sentripetal', 'Dinamika', 'Gaya sentripetal', 'F = m*v^2/r', {'F': 'gaya sentripetal (N)', 'm': 'massa (kg)', 'v': 'kecepatan (m/s)', 'r': 'jari-jari (m)'}),
    PhysicsFormula('gravitasi', 'Dinamika', 'Gaya gravitasi Newton', 'F = G*m1*m2/r^2', {'F': 'gaya (N)', 'G': 'konstanta gravitasi', 'm1': 'massa 1 (kg)', 'm2': 'massa 2 (kg)', 'r': 'jarak (m)'}),
    PhysicsFormula('usaha', 'Energi', 'Usaha', 'W = F*s*cos(theta)', {'W': 'usaha (J)', 'F': 'gaya (N)', 's': 'perpindahan (m)', 'theta': 'sudut gaya (°)'}, degrees: true),
    PhysicsFormula('ek', 'Energi', 'Energi kinetik', 'Ek = 0.5*m*v^2', {'Ek': 'energi kinetik (J)', 'm': 'massa (kg)', 'v': 'kecepatan (m/s)'}),
    PhysicsFormula('ep', 'Energi', 'Energi potensial gravitasi', 'Ep = m*g*h', {'Ep': 'energi potensial (J)', 'm': 'massa (kg)', 'g': 'gravitasi (m/s²)', 'h': 'ketinggian (m)'}),
    PhysicsFormula('daya', 'Energi', 'Daya', 'P = W/t', {'P': 'daya (W)', 'W': 'usaha (J)', 't': 'waktu (s)'}),
    PhysicsFormula('momentum', 'Momentum', 'Momentum', 'p = m*v', {'p': 'momentum (kg·m/s)', 'm': 'massa (kg)', 'v': 'kecepatan (m/s)'}),
    PhysicsFormula('impuls', 'Momentum', 'Impuls', 'I = F*t', {'I': 'impuls (N·s)', 'F': 'gaya (N)', 't': 'selang waktu (s)'}),
    PhysicsFormula('tekanan', 'Fluida', 'Tekanan', 'P = F/A', {'P': 'tekanan (Pa)', 'F': 'gaya (N)', 'A': 'luas (m²)'}),
    PhysicsFormula('hidrostatis', 'Fluida', 'Tekanan hidrostatis', 'P = rho*g*h', {'P': 'tekanan (Pa)', 'rho': 'massa jenis (kg/m³)', 'g': 'gravitasi (m/s²)', 'h': 'kedalaman (m)'}),
    PhysicsFormula('archimedes', 'Fluida', 'Gaya angkat Archimedes', 'Fa = rho*g*V', {'Fa': 'gaya angkat (N)', 'rho': 'massa jenis fluida (kg/m³)', 'g': 'gravitasi (m/s²)', 'V': 'volume tercelup (m³)'}),
    PhysicsFormula('kalor', 'Suhu & Kalor', 'Kalor', 'Q = m*c*dT', {'Q': 'kalor (J)', 'm': 'massa (kg)', 'c': 'kalor jenis (J/kg·K)', 'dT': 'perubahan suhu (K)'}),
    PhysicsFormula('gas_ideal', 'Suhu & Kalor', 'Gas ideal', 'P*V = n*R*T', {'P': 'tekanan (Pa)', 'V': 'volume (m³)', 'n': 'jumlah mol', 'R': 'konstanta gas', 'T': 'suhu (K)'}),
    PhysicsFormula('gelombang', 'Gelombang', 'Cepat rambat gelombang', 'v = lambda*f', {'v': 'cepat rambat (m/s)', 'lambda': 'panjang gelombang (m)', 'f': 'frekuensi (Hz)'}),
    PhysicsFormula('periode', 'Gelombang', 'Periode & frekuensi', 'T = 1/f', {'T': 'periode (s)', 'f': 'frekuensi (Hz)'}),
    PhysicsFormula('bandul', 'Gelombang', 'Periode bandul sederhana', 'T = 2*pi*sqrt(L/g)', {'T': 'periode (s)', 'L': 'panjang tali (m)', 'g': 'gravitasi (m/s²)'}),
    PhysicsFormula('pegas', 'Gelombang', 'Hukum Hooke', 'F = k*x', {'F': 'gaya (N)', 'k': 'konstanta pegas (N/m)', 'x': 'pertambahan panjang (m)'}),
    PhysicsFormula('cermin', 'Optika', 'Cermin/lensa tipis', '1/f = 1/so + 1/si', {'f': 'jarak fokus (cm)', 'so': 'jarak benda (cm)', 'si': 'jarak bayangan (cm)'}),
    PhysicsFormula('snellius', 'Optika', 'Hukum Snellius', 'n1*sin(theta1) = n2*sin(theta2)', {'n1': 'indeks bias 1', 'theta1': 'sudut datang (°)', 'n2': 'indeks bias 2', 'theta2': 'sudut bias (°)'}, degrees: true),
    PhysicsFormula('ohm', 'Listrik', 'Hukum Ohm', 'V = I*R', {'V': 'tegangan (V)', 'I': 'kuat arus (A)', 'R': 'hambatan (Ω)'}),
    PhysicsFormula('daya_listrik', 'Listrik', 'Daya listrik', 'P = V*I', {'P': 'daya (W)', 'V': 'tegangan (V)', 'I': 'kuat arus (A)'}),
    PhysicsFormula('coulomb', 'Listrik', 'Hukum Coulomb', 'F = k*q1*q2/r^2', {'F': 'gaya (N)', 'k': 'konstanta Coulomb', 'q1': 'muatan 1 (C)', 'q2': 'muatan 2 (C)', 'r': 'jarak (m)'}),
    PhysicsFormula('energi_foton', 'Fisika Modern', 'Energi foton', 'E = h*f', {'E': 'energi (J)', 'h': 'konstanta Planck', 'f': 'frekuensi (Hz)'}),
    PhysicsFormula('einstein', 'Fisika Modern', 'Kesetaraan massa-energi', 'E = m*c^2', {'E': 'energi (J)', 'm': 'massa (kg)', 'c': 'kecepatan cahaya (m/s)'}),
  ];

  static const Map<String, double> defaultValues = {'g': 9.8, 'G': 6.6743e-11, 'c': 299792458, 'h': 6.62607015e-34, 'R': 8.314};

  /// Selesaikan rumus untuk [unknown] dengan nilai variabel lain [known].
  static PhysicsSolveResult solve(PhysicsFormula f, String unknown, Map<String, double> known) {
    final Set<String> vars = f.variables.keys.toSet();
    MNode node;
    try {
      node = MathParser(f.equation, variables: vars).parse();
    } catch (ex) {
      return PhysicsSolveResult(unknown, const [], error: 'Rumus tidak valid: $ex');
    }
    if (node is! MCmp) return PhysicsSolveResult(unknown, const [], error: 'Rumus harus berbentuk persamaan');
    final MNode F = MB.sub(node.l, node.r);
    final MathEnv env = MathEnv(degreeMode: f.degrees);
    for (final String v in vars) {
      if (v == unknown) continue;
      final double? val = known[v];
      if (val == null) return PhysicsSolveResult(unknown, const [], error: 'Nilai "$v" belum diisi');
      env.set(v, val);
    }
    final MathExpr fe = MathExpr.fromNode(F);
    final double Function(double) fn = fe.asFunctionOf(unknown, env);
    final List<double> roots = <double>[];

    // polinom -> eksak
    final Polynomial? poly = Polynomial.fromNode(F, unknown, env);
    if (poly != null && poly.degree == 1) {
      roots.add(-poly.coef(0) / poly.coef(1));
    } else if (poly != null && poly.degree == 2) {
      final double a = poly.coef(2), b = poly.coef(1), c = poly.coef(0);
      final double D = b * b - 4 * a * c;
      if (D >= 0) {
        roots.add((-b + m.sqrt(D)) / (2 * a));
        if (D > 0) roots.add((-b - m.sqrt(D)) / (2 * a));
      }
    } else {
      // pemindaian logaritmik dari 1e-12 s.d. 1e12 (positif & negatif)
      final List<double> grid = <double>[0];
      for (int e = -12; e <= 12; e++) {
        for (final double k in const [1.0, 1.5, 2.2, 3.3, 4.7, 6.8]) {
          grid.add(k * m.pow(10, e).toDouble());
        }
      }
      grid.sort();
      final List<double> full = <double>[...grid.reversed.map((v) => -v), ...grid];
      for (int i = 0; i + 1 < full.length; i++) {
        final double a = full[i], b = full[i + 1];
        final double fa = fn(a), fb = fn(b);
        if (!fa.isFinite || !fb.isFinite) continue;
        if (fa == 0) {
          roots.add(a);
        } else if ((fa < 0) != (fb < 0)) {
          final double r = MathNumeric.brent(fn, a, b);
          final double fr = fn(r);
          if (fr.isFinite && fr.abs() <= 1e-6 * (fa.abs() + fb.abs())) roots.add(r);
        }
      }
    }
    // utamakan akar positif untuk besaran fisis
    roots.sort((x, y) => (x < 0 ? 1 : 0).compareTo(y < 0 ? 1 : 0));
    final List<double> uniq = <double>[];
    for (final double r in roots) {
      if (!uniq.any((u) => (u - r).abs() <= 1e-9 * m.max(1.0, r.abs()))) uniq.add(r);
    }
    final String subst = f.equation.replaceAllMapped(RegExp(r'[A-Za-z][A-Za-z0-9]*'), (mm) {
      final String name = mm.group(0)!;
      if (name == unknown || !vars.contains(name)) return name;
      return MathFormat.num(known[name]!, digits: 4);
    });
    return PhysicsSolveResult(unknown, uniq, substitution: subst, error: uniq.isEmpty ? 'Tidak ada penyelesaian real' : null);
  }

  /// Resultan beberapa vektor (besar, sudut derajat dari sumbu-x positif).
  static List<double> resultant(List<List<double>> vectors) {
    double rx = 0, ry = 0;
    for (final List<double> v in vectors) {
      rx += v[0] * m.cos(v[1] * m.pi / 180);
      ry += v[0] * m.sin(v[1] * m.pi / 180);
    }
    final double mag = m.sqrt(rx * rx + ry * ry);
    double ang = m.atan2(ry, rx) * 180 / m.pi;
    if (ang < 0) ang += 360;
    return [mag, ang, rx, ry];
  }
}

// ----------------------------------------------------------------------------
// TEMPLAT PEMBELAJARAN (Biologi, Geografi, Sejarah, Bahasa)
// ----------------------------------------------------------------------------
class LessonTemplate {
  final String id;
  final String subject; // 'Biologi', 'Geografi', 'Sejarah', 'Bahasa Inggris', 'Bahasa Indonesia', 'Fisika', 'Kimia'
  final String title;
  final String layout; // 'cycle', 'flow', 'timeline', 'card'
  final List<String> steps; // "Judul: keterangan"
  const LessonTemplate(this.id, this.subject, this.title, this.layout, this.steps);
}

class LessonTemplates {
  static const List<LessonTemplate> all = [
    // Biologi
    LessonTemplate('bio_mitosis', 'Biologi', 'Tahapan Mitosis', 'flow', ['Interfase: DNA bereplikasi', 'Profase: kromosom memadat, membran inti hilang', 'Metafase: kromosom berjajar di bidang ekuator', 'Anafase: kromatid saudara tertarik ke kutub', 'Telofase: membran inti terbentuk kembali', 'Sitokinesis: sitoplasma terbagi, 2 sel anak']),
    LessonTemplate('bio_metamorfosis', 'Biologi', 'Metamorfosis Sempurna Kupu-kupu', 'cycle', ['Telur', 'Larva (ulat)', 'Pupa (kepompong)', 'Imago (kupu-kupu dewasa)']),
    LessonTemplate('bio_nitrogen', 'Biologi', 'Siklus Nitrogen', 'cycle', ['Fiksasi: N₂ → NH₃ oleh bakteri', 'Nitrifikasi: NH₄⁺ → NO₂⁻ → NO₃⁻', 'Asimilasi: tumbuhan menyerap nitrat', 'Amonifikasi: pengurai menghasilkan NH₃', 'Denitrifikasi: NO₃⁻ → N₂ kembali ke udara']),
    LessonTemplate('bio_karbon', 'Biologi', 'Siklus Karbon', 'cycle', ['CO₂ di atmosfer', 'Fotosintesis tumbuhan', 'Konsumen memakan produsen', 'Respirasi & dekomposisi', 'Pembakaran bahan bakar fosil']),
    LessonTemplate('bio_pencernaan', 'Biologi', 'Jalur Sistem Pencernaan', 'flow', ['Mulut: pencernaan mekanik & amilase', 'Kerongkongan: gerak peristaltik', 'Lambung: HCl & pepsin', 'Usus halus: penyerapan sari makanan', 'Usus besar: penyerapan air', 'Anus: pengeluaran feses']),
    // Geografi
    LessonTemplate('geo_siklus_air', 'Geografi', 'Siklus Hidrologi', 'cycle', ['Evaporasi & transpirasi', 'Kondensasi: awan terbentuk', 'Adveksi: awan terbawa angin', 'Presipitasi: hujan/salju', 'Infiltrasi & limpasan permukaan']),
    LessonTemplate('geo_lapisan_atmosfer', 'Geografi', 'Lapisan Atmosfer', 'flow', ['Troposfer (0–±12 km): cuaca terjadi', 'Stratosfer (±12–50 km): lapisan ozon', 'Mesosfer (±50–85 km): meteor terbakar', 'Termosfer (±85–600 km): aurora', 'Eksosfer: batas luar atmosfer']),
    LessonTemplate('geo_batuan', 'Geografi', 'Siklus Batuan', 'cycle', ['Magma', 'Batuan beku', 'Pelapukan & sedimentasi', 'Batuan sedimen', 'Tekanan & suhu tinggi', 'Batuan metamorf']),
    // Sejarah
    LessonTemplate('sej_kebangsaan', 'Sejarah', 'Pergerakan Nasional hingga Proklamasi', 'timeline', ['20 Mei 1908: Berdirinya Budi Utomo', '1912: Sarekat Islam & Indische Partij', '28 Oktober 1928: Sumpah Pemuda', '1942: Pendudukan Jepang', '17 Agustus 1945: Proklamasi Kemerdekaan', '27 Desember 1949: Pengakuan kedaulatan (KMB)']),
    LessonTemplate('sej_kaa_reformasi', 'Sejarah', 'Indonesia Pasca-Kemerdekaan', 'timeline', ['1955: Pemilu pertama & Konferensi Asia Afrika', '5 Juli 1959: Dekret Presiden', '1966: Awal Orde Baru', 'Mei 1998: Reformasi', '2004: Pemilihan presiden langsung pertama']),
    // Bahasa Inggris (Kurikulum Merdeka SMA)
    LessonTemplate('en_recount', 'Bahasa Inggris', 'Recount Text', 'flow', ['Orientation: who, when, where', 'Event 1', 'Event 2', 'Event 3', 'Re-orientation: closing / personal comment']),
    LessonTemplate('en_narrative', 'Bahasa Inggris', 'Narrative Text', 'flow', ['Orientation: characters & setting', 'Complication: the problem arises', 'Resolution: the problem is solved', 'Coda: moral value (optional)']),
    LessonTemplate('en_descriptive', 'Bahasa Inggris', 'Descriptive Text', 'flow', ['Identification: what/who is described', 'Description: physical appearance', 'Description: qualities / characteristics', 'Description: other details']),
    LessonTemplate('en_procedure', 'Bahasa Inggris', 'Procedure Text', 'flow', ['Goal: what we will make/do', 'Materials & tools', 'Step 1 (imperative verb)', 'Step 2', 'Step 3', 'Closing / result']),
    LessonTemplate('en_report', 'Bahasa Inggris', 'Report Text', 'flow', ['General classification', 'Description: parts / features', 'Description: behaviour / uses', 'Conclusion (optional)']),
    LessonTemplate('en_analytical', 'Bahasa Inggris', 'Analytical Exposition', 'flow', ['Thesis: writer\'s position', 'Argument 1 + elaboration', 'Argument 2 + elaboration', 'Reiteration: restate the thesis']),
    LessonTemplate('en_hortatory', 'Bahasa Inggris', 'Hortatory Exposition', 'flow', ['Thesis', 'Argument 1', 'Argument 2', 'Recommendation: what should be done']),
    LessonTemplate('en_news', 'Bahasa Inggris', 'News Item', 'flow', ['Main event (newsworthy event)', 'Elaboration / background events', 'Source: comments from witnesses or experts']),
    LessonTemplate('en_explanation', 'Bahasa Inggris', 'Explanation Text', 'flow', ['General statement', 'Sequence of explanation 1', 'Sequence of explanation 2', 'Closing / interpretation']),
    LessonTemplate('en_discussion', 'Bahasa Inggris', 'Discussion Text', 'flow', ['Issue', 'Arguments for (pros)', 'Arguments against (cons)', 'Conclusion / recommendation']),
    // Bahasa Indonesia
    LessonTemplate('id_eksposisi', 'Bahasa Indonesia', 'Teks Eksposisi', 'flow', ['Tesis: pendapat penulis', 'Argumentasi 1 + fakta', 'Argumentasi 2 + fakta', 'Penegasan ulang']),
    LessonTemplate('id_lho', 'Bahasa Indonesia', 'Laporan Hasil Observasi', 'flow', ['Pernyataan umum (klasifikasi)', 'Deskripsi bagian', 'Deskripsi manfaat', 'Simpulan']),
    LessonTemplate('id_negosiasi', 'Bahasa Indonesia', 'Teks Negosiasi', 'flow', ['Orientasi', 'Pengajuan', 'Penawaran', 'Persetujuan', 'Penutup']),
    LessonTemplate('id_cerpen', 'Bahasa Indonesia', 'Struktur Cerpen', 'flow', ['Abstrak', 'Orientasi', 'Komplikasi', 'Evaluasi', 'Resolusi', 'Koda']),
    // Kimia & Fisika
    LessonTemplate('kim_stoikiometri', 'Kimia', 'Alur Stoikiometri', 'flow', ['Massa zat A (gram)', '÷ Mr A → mol A', '× perbandingan koefisien → mol B', '× Mr B → massa zat B (gram)']),
    LessonTemplate('fis_metode_ilmiah', 'Fisika', 'Metode Ilmiah', 'cycle', ['Mengamati & merumuskan masalah', 'Menyusun hipotesis', 'Merancang & melakukan eksperimen', 'Menganalisis data', 'Menarik kesimpulan', 'Mengomunikasikan hasil']),
  ];

  static List<String> get subjects => all.map((t) => t.subject).toSet().toList();
}
