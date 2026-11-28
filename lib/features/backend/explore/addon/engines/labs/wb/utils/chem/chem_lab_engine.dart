// ============================================================================
// CHEM LAB ENGINE — "otak" Lab Kimia Virtual
// ----------------------------------------------------------------------------
// Memprediksi hasil pencampuran dua zat (atau satu zat + kondisi) secara
// kimiawi, lalu menjelaskan DENGAN JELAS apa yang terbentuk — atau mengapa
// TIDAK terjadi reaksi (mis. Air + Hidrogen).
//
// Pengetahuan yang dipakai (setara materi Kimia SMA):
//  • Deret keaktifan logam (deret Volta) → logam + air / asam / larutan garam
//  • Aturan kelarutan → reaksi pengendapan (+ warna endapan, persamaan ion bersih)
//  • Pembentukan air / gas / elektrolit lemah → netralisasi, asam + karbonat, dst.
//  • Energi aktivasi & kondisi: panas, percikan api, cahaya, katalis, listrik
//  • Pembakaran, sintesis, penguraian termal, elektrolisis, fotosintesis
//  • Uji bahan makanan (Lugol, Benedict, Biuret) & indikator PP
// Persamaan disetarakan otomatis dengan ChemicalBalancer (subject_data.dart).
// Pure Dart: bisa diuji dengan `flutter test`.
// ============================================================================

import 'dart:math' as math;

import '../math/subject_data.dart';

enum LabCondition { panas, percikan, cahaya, katalis, listrik }

extension LabConditionInfo on LabCondition {
  static const Map<LabCondition, String> _labels = {
    LabCondition.panas: 'Dipanaskan',
    LabCondition.percikan: 'Percikan api',
    LabCondition.cahaya: 'Cahaya / UV',
    LabCondition.katalis: 'Katalis',
    LabCondition.listrik: 'Arus listrik',
  };
  String get label => _labels[this] ?? name;
}

// ----------------------------------------------------------------------------
// ION
// ----------------------------------------------------------------------------
class ChemIon {
  final String key;
  final String formula; // bagian rumus, mis. 'NH4', 'SO4', 'Fe'
  final int charge;
  final String name;
  final bool poly;
  final int? aqColor; // warna larutan (ARGB) bila berwarna
  const ChemIon(this.key, this.formula, this.charge, this.name, {this.poly = false, this.aqColor});
}

class ChemIons {
  static const Map<String, ChemIon> cations = {
    'H': ChemIon('H', 'H', 1, 'hidrogen'),
    'Li': ChemIon('Li', 'Li', 1, 'litium'),
    'Na': ChemIon('Na', 'Na', 1, 'natrium'),
    'K': ChemIon('K', 'K', 1, 'kalium'),
    'NH4': ChemIon('NH4', 'NH4', 1, 'amonium', poly: true),
    'Ag': ChemIon('Ag', 'Ag', 1, 'perak'),
    'Mg': ChemIon('Mg', 'Mg', 2, 'magnesium'),
    'Ca': ChemIon('Ca', 'Ca', 2, 'kalsium'),
    'Ba': ChemIon('Ba', 'Ba', 2, 'barium'),
    'Zn': ChemIon('Zn', 'Zn', 2, 'seng'),
    'Fe2': ChemIon('Fe2', 'Fe', 2, 'besi(II)', aqColor: 0xFF9BD5A0),
    'Fe3': ChemIon('Fe3', 'Fe', 3, 'besi(III)', aqColor: 0xFFD6A13A),
    'Cu': ChemIon('Cu', 'Cu', 2, 'tembaga(II)', aqColor: 0xFF3B8FE0),
    'Pb': ChemIon('Pb', 'Pb', 2, 'timbal(II)'),
    'Al': ChemIon('Al', 'Al', 3, 'aluminium'),
  };

  static const Map<String, ChemIon> anions = {
    'OH': ChemIon('OH', 'OH', -1, 'hidroksida', poly: true),
    'Cl': ChemIon('Cl', 'Cl', -1, 'klorida'),
    'Br': ChemIon('Br', 'Br', -1, 'bromida'),
    'I': ChemIon('I', 'I', -1, 'iodida'),
    'NO3': ChemIon('NO3', 'NO3', -1, 'nitrat', poly: true),
    'SO4': ChemIon('SO4', 'SO4', -2, 'sulfat', poly: true),
    'SO3': ChemIon('SO3', 'SO3', -2, 'sulfit', poly: true),
    'CO3': ChemIon('CO3', 'CO3', -2, 'karbonat', poly: true),
    'HCO3': ChemIon('HCO3', 'HCO3', -1, 'hidrogen karbonat', poly: true),
    'PO4': ChemIon('PO4', 'PO4', -3, 'fosfat', poly: true),
    'CH3COO': ChemIon('CH3COO', 'CH3COO', -1, 'asetat', poly: true),
    'S': ChemIon('S', 'S', -2, 'sulfida'),
    'O': ChemIon('O', 'O', -2, 'oksida'),
  };

  static const Map<String, String> acidNames = {
    'Cl': 'asam klorida',
    'Br': 'asam bromida',
    'I': 'asam iodida',
    'NO3': 'asam nitrat',
    'SO4': 'asam sulfat',
    'SO3': 'asam sulfit',
    'CO3': 'asam karbonat',
    'PO4': 'asam fosfat',
    'CH3COO': 'asam asetat',
    'S': 'hidrogen sulfida',
  };

  static int _gcd(int a, int b) => b == 0 ? a.abs() : _gcd(b, a % b);

  /// Rumus senyawa ion netral, mis. Ca + NO3 -> Ca(NO3)2 ; Al + SO4 -> Al2(SO4)3
  static String compose(ChemIon c, ChemIon a) {
    if (c.key == 'H') {
      if (a.key == 'OH' || a.key == 'O') return 'H2O';
      if (a.key == 'CH3COO') return 'CH3COOH';
    }
    final int g = _gcd(c.charge, a.charge.abs());
    final int nc = a.charge.abs() ~/ g;
    final int na = c.charge ~/ g;
    String part(ChemIon ion, int n) {
      if (n == 1) return ion.formula;
      return ion.poly ? '(${ion.formula})$n' : '${ion.formula}$n';
    }

    if (a.key == 'CH3COO' && c.key != 'H') {
      // penulisan lazim: NaCH3COO, Ca(CH3COO)2
      return '${part(c, nc)}${part(a, na)}';
    }
    return '${part(c, nc)}${part(a, na)}';
  }

  static String nameOf(ChemIon c, ChemIon a) {
    if (c.key == 'H') return acidNames[a.key] ?? 'asam ${a.name}';
    return '${c.name} ${a.name}';
  }

  /// Aturan kelarutan sederhana (air, 25 °C) — true bila mudah larut.
  static bool soluble(String cat, String an) {
    const Set<String> always = {'Li', 'Na', 'K', 'NH4', 'H'};
    if (always.contains(cat)) return true;
    if (an == 'NO3' || an == 'CH3COO') return true;
    if (an == 'Cl' || an == 'Br' || an == 'I') return !(cat == 'Ag' || cat == 'Pb');
    if (an == 'SO4') return !(cat == 'Ba' || cat == 'Pb' || cat == 'Ca' || cat == 'Ag');
    if (an == 'OH') return cat == 'Ba';
    if (an == 'O') return false;
    return false; // CO3, PO4, S, SO3, HCO3 (kecuali golongan IA & NH4)
  }

  /// Warna endapan khas.
  static int precipitateColor(String cat, String an) {
    const Map<String, int> m = {
      'Ag|Cl': 0xFFF8FAFC,
      'Ag|Br': 0xFFFEF3C7,
      'Ag|I': 0xFFFDE68A,
      'Pb|I': 0xFFFACC15,
      'Pb|Cl': 0xFFF8FAFC,
      'Ba|SO4': 0xFFF8FAFC,
      'Ca|SO4': 0xFFF1F5F9,
      'Pb|SO4': 0xFFF8FAFC,
      'Ca|CO3': 0xFFF8FAFC,
      'Ba|CO3': 0xFFF8FAFC,
      'Cu|OH': 0xFF60A5FA,
      'Fe3|OH': 0xFFB45309,
      'Fe2|OH': 0xFF6B8E5A,
      'Mg|OH': 0xFFF8FAFC,
      'Zn|OH': 0xFFF8FAFC,
      'Al|OH': 0xFFF1F5F9,
      'Cu|S': 0xFF111827,
      'Pb|S': 0xFF111827,
      'Zn|S': 0xFFF8FAFC,
      'Cu|CO3': 0xFF34D399,
      'Ag|CO3': 0xFFFEF9C3,
    };
    return m['$cat|$an'] ?? 0xFFE2E8F0;
  }
}

// ----------------------------------------------------------------------------
// ZAT DI RAK LAB
// ----------------------------------------------------------------------------
class LabSpecies {
  final String id;
  final String formula;
  final String name;
  final String group; // kategori rak
  final String state; // s l g aq
  final String kind; // metal nonmetal noble water acid base salt metalOxide nonmetalOxide peroxide organic catalyst test food indicator
  final String? cation;
  final String? anion;
  final int color; // tampilan zat
  final String look;
  final String hazard;
  final double ph; // NaN bila bukan larutan
  final bool strong;
  const LabSpecies(this.id, this.formula, this.name, this.group, this.state, this.kind, {this.cation, this.anion, this.color = 0x00FFFFFF, this.look = '', this.hazard = 'aman', this.ph = double.nan, this.strong = false});

  String get pretty => kind == 'food' || kind == 'indicator' || id == 'Benedict' || id == 'Biuret' ? formula : ChemistryData.prettyFormula(formula);
  bool get isSolution => state == 'aq' || state == 'l';
}

