// ============================================================================
// LAB FISIKA — katalog percobaan
// ============================================================================

import 'physics_lab_core.dart';
import 'physics_lab_mechanics.dart';
import 'physics_lab_thermo_em.dart';
import 'physics_lab_waves.dart';

export 'physics_lab_core.dart';

class PhysicsLab {
  /// Semua percobaan (urutan tampil).
  static List<PhysExperiment> createAll() => <PhysExperiment>[
        GerakLurusExp(),
        ParabolaExp(),
        BidangMiringExp(),
        MelingkarExp(),
        BandulExp(),
        PegasExp(),
        TumbukanExp(),
        ArchimedesExp(),
        GelombangExp(),
        DopplerExp(),
        OptikExp(),
        SnelliusExp(),
        KalorExp(),
        GasExp(),
        RangkaianExp(),
        InduksiExp(),
        FotolistrikExp(),
      ];

  /// Daftar ringkas (id, judul, bab) untuk menu luncur.
  static List<List<String>> catalog() => createAll().map((e) => [e.id, e.title, e.category, e.subtitle]).toList();
}
