// ============================================================================
// [SKULHUB] Versi ringkas whiteboard_pro_extensions.dart untuk lab addon.
// Hanya fungsi yang dipakai Lab Kimia; menaruh objek ke papan diganti salin teks.
// ============================================================================

import 'package:material_ui/material_ui.dart';

import '../../../utils/chem/chem_lab_engine.dart';
import 'whiteboard_controller.dart';

/// Kunci molekul yang punya model 3D di Dynamic3DLoader.createChemistryMoleculeModel.
const Set<String> kPro3DMoleculeKeys = {'H2O', 'H2O2', 'CO2', 'CO', 'CH4', 'NH3', 'NaCl', 'KCl', 'HCl', 'NaOH', 'MgO', 'CaO', 'CuO', 'ZnO', 'FeS', 'Fe2O3', 'Al2O3', 'CaCO3', 'SO2', 'H2SO4', 'CuSO4', 'ZnCl2', 'CaCl2', 'MgCl2', 'H2', 'O2', 'N2', 'Cl2'};

String _proWrap(String text, int width) {
  final StringBuffer out = StringBuffer();
  for (final String para in text.split('\n')) {
    int col = 0;
    final List<String> words = para.split(' ');
    for (int i = 0; i < words.length; i++) {
      final String w = words[i];
      if (col > 0 && col + 1 + w.length > width) {
        out.write('\n');
        col = 0;
      } else if (i > 0) {
        out.write(' ');
        col++;
      }
      out.write(w);
      col += w.length;
    }
    out.write('\n');
  }
  return out.toString().trimRight();
}

extension WhiteboardProTools on WhiteboardController {
  String? proChem3DKeyFor(LabResult r) {
    if (!r.reacts) return null;
    final List<LabProduct> ps = List<LabProduct>.from(r.products);
    ps.sort((a, b) => (a.formula == 'H2O' ? 1 : 0).compareTo(b.formula == 'H2O' ? 1 : 0));
    for (final LabProduct p in ps) {
      if (kPro3DMoleculeKeys.contains(p.formula)) return p.formula;
    }
    return null;
  }

  String proChemCardText(LabResult r) {
    final StringBuffer b = StringBuffer();
    b.writeln('${r.reacts ? '⚗️' : '⛔'} ${r.title}');
    b.writeln(r.equation);
    if (r.netIonic != null) b.writeln('Ion bersih: ${r.netIonic}');
    if (r.reacts && r.products.isNotEmpty) b.writeln('Terbentuk: ${r.products.map((p) => '${p.pretty} (${p.name})').join(', ')}');
    if (r.deltaH.isNotEmpty) b.writeln('${r.heat > 0 ? 'Eksoterm' : (r.heat < 0 ? 'Endoterm' : 'Entalpi')}: ${r.deltaH}');
    if (r.observations.isNotEmpty) b.writeln('Pengamatan: ${r.observations.join('; ')}');
    b.writeln(r.explanation);
    if (r.tip != null) b.writeln('💡 ${r.tip}');
    return _proWrap(b.toString().trim(), 58);
  }

  void proInsertChemLabCard(LabResult r, Size screen, {Offset? at}) => proInsertText(proChemCardText(r), screen, at: at);

  /// Menaruh model 3D produk di papan — tidak tersedia di Skulhub.
  void proSpawnChemProduct3D(LabResult r, Size screen, {Offset? at}) {}
}