class LabShelf {
  static const List<LabSpecies> all = [
    // Logam
    LabSpecies('Na', 'Na', 'Natrium (logam)', 'Logam', 's', 'metal', cation: 'Na', color: 0xFFD1D5DB, look: 'padatan lunak keperakan, disimpan dalam minyak', hazard: 'sangat reaktif'),
    LabSpecies('K', 'K', 'Kalium (logam)', 'Logam', 's', 'metal', cation: 'K', color: 0xFFD1D5DB, look: 'padatan lunak keperakan', hazard: 'sangat reaktif'),
    LabSpecies('Ca', 'Ca', 'Kalsium (logam)', 'Logam', 's', 'metal', cation: 'Ca', color: 0xFFE5E7EB, look: 'butiran putih keperakan', hazard: 'reaktif'),
    LabSpecies('Mg', 'Mg', 'Pita magnesium', 'Logam', 's', 'metal', cation: 'Mg', color: 0xFFE5E7EB, look: 'pita logam putih mengilap'),
    LabSpecies('Al', 'Al', 'Aluminium (foil)', 'Logam', 's', 'metal', cation: 'Al', color: 0xFFCBD5E1, look: 'lembaran logam abu-abu'),
    LabSpecies('Zn', 'Zn', 'Butiran seng', 'Logam', 's', 'metal', cation: 'Zn', color: 0xFF94A3B8, look: 'butiran logam abu-abu'),
    LabSpecies('Fe', 'Fe', 'Serbuk besi / paku', 'Logam', 's', 'metal', cation: 'Fe2', color: 0xFF6B7280, look: 'logam abu-abu gelap'),
    LabSpecies('Cu', 'Cu', 'Kawat tembaga', 'Logam', 's', 'metal', cation: 'Cu', color: 0xFFC2703D, look: 'logam merah kecokelatan'),
    LabSpecies('Ag', 'Ag', 'Perak', 'Logam', 's', 'metal', cation: 'Ag', color: 0xFFE2E8F0, look: 'logam putih mengilap'),
    LabSpecies('Au', 'Au', 'Emas', 'Logam', 's', 'metal', color: 0xFFFACC15, look: 'logam kuning mengilap'),
    // Nonlogam & gas
    LabSpecies('H2', 'H2', 'Gas hidrogen', 'Gas & Nonlogam', 'g', 'nonmetal', color: 0x00FFFFFF, look: 'gas tak berwarna, sangat ringan', hazard: 'mudah terbakar'),
    LabSpecies('O2', 'O2', 'Gas oksigen', 'Gas & Nonlogam', 'g', 'nonmetal', color: 0x00FFFFFF, look: 'gas tak berwarna', hazard: 'mendukung pembakaran'),
    LabSpecies('N2', 'N2', 'Gas nitrogen', 'Gas & Nonlogam', 'g', 'nonmetal', color: 0x00FFFFFF, look: 'gas tak berwarna, sangat stabil'),
    LabSpecies('Cl2', 'Cl2', 'Gas klorin', 'Gas & Nonlogam', 'g', 'nonmetal', color: 0x80B5E61D, look: 'gas kuning kehijauan berbau tajam', hazard: 'beracun'),
    LabSpecies('Ar', 'Ar', 'Gas argon (gas mulia)', 'Gas & Nonlogam', 'g', 'noble', color: 0x00FFFFFF, look: 'gas mulia tak berwarna'),
    LabSpecies('C', 'C', 'Karbon (arang)', 'Gas & Nonlogam', 's', 'nonmetal', color: 0xFF1F2937, look: 'padatan hitam'),
    LabSpecies('S', 'S', 'Belerang', 'Gas & Nonlogam', 's', 'nonmetal', color: 0xFFFDE047, look: 'serbuk kuning'),
    // Air & oksida
    LabSpecies('H2O', 'H2O', 'Air murni', 'Air & Oksida', 'l', 'water', color: 0x26BAE6FD, look: 'cairan bening', ph: 7),
    LabSpecies('CaO', 'CaO', 'Kapur tohor', 'Air & Oksida', 's', 'metalOxide', cation: 'Ca', anion: 'O', color: 0xFFF8FAFC, look: 'bongkahan putih'),
    LabSpecies('MgO', 'MgO', 'Magnesium oksida', 'Air & Oksida', 's', 'metalOxide', cation: 'Mg', anion: 'O', color: 0xFFF8FAFC, look: 'serbuk putih'),
    LabSpecies('CuO', 'CuO', 'Tembaga(II) oksida', 'Air & Oksida', 's', 'metalOxide', cation: 'Cu', anion: 'O', color: 0xFF111827, look: 'serbuk hitam'),
    LabSpecies('Fe2O3', 'Fe2O3', 'Besi(III) oksida (karat)', 'Air & Oksida', 's', 'metalOxide', cation: 'Fe3', anion: 'O', color: 0xFF9A3412, look: 'serbuk merah kecokelatan'),
    LabSpecies('CO2', 'CO2', 'Gas karbon dioksida', 'Air & Oksida', 'g', 'nonmetalOxide', anion: 'CO3', color: 0x00FFFFFF, look: 'gas tak berwarna'),
    LabSpecies('SO2', 'SO2', 'Gas belerang dioksida', 'Air & Oksida', 'g', 'nonmetalOxide', anion: 'SO3', color: 0x00FFFFFF, look: 'gas tak berwarna berbau menyengat', hazard: 'beracun'),
    LabSpecies('H2O2', 'H2O2', 'Hidrogen peroksida 3%', 'Air & Oksida', 'aq', 'peroxide', color: 0x22E0F2FE, look: 'larutan bening', hazard: 'oksidator', ph: 6),
    LabSpecies('MnO2', 'MnO2', 'Mangan dioksida (katalis)', 'Air & Oksida', 's', 'catalyst', color: 0xFF1C1917, look: 'serbuk hitam'),
    // Asam
    LabSpecies('HCl', 'HCl', 'Asam klorida 1 M', 'Asam', 'aq', 'acid', cation: 'H', anion: 'Cl', color: 0x1FE0F2FE, look: 'larutan bening', hazard: 'korosif', ph: 0, strong: true),
    LabSpecies('H2SO4', 'H2SO4', 'Asam sulfat encer', 'Asam', 'aq', 'acid', cation: 'H', anion: 'SO4', color: 0x1FE0F2FE, look: 'larutan bening', hazard: 'korosif', ph: 0.7, strong: true),
    LabSpecies('HNO3', 'HNO3', 'Asam nitrat encer', 'Asam', 'aq', 'acid', cation: 'H', anion: 'NO3', color: 0x1FFEF9C3, look: 'larutan bening', hazard: 'korosif, oksidator', ph: 1, strong: true),
    LabSpecies('CH3COOH', 'CH3COOH', 'Asam asetat (cuka)', 'Asam', 'aq', 'acid', cation: 'H', anion: 'CH3COO', color: 0x1FFEF9C3, look: 'larutan bening berbau cuka', ph: 2.9),
    // Basa
    LabSpecies('NaOH', 'NaOH', 'Natrium hidroksida 1 M', 'Basa', 'aq', 'base', cation: 'Na', anion: 'OH', color: 0x1FE0F2FE, look: 'larutan bening licin', hazard: 'korosif', ph: 14, strong: true),
    LabSpecies('KOH', 'KOH', 'Kalium hidroksida', 'Basa', 'aq', 'base', cation: 'K', anion: 'OH', color: 0x1FE0F2FE, look: 'larutan bening licin', hazard: 'korosif', ph: 14, strong: true),
    LabSpecies('Ca(OH)2', 'Ca(OH)2', 'Air kapur', 'Basa', 'aq', 'base', cation: 'Ca', anion: 'OH', color: 0x26F1F5F9, look: 'larutan bening', ph: 12.4, strong: true),
    LabSpecies('Ba(OH)2', 'Ba(OH)2', 'Barium hidroksida', 'Basa', 'aq', 'base', cation: 'Ba', anion: 'OH', color: 0x1FE0F2FE, look: 'larutan bening', hazard: 'beracun', ph: 13.5, strong: true),
    LabSpecies('NH3', 'NH3', 'Larutan amonia', 'Basa', 'aq', 'base', color: 0x1FE0F2FE, look: 'larutan bening berbau tajam', hazard: 'iritan', ph: 11.1),
    // Garam
    LabSpecies('NaCl', 'NaCl', 'Natrium klorida (garam dapur)', 'Garam', 'aq', 'salt', cation: 'Na', anion: 'Cl', color: 0x1FE0F2FE, look: 'larutan bening', ph: 7),
    LabSpecies('KI', 'KI', 'Kalium iodida', 'Garam', 'aq', 'salt', cation: 'K', anion: 'I', color: 0x1FE0F2FE, look: 'larutan bening', ph: 7),
    LabSpecies('AgNO3', 'AgNO3', 'Perak nitrat', 'Garam', 'aq', 'salt', cation: 'Ag', anion: 'NO3', color: 0x1FE0F2FE, look: 'larutan bening', hazard: 'menodai kulit', ph: 6),
    LabSpecies('CuSO4', 'CuSO4', 'Tembaga(II) sulfat', 'Garam', 'aq', 'salt', cation: 'Cu', anion: 'SO4', color: 0xCC3B8FE0, look: 'larutan biru', hazard: 'berbahaya bila tertelan', ph: 4),
    LabSpecies('CuSO4·5H2O', 'CuSO4·5H2O', 'Kristal terusi (CuSO₄·5H₂O)', 'Garam', 's', 'salt', cation: 'Cu', anion: 'SO4', color: 0xFF2563EB, look: 'kristal biru'),
    LabSpecies('ZnSO4', 'ZnSO4', 'Seng sulfat', 'Garam', 'aq', 'salt', cation: 'Zn', anion: 'SO4', color: 0x1FE0F2FE, look: 'larutan bening', ph: 5),
    LabSpecies('FeSO4', 'FeSO4', 'Besi(II) sulfat', 'Garam', 'aq', 'salt', cation: 'Fe2', anion: 'SO4', color: 0x999BD5A0, look: 'larutan hijau pucat', ph: 4),
    LabSpecies('FeCl3', 'FeCl3', 'Besi(III) klorida', 'Garam', 'aq', 'salt', cation: 'Fe3', anion: 'Cl', color: 0xCCD6A13A, look: 'larutan kuning kecokelatan', hazard: 'korosif', ph: 2),
    LabSpecies('Pb(NO3)2', 'Pb(NO3)2', 'Timbal(II) nitrat', 'Garam', 'aq', 'salt', cation: 'Pb', anion: 'NO3', color: 0x1FE0F2FE, look: 'larutan bening', hazard: 'beracun', ph: 4),
    LabSpecies('BaCl2', 'BaCl2', 'Barium klorida', 'Garam', 'aq', 'salt', cation: 'Ba', anion: 'Cl', color: 0x1FE0F2FE, look: 'larutan bening', hazard: 'beracun', ph: 7),
    LabSpecies('Na2SO4', 'Na2SO4', 'Natrium sulfat', 'Garam', 'aq', 'salt', cation: 'Na', anion: 'SO4', color: 0x1FE0F2FE, look: 'larutan bening', ph: 7),
    LabSpecies('CaCl2', 'CaCl2', 'Kalsium klorida', 'Garam', 'aq', 'salt', cation: 'Ca', anion: 'Cl', color: 0x1FE0F2FE, look: 'larutan bening', ph: 7),
    LabSpecies('Na2CO3', 'Na2CO3', 'Natrium karbonat (soda abu)', 'Garam', 'aq', 'salt', cation: 'Na', anion: 'CO3', color: 0x1FE0F2FE, look: 'larutan bening', ph: 11.4),
    LabSpecies('NaHCO3', 'NaHCO3', 'Soda kue (NaHCO₃)', 'Garam', 's', 'salt', cation: 'Na', anion: 'HCO3', color: 0xFFF8FAFC, look: 'serbuk putih', ph: 8.3),
    LabSpecies('CaCO3', 'CaCO3', 'Batu kapur / marmer', 'Garam', 's', 'salt', cation: 'Ca', anion: 'CO3', color: 0xFFF1F5F9, look: 'kepingan putih'),
    LabSpecies('NH4Cl', 'NH4Cl', 'Amonium klorida', 'Garam', 's', 'salt', cation: 'NH4', anion: 'Cl', color: 0xFFF8FAFC, look: 'kristal putih', ph: 5),
    LabSpecies('KClO3', 'KClO3', 'Kalium klorat', 'Garam', 's', 'salt', color: 0xFFF8FAFC, look: 'kristal putih', hazard: 'oksidator kuat'),
    // Organik
    LabSpecies('CH4', 'CH4', 'Gas metana (gas alam)', 'Organik', 'g', 'organic', color: 0x00FFFFFF, look: 'gas tak berwarna', hazard: 'mudah terbakar'),
    LabSpecies('C3H8', 'C3H8', 'Propana (LPG)', 'Organik', 'g', 'organic', color: 0x00FFFFFF, look: 'gas tak berwarna', hazard: 'mudah terbakar'),
    LabSpecies('C2H5OH', 'C2H5OH', 'Etanol (alkohol)', 'Organik', 'l', 'organic', color: 0x1FE0F2FE, look: 'cairan bening mudah menguap', hazard: 'mudah terbakar', ph: 7),
    LabSpecies('C6H12O6', 'C6H12O6', 'Larutan glukosa', 'Organik', 'aq', 'organic', color: 0x1FFEF9C3, look: 'larutan bening manis', ph: 7),
    // Uji makanan & indikator
    LabSpecies('Amilum', 'Amilum', 'Larutan amilum (pati)', 'Uji & Indikator', 'aq', 'food', color: 0x66F1F5F9, look: 'larutan putih keruh', ph: 7),
    LabSpecies('Protein', 'Protein', 'Putih telur (protein)', 'Uji & Indikator', 'aq', 'food', color: 0x66FEF3C7, look: 'larutan agak keruh', ph: 7.6),
    LabSpecies('I2', 'I2', 'Larutan Lugol (iodin)', 'Uji & Indikator', 'aq', 'test', color: 0xCC92400E, look: 'larutan cokelat'),
    LabSpecies('Benedict', 'Benedict', 'Reagen Benedict', 'Uji & Indikator', 'aq', 'test', color: 0xCC3B8FE0, look: 'larutan biru'),
    LabSpecies('Biuret', 'Biuret', 'Reagen Biuret', 'Uji & Indikator', 'aq', 'test', color: 0x993B8FE0, look: 'larutan biru muda'),
    LabSpecies('PP', 'PP', 'Indikator fenolftalein (PP)', 'Uji & Indikator', 'aq', 'indicator', color: 0x10FFFFFF, look: 'larutan tak berwarna'),
  ];

  static final Map<String, LabSpecies> byId = {for (final s in all) s.id: s};

  static List<String> get groups {
    final List<String> g = <String>[];
    for (final LabSpecies s in all) {
      if (!g.contains(s.group)) g.add(s.group);
    }
    return g;
  }

  static LabSpecies? find(String idOrFormula) {
    final String q = idOrFormula.trim();
    if (byId.containsKey(q)) return byId[q];
    for (final LabSpecies s in all) {
      if (s.formula.toLowerCase() == q.toLowerCase() || s.name.toLowerCase() == q.toLowerCase()) return s;
    }
    return null;
  }
}

// ----------------------------------------------------------------------------
// HASIL REAKSI
// ----------------------------------------------------------------------------
class LabProduct {
  final String formula;
  final String name;
  final String state; // s l g aq
  final int color;
  const LabProduct(this.formula, this.name, this.state, {this.color = 0x00FFFFFF});
  bool get isGas => state == 'g';
  bool get isPrecipitate => state == 's';
  String get pretty => formula == 'Kompleks biru-ungu' || formula.contains(' ') ? formula : ChemistryData.prettyFormula(formula);
}

class LabResult {
  final bool reacts;
  final String title;
  final String type;
  final List<LabSpecies> reactants;
  final List<String> reactantFormulas; // dapat berbeda dari rak (mis. O2 udara)
  final List<LabProduct> products;
  final List<int> coefficients; // reaktan lalu produk
  final String equation; // dengan wujud zat
  final String? netIonic;
  final String deltaH;
  final int heat; // +1 eksoterm, -1 endoterm, 0 tidak berarti
  final List<String> observations;
  final String explanation;
  final String? tip;
  final String safety;
  final int solutionBefore;
  final int solutionAfter;
  final String? gas;
  final int gasColor;
  final String? precipitate;
  final int precipitateColor;
  final int? flameColor;
  final bool lightFlash;
  final double phBefore;
  final double phAfter;
  final Set<LabCondition> usedConditions;
  final bool consumesSolid;
  final int solidColor;

  const LabResult({
    required this.reacts,
    required this.title,
    required this.type,
    required this.reactants,
    this.reactantFormulas = const [],
    this.products = const [],
    this.coefficients = const [],
    this.equation = '',
    this.netIonic,
    this.deltaH = '',
    this.heat = 0,
    this.observations = const [],
    this.explanation = '',
    this.tip,
    this.safety = '',
    this.solutionBefore = 0x26BAE6FD,
    this.solutionAfter = 0x26BAE6FD,
    this.gas,
    this.gasColor = 0x00FFFFFF,
    this.precipitate,
    this.precipitateColor = 0xFFFFFFFF,
    this.flameColor,
    this.lightFlash = false,
    this.phBefore = double.nan,
    this.phAfter = double.nan,
    this.usedConditions = const {},
    this.consumesSolid = false,
    this.solidColor = 0xFF94A3B8,
  });

  /// Daftar molekul (rumus) untuk animasi tingkat partikel.
  List<MapEntry<String, int>> get reactantMolecules {
    final List<MapEntry<String, int>> out = <MapEntry<String, int>>[];
    for (int i = 0; i < reactantFormulas.length; i++) {
      out.add(MapEntry(reactantFormulas[i], i < coefficients.length ? coefficients[i] : 1));
    }
    return out;
  }

  List<MapEntry<String, int>> get productMolecules {
    final List<MapEntry<String, int>> out = <MapEntry<String, int>>[];
    for (int i = 0; i < products.length; i++) {
      final int k = reactantFormulas.length + i;
      out.add(MapEntry(products[i].formula, k < coefficients.length ? coefficients[k] : 1));
    }
    return out;
  }

  String get shortSummary => reacts ? equation : 'Tidak bereaksi — ${reactants.map((r) => r.pretty).join(' + ')}';
}

// ----------------------------------------------------------------------------
// MESIN
// ----------------------------------------------------------------------------
class ChemLab {
  static const List<String> activity = ['K', 'Ba', 'Ca', 'Na', 'Mg', 'Al', 'Zn', 'Fe', 'Ni', 'Sn', 'Pb', 'H', 'Cu', 'Hg', 'Ag', 'Pt', 'Au'];
  static const Set<String> _waterReactiveCold = {'K', 'Na', 'Ca', 'Ba', 'Li'};
  static const Map<String, int> _flame = {'Na': 0xFFFACC15, 'K': 0xFFC084FC, 'Cu': 0xFF22C55E, 'Ca': 0xFFF97316, 'Mg': 0xFFFFFFFF, 'S': 0xFF60A5FA, 'H2': 0xFF93C5FD, 'Ba': 0xFFA3E635};

  static int _rank(String metal) {
    final int i = activity.indexOf(metal);
    return i < 0 ? 99 : i;
  }

  static String _metalOf(LabSpecies s) => s.formula.replaceAll(RegExp(r'[^A-Za-z]'), '');

