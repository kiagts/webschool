// ============================================================================
// LAB BIOLOGI — DAFTAR KEGIATAN
// (tanpa dependensi controller agar mudah diuji)
// ============================================================================

import 'bio_lab_cells.dart';
import 'bio_lab_genetics_ecology.dart';
import 'bio_lab_human.dart';
import 'bio_lab_plants.dart';
import 'physics_lab_core.dart';

export 'physics_lab_core.dart';

class BiologyLab {
  static List<PhysExperiment> createAll() => <PhysExperiment>[
        // Tumbuhan
        PertumbuhanTanamanExp(),
        FotosintesisExp(),
        JaringanTumbuhanExp(),
        // Sel & molekuler
        StrukturSelExp(),
        OsmosisExp(),
        EnzimExp(),
        PembelahanSelExp(),
        SintesisProteinExp(),
        // Genetika & evolusi
        MendelExp(),
        SeleksiAlamExp(),
        // Ekologi
        PredatorMangsaExp(),
        BakteriExp(),
        // Tubuh manusia
        JantungExp(),
        PernapasanExp(),
        ImpulsSarafExp(),
        PencernaanExp(),
      ];

  static List<List<String>> catalog() => createAll().map((e) => [e.id, e.title, e.category, e.subtitle]).toList();
}
