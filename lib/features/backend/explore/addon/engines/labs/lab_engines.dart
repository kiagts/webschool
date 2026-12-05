// ============================================================================
// ENGINE LAB BAWAAN — Fisika (physics_sim) · Biologi (bio_lab) ·
// Kimia (chem_lab) · Bahasa Inggris (english_grammar)
// Kode simulasi = kode lab aplikasi papan tulis (folder wb/), dibuka dari
// beranda lab sesuai materi bawaan yang diaktifkan superadmin.
// ============================================================================

import 'package:material_ui/material_ui.dart';

export 'history_lab.dart' show HistoryLabEngine;
export 'math_lab.dart' show MathLabEngine;

import '../engine_api.dart';
import 'chem_tools.dart';
import 'lab_catalog.dart';
import 'lab_home.dart';
import 'wb/modules/whiteboard/controllers/whiteboard_controller.dart';
import 'wb/modules/whiteboard/widgets/bio_lab_panel.dart';
import 'wb/modules/whiteboard/widgets/chem_lab_panel.dart';
import 'wb/modules/whiteboard/widgets/english_lab_panel.dart';
import 'wb/modules/whiteboard/widgets/physics_lab_panel.dart';

// ---------------------------------------------------------------- FISIKA
class PhysicsLabEngine extends StatelessWidget {
  final AddonEngineContext ctx;
  const PhysicsLabEngine({super.key, required this.ctx});

  static const LabSpec spec = LabSpec(
    engine: 'physics_sim',
    title: 'Lab Fisika',
    subtitle: 'Simulasi beranimasi: atur parameter, amati grafik & rumus secara langsung',
    icon: Icons.speed_rounded,
    color: Color(0xFF3B82F6),
    categoryColors: {
      'Mekanika': Color(0xFF3B82F6),
      'Gelombang & Optik': Color(0xFF06B6D4),
      'Termodinamika': Color(0xFFF97316),
      'Listrik & Magnet': Color(0xFFEAB308),
      'Fisika Modern': Color(0xFF8B5CF6),
    },
    categoryIcons: {
      'Mekanika': Icons.sports_baseball_rounded,
      'Gelombang & Optik': Icons.waves_rounded,
      'Termodinamika': Icons.local_fire_department_rounded,
      'Listrik & Magnet': Icons.bolt_rounded,
      'Fisika Modern': Icons.flare_rounded,
    },
  );

  @override
  Widget build(BuildContext context) => LabHome(
        ctx: ctx,
        spec: spec,
        open: (c, wb, i) => SciLabPanel.open(c, wb, SciLabConfig.physics, experimentId: i.id),
        openPreset: (c, wb, exp, m) => SciLabPanel.open(c, wb, SciLabConfig.physics, experimentId: exp),
      );
}

// ---------------------------------------------------------------- BIOLOGI
class BiologyLabEngine extends StatelessWidget {
  final AddonEngineContext ctx;
  const BiologyLabEngine({super.key, required this.ctx});

  static const LabSpec spec = LabSpec(
    engine: 'bio_lab',
    title: 'Lab Biologi',
    subtitle: 'Percobaan beranimasi tumbuhan, sel, genetika, ekologi, tubuh manusia & model anatomi 3D',
    icon: Icons.eco_rounded,
    color: Color(0xFF10B981),
    categoryColors: {
      'Tumbuhan': Color(0xFF22C55E),
      'Sel & Molekuler': Color(0xFF14B8A6),
      'Genetika & Evolusi': Color(0xFF8B5CF6),
      'Ekologi': Color(0xFFEAB308),
      'Tubuh Manusia': Color(0xFFEF4444),
      'Model 3D': Color(0xFF0EA5E9),
    },
    categoryIcons: {
      'Tumbuhan': Icons.local_florist_rounded,
      'Sel & Molekuler': Icons.bubble_chart_rounded,
      'Genetika & Evolusi': Icons.account_tree_rounded,
      'Ekologi': Icons.forest_rounded,
      'Tubuh Manusia': Icons.favorite_rounded,
      'Model 3D': Icons.view_in_ar_rounded,
    },
  );

  static Future<void> _open(BuildContext c, WhiteboardController wb, String id) {
    if (id == 'anatomi_3d') return openModelViewer(c, wb, BioLabPanel.viewerEntries, accent: BioLabPanel.accent);
    return BioLabPanel.open(c, wb, experimentId: id);
  }

  @override
  Widget build(BuildContext context) => LabHome(
        ctx: ctx,
        spec: spec,
        open: (c, wb, i) => _open(c, wb, i.id),
        openPreset: (c, wb, exp, m) => _open(c, wb, exp),
      );
}

// ---------------------------------------------------------------- KIMIA
class ChemLabEngine extends StatelessWidget {
  final AddonEngineContext ctx;
  const ChemLabEngine({super.key, required this.ctx});

  static const LabSpec spec = LabSpec(
    engine: 'chem_lab',
    title: 'Lab Kimia',
    subtitle: 'Rak zat, reaksi lengkap dengan persamaan & pengamatan, tabel periodik, molekul 3D',
    icon: Icons.science_rounded,
    color: Color(0xFF8B5CF6),
    categoryColors: {
      'Laboratorium': Color(0xFF8B5CF6),
      'Jenis Reaksi': Color(0xFFEC4899),
      'Laju Reaksi': Color(0xFFF97316),
      'Elektrokimia': Color(0xFFEAB308),
      'Biokimia': Color(0xFF22C55E),
      'Materi': Color(0xFF06B6D4),
      'Struktur Atom': Color(0xFF3B82F6),
      'Stoikiometri': Color(0xFF64748B),
    },
    categoryIcons: {
      'Laboratorium': Icons.inventory_2_rounded,
      'Jenis Reaksi': Icons.local_fire_department_rounded,
      'Laju Reaksi': Icons.speed_rounded,
      'Elektrokimia': Icons.battery_charging_full_rounded,
      'Biokimia': Icons.restaurant_rounded,
      'Materi': Icons.water_drop_rounded,
      'Struktur Atom': Icons.blur_circular_rounded,
      'Stoikiometri': Icons.balance_rounded,
    },
  );