  static String _elementName(String sym) => ChemistryData.bySymbol[sym]?.name ?? sym;

  static bool _has(Set<LabCondition> c, LabCondition x) => c.contains(x);

  // ---------------------------------------------------------------- SUHU
  static double _T = 25.0; // suhu percobaan (°C)
  static bool _tempMode = false; // true bila suhu diatur pengguna (Lab), false = mode lama (kondisi "panas")
  static int _depth = 0;

  /// Suhu yang dipakai pada evaluasi terakhir.
  static double get lastTemperature => _T;

  /// Cukup panas? (kondisi "panas" lama = selalu cukup; mode suhu = bandingkan dengan suhu yang diperlukan)
  static bool _heated(Set<LabCondition> c, double need) => c.contains(LabCondition.panas) || _T >= need;

  /// Tersulut? (percikan api ATAU suhu mencapai suhu nyala)
  static bool _ignite(Set<LabCondition> c, double need) => c.contains(LabCondition.percikan) || _heated(c, need);

  static Set<LabCondition> _heatUsed(Set<LabCondition> c, [Set<LabCondition> also = const {}]) => <LabCondition>{...c.intersection(also), LabCondition.panas};

  static Set<LabCondition> _igniteUsed(Set<LabCondition> c, double need) {
    if (c.contains(LabCondition.percikan)) return <LabCondition>{LabCondition.percikan, if (_tempMode && _T >= need) LabCondition.panas};
    return <LabCondition>{LabCondition.panas};
  }

  static String _heatTip(double need, {String alt = ''}) {
    if (_tempMode) return 'Naikkan suhu ke ≥ ${need.round()} °C (sekarang ${_T.round()} °C)$alt.';
    return 'Aktifkan "Dipanaskan"$alt.';
  }

  static bool get _frozen => _tempMode && _T <= -3;

  static String _condText(LabCondition c) => c == LabCondition.panas && _tempMode ? '${_T.round()} °C' : c.label.toLowerCase();

  /// Titik masuk utama. [temperatureC] = suhu percobaan; bila null dipakai mode lama (25 °C + kondisi "panas").
  static LabResult react(LabSpecies a, LabSpecies? b, {Set<LabCondition> conditions = const {}, double? temperatureC}) {
    if (_depth == 0) {
      _T = temperatureC ?? 25.0;
      _tempMode = temperatureC != null;
    }
    _depth++;
    try {
      return _react(a, b, conditions);
    } finally {
      _depth--;
    }
  }

  static LabResult _react(LabSpecies a, LabSpecies? b, Set<LabCondition> conditions) {
    final Set<LabCondition> cond = Set<LabCondition>.from(conditions);
    if (b == null) return _single(a, cond);
    if (a.id == b.id) {
      return _none([a, b], 'Zat yang sama', 'Mencampur ${a.pretty} dengan ${a.pretty} hanya menambah jumlahnya — tidak ada zat baru yang terbentuk.', tip: 'Pilih zat kedua yang berbeda.');
    }
    // katalis MnO2 diperlakukan sebagai kondisi
    if (a.kind == 'catalyst' || b.kind == 'catalyst') {
      final LabSpecies other = a.kind == 'catalyst' ? b : a;
      cond.add(LabCondition.katalis);
      final LabResult r = _single(other, cond);
      if (r.reacts) return r;
      return _none([a, b], 'Katalis tidak mengubah apa pun', 'MnO₂ adalah katalis: ia hanya mempercepat reaksi yang memang bisa terjadi (mis. penguraian H₂O₂ atau KClO₃) dan tidak ikut habis bereaksi. ${other.pretty} tidak terurai oleh MnO₂.', tip: 'Coba MnO₂ + H₂O₂ untuk melihat gelembung oksigen yang deras.');
    }
    if (a.kind == 'noble' || b.kind == 'noble') {
      return _none([a, b], 'Gas mulia tidak bereaksi', 'Argon adalah gas mulia dengan kulit valensi penuh (oktet stabil), sehingga hampir tidak pernah membentuk ikatan dengan zat lain.', tip: 'Karena sifat inilah argon dipakai untuk mengisi bola lampu dan melindungi las.');
    }

    final LabResult? special = _specialPair(a, b, cond);
    if (special != null) return special;

    // indikator & uji makanan
    final LabResult? test = _tests(a, b, cond);
    if (test != null) return test;

    // logam + ...
    if (a.kind == 'metal' || b.kind == 'metal') {
      final LabSpecies m = a.kind == 'metal' ? a : b;
      final LabSpecies o = identical(m, a) ? b : a;
      final LabResult? r = _metalWith(m, o, cond);
      if (r != null) return r;
    }

    // pertukaran ion dalam larutan
    if ((a.kind == 'metalOxide' && b.kind != 'acid' && b.kind != 'water') || (b.kind == 'metalOxide' && a.kind != 'acid' && a.kind != 'water')) {
      final LabSpecies ox = a.kind == 'metalOxide' ? a : b;
      return _none([a, b], 'Oksida basa tidak bereaksi', '${ox.pretty} adalah oksida basa: ia bereaksi dengan ASAM (membentuk garam + air), bukan dengan ${(identical(ox, a) ? b : a).name.toLowerCase()}.', tip: 'Coba ${ox.pretty} + HCl atau + H₂SO₄.');
    }
    const Set<String> ionic = {'acid', 'base', 'salt', 'metalOxide'};
    if (ionic.contains(a.kind) && ionic.contains(b.kind) && a.cation != null && b.cation != null && a.anion != null && b.anion != null) {
      return _metathesis(a, b, cond);
    }

    // air + zat ion -> pelarutan
    if (a.kind == 'water' || b.kind == 'water') {
      final LabSpecies o = a.kind == 'water' ? b : a;
      return _waterWith(o, a.kind == 'water' ? a : b, cond);
    }

    return _none([a, b], 'Tidak terjadi reaksi', 'Pada kondisi yang dipilih, ${a.pretty} dan ${b.pretty} tidak membentuk zat baru: tidak ada endapan, gas, perubahan warna, maupun perubahan suhu yang berarti.', tip: _hint(a, b));
  }

  // --------------------------------------------------------------------------
  static LabResult _none(List<LabSpecies> rs, String title, String why, {String? tip, List<String>? obs}) {
    double ph = double.nan;
    for (final LabSpecies r in rs) {
      if (!r.ph.isNaN) ph = ph.isNaN ? r.ph : (ph + r.ph) / 2;
    }
    final int sol = _mixColor(rs);
    return LabResult(
      reacts: false,
      title: title,
      type: 'Tidak Bereaksi',
      reactants: rs,
      reactantFormulas: rs.map((r) => r.formula).toList(),
      equation: '${rs.map((r) => '${r.pretty}${_st(r.state)}').join(' + ')} → tidak bereaksi',
      observations: obs ?? const ['Tidak ada gelembung gas', 'Tidak ada endapan', 'Warna dan suhu tetap'],
      explanation: why,
      tip: tip,
      solutionBefore: sol,
      solutionAfter: sol,
      phBefore: ph,
      phAfter: ph,
    );
  }

  static String _st(String s) => s.isEmpty ? '' : '($s)';

  static int _mixColor(List<LabSpecies> rs) {
    int? c;
    for (final LabSpecies r in rs) {
      if (r.isSolution && (r.color >> 24) > 0x30) c = r.color;
    }
    return c ?? 0x26BAE6FD;
  }

  static String? _hint(LabSpecies a, LabSpecies b) {
    if (a.kind == 'water' || b.kind == 'water') return 'Logam aktif (Na, K, Ca) bereaksi hebat dengan air. Oksida logam seperti CaO juga bereaksi dengan air.';
    if (a.kind == 'salt' && b.kind == 'salt') return 'Dua garam hanya bereaksi bila salah satu hasil pertukaran ionnya mengendap, mis. AgNO₃ + NaCl atau Pb(NO₃)₂ + KI.';
    return null;
  }

  /// Bangun hasil reaksi lengkap dari rumus (dengan penyetaraan otomatis).
  static LabResult _build({
    required List<LabSpecies> reactants,
    List<String>? reactantFormulas,
    List<String>? reactantStates,
    required List<LabProduct> products,
    required String title,
    required String type,
    required String explanation,
    String? netIonic,
    String deltaH = '',
    int heat = 0,
    List<String> extraObs = const [],
    String? tip,
    String safety = '',
    int? flameColor,
    bool lightFlash = false,
    double? phAfter,
    Set<LabCondition> used = const {},
    int? solutionAfter,
  }) {
    final List<String> rf = reactantFormulas ?? reactants.map((r) => r.formula).toList();
    final List<String> rStates = reactantStates ?? reactants.map((r) => r.state).toList();
    final String raw = '${rf.join(' + ')} -> ${products.map((p) => p.formula).join(' + ')}';
    List<int> coeffs = List<int>.filled(rf.length + products.length, 1);
    final BalanceResult br = ChemicalBalancer.balance(raw);
    if (br.error == null && br.coefficients.length == coeffs.length) coeffs = br.coefficients;
    String term(int coef, String formula, String state) => '${coef == 1 ? '' : coef}${ChemistryData.prettyFormula(formula)}${_st(state)}';
    final List<String> lhs = <String>[for (int i = 0; i < rf.length; i++) term(coeffs[i], rf[i], i < rStates.length ? rStates[i] : '')];
    final List<String> rhs = <String>[for (int i = 0; i < products.length; i++) term(coeffs[rf.length + i], products[i].formula, products[i].state)];
    final String arrow = type == 'Kesetimbangan' ? ' ⇌ ' : ' → ';
    final String cond = used.isEmpty ? '' : ' [${used.map(_condText).join(', ')}]';
    final String eq = '${lhs.join(' + ')}$arrow${rhs.join(' + ')}$cond';

    final LabProduct? gas = products.where((p) => p.isGas).isNotEmpty ? products.firstWhere((p) => p.isGas) : null;
    final LabProduct? ppt = products.where((p) => p.isPrecipitate && p.formula != 'Cu' && p.formula != 'Ag').isNotEmpty ? products.firstWhere((p) => p.isPrecipitate && p.formula != 'Cu' && p.formula != 'Ag') : null;
    final LabProduct? metalDeposit = products.where((p) => p.isPrecipitate && (p.formula == 'Cu' || p.formula == 'Ag')).isNotEmpty ? products.firstWhere((p) => p.isPrecipitate && (p.formula == 'Cu' || p.formula == 'Ag')) : null;

    final List<String> obs = <String>[];
    if (gas != null) obs.add('Terbentuk gelembung gas ${gas.pretty} (${gas.name})');
    if (ppt != null) obs.add('Terbentuk endapan ${_colorWord(ppt.color)} ${ppt.pretty} (${ppt.name})');
    if (metalDeposit != null) obs.add('Logam ${metalDeposit.pretty} ${metalDeposit.formula == 'Cu' ? 'merah kecokelatan' : 'perak mengilap'} melapisi permukaan logam');
    if (heat > 0) obs.add('Wadah terasa panas (reaksi eksoterm)');
    if (heat < 0) obs.add('Wadah terasa dingin / butuh pemanasan terus (reaksi endoterm)');
    obs.addAll(extraObs);

    final int before = _mixColor(reactants);
    int after = solutionAfter ?? 0x26BAE6FD;
    if (solutionAfter == null) {
      for (final LabProduct p in products) {
        if (p.state == 'aq' && (p.color >> 24) > 0x30) after = p.color;
      }
    }
    double phB = double.nan;
    for (final LabSpecies r in reactants) {
      if (!r.ph.isNaN) phB = phB.isNaN ? r.ph : (phB + r.ph) / 2;
    }

    return LabResult(
      reacts: true,
      title: title,
      type: type,
      reactants: reactants,
      reactantFormulas: rf,
      products: products,
      coefficients: coeffs,
      equation: eq,
      netIonic: netIonic,
      deltaH: deltaH,
      heat: heat,
      observations: obs,
      explanation: explanation,
      tip: tip,
      safety: safety,
      solutionBefore: before,
      solutionAfter: after,
      gas: gas?.formula,
      gasColor: gas?.color ?? 0x00FFFFFF,
      precipitate: ppt?.formula ?? metalDeposit?.formula,
      precipitateColor: ppt?.color ?? metalDeposit?.color ?? 0xFFFFFFFF,
      flameColor: flameColor,
      lightFlash: lightFlash,
      phBefore: phB,
      phAfter: phAfter ?? phB,
      usedConditions: used,
      consumesSolid: reactants.any((r) => r.state == 's'),
      solidColor: reactants.firstWhere((r) => r.state == 's', orElse: () => reactants.first).color,
    );
  }

  static String _colorWord(int c) {
    const Map<int, String> m = {
      0xFFF8FAFC: 'putih',
      0xFFF1F5F9: 'putih',
      0xFFFEF3C7: 'kuning muda',
      0xFFFDE68A: 'kuning',
      0xFFFACC15: 'kuning terang',
      0xFF60A5FA: 'biru',
      0xFFB45309: 'cokelat kemerahan',
      0xFF6B8E5A: 'hijau kotor',
      0xFF111827: 'hitam',
      0xFF34D399: 'hijau kebiruan',
      0xFFFEF9C3: 'kuning pucat',
      0xFFB91C1C: 'merah bata',
    };
    return m[c] ?? 'putih';
  }

  // --------------------------------------------------------------------------
  // REAKSI KHUSUS PASANGAN
  // --------------------------------------------------------------------------
  static bool _pair(LabSpecies a, LabSpecies b, String x, String y) => (a.id == x && b.id == y) || (a.id == y && b.id == x);

