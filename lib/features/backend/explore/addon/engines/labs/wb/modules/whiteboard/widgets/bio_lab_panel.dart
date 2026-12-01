// ============================================================================
// LAB BIOLOGI VIRTUAL — pintu masuk
// 16 kegiatan beranimasi + model 3D (tanaman, paramecium, DNA, organ tubuh)
// Memakai layar lab yang sama dengan Lab Fisika (SciLabPanel).
// ============================================================================

import 'package:material_ui/material_ui.dart';

import '../../../models/anatomy_models.dart';
import '../../../models/object_3d_models.dart';
import '../controllers/whiteboard_controller.dart';
import 'bio_lab_catalog.dart';
import 'physics_lab_panel.dart';

class BioLabPanel {
  static const Color accent = Color(0xFF10B981);

  static void _catalog3D(WhiteboardController c, Size screen, String id) {
    Remote3DModelEntry? entry;
    for (final Remote3DModelEntry e in default3DModelDefaults) {
      if (e.id == id) {
        entry = e;
        break;
      }
    }
    if (entry == null) {
      c.showCustomNotification('Model 3D "$id" tidak ditemukan di katalog.', isError: true);
      return;
    }
    c.add3DModelFromCatalogEntry(entry, screenSize: screen);
  }

  static void _anat(WhiteboardController c, Size s, String id) {
    final Remote3DModelEntry? e = AnatomyModels.byId(id);
    if (e != null) c.add3DModelFromCatalogEntry(e, screenSize: s);
  }

  /// Model yang bisa dibuka di penampil 3D di dalam lab.
  static List<Remote3DModelEntry> get viewerEntries {
    final List<Remote3DModelEntry> out = <Remote3DModelEntry>[...AnatomyModels.entries];
    for (final String id in const ['enlarged-neuron-cell', 'heart-with-major-blood-vessels', 'lungs-with-trachea-respiratory-system', 'digestive-tract', 'brain-with-spinal-cord', 'ear-anatomy-model', '03_dna_double_helix']) {
      for (final Remote3DModelEntry e in default3DModelDefaults) {
        if (e.id == id) out.add(e);
      }
    }
    return out;
  }