  /// Materi bawaan → zat A, zat B, kondisi (sama dengan contoh di mesin Lab Kimia).
  static const Map<String, List<String>> presets = {
    'rak_zat': ['', '', ''],
    'pembakaran': ['H2', 'O2', 'percikan'],
    'logam_air': ['Na', 'H2O', ''],
    'pendesakan': ['Zn', 'CuSO4', ''],
    'logam_asam': ['Mg', 'HCl', ''],
    'pengendapan': ['AgNO3', 'NaCl', ''],
    'netralisasi': ['HCl', 'NaOH', ''],
    'karbonat': ['CaCO3', 'HCl', ''],
    'katalis': ['H2O2', 'MnO2', ''],
    'dekomposisi': ['CaCO3', '', 't=900'],
    'elektrolisis': ['H2O', '', 'listrik'],
    'uji_makanan': ['Amilum', 'I2', ''],
    'wujud_zat': ['H2O', '', 't=-10'],
  };

  static Future<void> open(BuildContext c, WhiteboardController wb, String id, {Map<String, dynamic>? module}) {
    switch (id) {
      case 'tabel_periodik':
        return Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => LabSoftTheme(color: spec.color, child: const PeriodicTablePage())));
      case 'molekul_3d':
        return Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => LabSoftTheme(color: spec.color, child: const Molecule3DPage())));
      case 'penyetaraan':
        return Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => LabSoftTheme(color: spec.color, child: const BalancerPage())));
    }
    // preset guru boleh menulis zat sendiri: { "a": "Zn", "b": "HCl", "conditions": "t=60" }
    final List<String> p = presets[id] ?? const ['', '', ''];
    final String a = '${module?['a'] ?? p[0]}', b = '${module?['b'] ?? p[1]}', cond = '${module?['conditions'] ?? p[2]}';
    return ChemLabPanel.open(c, wb, a: a.isEmpty ? null : a, b: b.isEmpty ? null : b, conditions: cond, autoRun: a.isNotEmpty);
  }

  @override
  Widget build(BuildContext context) => LabHome(
        ctx: ctx,
        spec: spec,
        open: (c, wb, i) => open(c, wb, i.id),
        openPreset: (c, wb, exp, m) => open(c, wb, exp, module: m),
      );
}

// ---------------------------------------------------------------- LAB DINAMIS
/// Lab yang seluruh percobaannya berasal dari resep "lab_scene" di paket (zip).
class DynamicLabEngine extends StatelessWidget {
  final AddonEngineContext ctx;
  const DynamicLabEngine({super.key, required this.ctx});

  static const LabSpec spec = LabSpec(
    engine: 'dynamic_lab',
    title: 'Lab Interaktif',
    subtitle: 'Percobaan beranimasi: atur, seret, amati grafik dan alat ukurnya',
    icon: Icons.science_rounded,
    color: Color(0xFF6366F1),
  );

  @override
  Widget build(BuildContext context) => LabHome(ctx: ctx, spec: spec, open: (c, wb, i) async {});
}

// ---------------------------------------------------------------- BAHASA INGGRIS
class EnglishGrammarEngine extends StatelessWidget {
  final AddonEngineContext ctx;
  const EnglishGrammarEngine({super.key, required this.ctx});

  static const LabSpec spec = LabSpec(
    engine: 'english_grammar',
    title: 'Lab Bahasa Inggris',
    subtitle: 'Simulator tenses, grammar interaktif, plural kata apa saja, reading & speaking',
    icon: Icons.translate_rounded,
    color: Color(0xFFF97316),
    categoryColors: {'Tenses': Color(0xFFF97316), 'Grammar': Color(0xFF14B8A6), 'Kosakata': Color(0xFFF59E0B), 'Skills': Color(0xFFE11D48)},
    categoryIcons: {'Tenses': Icons.timeline_rounded, 'Grammar': Icons.spellcheck_rounded, 'Kosakata': Icons.style_rounded, 'Skills': Icons.record_voice_over_rounded},
  );

  /// Materi bawaan → (bagian lab, tab grammar).
  static const Map<String, List<int>> sections = {
    'tense_simulator': [2, -1],
    'tense_timeline': [3, 0],
    'sentence_builder': [3, 1],
    'passive': [3, 2],
    'plural': [3, 3],
    'verb_forms': [3, 4],
    'preposition': [3, 5],
    'comparison': [3, 6],
    'vocab': [0, -1],
    'games': [1, -1],
    'reading': [4, -1],
    'speaking': [5, -1],
  };

  static Future<void> open(BuildContext c, WhiteboardController wb, LabItem i) {
    final List<int> s = sections[i.id] ?? const [0, -1];
    wb.initialSub = s[1] >= 0 ? s[1] : null;
    return EnglishLabPanel.open(c, wb, section: s[0]);
  }

  @override
  Widget build(BuildContext context) => LabHome(ctx: ctx, spec: spec, open: open);
}