  static LabResult? _specialPair(LabSpecies a, LabSpecies b, Set<LabCondition> c) {
    final List<LabSpecies> rs = [a, b];
    // ---- Air + Hidrogen (contoh guru) ----
    if (_pair(a, b, 'H2O', 'H2')) {
      return _none(
        rs,
        'Air dan hidrogen TIDAK bereaksi',
        'Air (H₂O) adalah hasil pembakaran hidrogen — hidrogen di dalamnya sudah teroksidasi penuh dan sangat stabil. Gas H₂ hanya akan menggelembung keluar lalu lepas ke udara tanpa membentuk zat baru. Tidak ada senyawa "H₄O" atau sejenisnya.',
        tip: 'Kebalikannya bisa: air diuraikan menjadi H₂ dan O₂ dengan ELEKTROLISIS (pilih Air + kondisi Arus listrik). Untuk MEMBENTUK air, reaksikan H₂ + O₂ dengan percikan api.',
        obs: const ['Gelembung H₂ naik lalu keluar dari permukaan air', 'Tidak ada perubahan warna, suhu, atau zat baru'],
      );
    }
    // ---- H2 + O2 ----
    if (_pair(a, b, 'H2', 'O2')) {
      if (!_ignite(c, 500)) {
        return _none(rs, 'Belum bereaksi — butuh energi aktivasi', 'Campuran H₂ dan O₂ stabil pada suhu kamar karena molekul perlu energi aktivasi untuk memutus ikatan H–H dan O=O. Begitu diberi percikan api (atau dipanaskan sampai suhu nyalanya ±500 °C), campuran ini meledak membentuk air.', tip: 'Aktifkan kondisi "Percikan api"${_tempMode ? ' atau naikkan suhu ≥ 500 °C' : ''}, lalu reaksikan lagi.', obs: const ['Kedua gas bercampur tanpa perubahan']);
      }
      return _build(reactants: rs, products: const [LabProduct('H2O', 'air (uap)', 'l')], title: 'Sintesis air (pembakaran hidrogen)', type: 'Sintesis / Pembakaran', explanation: 'Setiap 2 molekul H₂ bergabung dengan 1 molekul O₂: ikatan H–H dan O=O putus, lalu terbentuk 4 ikatan O–H baru. Energi yang dilepas jauh lebih besar daripada yang diserap sehingga terdengar letupan "pop" dan terbentuk embun air. Inilah dasar uji gas hidrogen dan bahan bakar roket.', deltaH: 'ΔH = −572 kJ', heat: 1, extraObs: const ['Bunyi letupan "pop"', 'Muncul embun air di dinding wadah'], flameColor: _flame['H2'], lightFlash: true, used: _igniteUsed(c, 500), safety: 'Campuran H₂–O₂ mudah meledak; hanya untuk demonstrasi skala kecil.');
    }
    // ---- H2 + Cl2 ----
    if (_pair(a, b, 'H2', 'Cl2')) {
      if (!_has(c, LabCondition.cahaya) && !_has(c, LabCondition.percikan)) {
        return _none(rs, 'Belum bereaksi di tempat gelap', 'Dalam gelap, H₂ dan Cl₂ bercampur tanpa reaksi berarti. Cahaya (UV) memutus molekul Cl₂ menjadi radikal klorin yang memulai reaksi berantai.', tip: 'Aktifkan "Cahaya / UV".');
      }
      return _build(reactants: rs, products: const [LabProduct('HCl', 'gas hidrogen klorida', 'g')], title: 'Sintesis hidrogen klorida', type: 'Sintesis (reaksi berantai radikal)', explanation: 'Cahaya memutus Cl₂ menjadi atom Cl reaktif; atom ini merebut H dari H₂ dan reaksi berantai menghasilkan gas HCl. Bila dilarutkan dalam air, HCl menjadi asam klorida.', deltaH: 'ΔH = −185 kJ', heat: 1, extraObs: const ['Warna kuning-hijau Cl₂ memudar', 'Bisa terjadi letupan bila cahaya kuat'], used: c.intersection({LabCondition.cahaya, LabCondition.percikan}), safety: 'Cl₂ dan HCl beracun — lakukan di lemari asam.', phAfter: 1);
    }
    // ---- N2 + H2 (Haber) ----
    if (_pair(a, b, 'N2', 'H2')) {
      if (!(_has(c, LabCondition.katalis) && _heated(c, 400))) {
        return _none(rs, 'Butuh katalis besi + suhu tinggi', 'Ikatan rangkap tiga N≡N sangat kuat sehingga N₂ hampir tidak reaktif. Industri (proses Haber–Bosch) memakai katalis besi, suhu ±450 °C, dan tekanan ±200 atm.', tip: _tempMode ? 'Aktifkan "Katalis" dan naikkan suhu ke ±450 °C.' : 'Aktifkan "Katalis" dan "Dipanaskan".');
      }
      return _build(reactants: rs, products: const [LabProduct('NH3', 'gas amonia', 'g')], title: 'Proses Haber–Bosch (sintesis amonia)', type: 'Kesetimbangan', explanation: 'Katalis besi menurunkan energi aktivasi sehingga N₂ dan H₂ bergabung membentuk amonia. Reaksi ini bolak-balik (kesetimbangan); amonia hasilnya menjadi bahan utama pupuk urea.', deltaH: 'ΔH = −92 kJ', heat: 1, extraObs: const ['Tercium bau tajam amonia'], used: _heatUsed(c, {LabCondition.katalis}), phAfter: 11);
    }
    // ---- N2 + O2 ----
    if (_pair(a, b, 'N2', 'O2')) {
      if (!_has(c, LabCondition.listrik)) {
        return _none(rs, 'Tidak bereaksi pada suhu biasa', 'Udara kita sendiri adalah campuran N₂ dan O₂ yang tidak bereaksi. Hanya energi sangat besar seperti petir yang mampu memutus N≡N.', tip: 'Aktifkan "Arus listrik" untuk meniru petir.');
      }
      return _build(reactants: rs, products: const [LabProduct('NO', 'gas nitrogen monoksida', 'g')], title: 'Fiksasi nitrogen oleh petir', type: 'Sintesis (endoterm)', explanation: 'Energi listrik petir memutus ikatan N≡N sehingga terbentuk NO. Di udara NO teroksidasi menjadi NO₂ cokelat, lalu larut dalam hujan sebagai nitrat yang menyuburkan tanah.', deltaH: 'ΔH = +181 kJ', heat: -1, extraObs: const ['Kilatan listrik', 'Gas lama-kelamaan menjadi cokelat (NO₂) di udara'], lightFlash: true, used: {LabCondition.listrik});
    }
    // ---- reduksi oksida tembaga ----
    if (_pair(a, b, 'H2', 'CuO') || _pair(a, b, 'C', 'CuO')) {
      final bool withC = a.id == 'C' || b.id == 'C';
      if (!_heated(c, withC ? 700 : 300)) return _none(rs, 'Perlu dipanaskan', 'Reduksi CuO hanya berlangsung pada suhu tinggi (±${withC ? 700 : 300} °C).', tip: _heatTip(withC ? 700 : 300));
      return _build(reactants: rs, products: withC ? const [LabProduct('Cu', 'tembaga', 's', color: 0xFFC2703D), LabProduct('CO2', 'karbon dioksida', 'g')] : const [LabProduct('Cu', 'tembaga', 's', color: 0xFFC2703D), LabProduct('H2O', 'uap air', 'l')], title: 'Reduksi tembaga(II) oksida', type: 'Redoks', explanation: '${withC ? 'Karbon' : 'Hidrogen'} merebut oksigen dari CuO (reduktor), sehingga serbuk hitam CuO berubah menjadi tembaga merah. ${withC ? 'Karbon' : 'Hidrogen'} sendiri teroksidasi. Prinsip ini dipakai pada pengolahan bijih logam.', heat: 0, extraObs: const ['Serbuk hitam berubah menjadi merah kecokelatan'], used: _heatUsed(c));
    }
    // ---- logam + belerang ----
    if ((a.id == 'S' || b.id == 'S') && (a.kind == 'metal' || b.kind == 'metal')) {
      final LabSpecies m = a.kind == 'metal' ? a : b;
      final Map<String, String> sulfide = {'Fe': 'FeS', 'Zn': 'ZnS', 'Cu': 'Cu2S', 'Mg': 'MgS', 'Na': 'Na2S'};
      final String? prod = sulfide[m.id];
      if (prod == null) return _none(rs, 'Tidak bereaksi', '${m.pretty} tidak bereaksi berarti dengan belerang dalam kondisi ini.');
      if (!_heated(c, 300)) return _none(rs, 'Perlu dipanaskan', 'Campuran serbuk logam dan belerang perlu dipanaskan (±300 °C) agar bereaksi. Tanpa pemanasan, keduanya bisa dipisahkan lagi dengan magnet (khusus besi) — masih berupa campuran.', tip: '${_heatTip(300)} Bandingkan: sebelum dipanaskan besi masih tertarik magnet, sesudahnya FeS tidak.');
      return _build(reactants: rs, products: [LabProduct(prod, m.id == 'Cu' ? 'tembaga(I) sulfida' : '${ChemIons.cations[m.cation]?.name ?? m.name} sulfida', 's', color: 0xFF292524)], title: 'Pembentukan senyawa sulfida', type: 'Sintesis', explanation: 'Pemanasan memicu reaksi antara ${m.pretty} dan belerang menjadi senyawa ${ChemistryData.prettyFormula(prod)}. Senyawa baru ini sifatnya berbeda dari unsur penyusunnya (contoh klasik campuran vs senyawa).', heat: 1, extraObs: const ['Campuran berpijar merah dan terus menyala setelah api diangkat'], used: _heatUsed(c));
    }
    // ---- karbon / belerang + oksigen ----
    if (_pair(a, b, 'C', 'O2') || _pair(a, b, 'S', 'O2')) {
      final bool isS = a.id == 'S' || b.id == 'S';
      final double need = isS ? 250 : 400;
      if (!_ignite(c, need)) return _none(rs, 'Belum terbakar', '${isS ? 'Belerang' : 'Arang'} perlu dipanaskan sampai suhu nyalanya (±${need.round()} °C) terlebih dahulu.', tip: _heatTip(need, alt: ' atau pakai percikan api'));
      return _build(reactants: rs, products: [isS ? const LabProduct('SO2', 'gas belerang dioksida', 'g') : const LabProduct('CO2', 'gas karbon dioksida', 'g')], title: isS ? 'Pembakaran belerang' : 'Pembakaran sempurna karbon', type: 'Pembakaran', explanation: isS ? 'Belerang terbakar dengan nyala biru khas membentuk gas SO₂ berbau menyengat — penyebab hujan asam bila dilepas pabrik.' : 'Karbon bereaksi dengan oksigen membentuk CO₂. Bila oksigen terbatas, sebagian menjadi CO yang beracun.', deltaH: isS ? 'ΔH = −297 kJ' : 'ΔH = −393,5 kJ', heat: 1, flameColor: isS ? _flame['S'] : 0xFFF97316, used: _igniteUsed(c, need));
    }
    // ---- pembakaran organik ----
    if ((a.kind == 'organic' && b.id == 'O2') || (b.kind == 'organic' && a.id == 'O2')) {
      final LabSpecies org = a.kind == 'organic' ? a : b;
      const Map<String, double> ignition = {'CH4': 580, 'C3H8': 470, 'C2H5OH': 365, 'C6H12O6': 400};
      final double need = ignition[org.id] ?? 450;
      if (!_ignite(c, need)) {
        return _none(rs, 'Belum terbakar', org.id == 'C6H12O6' ? 'Glukosa tidak terbakar begitu saja pada suhu tubuh. Di dalam sel, glukosa "dibakar" perlahan oleh enzim melalui respirasi seluler.' : '${org.pretty} perlu disulut (energi aktivasi) sebelum terbakar. Suhu nyala otomatisnya ±${need.round()} °C.', tip: _tempMode ? 'Aktifkan "Percikan api" atau naikkan suhu ≥ ${need.round()} °C.' : 'Aktifkan "Percikan api" atau "Dipanaskan".');
      }
      const Map<String, String> dh = {'CH4': 'ΔH = −890 kJ', 'C3H8': 'ΔH = −2.220 kJ', 'C2H5OH': 'ΔH = −1.367 kJ', 'C6H12O6': 'ΔH = −2.803 kJ'};
      return _build(reactants: rs, products: const [LabProduct('CO2', 'karbon dioksida', 'g'), LabProduct('H2O', 'uap air', 'g')], title: 'Pembakaran sempurna ${org.name.toLowerCase()}', type: 'Pembakaran', explanation: 'Atom C dari ${org.pretty} menjadi CO₂ dan atom H menjadi H₂O. Pembakaran sempurna menghasilkan nyala biru; bila oksigen kurang, nyala menjadi kuning berjelaga dan terbentuk CO.', deltaH: dh[org.id] ?? '', heat: 1, flameColor: 0xFF60A5FA, extraObs: const ['Nyala api biru', 'Gas hasil mengeruhkan air kapur (uji CO₂)'], used: _igniteUsed(c, need));
    }
    // ---- fotosintesis / asam karbonat ----
    if (_pair(a, b, 'CO2', 'H2O')) {
      if (_has(c, LabCondition.cahaya)) {
        return _build(reactants: rs, products: const [LabProduct('C6H12O6', 'glukosa', 'aq'), LabProduct('O2', 'oksigen', 'g')], title: 'Fotosintesis', type: 'Fotosintesis (endoterm)', explanation: 'Dengan energi cahaya dan klorofil, tumbuhan mengubah CO₂ dan air menjadi glukosa serta melepas oksigen. Di lab biasa reaksi ini tidak terjadi tanpa klorofil — simulasi ini menunjukkan proses di dalam kloroplas.', deltaH: 'ΔH = +2.803 kJ', heat: -1, extraObs: const ['Gelembung oksigen (seperti pada percobaan Hydrilla)'], used: {LabCondition.cahaya});
      }
      return _build(reactants: rs, products: const [LabProduct('H2CO3', 'asam karbonat', 'aq')], title: 'CO₂ larut membentuk asam karbonat', type: 'Kesetimbangan', explanation: 'Sebagian kecil CO₂ bereaksi dengan air membentuk asam karbonat (asam lemah). Itulah sebabnya air soda terasa asam dan air hujan normal ber-pH ±5,6.', extraObs: const ['Lakmus biru berubah menjadi merah muda'], phAfter: 5.6);
    }
    if (_pair(a, b, 'SO2', 'H2O')) {
      return _build(reactants: rs, products: const [LabProduct('H2SO3', 'asam sulfit', 'aq')], title: 'SO₂ larut membentuk asam sulfit', type: 'Sintesis', explanation: 'Gas SO₂ dari pembakaran batubara larut dalam air hujan membentuk asam sulfit — salah satu penyebab hujan asam yang merusak bangunan dan tumbuhan.', phAfter: 2);
    }
    // ---- oksida nonlogam + basa ----
    if ((a.kind == 'nonmetalOxide' && b.kind == 'base') || (b.kind == 'nonmetalOxide' && a.kind == 'base')) {
      final LabSpecies ox = a.kind == 'nonmetalOxide' ? a : b;
      final LabSpecies base = identical(ox, a) ? b : a;
      if (base.cation == null || ox.anion == null) return null;
      final ChemIon cat = ChemIons.cations[base.cation]!;
      final ChemIon an = ChemIons.anions[ox.anion]!;
      final bool sol = ChemIons.soluble(cat.key, an.key);
      final String salt = ChemIons.compose(cat, an);
      final bool limewater = base.id == 'Ca(OH)2' && ox.id == 'CO2';
      return _build(reactants: [ox, base], products: [LabProduct(salt, ChemIons.nameOf(cat, an), sol ? 'aq' : 's', color: sol ? 0x26BAE6FD : ChemIons.precipitateColor(cat.key, an.key)), const LabProduct('H2O', 'air', 'l')], title: limewater ? 'Uji CO₂: air kapur menjadi keruh' : 'Oksida asam + basa', type: 'Netralisasi (oksida asam)', explanation: limewater ? 'CO₂ bereaksi dengan air kapur membentuk CaCO₃ yang tidak larut sehingga larutan menjadi keruh putih. Inilah uji standar untuk mengenali gas CO₂ (misalnya dari napas kita).' : '${ox.pretty} adalah oksida asam; bersama basa ${base.pretty} ia membentuk garam ${ChemistryData.prettyFormula(salt)} dan air.', heat: 1, phAfter: 9, extraObs: limewater ? const ['Larutan bening menjadi keruh seperti susu'] : const []);
    }
    // ---- amonia + asam ----
    if ((a.id == 'NH3' && b.kind == 'acid') || (b.id == 'NH3' && a.kind == 'acid')) {
      final LabSpecies acid = a.kind == 'acid' ? a : b;
      final ChemIon an = ChemIons.anions[acid.anion]!;
      final String salt = ChemIons.compose(ChemIons.cations['NH4']!, an);
      return _build(reactants: [ChemLab._sp('NH3'), acid], products: [LabProduct(salt, 'amonium ${an.name}', 'aq')], title: 'Amonia + asam → garam amonium', type: 'Netralisasi', explanation: 'Molekul NH₃ menerima ion H⁺ dari asam menjadi ion amonium (NH₄⁺). Bila keduanya berupa gas (NH₃ dan HCl), terbentuk asap putih NH₄Cl di udara.', netIonic: 'NH₃(aq) + H⁺(aq) → NH₄⁺(aq)', heat: 1, phAfter: 5.5, extraObs: acid.id == 'HCl' ? const ['Muncul asap putih NH₄Cl di mulut tabung'] : const []);
    }
    // ---- logam + asam nitrat (asam oksidator) ----
    if (((a.kind == 'metal' && b.id == 'HNO3') || (b.kind == 'metal' && a.id == 'HNO3')) && !_waterReactiveCold.contains(_metalOf(a.kind == 'metal' ? a : b))) {
      final LabSpecies m = a.kind == 'metal' ? a : b;
      final String metal = _metalOf(m);
      if (metal == 'Au') {
        return _none(rs, 'Emas tidak larut dalam asam nitrat', 'Emas adalah logam paling mulia. Ia hanya larut dalam air raja (aqua regia), campuran HNO₃ pekat dan HCl pekat dengan perbandingan 1 : 3.');
      }
      final ChemIon cat = ChemIons.cations[metal == 'Fe' ? 'Fe3' : m.cation]!;
      final String nitrate = ChemIons.compose(cat, ChemIons.anions['NO3']!);
      final bool isCu = metal == 'Cu';
      return _build(
        reactants: [m, _sp('HNO3')],
        products: [LabProduct(nitrate, '${cat.name} nitrat', 'aq', color: cat.aqColor != null ? (0xCC000000 | (cat.aqColor! & 0xFFFFFF)) : 0x26BAE6FD), const LabProduct('NO', 'gas nitrogen monoksida', 'g'), const LabProduct('H2O', 'air', 'l')],
        title: '${_elementName(metal)} larut dalam asam nitrat',
        type: 'Redoks (asam oksidator)',
        explanation: '${isCu || metal == 'Ag' ? '${_elementName(metal)} berada di kanan H pada deret Volta sehingga TIDAK bereaksi dengan HCl. Namun' : 'Dengan'} HNO₃ yang merupakan asam OKSIDATOR, ion nitratnya (bukan H⁺) yang mengoksidasi logam menjadi ion ${ChemistryData.prettyFormula(cat.formula)}. Karena itu yang keluar bukan H₂, melainkan gas NO yang langsung berubah menjadi NO₂ cokelat di udara.',
        heat: 1,
        extraObs: [if (isCu) 'Larutan menjadi biru', 'Gas cokelat (NO₂) di mulut tabung'],
        safety: 'Gas NO₂ beracun — lakukan di lemari asam.',
        phAfter: 2,
      );
    }
    // ---- logam oksida + air ----
    if ((a.kind == 'metalOxide' && b.kind == 'water') || (b.kind == 'metalOxide' && a.kind == 'water')) {
      final LabSpecies ox = a.kind == 'metalOxide' ? a : b;
      final ChemIon cat = ChemIons.cations[ox.cation]!;
      if (ox.id == 'CaO' || ox.id == 'MgO') {
        final String hyd = ChemIons.compose(cat, ChemIons.anions['OH']!);
        return _build(reactants: [ox, ChemLab._sp('H2O')], products: [LabProduct(hyd, '${cat.name} hidroksida', ox.id == 'CaO' ? 'aq' : 's', color: 0x40F1F5F9)], title: ox.id == 'CaO' ? 'Kapur tohor + air (pemadaman kapur)' : 'Magnesium oksida + air', type: 'Sintesis', explanation: ox.id == 'CaO' ? 'CaO bereaksi hebat dengan air membentuk kapur mati Ca(OH)₂ sambil melepas banyak panas — air bisa sampai mendidih. Larutannya bersifat basa kuat.' : 'MgO sedikit bereaksi dengan air membentuk Mg(OH)₂ (susu magnesia) yang bersifat basa lemah.', deltaH: ox.id == 'CaO' ? 'ΔH = −65 kJ' : '', heat: ox.id == 'CaO' ? 1 : 0, extraObs: ox.id == 'CaO' ? const ['Air mendesis dan beruap'] : const [], phAfter: ox.id == 'CaO' ? 12.4 : 10.3);
      }
      return _none(rs, 'Tidak larut, tidak bereaksi', '${ox.pretty} tidak larut dan tidak bereaksi dengan air. Oksida logam transisi seperti ini perlu asam untuk dilarutkan.', tip: 'Coba ${ox.pretty} + H₂SO₄ atau + HCl.');
    }
    return null;
  }