  static final List<SciLabModel> models = <SciLabModel>[
    SciLabModel('Impor file .glb ke papan', 'Model 3D dari perangkat (.glb, .gltf, .obj)', Icons.upload_file_rounded, (c, s) => c.pick3DModelFromComputer(screenSize: s)),
    SciLabModel('Jantung realistis', 'BodyParts3D: otot, koroner, katup', Icons.favorite_rounded, (c, s) => _anat(c, s, 'anat_heart_bp3d')),
    SciLabModel('Paru-paru realistis', 'Lobus paru & trakea', Icons.air_rounded, (c, s) => _anat(c, s, 'anat_lungs_bp3d')),
    SciLabModel('Otak realistis', 'Lobus, serebelum, batang otak', Icons.psychology_rounded, (c, s) => _anat(c, s, 'anat_brain_bp3d')),
    SciLabModel('Pencernaan realistis', 'Lambung, hati, pankreas, usus', Icons.restaurant_rounded, (c, s) => _anat(c, s, 'anat_digestive_bp3d')),
    SciLabModel('Ginjal realistis', 'Ginjal & kandung kemih', Icons.water_drop_rounded, (c, s) => _anat(c, s, 'anat_urinary_bp3d')),
    SciLabModel('Rangka realistis', '27 kelompok tulang', Icons.accessibility_new_rounded, (c, s) => _anat(c, s, 'anat_skeleton_bp3d')),
    SciLabModel('Tanaman tumbuh 3D', 'Biji → kecambah → tanaman berbunga (geser waktu)', Icons.local_florist_rounded, (c, s) => c.spawnPlantGrowthMorph()),
    SciLabModel('Paramecium 3D', 'Protozoa bersilia: pelikel, inti, vakuola', Icons.biotech_rounded, (c, s) => c.spawnParamecium3D()),
    SciLabModel('DNA heliks ganda', 'Pasangan basa A–T, G–C & rangka gula-fosfat', Icons.all_inclusive_rounded, (c, s) => _catalog3D(c, s, '03_dna_double_helix')),
    SciLabModel('Sel saraf (neuron)', 'Dendrit, badan sel, akson', Icons.hub_rounded, (c, s) => _catalog3D(c, s, 'enlarged-neuron-cell')),
    SciLabModel('Jantung & pembuluh besar', 'Sistem peredaran darah', Icons.favorite_rounded, (c, s) => _catalog3D(c, s, 'heart-with-major-blood-vessels')),
    SciLabModel('Paru-paru & trakea', 'Sistem pernapasan', Icons.air_rounded, (c, s) => _catalog3D(c, s, 'lungs-with-trachea-respiratory-system')),
    SciLabModel('Saluran pencernaan', 'Kerongkongan, lambung, usus', Icons.restaurant_rounded, (c, s) => _catalog3D(c, s, 'digestive-tract')),
    SciLabModel('Otak & sumsum tulang belakang', 'Sistem saraf pusat', Icons.psychology_rounded, (c, s) => _catalog3D(c, s, 'brain-with-spinal-cord')),
    SciLabModel('Saraf kranial', 'Saraf di bawah otak', Icons.account_tree_rounded, (c, s) => _catalog3D(c, s, 'cranial-nerves-under-the-brain')),
    SciLabModel('Sistem saraf tepi', 'Seluruh tubuh', Icons.accessibility_new_rounded, (c, s) => _catalog3D(c, s, 'full-body-peripheral-nervous-system-figure')),
    SciLabModel('Otot rangka', 'Lapisan otot superfisial seluruh tubuh', Icons.fitness_center_rounded, (c, s) => _catalog3D(c, s, 'full-body-muscular-system-superficial-layer')),
    SciLabModel('Telinga', 'Anatomi indra pendengaran', Icons.hearing_rounded, (c, s) => _catalog3D(c, s, 'ear-anatomy-model')),
    SciLabModel('Ginjal & saluran kemih', 'Sistem ekskresi', Icons.water_drop_rounded, (c, s) => _catalog3D(c, s, 'urinary-system-with-kidneys')),
  ];

  static final SciLabConfig config = SciLabConfig(
    title: 'Lab Biologi Virtual',
    icon: Icons.eco_rounded,
    accent: accent,
    create: BiologyLab.createAll,
    categoryColors: const {
      'Tumbuhan': Color(0xFF22C55E),
      'Sel & Molekuler': Color(0xFF2DD4BF),
      'Genetika & Evolusi': Color(0xFFA78BFA),
      'Ekologi': Color(0xFFFBBF24),
      'Tubuh Manusia': Color(0xFFF87171),
    },
    formulasTitle: 'Konsep & fakta kunci',
    searchHint: 'Cari: tanaman, sel, jantung…',
    cardEmoji: '🌿',
    models: const <SciLabModel>[], // [SKULHUB] tanpa papan: model 3D dibuka di penampil lab
    viewerEntries: viewerEntries,
    models3DByExperiment: const {
      'jantung': ['anat_heart_bp3d', 'heart-with-major-blood-vessels'],
      'pernapasan': ['anat_lungs_bp3d', 'lungs-with-trachea-respiratory-system'],
      'pencernaan': ['anat_digestive_bp3d', 'digestive-tract'],
      'impuls_saraf': ['anat_brain_bp3d', 'enlarged-neuron-cell', 'brain-with-spinal-cord'],
      'sintesis_protein': ['03_dna_double_helix'],
      'osmosis': ['anat_urinary_bp3d'],
    },
  );

  static Future<void> open(BuildContext context, WhiteboardController controller, {String? experimentId}) => SciLabPanel.open(context, controller, config, experimentId: experimentId);
}