  static LabSpecies _sp(String id) => LabShelf.byId[id]!;

  // --------------------------------------------------------------------------
  // UJI MAKANAN & INDIKATOR
  // --------------------------------------------------------------------------
  static LabResult? _tests(LabSpecies a, LabSpecies b, Set<LabCondition> c) {
    final List<LabSpecies> rs = [a, b];
    if (a.id == 'PP' || b.id == 'PP') {
      final LabSpecies o = a.id == 'PP' ? b : a;
      final bool basic = !o.ph.isNaN && o.ph >= 8.3;
      return LabResult(
        reacts: basic,
        title: basic ? 'Indikator PP berubah merah muda' : 'Indikator PP tetap tak berwarna',
        type: 'Uji Indikator',
        reactants: rs,
        reactantFormulas: rs.map((r) => r.formula).toList(),
        equation: basic ? 'PP + ${o.pretty} → larutan merah muda (pH > 8,3)' : 'PP + ${o.pretty} → tetap tak berwarna (pH < 8,3)',
        observations: [basic ? 'Larutan berubah merah muda/magenta' : 'Larutan tetap bening'],
        explanation: 'Fenolftalein (PP) tidak berwarna pada pH < 8,3 dan merah muda pada pH ≥ 8,3. ${o.pretty} memiliki pH sekitar ${o.ph.isNaN ? '-' : o.ph.toStringAsFixed(1)}, ${basic ? 'jadi bersifat basa.' : 'jadi tidak cukup basa untuk mengubah warna PP.'}',
        solutionBefore: 0x1FE0F2FE,
        solutionAfter: basic ? 0xCCEC4899 : 0x1FE0F2FE,
        phBefore: o.ph,
        phAfter: o.ph,
      );
    }
    LabResult food({required bool positive, required String title, required String eq, required String why, required int after, int? ppt, String? pptName, Set<LabCondition> used = const {}}) {
      return LabResult(
        reacts: positive,
        title: title,
        type: 'Uji Bahan Makanan',
        reactants: rs,
        reactantFormulas: rs.map((r) => r.formula).toList(),
        equation: eq,
        observations: [positive ? 'Hasil uji POSITIF' : 'Hasil uji NEGATIF', if (pptName != null) 'Terbentuk endapan $pptName'],
        explanation: why,
        solutionBefore: _mixColor(rs),
        solutionAfter: after,
        precipitate: ppt != null ? pptName : null,
        precipitateColor: ppt ?? 0xFFFFFFFF,
        usedConditions: used,
      );
    }

    if (_pair(a, b, 'Amilum', 'I2')) {
      return food(positive: true, title: 'Uji amilum: biru kehitaman', eq: 'Amilum + Lugol (I₂) → kompleks biru-ungu kehitaman', why: 'Molekul iodin terperangkap di dalam heliks amilosa (pati) sehingga warnanya berubah dari cokelat menjadi biru kehitaman. Ini menunjukkan bahan mengandung karbohidrat jenis pati.', after: 0xEE1E1B4B);
    }
    if (_pair(a, b, 'C6H12O6', 'I2') || _pair(a, b, 'Protein', 'I2')) {
      return food(positive: false, title: 'Uji amilum negatif', eq: '${(a.id == 'I2' ? b : a).pretty} + Lugol → tetap cokelat', why: 'Lugol hanya berubah biru kehitaman dengan pati (amilum). ${(a.id == 'I2' ? b : a).name} tidak mengandung pati.', after: 0xCC92400E);
    }
    if (_pair(a, b, 'C6H12O6', 'Benedict') || _pair(a, b, 'Amilum', 'Benedict')) {
      final bool glucose = a.id == 'C6H12O6' || b.id == 'C6H12O6';
      if (!_heated(c, 70)) {
        return food(positive: false, title: 'Uji Benedict harus dipanaskan', eq: '${glucose ? 'Glukosa' : 'Amilum'} + Benedict → tetap biru (belum dipanaskan)', why: 'Reaksi Benedict baru berjalan pada penangas air ±80–100 °C. ${_heatTip(80)}', after: 0xCC3B8FE0);
      }
      if (glucose) {
        return food(positive: true, title: 'Uji Benedict positif: endapan merah bata', eq: 'Glukosa + Benedict (Cu²⁺) → Cu₂O (endapan merah bata)', why: 'Glukosa adalah gula pereduksi: gugus aldehidanya mereduksi ion Cu²⁺ (biru) menjadi Cu₂O yang mengendap merah bata. Warna bisa hijau → kuning → oranye → merah bata sesuai kadar gula.', after: 0x99F59E0B, ppt: 0xFFB91C1C, pptName: 'merah bata Cu₂O', used: {LabCondition.panas});
      }
      return food(positive: false, title: 'Uji Benedict negatif', eq: 'Amilum + Benedict → tetap biru', why: 'Amilum (pati) bukan gula pereduksi, jadi tidak mereduksi Cu²⁺. Warna tetap biru walau dipanaskan.', after: 0xCC3B8FE0, used: {LabCondition.panas});
    }
    if (_pair(a, b, 'Protein', 'Biuret') || _pair(a, b, 'C6H12O6', 'Biuret') || _pair(a, b, 'Amilum', 'Biuret')) {
      final bool protein = a.id == 'Protein' || b.id == 'Protein';
      return food(positive: protein, title: protein ? 'Uji Biuret positif: ungu' : 'Uji Biuret negatif', eq: protein ? 'Protein + Biuret (Cu²⁺/OH⁻) → kompleks ungu' : '${(a.id == 'Biuret' ? b : a).pretty} + Biuret → tetap biru', why: protein ? 'Ion Cu²⁺ dalam suasana basa membentuk kompleks ungu dengan ikatan peptida protein.' : 'Tidak ada ikatan peptida, sehingga warna biru reagen tidak berubah.', after: protein ? 0xDD7C3AED : 0x993B8FE0);
    }
    return null;
  }

  // --------------------------------------------------------------------------
  // LOGAM
  // --------------------------------------------------------------------------
  static LabResult? _metalWith(LabSpecies m, LabSpecies o, Set<LabCondition> c) {
    final String metal = _metalOf(m);
    final List<LabSpecies> rs = [m, o];
    final int rM = _rank(metal);
    // logam + air
    if (o.kind == 'water') {
      if (_waterReactiveCold.contains(metal) || (metal == 'Mg' && _heated(c, 70))) {
        final ChemIon cat = ChemIons.cations[m.cation]!;
        final String hyd = ChemIons.compose(cat, ChemIons.anions['OH']!);
        final bool sol = metal != 'Mg';
        final bool violent = metal == 'K' || metal == 'Na';
        return _build(
          reactants: rs,
          products: [LabProduct(hyd, '${cat.name} hidroksida', sol ? 'aq' : 's', color: sol ? 0x26BAE6FD : 0xFFF8FAFC), const LabProduct('H2', 'gas hidrogen', 'g')],
          title: '${_elementName(metal)} + air',
          type: 'Redoks (logam aktif + air)',
          explanation: '$metal terletak di kiri deret Volta sehingga sangat mudah melepas elektron. Logam ini mendesak hidrogen dari air: terbentuk larutan basa ${ChemistryData.prettyFormula(hyd)} dan gas H₂. ${violent ? 'Panas reaksi bisa menyulut H₂ sehingga muncul nyala ${metal == 'K' ? 'ungu' : 'kuning-oranye'}.' : ''}',
          netIonic: '$metal(s) + H₂O(l) → $metal${cat.charge == 1 ? '⁺' : '²⁺'}(aq) + OH⁻(aq) + H₂(g)',
          deltaH: metal == 'Na' ? 'ΔH = −368 kJ' : '',
          heat: 1,
          extraObs: [if (violent) 'Logam meluncur cepat di permukaan air sambil mendesis', 'Indikator PP berubah merah muda (larutan basa)'],
          flameColor: violent ? _flame[metal] : null,
          phAfter: sol ? 13 : 10,
          safety: violent ? 'Gunakan potongan sangat kecil dan pelindung wajah.' : '',
          used: metal == 'Mg' ? _heatUsed(c) : const {},
        );
      }
      if ((metal == 'Zn' || metal == 'Fe') && _heated(c, metal == 'Zn' ? 400 : 500)) {
        final String oxide = metal == 'Zn' ? 'ZnO' : 'Fe3O4';
        return _build(reactants: rs, reactantStates: const ['s', 'g'], products: [LabProduct(oxide, metal == 'Zn' ? 'seng oksida' : 'besi oksida (magnetit)', 's', color: metal == 'Zn' ? 0xFFF8FAFC : 0xFF1F2937), const LabProduct('H2', 'gas hidrogen', 'g')], title: '$metal + uap air panas', type: 'Redoks', explanation: '$metal tidak bereaksi dengan air dingin, tetapi dapat bereaksi dengan UAP air panas (logam membara ±${metal == 'Zn' ? 400 : 500} °C) membentuk oksida logam dan gas hidrogen.', used: _heatUsed(c));
      }
      if (metal == 'Mg') return _none(rs, 'Sangat lambat dengan air dingin', 'Magnesium bereaksi sangat lambat dengan air dingin (hanya beberapa gelembung setelah berhari-hari). Dengan air panas (≥ 70 °C) reaksinya jelas.', tip: _heatTip(70));
      if (metal == 'Fe') return _none(rs, 'Tidak bereaksi cepat', 'Besi tidak bereaksi langsung dengan air murni. Perkaratan membutuhkan AIR dan OKSIGEN sekaligus dan berlangsung berhari-hari.', tip: 'Untuk karat, keduanya (H₂O dan O₂) harus hadir; untuk reaksi cepat, panaskan (uap air).');
      return _none(rs, 'Logam tidak bereaksi dengan air', '$metal berada di kanan ${rM > _rank('H') ? 'hidrogen' : 'Mg'} pada deret Volta, sehingga tidak mampu mendesak hidrogen dari air.', tip: 'Logam yang bereaksi dengan air dingin: K, Na, Ca, Ba.');
    }
    // logam + oksigen
    if (o.id == 'O2') {
      const Map<String, String> oxides = {'Mg': 'MgO', 'Ca': 'CaO', 'Na': 'Na2O', 'K': 'K2O', 'Zn': 'ZnO', 'Al': 'Al2O3', 'Cu': 'CuO', 'Fe': 'Fe2O3'};
      final String? ox = oxides[metal];
      if (ox == null) return _none(rs, 'Logam mulia tidak teroksidasi', '$metal adalah logam mulia: tidak bereaksi dengan oksigen, karena itu tetap berkilau selama ratusan tahun.');
      const Map<String, double> oxNeed = {'Mg': 600, 'Fe': 500, 'Cu': 300, 'Zn': 400, 'Al': 650, 'Ca': 300};
      final double need = oxNeed[metal] ?? 0;
      if (need > 0 && !_ignite(c, need)) return _none(rs, 'Perlu dipanaskan', 'Oksidasi $metal berlangsung sangat lambat pada suhu kamar. Panaskan sampai ±${need.round()} °C agar terbakar/teroksidasi jelas.', tip: _heatTip(need));
      final bool mg = metal == 'Mg';
      return _build(reactants: rs, products: [LabProduct(ox, metal == 'Fe' ? 'besi(III) oksida' : '${ChemIons.cations[m.cation]?.name ?? metal} oksida', 's', color: metal == 'Cu' ? 0xFF111827 : (metal == 'Fe' ? 0xFF9A3412 : 0xFFF8FAFC))], title: mg ? 'Pembakaran pita magnesium' : 'Oksidasi $metal', type: 'Sintesis / Oksidasi', explanation: mg ? 'Magnesium terbakar dengan cahaya putih sangat terang (dulu dipakai pada lampu kilat kamera) dan berubah menjadi abu putih MgO.' : '$metal bereaksi dengan oksigen membentuk oksida ${ChemistryData.prettyFormula(ox)}.', deltaH: mg ? 'ΔH = −1.203 kJ' : '', heat: 1, flameColor: mg ? 0xFFFFFFFF : _flame[metal], lightFlash: mg, used: need > 0 ? _igniteUsed(c, need) : const {}, safety: mg ? 'Jangan menatap langsung nyala magnesium.' : '');
    }
    // logam + klorin
    if (o.id == 'Cl2') {
      const Map<String, String> ch = {'Na': 'NaCl', 'K': 'KCl', 'Mg': 'MgCl2', 'Ca': 'CaCl2', 'Al': 'AlCl3', 'Zn': 'ZnCl2', 'Fe': 'FeCl3', 'Cu': 'CuCl2'};
      final String? p = ch[metal];
      if (p == null) return _none(rs, 'Tidak bereaksi berarti', '$metal sangat tahan terhadap klorin pada kondisi ini.');
      return _build(reactants: rs, products: [LabProduct(p, '${metal == 'Fe' ? 'besi(III)' : (ChemIons.cations[m.cation]?.name ?? metal)} klorida', 's', color: metal == 'Fe' ? 0xFF92400E : 0xFFF8FAFC)], title: metal == 'Na' ? 'Natrium + klorin → garam dapur' : '$metal + klorin', type: 'Sintesis (redoks)', explanation: metal == 'Na' ? 'Contoh paling terkenal: logam yang meledak di air dan gas beracun bergabung menjadi garam dapur yang aman dimakan. Na melepas 1 elektron ke Cl sehingga terbentuk ion Na⁺ dan Cl⁻ (ikatan ion).' : '$metal melepas elektron kepada klorin membentuk garam klorida.', heat: 1, flameColor: _flame[metal] ?? 0xFFFDE68A, lightFlash: metal == 'Na', extraObs: const ['Warna kuning-hijau gas klorin hilang', 'Terbentuk asap/padatan putih'], used: c.intersection({LabCondition.panas}), safety: 'Klorin beracun — lemari asam wajib.');
    }
    // logam + asam / garam (pendesakan)
    if ((o.kind == 'acid' || o.kind == 'salt') && o.cation != null && o.anion != null && o.state != 's') {
      final ChemIon target = ChemIons.cations[o.cation]!;
      final String tMetal = target.formula; // H, Cu, Ag, Zn, ...
      if (_frozen) return _frozenResult(rs);
      if (_waterReactiveCold.contains(metal) && o.kind == 'salt') {
        return _none(rs, 'Logam bereaksi dengan airnya dulu', '$metal sangat reaktif sehingga lebih dulu bereaksi dengan AIR dalam larutan (membentuk ${metal}OH dan H₂), bukan mendesak ${target.formula}. Hasil akhirnya bisa berupa endapan hidroksida.', tip: 'Untuk melihat pendesakan logam yang rapi, pakai Zn atau Fe dengan larutan CuSO₄.');
      }
      final int rT = _rank(tMetal);
      if (rM < rT) {
        // pendesakan
        final ChemIon newCat = ChemIons.cations[m.cation]!;
        final ChemIon an = ChemIons.anions[o.anion]!;
        final String salt = ChemIons.compose(newCat, an);
        final bool fromAcid = tMetal == 'H';
        final List<LabProduct> prods = [
          LabProduct(salt, ChemIons.nameOf(newCat, an), 'aq', color: newCat.aqColor != null ? (0xCC000000 | (newCat.aqColor! & 0xFFFFFF)) : 0x26BAE6FD),
          fromAcid ? const LabProduct('H2', 'gas hidrogen', 'g') : LabProduct(tMetal, target.name.replaceAll(RegExp(r'\(.*\)'), ''), 's', color: tMetal == 'Cu' ? 0xFFC2703D : (tMetal == 'Ag' ? 0xFFE2E8F0 : 0xFF6B7280)),
        ];
        final String chM = newCat.charge == 1 ? '⁺' : (newCat.charge == 2 ? '²⁺' : '³⁺');
        final String chT = target.charge == 1 ? '⁺' : (target.charge == 2 ? '²⁺' : '³⁺');
        final String net = fromAcid ? '$metal(s) + ${newCat.charge == 1 ? '' : newCat.charge}H⁺(aq) → $metal$chM(aq) + ${newCat.charge == 2 ? '' : '${newCat.charge}/2 '}H₂(g)' : '$metal(s) + $tMetal$chT(aq) → $metal$chM(aq) + $tMetal(s)';
        final bool blueFades = tMetal == 'Cu';
        return _build(
          reactants: rs,
          products: prods,
          title: fromAcid ? '$metal larut dalam ${o.name.split(' ').take(2).join(' ').toLowerCase()}' : '$metal mendesak $tMetal dari larutannya',
          type: fromAcid ? 'Redoks (logam + asam)' : 'Redoks (reaksi pendesakan)',
          explanation: fromAcid
              ? '$metal berada di KIRI H pada deret Volta (lebih mudah teroksidasi), sehingga mampu mendesak H⁺ dari asam menjadi gas H₂. Logam larut sebagai ion $metal$chM. ${metal == 'Fe' ? 'Besi membentuk Fe²⁺ yang berwarna hijau pucat.' : ''}${metal == 'Al' ? ' Awalnya lambat karena lapisan pelindung Al₂O₃.' : ''}'
              : '$metal lebih reaktif (di kiri $tMetal pada deret Volta), sehingga $metal melepas elektron kepada ion $tMetal$chT. $metal larut, sedangkan $tMetal mengendap sebagai logam. ${blueFades ? 'Warna biru ion Cu²⁺ memudar.' : ''}',
          netIonic: net,
          heat: 1,
          extraObs: [if (blueFades) 'Warna biru larutan memudar', if (fromAcid && (metal == 'Mg' || metal == 'Zn')) 'Gas H₂ menyala dengan bunyi "pop" bila didekati api'],
          phAfter: fromAcid ? 5 : 6,
          solutionAfter: blueFades ? (metal == 'Fe' ? 0x999BD5A0 : 0x26BAE6FD) : null,
          deltaH: (metal == 'Zn' && tMetal == 'Cu') ? 'ΔH ≈ −218 kJ' : ((metal == 'Mg' && fromAcid) ? 'ΔH ≈ −467 kJ' : ''),
        );
      }
      // tidak cukup reaktif
      return _none(rs, '$metal tidak mampu mendesak $tMetal', 'Pada deret Volta ($metal di kanan $tMetal), $metal KURANG reaktif dibanding ${tMetal == 'H' ? 'hidrogen' : tMetal}. Jadi $metal tidak bisa melepas elektron ke ion ${tMetal == 'H' ? 'H⁺' : tMetal}. ${metal == 'Cu' && tMetal == 'H' ? 'Itulah sebabnya peralatan masak dari tembaga tahan terhadap cuka.' : ''}',
          tip: tMetal == 'H' ? 'Logam di kiri H (Mg, Al, Zn, Fe) bereaksi dengan HCl. Tembaga hanya larut dalam asam oksidator seperti HNO₃.' : 'Balik pasangannya: ${tMetal == 'Zn' ? 'Zn + CuSO₄' : '$tMetal yang lebih reaktif'} akan bereaksi.');
    }
    if (o.kind == 'metal') {
      return _none(rs, 'Hanya campuran logam', 'Dua logam padat tidak bereaksi pada suhu kamar. Bila dilebur bersama, keduanya dapat membentuk paduan (aloi) seperti kuningan (Cu–Zn) — tetapi itu campuran, bukan senyawa baru.');
    }
    return null;
  }

  // --------------------------------------------------------------------------
  // PERTUKARAN ION (METATESIS)
  // --------------------------------------------------------------------------
  static LabResult _frozenResult(List<LabSpecies> rs) => _none(
        rs,
        'Larutan membeku — reaksi terhenti',
        'Pada ${_T.round()} °C larutan berair membeku menjadi padatan. Ion-ion terkunci di kisi es sehingga tidak dapat bergerak, bertemu, dan bertukar pasangan. Reaksi baru berlangsung setelah larutan mencair.',
        tip: 'Naikkan suhu di atas 0 °C.',
        obs: const ['Isi labu berupa padatan es', 'Tidak ada gelembung atau endapan'],
      );

  static LabResult _metathesis(LabSpecies a, LabSpecies b, Set<LabCondition> c) {
    if (_frozen) return _frozenResult([a, b]);
    final ChemIon c1 = ChemIons.cations[a.cation]!, a1 = ChemIons.anions[a.anion]!;
    final ChemIon c2 = ChemIons.cations[b.cation]!, a2 = ChemIons.anions[b.anion]!;
    if (c1.key == c2.key || a1.key == a2.key) {
      return _none([a, b], 'Ion sejenis — tidak ada pertukaran', '${a.pretty} dan ${b.pretty} memiliki ion yang sama, sehingga mencampurnya hanya menghasilkan campuran ion yang sama.', tip: _hint(a, b));
    }
    final List<LabProduct> prods = <LabProduct>[];
    final List<String> nets = <String>[];
    bool water = false, gas = false, ppt = false, weak = false;
    String? gasName;

    void pairUp(ChemIon cat, ChemIon an) {
      if (cat.key == 'H' && (an.key == 'OH' || an.key == 'O')) {
        prods.add(const LabProduct('H2O', 'air', 'l'));
        nets.add(an.key == 'OH' ? 'H⁺(aq) + OH⁻(aq) → H₂O(l)' : '2H⁺(aq) + O²⁻ → H₂O(l)');
        water = true;
        return;
      }
      if (cat.key == 'H' && (an.key == 'CO3' || an.key == 'HCO3')) {
        prods.add(const LabProduct('H2O', 'air', 'l'));
        prods.add(const LabProduct('CO2', 'gas karbon dioksida', 'g'));
        nets.add('${an.key == 'CO3' ? '2H⁺(aq) + CO₃²⁻' : 'H⁺(aq) + HCO₃⁻'} → H₂O(l) + CO₂(g)');
        gas = true;
        gasName = 'CO₂';
        return;
      }
      if (cat.key == 'H' && an.key == 'S') {
        prods.add(const LabProduct('H2S', 'gas hidrogen sulfida', 'g'));
        gas = true;
        gasName = 'H₂S (bau telur busuk)';
        return;
      }
      if (cat.key == 'NH4' && an.key == 'OH') {
        prods.add(const LabProduct('NH3', 'gas amonia', 'g'));
        prods.add(const LabProduct('H2O', 'air', 'l'));
        nets.add('NH₄⁺(aq) + OH⁻(aq) → NH₃(g) + H₂O(l)');
        gas = true;
        gasName = 'NH₃ (berbau tajam)';
        return;
      }
      if (cat.key == 'H' && an.key == 'CH3COO') {
        prods.add(const LabProduct('CH3COOH', 'asam asetat', 'aq'));
        weak = true;
        return;
      }
      final String f = ChemIons.compose(cat, an);
      final bool sol = ChemIons.soluble(cat.key, an.key);
      if (!sol) {
        ppt = true;
        final int col = ChemIons.precipitateColor(cat.key, an.key);
        prods.add(LabProduct(f, ChemIons.nameOf(cat, an), 's', color: col));
        String ch(int q) => q == 1 ? '⁺' : (q == 2 ? '²⁺' : (q == 3 ? '³⁺' : (q == -1 ? '⁻' : (q == -2 ? '²⁻' : '³⁻'))));
        final int g = ChemIons._gcd(cat.charge, an.charge.abs());
        final int nc = an.charge.abs() ~/ g, na = cat.charge ~/ g;
        nets.add('${nc > 1 ? nc : ''}${ChemistryData.prettyFormula(cat.formula)}${ch(cat.charge)}(aq) + ${na > 1 ? na : ''}${ChemistryData.prettyFormula(an.formula)}${ch(an.charge)}(aq) → ${ChemistryData.prettyFormula(f)}(s)');
      } else {
        prods.add(LabProduct(f, ChemIons.nameOf(cat, an), 'aq', color: cat.aqColor != null ? (0xCC000000 | (cat.aqColor! & 0xFFFFFF)) : 0x26BAE6FD));
      }
    }

    pairUp(c1, a2);
    pairUp(c2, a1);
    // asam kuat + garam asam lemah juga dianggap reaksi (terbentuk elektrolit lemah)
    if (!(water || gas || ppt || weak)) {
      return _none([a, b], 'Tidak terjadi reaksi — hanya campuran ion', 'Semua kemungkinan hasil pertukaran ion (${prods.map((p) => p.pretty).join(' dan ')}) mudah larut dalam air. Ion-ion ${ChemistryData.prettyFormula(c1.formula)}, ${ChemistryData.prettyFormula(a1.formula)}, ${ChemistryData.prettyFormula(c2.formula)}, dan ${ChemistryData.prettyFormula(a2.formula)} tetap bebas di larutan, jadi tidak ada zat baru (ion penonton semua).', tip: _hint(a, b));
    }
    String type;
    String title;
    String why;
    double ph = 7;
    int heat = 0;
    String dh = '';
    final bool acidBase = (a.kind == 'acid' && (b.kind == 'base' || b.kind == 'metalOxide')) || (b.kind == 'acid' && (a.kind == 'base' || a.kind == 'metalOxide'));
    if (acidBase) {
      final LabSpecies acid = a.kind == 'acid' ? a : b;
      final LabSpecies base = identical(acid, a) ? b : a;
      type = 'Netralisasi';
      title = base.kind == 'metalOxide' ? 'Oksida basa larut dalam asam' : 'Netralisasi asam–basa';
      why = base.kind == 'metalOxide'
          ? '${base.pretty} adalah oksida basa: ion O²⁻-nya mengikat H⁺ dari ${acid.pretty} menjadi air, sedangkan ion logamnya larut membentuk garam. ${base.id == 'CuO' ? 'Serbuk hitam CuO larut menjadi larutan biru CuSO₄/CuCl₂.' : ''}${base.id == 'Fe2O3' ? 'Karat larut menjadi larutan kuning kecokelatan (Fe³⁺) — prinsip pembersih karat.' : ''}'
          : 'Ion H⁺ dari asam bereaksi dengan ion OH⁻ dari basa membentuk air. Ion sisanya membentuk garam. Bila jumlah mol H⁺ = OH⁻, larutan menjadi netral (pH ≈ 7${acid.strong && base.strong ? '' : '; dengan asam/basa lemah pH akhir tidak tepat 7'}).';
      heat = 1;
      dh = base.kind == 'metalOxide' ? '' : (acid.strong && base.strong ? 'ΔH = −57,3 kJ per mol H₂O' : '');
      ph = acid.strong && base.strong ? 7 : (acid.strong ? 5.3 : 8.7);
      if (ppt) why += ' Selain itu terbentuk endapan karena garamnya tidak larut.';
    } else if (gas) {
      type = 'Pertukaran ion (terbentuk gas)';
      title = 'Terbentuk gas $gasName';
      why = 'Ion H⁺ dari asam bertemu ion karbonat/sulfida/amonium sehingga terbentuk zat yang tidak stabil dan terurai menjadi gas $gasName. Gas lepas dari larutan sehingga reaksi berjalan tuntas.';
      if (gasName == 'CO₂') why += ' Gas CO₂ dapat dibuktikan dengan air kapur yang menjadi keruh. Inilah yang terjadi saat cuka dicampur soda kue (gunung berapi mini).';
      heat = 0;
      ph = 6;
    } else if (ppt) {
      type = 'Pengendapan';
      final LabProduct pp = prods.firstWhere((p) => p.isPrecipitate);
      title = 'Terbentuk endapan ${_colorWord(pp.color)} ${pp.pretty}';
      why = 'Ion-ion bertukar pasangan. Pasangan ion ${pp.pretty} (${pp.name}) TIDAK LARUT dalam air menurut aturan kelarutan, sehingga keluar dari larutan sebagai endapan ${_colorWord(pp.color)}. Ion lain tetap larut sebagai ion penonton.';
      if (pp.formula == 'PbI2') why += ' Kristal kuning PbI₂ yang berkilau ini dikenal sebagai "hujan emas".';
      if (pp.formula == 'AgCl') why += ' Reaksi ini dipakai untuk menguji ion klorida dalam air.';
      if (pp.formula == 'BaSO4') why += ' BaSO₄ juga dipakai sebagai "bubur barium" untuk rontgen saluran pencernaan.';
    } else {
      type = 'Pertukaran ion';
      title = 'Terbentuk elektrolit lemah';
      why = 'Asam kuat mendesak asam lemah dari garamnya, sehingga terbentuk molekul asam lemah yang tidak terionisasi sempurna.';
      ph = 4;
    }
    return _build(reactants: [a, b], products: prods, title: title, type: type, explanation: why, netIonic: nets.isEmpty ? null : nets.join(';  '), deltaH: dh, heat: heat, phAfter: ph);
  }

  // --------------------------------------------------------------------------
  // AIR + ZAT LAIN
  // --------------------------------------------------------------------------
  static LabResult _waterWith(LabSpecies o, LabSpecies water, Set<LabCondition> c) {
    final List<LabSpecies> rs = [o, water];
    if (o.kind == 'acid') {
      return _none(rs, 'Pengenceran asam (tidak ada zat baru)', 'Asam hanya diencerkan: ion H⁺ menjadi lebih sedikit per liter sehingga pH naik sedikit.${o.id == 'H2SO4' ? ' Pengenceran H₂SO₄ melepas banyak panas — selalu tuangkan ASAM ke dalam AIR, jangan sebaliknya.' : ''}', obs: [o.id == 'H2SO4' ? 'Larutan menjadi hangat' : 'Tidak ada perubahan yang terlihat']);
    }
    if (o.kind == 'base' || o.kind == 'salt') {
      if (o.state == 's' && o.anion != null && o.cation != null && !ChemIons.soluble(o.cation!, o.anion!)) {
        return _none(rs, '${o.pretty} tidak larut dalam air', '${o.name} termasuk zat yang sukar larut, sehingga tetap berupa padatan di dasar wadah.', tip: o.id == 'CaCO3' ? 'CaCO₃ larut dalam asam: coba CaCO₃ + HCl.' : null);
      }
      return _none(rs, 'Zat larut (proses fisika)', '${o.name} larut dan terurai menjadi ion-ionnya di dalam air. Ini perubahan fisika (pelarutan), bukan reaksi pembentukan zat baru — air diuapkan, zatnya kembali.', obs: const ['Padatan/larutan tercampur rata', 'Tidak ada gas atau endapan']);
    }
    if (o.kind == 'organic') {
      return _none(rs, o.id == 'C2H5OH' ? 'Etanol bercampur sempurna' : 'Tidak bereaksi', o.id == 'C2H5OH' ? 'Etanol dan air bercampur dalam segala perbandingan karena sama-sama polar (ikatan hidrogen), tetapi tidak membentuk zat baru.' : '${o.pretty} tidak bereaksi dengan air pada kondisi ini.');
    }
    if (o.kind == 'nonmetal' && o.id != 'H2') {
      return _none(rs, 'Tidak bereaksi berarti', '${o.name} tidak bereaksi dengan air pada kondisi ini (hanya sedikit larut).${o.id == 'Cl2' ? ' Sebagian kecil Cl₂ larut membentuk air klorin yang bersifat pemutih.' : ''}');
    }
    if (o.kind == 'peroxide') return _none(rs, 'Pengenceran', 'H₂O₂ hanya diencerkan oleh air.');
    return _none(rs, 'Tidak bereaksi', '${o.pretty} tidak membentuk zat baru dengan air.');
  }

  // --------------------------------------------------------------------------
  // SATU ZAT + KONDISI (penguraian, elektrolisis, pembakaran di udara)
  // --------------------------------------------------------------------------
  static LabResult _single(LabSpecies a, Set<LabCondition> c) {
    final List<LabSpecies> rs = [a];
    switch (a.id) {
      case 'CaCO3':
        if (_heated(c, 840)) {
          return _build(reactants: rs, products: const [LabProduct('CaO', 'kapur tohor', 's', color: 0xFFF8FAFC), LabProduct('CO2', 'gas karbon dioksida', 'g')], title: 'Penguraian termal batu kapur', type: 'Penguraian (endoterm)', explanation: 'Pada ±840–900 °C, CaCO₃ terurai menjadi kapur tohor (CaO) dan CO₂. Proses ini dipakai di tanur pembuatan kapur dan semen.', deltaH: 'ΔH = +178 kJ', heat: -1, used: _heatUsed(c));
        }
        if (_tempMode && _T > 60) return _none(rs, 'Belum terurai', 'CaCO₃ stabil sampai ±840 °C. Pada ${_T.round()} °C batu kapur hanya ikut panas tanpa berubah.', tip: _heatTip(840));
        break;
      case 'NaHCO3':
        if (_heated(c, 80)) {
          return _build(reactants: rs, products: const [LabProduct('Na2CO3', 'natrium karbonat', 's', color: 0xFFF8FAFC), LabProduct('H2O', 'uap air', 'g'), LabProduct('CO2', 'gas karbon dioksida', 'g')], title: 'Soda kue dipanaskan', type: 'Penguraian (endoterm)', explanation: 'Mulai ±80 °C NaHCO₃ terurai dan melepaskan CO₂. Gas inilah yang membuat adonan kue mengembang di oven.', deltaH: 'ΔH ≈ +129 kJ', heat: -1, used: _heatUsed(c));
        }
        break;
      case 'H2O2':
        if (_has(c, LabCondition.katalis) || _heated(c, 60)) {
          final bool cat = _has(c, LabCondition.katalis);
          return _build(reactants: rs, products: const [LabProduct('H2O', 'air', 'l'), LabProduct('O2', 'gas oksigen', 'g')], title: 'Penguraian hidrogen peroksida', type: 'Penguraian (redoks)', explanation: 'H₂O₂ terurai menjadi air dan oksigen. ${cat ? 'Katalis MnO₂ (atau enzim katalase di hati/kentang) menurunkan energi aktivasi sehingga gelembung O₂ keluar sangat deras. MnO₂ sendiri tidak habis.' : 'Pemanasan mempercepat penguraian.'} Uji O₂: bara lidi menyala kembali.', deltaH: 'ΔH = −196 kJ', heat: 1, extraObs: const ['Bara lidi yang dimasukkan menyala kembali (uji O₂)'], used: _tempMode && _T >= 60 ? _heatUsed(c, {LabCondition.katalis}) : c.intersection({LabCondition.katalis, LabCondition.panas}));
        }
        return _none(rs, 'Terurai sangat lambat', 'Tanpa katalis, H₂O₂ terurai sangat perlahan (karena itu disimpan dalam botol gelap).', tip: 'Tambahkan MnO₂ sebagai zat kedua, aktifkan "Katalis", atau panaskan ≥ 60 °C. (Percikan api tidak menguraikan H₂O₂ — larutannya berair dan tidak mudah terbakar.)');
      case 'KClO3':
        if (_heated(c, _has(c, LabCondition.katalis) ? 150 : 400)) {
          return _build(reactants: rs, products: const [LabProduct('KCl', 'kalium klorida', 's', color: 0xFFF8FAFC), LabProduct('O2', 'gas oksigen', 'g')], title: 'Pembuatan oksigen di laboratorium', type: 'Penguraian', explanation: 'Kalium klorat dipanaskan (dipercepat katalis MnO₂) melepaskan gas oksigen. Ini cara klasik membuat O₂ di laboratorium sekolah.', extraObs: const ['Bara lidi menyala terang'], used: _heatUsed(c, {LabCondition.katalis}), safety: 'KClO₃ oksidator kuat — jangan dicampur bahan organik.');
        }
        break;
      case 'CuSO4·5H2O':
        if (_heated(c, 110)) {
          return _build(reactants: rs, products: const [LabProduct('CuSO4', 'tembaga(II) sulfat anhidrat', 's', color: 0xFFF1F5F9), LabProduct('H2O', 'uap air', 'g')], title: 'Kristal terusi kehilangan air kristal', type: 'Penguraian (dehidrasi)', explanation: 'Pemanasan melepas 5 molekul air kristal sehingga kristal biru berubah menjadi serbuk PUTIH CuSO₄ anhidrat. Bila ditetesi air, warnanya kembali biru — uji keberadaan air.', heat: -1, extraObs: const ['Kristal biru berubah menjadi serbuk putih', 'Embun air di mulut tabung'], used: _heatUsed(c));
        }
        break;
      case 'H2O':
        if (_has(c, LabCondition.listrik)) {
          return _build(reactants: rs, products: const [LabProduct('H2', 'gas hidrogen (katode)', 'g'), LabProduct('O2', 'gas oksigen (anode)', 'g')], title: 'Elektrolisis air', type: 'Penguraian (elektrolisis)', explanation: 'Arus listrik menguraikan air: di katode (−) terbentuk H₂, di anode (+) terbentuk O₂ dengan perbandingan volume 2 : 1. Air murni perlu sedikit elektrolit (mis. Na₂SO₄) agar menghantarkan listrik.', deltaH: 'ΔH = +572 kJ', heat: -1, extraObs: const ['Gelembung di kedua elektrode', 'Volume gas di katode dua kali anode'], used: {LabCondition.listrik});
        }
        if (_heated(c, 100)) return _none(rs, 'Air hanya mendidih', 'Pemanasan membuat air mendidih menjadi uap pada 100 °C — perubahan wujud (fisika), bukan reaksi kimia. Molekul H₂O tetap utuh.', obs: const ['Air mendidih dan menguap']);
        if (_tempMode && _T <= 0) return _none(rs, 'Air membeku menjadi es', 'Pada ${_T.round()} °C air membeku (titik beku 0 °C). Ini perubahan wujud (fisika): molekul H₂O tetap utuh, hanya tersusun rapi dalam kisi kristal heksagonal. Es lebih ringan dari air karena susunannya renggang.', obs: const ['Air berubah menjadi padatan es putih kebiruan']);
        break;
      case 'NaCl':
        if (_has(c, LabCondition.listrik)) {
          return _build(reactants: [a, _sp('H2O')], products: const [LabProduct('NaOH', 'natrium hidroksida', 'aq'), LabProduct('H2', 'gas hidrogen', 'g'), LabProduct('Cl2', 'gas klorin', 'g', color: 0x80B5E61D)], title: 'Elektrolisis larutan garam dapur', type: 'Elektrolisis', explanation: 'Di katode air direduksi menjadi H₂ dan OH⁻; di anode Cl⁻ dioksidasi menjadi Cl₂. Larutan sisa menjadi NaOH. Proses klor-alkali ini menghasilkan bahan pemutih dan soda api.', heat: -1, extraObs: const ['Gas kuning-hijau berbau di anode', 'PP di sekitar katode menjadi merah muda'], used: {LabCondition.listrik}, phAfter: 13);
        }
        break;
      case 'C6H12O6':
        if (_heated(c, 200)) {
          return _build(reactants: rs, products: const [LabProduct('C', 'karbon (arang gula)', 's', color: 0xFF111827), LabProduct('H2O', 'uap air', 'g')], title: 'Gula dipanaskan menjadi arang', type: 'Penguraian', explanation: 'Pemanasan kuat menguraikan glukosa menjadi karbon hitam dan uap air — bukti bahwa gula tersusun dari C, H, dan O.', heat: -1, extraObs: const ['Karamel cokelat lalu menghitam'], used: _heatUsed(c));
        }
        break;
    }
    // pembakaran di udara
    if ((a.kind == 'organic' || a.id == 'H2' || a.id == 'Mg' || a.id == 'S' || a.id == 'C') && (_has(c, LabCondition.percikan) || _heated(c, 150))) {
      final LabResult r = react(a, _sp('O2'), conditions: c);
      if (r.reacts) return r;
    }
    if (a.kind == 'metal' && _heated(c, 250)) {
      final LabResult r = react(a, _sp('O2'), conditions: c);
      if (r.reacts) return r;
    }
    return _none(rs, 'Belum ada perubahan', '${a.name} saja (tanpa zat lain) tidak mengalami perubahan kimia pada kondisi yang dipilih.', tip: _tempMode ? 'Pilih zat kedua, atau ubah suhu (CaCO₃ ≥ 840 °C, NaHCO₃ ≥ 80 °C, terusi ≥ 110 °C), Arus listrik (air, garam), Katalis (H₂O₂).' : 'Pilih zat kedua, atau coba kondisi: Dipanaskan (CaCO₃, NaHCO₃, terusi), Arus listrik (air, garam), Katalis (H₂O₂).');
  }

  // --------------------------------------------------------------------------
  /// Daftar contoh eksperimen menarik untuk tombol "Coba ini".
  static const List<List<String>> showcase = [
    ['H2O', 'H2', ''],
    ['H2', 'O2', 'percikan'],
    ['Na', 'H2O', ''],
    ['Zn', 'CuSO4', ''],
    ['Cu', 'AgNO3', ''],
    ['Mg', 'HCl', ''],
    ['Cu', 'HCl', ''],
    ['AgNO3', 'NaCl', ''],
    ['Pb(NO3)2', 'KI', ''],
    ['CuSO4', 'NaOH', ''],
    ['FeCl3', 'NaOH', ''],
    ['HCl', 'NaOH', ''],
    ['CaCO3', 'HCl', ''],
    ['NaHCO3', 'CH3COOH', ''],
    ['CO2', 'Ca(OH)2', ''],
    ['CaO', 'H2O', ''],
    ['H2O2', 'MnO2', ''],
    ['CH4', 'O2', 'percikan'],
    ['Amilum', 'I2', ''],
    ['C6H12O6', 'Benedict', 't=90'],
    ['Protein', 'Biuret', ''],
    ['NaCl', 'CuSO4', ''],
    ['H2O', '', 't=-10'],
    ['H2O', '', 'listrik'],
    ['CaCO3', '', 't=900'],
    ['NaHCO3', '', 't=120'],
    ['Mg', 'O2', 't=650'],
    ['Fe', 'S', 't=350'],
    ['HCl', 'NaOH', 't=-10'],
  ];

  /// Suhu dari teks kondisi "t=900" (null bila tidak ada).
  static double? parseTemperature(String s) {
    for (final String p in s.split(',')) {
      final String t = p.trim();
      if (t.startsWith('t=')) return double.tryParse(t.substring(2));
    }
    return null;
  }

  /// Ringkasan kondisi untuk label (mis. "900 °C · Katalis").
  static String describeSetup(String s) {
    final List<String> parts = <String>[];
    final double? t = parseTemperature(s);
    if (t != null) parts.add('${t.round()} °C');
    for (final LabCondition c in parseConditions(s)) {
      parts.add(c.label);
    }
    return parts.join(' · ');
  }

  static Set<LabCondition> parseConditions(String s) {
    final Set<LabCondition> out = <LabCondition>{};
    for (final String p in s.split(',')) {
      final String t = p.trim();
      for (final LabCondition c in LabCondition.values) {
        if (c.name == t) out.add(c);
      }
    }
    return out;
  }

  /// Pemetaan dari simbol 3D lama (H, O, H2O, Na, ...) ke zat rak lab.
  static LabSpecies? fromLegacySymbol(String sym) {
    const Map<String, String> m = {'H': 'H2', 'O': 'O2', 'N': 'N2', 'Cl': 'Cl2', 'C': 'C', 'S': 'S'};
    return LabShelf.find(m[sym] ?? sym);
  }
}

// ----------------------------------------------------------------------------
// FISIKA ZAT PADA SUHU TERTENTU (wujud, titik leleh/didih, warna, pijar)
// ----------------------------------------------------------------------------
class LabPhase {
  final String state; // s l g
  final String label;
  final String note;
  final int color; // warna tampilan zat pada suhu ini (ARGB)
  final double glow; // 0..1 cahaya pijar (benda panas)
  final bool frozen;
  final bool boiling;
  final bool melted;
  const LabPhase({required this.state, required this.label, required this.note, required this.color, this.glow = 0, this.frozen = false, this.boiling = false, this.melted = false});
}

class LabPhysics {
  /// [titik leleh, titik didih] dalam °C (9999 = terurai sebelum mendidih/meleleh).
  static const Map<String, List<double>> mpbp = {
    'H2O': [0, 100],
    'C2H5OH': [-114, 78],
    'H2': [-259, -253],
    'O2': [-218, -183],
    'N2': [-210, -196],
    'Cl2': [-101, -34],
    'Ar': [-189, -186],
    'CO2': [-78, -78],
    'SO2': [-72, -10],
    'CH4': [-182, -162],
    'C3H8': [-188, -42],
    'NO': [-164, -152],
    'NH3': [-78, -33],
    'HCl': [-114, -85],
    'H2S': [-86, -60],
    'Na': [98, 883],
    'K': [63, 759],
    'Ca': [842, 1484],
    'Mg': [650, 1090],
    'Al': [660, 2470],
    'Zn': [420, 907],
    'Fe': [1538, 2862],
    'Cu': [1085, 2562],
    'Ag': [962, 2162],
    'Au': [1064, 2856],
    'S': [115, 445],
    'C': [3642, 3642],
    'CaO': [2613, 2850],
    'MgO': [2852, 3600],
    'CuO': [1326, 9999],
    'Fe2O3': [1565, 9999],
    'MnO2': [535, 9999],
    'CaCO3': [840, 9999],
    'NaHCO3': [80, 9999],
    'NH4Cl': [338, 9999],
    'KClO3': [356, 400],
    'CuSO4·5H2O': [110, 9999],
    'NaCl': [801, 1465],
    'KCl': [770, 1420],
    'C6H12O6': [146, 9999],
    'AgCl': [455, 1547],
    'PbI2': [402, 872],
    'BaSO4': [1580, 9999],
  };

  static double _sm(double a, double b, double x) {
    final double t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  /// Warna pijar benda panas (radiasi benda hitam, disederhanakan).
  static int glowColor(double t) {
    if (t < 650) return 0xFF7F1D1D; // merah tua
    if (t < 850) return 0xFFDC2626; // merah ceri
    if (t < 1050) return 0xFFF97316; // jingga
    if (t < 1250) return 0xFFFBBF24; // kuning
    return 0xFFFEF3C7; // putih kekuningan
  }

  static double glowAmount(double t) => _sm(480, 1150, t);

  static String glowName(double t) {
    if (t < 480) return '';
    if (t < 650) return 'merah tua redup';
    if (t < 850) return 'merah ceri';
    if (t < 1050) return 'jingga';
    if (t < 1250) return 'kuning';
    return 'putih menyilaukan';
  }

  static int _lerp(int a, int b, double t) {
    int ch(int sh) => (((a >> sh) & 0xFF) + ((((b >> sh) & 0xFF) - ((a >> sh) & 0xFF)) * t)).round().clamp(0, 255);
    return (ch(24) << 24) | (ch(16) << 16) | (ch(8) << 8) | ch(0);
  }

  static bool _aqueous(LabSpecies s) => s.state == 'aq' || s.kind == 'food' || s.kind == 'test' || s.kind == 'indicator';

  /// Wujud & penampilan zat rak pada suhu [t].
  static LabPhase of(LabSpecies s, double t) => ofFormula(s.formula, s.state, t, baseColor: s.color, aqueous: _aqueous(s), name: s.name);

  /// Wujud & penampilan zat berdasar rumus (dipakai juga untuk produk reaksi).
  static LabPhase ofFormula(String formula, String state, double t, {int baseColor = 0x26BAE6FD, bool? aqueous, String? name}) {
    final bool aq = aqueous ?? state == 'aq';
    final String nm = name ?? ChemistryData.prettyFormula(formula);
    final double glow = glowAmount(t);
    final String glowTxt = glow > 0.01 ? ' Benda berpijar ${glowName(t)} karena suhunya ${t.round()} °C.' : '';
    if (aq || formula == 'H2O') {
      final double mp = aq ? -2 : 0, bp = aq ? 101 : 100;
      if (t <= mp) {
        return LabPhase(state: 's', label: aq ? 'Larutan membeku' : 'Es (padat)', note: '$nm membeku pada ${t.round()} °C (titik beku ${aq ? '±−2 °C, sedikit di bawah 0 °C karena ada zat terlarut' : '0 °C'}). Partikel air terkunci dalam kisi kristal.', color: _lerp(baseColor | 0xCC000000, 0xFFE0F2FE, 0.65), frozen: true);
      }
      if (t >= bp) {
        return LabPhase(state: 'g', label: 'Mendidih → uap', note: '$nm mendidih pada ${bp.round()} °C: air berubah menjadi uap. ${aq ? 'Larutan makin pekat karena airnya menguap.' : 'Volume uap ±1.700× volume air cair.'}', color: baseColor, boiling: true);
      }
      return LabPhase(state: 'l', label: 'Cair', note: '$nm cair (titik beku ${mp.round()} °C, titik didih ±${bp.round()} °C).', color: baseColor);
    }
    final List<double>? d = mpbp[formula];
    if (d == null) {
      return LabPhase(state: state, label: _stateName(state), note: '$nm berwujud ${_stateName(state).toLowerCase()}.$glowTxt', color: baseColor, glow: state == 's' ? glow : 0);
    }
    final double mp = d[0], bp = d[1];
    final bool decomposes = bp >= 9999;
    if (t >= bp && !decomposes) {
      return LabPhase(state: 'g', label: state == 'g' ? 'Gas' : 'Menguap (gas)', note: state == 'g' ? '$nm berupa gas (titik didih ${bp.round()} °C).' : '$nm sudah melewati titik didihnya (${bp.round()} °C) sehingga menguap.', color: baseColor, boiling: state != 'g');
    }
    if (t >= mp) {
      if (decomposes) {
        return LabPhase(state: 's', label: 'Terurai', note: '$nm mulai terurai pada ±${mp.round()} °C (tidak meleleh biasa).$glowTxt', color: baseColor, glow: glow);
      }
      if (state == 'g') {
        return LabPhase(state: 'l', label: 'Mencair', note: '$nm mencair karena didinginkan di bawah titik didihnya (${bp.round()} °C).', color: baseColor | 0x99000000);
      }
      int col = baseColor;
      String extra = '';
      if (formula == 'S' && t >= 160) {
        col = 0xFF9A3412;
        extra = ' Di atas ±160 °C belerang cair menjadi kental dan berwarna merah-cokelat.';
      }
      return LabPhase(state: 'l', label: 'Meleleh (cair)', note: '$nm meleleh pada ${mp.round()} °C dan kini berupa cairan.$extra$glowTxt', color: col, glow: glow, melted: true);
    }
    // di bawah titik leleh
    if (state == 'g') {
      if (t <= mp) return LabPhase(state: 's', label: 'Membeku (padat)', note: '$nm membeku pada ${t.round()} °C (titik beku ${mp.round()} °C).', color: _lerp(baseColor | 0x88000000, 0xFFF1F5F9, 0.5), frozen: true);
    }
    return LabPhase(state: 's', label: 'Padat', note: '$nm padat (meleleh pada ${mp.round()} °C).$glowTxt', color: baseColor, glow: glow);
  }

  static String _stateName(String s) => const {'s': 'Padat', 'l': 'Cair', 'g': 'Gas', 'aq': 'Larutan'}[s] ?? s;

  /// Faktor laju reaksi relatif terhadap 25 °C (aturan kasar: ×2 tiap naik 10 °C).
  static double rateFactor(double t) => math.pow(2.0, ((t - 25.0) / 10.0).clamp(-6.0, 12.0)).toDouble();

  static String rateNote(double t) {
    if ((t - 25).abs() < 8) return 'Suhu kamar: laju reaksi normal.';
    final double f = rateFactor(t);
    if (f > 1) return 'Laju reaksi kira-kira ${f > 999 ? '>1000' : f.toStringAsFixed(f < 10 ? 1 : 0)}× lebih cepat daripada pada 25 °C (aturan kasar: 2× tiap naik 10 °C), karena partikel bergerak lebih cepat dan lebih sering bertumbukan dengan energi cukup.';
    return 'Laju reaksi melambat (±${(1 / f).toStringAsFixed(1)}× lebih lambat daripada pada 25 °C) karena partikel bergerak lebih pelan.';
  }
}
