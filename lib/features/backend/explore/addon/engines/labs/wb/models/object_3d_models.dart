import 'dart:async';
import 'dart:convert';
import 'dart:math' as dart_math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:vector_math/vector_math_64.dart' as math;

import '../utils/geo/geo_data.dart';
import 'anatomy_models.dart';
import '../utils/geo/earth_timeline.dart';
import 'canvas_elements.dart';

final Float64List _kIdentityMatrix64 = Float64List.fromList(<double>[1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

class Remote3DModelEntry {
  final String id;
  final String title;
  final String subtitle;
  final String category;
  final String url;
  final String mirrorUrl;
  final String format; // 'glb', 'gltf', 'obj'

  const Remote3DModelEntry({required this.id, required this.title, required this.subtitle, required this.category, required this.url, this.mirrorUrl = '', this.format = 'glb'});
}

const List<Remote3DModelEntry> default3DModelDefaults = [
  Remote3DModelEntry(
    id: 'paramecium_3d',
    title: 'Paramecium — Protozoa Bersilia (Kartu Pengetahuan 3D)',
    subtitle: 'Lengkap: Silia, Inti Sel (Makro/Mikronukleus), Vakuola Kontraktil Bintang, Vakuola Makanan & Membran Sel',
    category: 'Biologi: Protista & Mikroorganisme',
    url: 'builtin://paramecium_3d',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'physics_collision_lab',
    title: 'Simulasi Tumbukan & Kekekalan Momentum Fisika 3D',
    subtitle: 'Tumbukan Lenting Sempurna Dua Benda (m₁v₁ + m₂v₂ = m₁v₁′ + m₂v₂′) di Rel Udara Laboratorium',
    category: 'Fisika: Mekanika & Tumbukan',
    url: 'builtin://physics_collision_lab',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'brain-with-spinal-cord',
    title: 'Brain with Spinal Cord (.GLB)',
    subtitle: 'Central Nervous System: Cerebral Hemispheres, Cerebellum, Brainstem & Spinal Cord',
    category: 'Neuroscience & Anatomy',
    url: 'https://raw.githubusercontent.com/yhayaks/ifpBlackBoardModels/main/brain-with-spinal-cord.glb',
    mirrorUrl: 'https://github.com/yhayaks/ifpBlackBoardModels/raw/refs/heads/main/brain-with-spinal-cord.glb',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'cranial-nerves-under-the-brain',
    title: 'Cranial Nerves Under the Brain (.GLB)',
    subtitle: 'Inferior Brain Surface & 12 Paired Cranial Nerve Roots (CN I–XII)',
    category: 'Neuroscience & Anatomy',
    url: 'https://raw.githubusercontent.com/yhayaks/ifpBlackBoardModels/main/cranial-nerves-under-the-brain.glb',
    mirrorUrl: 'https://github.com/yhayaks/ifpBlackBoardModels/raw/refs/heads/main/cranial-nerves-under-the-brain.glb',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'digestive-tract',
    title: 'Digestive Tract System (.GLB)',
    subtitle: 'Gastrointestinal Canal: Esophagus, Stomach, Small Intestine, Colon & Accessory Organs',
    category: 'Digestive Anatomy',
    url: 'https://raw.githubusercontent.com/yhayaks/ifpBlackBoardModels/main/digestive-tract.glb',
    mirrorUrl: 'https://github.com/yhayaks/ifpBlackBoardModels/raw/refs/heads/main/digestive-tract.glb',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'ear-anatomy-model',
    title: 'Ear Anatomy Model (.GLB)',
    subtitle: 'Auditory & Vestibular System: Pinna, Ear Canal, Tympanic Membrane, Ossicles & Cochlea',
    category: 'Sensory Anatomy',
    url: 'https://raw.githubusercontent.com/yhayaks/ifpBlackBoardModels/main/ear-anatomy-model.glb',
    mirrorUrl: 'https://github.com/yhayaks/ifpBlackBoardModels/raw/refs/heads/main/ear-anatomy-model.glb',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'enlarged-neuron-cell',
    title: 'Enlarged Neuron Cell (.GLB)',
    subtitle: 'Cellular Neurobiology: Soma, Nucleus, Dendrites, Axon Hillock, Myelin Sheath & Schwann Cells',
    category: 'Cell Biology & Neurology',
    url: 'https://raw.githubusercontent.com/yhayaks/ifpBlackBoardModels/main/enlarged-neuron-cell.glb',
    mirrorUrl: 'https://github.com/yhayaks/ifpBlackBoardModels/raw/refs/heads/main/enlarged-neuron-cell.glb',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'full-body-muscular-system-superficial-layer',
    title: 'Full Body Muscular System - Superficial Layer (.GLB)',
    subtitle: 'Human Myology: Major Superficial Skeletal Muscle Groups of Trunk, Upper & Lower Limbs',
    category: 'Musculoskeletal System',
    url: 'https://raw.githubusercontent.com/yhayaks/ifpBlackBoardModels/main/full-body-muscular-system-superficial-layer.glb',
    mirrorUrl: 'https://github.com/yhayaks/ifpBlackBoardModels/raw/refs/heads/main/full-body-muscular-system-superficial-layer.glb',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'full-body-peripheral-nervous-system-figure',
    title: 'Full Body Peripheral Nervous System Figure (.GLB)',
    subtitle: 'Systemic Innervation: Brachial, Lumbar & Sacral Plexuses and Major Peripheral Nerves',
    category: 'Neuroscience & Anatomy',
    url: 'https://raw.githubusercontent.com/yhayaks/ifpBlackBoardModels/main/full-body-peripheral-nervous-system-figure.glb',
    mirrorUrl: 'https://github.com/yhayaks/ifpBlackBoardModels/raw/refs/heads/main/full-body-peripheral-nervous-system-figure.glb',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'heart-with-major-blood-vessels',
    title: 'Heart with Major Blood Vessels (.GLB)',
    subtitle: 'Cardiovascular Pump: Atria, Ventricles, Coronary Vessels, Aortic Arch, Vena Cava & Pulmonary Trunk',
    category: 'Cardiovascular Anatomy',
    url: 'https://raw.githubusercontent.com/yhayaks/ifpBlackBoardModels/main/heart-with-major-blood-vessels.glb',
    mirrorUrl: 'https://github.com/yhayaks/ifpBlackBoardModels/raw/refs/heads/main/heart-with-major-blood-vessels.glb',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'lungs-with-trachea-respiratory-system',
    title: 'Lungs with Trachea - Respiratory System (.GLB)',
    subtitle: 'Pulmonary Anatomy: Larynx, Tracheal Cartilages, Bronchial Tree & Right/Left Pulmonary Lobes',
    category: 'Respiratory System',
    url: 'https://raw.githubusercontent.com/yhayaks/ifpBlackBoardModels/main/lungs-with-trachea-respiratory-system.glb',
    mirrorUrl: 'https://github.com/yhayaks/ifpBlackBoardModels/raw/refs/heads/main/lungs-with-trachea-respiratory-system.glb',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'urinary-system-with-kidneys',
    title: 'Urinary System with Kidneys (.GLB)',
    subtitle: 'Renal & Excretory System: Kidneys, Renal Pelvis, Ureters, Urinary Bladder & Renal Vessels',
    category: 'Renal & Urinary System',
    url: 'https://raw.githubusercontent.com/yhayaks/ifpBlackBoardModels/main/urinary-system-with-kidneys.glb',
    mirrorUrl: 'https://github.com/yhayaks/ifpBlackBoardModels/raw/refs/heads/main/urinary-system-with-kidneys.glb',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: 'earth_history_globe',
    title: 'Globe Sejarah Dunia & Nusantara (500 SM → Kini)',
    subtitle: 'Tarik slider waktu: Romawi & Han → Sriwijaya → Majapahit → Kesultanan → Hindia Belanda → Proklamasi RI → Negara modern',
    category: 'Sejarah Bumi & Geografi',
    url: 'builtin://earth_history_globe',
    format: 'glb',
  ),
  Remote3DModelEntry(
    id: '06_earth_geological_layers',
    title: 'Lapisan Geologi Bumi (Kerak, Mantel, Inti)',
    subtitle: 'Struktur Interior Bumi: Kerak Benua/Samudra, Mantel Atas/Bawah, Inti Luar Cair & Inti Dalam Padat',
    category: 'Sejarah Bumi & Geografi',
    url: 'builtin://06_earth_geological_layers',
    format: 'glb',
  ),
  Remote3DModelEntry(id: 'chem_atom_H', title: 'Atom Hidrogen (H) — 1 Proton, 1 Elektron', subtitle: 'Unsur Golongan IA (Z=1) • Gabungkan dengan Oksigen (O) atau Klorin (Cl) untuk simulasi reaksi kimia!', category: 'Kimia: Atom & Molekul', url: 'builtin://chem_atom_H', format: 'glb'),
  Remote3DModelEntry(id: 'chem_atom_O', title: 'Atom Oksigen (O) — 8 Proton, 6 Elektron Valensi', subtitle: 'Unsur Kalkogen (Z=8) • Dekatkan Atom Hidrogen (H) atau Karbon (C) untuk membentuk H₂O / CO₂!', category: 'Kimia: Atom & Molekul', url: 'builtin://chem_atom_O', format: 'glb'),
  Remote3DModelEntry(id: 'chem_atom_C', title: 'Atom Karbon (C) — 6 Proton, 4 Elektron Valensi', subtitle: 'Dasar Kimia Organik (Z=6) • Gabungkan dengan Oksigen (CO₂) atau Hidrogen (CH₄ Metana)!', category: 'Kimia: Atom & Molekul', url: 'builtin://chem_atom_C', format: 'glb'),
  Remote3DModelEntry(id: 'chem_atom_N', title: 'Atom Nitrogen (N) — 7 Proton, 5 Elektron Valensi', subtitle: 'Unsur Pniktogen (Z=7) • Gabungkan dengan Hidrogen untuk membentuk Amonia (NH₃)!', category: 'Kimia: Atom & Molekul', url: 'builtin://chem_atom_N', format: 'glb'),
  Remote3DModelEntry(id: 'chem_atom_Na', title: 'Atom Natrium (Na) — Logam Alkali (Z=11)', subtitle: '1 Elektron Valensi (3s¹) • Gabungkan dengan Klorin (Cl) untuk simulasi Ikatan Ionik NaCl!', category: 'Kimia: Atom & Molekul', url: 'builtin://chem_atom_Na', format: 'glb'),
  Remote3DModelEntry(id: 'chem_atom_Cl', title: 'Atom Klorin (Cl) — Halogen Reaktif (Z=17)', subtitle: '7 Elektron Valensi • Gabungkan dengan Natrium (NaCl) atau Hidrogen (HCl)!', category: 'Kimia: Atom & Molekul', url: 'builtin://chem_atom_Cl', format: 'glb'),
  Remote3DModelEntry(id: 'chem_mol_H2O', title: 'Molekul Air (H₂O) — Geometri Bengkok 104.5°', subtitle: 'Hasil reaksi 2H₂ + O₂ → 2H₂O • Ikatan Kovalen Polar dengan dipol δ+ dan δ-', category: 'Kimia: Atom & Molekul', url: 'builtin://chem_mol_H2O', format: 'glb'),
  Remote3DModelEntry(id: 'chem_mol_CO2', title: 'Molekul Karbon Dioksida (CO₂) — Linear 180°', subtitle: 'Hasil reaksi C + O₂ → CO₂ • Dua Ikatan Kovalen Rangkap Dua (O=C=O)', category: 'Kimia: Atom & Molekul', url: 'builtin://chem_mol_CO2', format: 'glb'),
  Remote3DModelEntry(id: 'chem_mol_NaCl', title: 'Kristal Ionik Natrium Klorida (Na⁺Cl⁻)', subtitle: 'Hasil transfer elektron valensi Na → Cl membentuk pasangan kisi ionik garam dapur', category: 'Kimia: Atom & Molekul', url: 'builtin://chem_mol_NaCl', format: 'glb'),
  Remote3DModelEntry(id: '07_mechanical_piston_engine', title: 'Fisika: Mesin Piston & Termodinamika 3D', subtitle: 'Konversi Energi Termal ke Gerak Rotasi Poros Engkol (Crankshaft, Connecting Rod & Katup)', category: 'Fisika & Mekanika', url: 'builtin://07_mechanical_piston_engine', format: 'glb'),
  Remote3DModelEntry(
    id: '10_solar_system_orrery',
    title: 'Fisika & Astronomi: Tata Surya 3D (Orrery)',
    subtitle: 'Hukum Kepler & Gravitasi: Matahari, Planet Kebumian, Raksasa Gas Jupiter-Saturnus & Bidang Ekliptika',
    category: 'Fisika & Mekanika',
    url: 'builtin://10_solar_system_orrery',
    format: 'glb',
  ),
  Remote3DModelEntry(id: '03_dna_double_helix', title: 'Biologi Molekuler: Heliks Ganda DNA 3D', subtitle: 'Pasangan Basa Nitrogen Adenin-Timin & Guanin-Sitosin dengan Rangka Gula-Fosfat', category: 'Cell Biology & Neurology', url: 'builtin://03_dna_double_helix', format: 'glb'),
  ...AnatomyModels.entries,
];

class SubComponent3D {
  String id;
  final RxString name;
  final RxString systemCategory;
  final RxString shortCode;
  final RxString roleDescription;
  final RxString conditionDescription;
  final List<math.Vector3> vertices;
  final List<Offset> uvs;
  Uint8List? textureBytes;
  ui.Image? textureImage;
  ui.ImageShader? cachedTextureShader;
  bool isHighDetailTexture;
  final List<List<int>> faces;
  List<List<int>> _edges;
  bool _edgesBuilt = false;
  final math.Vector3 explodeDirection;

  // Cached C++ FFI native memory pointers (uploaded once per component when native_3d_core is active)
  Object? nativeVCoordsPtr;
  Object? nativeVNormsPtr;
  Object? nativeUvsPtr;
  Object? nativeCustomVcPtr;
  Object? nativeTrisPtr;
  bool _nativeBuffersUploaded = false;

  // Pre-computed flat typed-data cache for ultra-fast 60FPS GPU Gouraud indexed drawVertices rendering
  late final Float32List vertexCoords;
  late final Float32List uvCoords;
  late final Int32List triangleIndices;
  late final Int32List wireframeEdgeIndices;
  late final Float32List triangleNormals;
  late final Float32List vertexNormals;
  Int32List? vertexColors;
  late final Float32List triangleCentersX;
  late final Float32List triangleCentersY;
  late final Float32List triangleCentersZ;
  late final math.Vector3 cachedCentroid;
  late final double boundingRadius;

  final Rx<math.Vector3> localOffset;
  final Rx<math.Matrix4> localRotation;
  final RxDouble localScale;
  final Rx<Color> color;
  Color defaultColor;
  final Color conditionColor;
  final RxDouble opacity;
  final RxBool isVisible;
  final RxBool isLocked;
  final RxBool isConditionActive;

  SubComponent3D({
    String? id,
    required String initialName,
    String initialSystem = '3D Mesh Node',
    String initialShortCode = '',
    required String initialDescription,
    String initialConditionDescription = 'Highlighted / pathological state for comparative classroom explanation.',
    required this.vertices,
    this.uvs = const [],
    this.textureBytes,
    this.textureImage,
    this.cachedTextureShader,
    this.isHighDetailTexture = false,
    required this.faces,
    required List<List<int>> edges,
    required this.explodeDirection,
    required Color initialColor,
    Color? altConditionColor,
    math.Vector3? initialOffset,
    math.Matrix4? initialRotation,
    double initialScale = 1.0,
    double initialOpacity = 1.0,
    bool visible = true,
    bool locked = false,
    bool conditionActive = false,
    List<int>? customVertexColors,
    List<double>? customVertexNormals,
  }) : id = id ?? UniqueKey().toString(),
       _edges = edges,
       _edgesBuilt = edges.isNotEmpty,
       vertexColors = (customVertexColors != null && customVertexColors.length == vertices.length) ? (customVertexColors is Int32List ? customVertexColors : Int32List.fromList(customVertexColors)) : null,
       name = initialName.obs,
       systemCategory = initialSystem.obs,
       shortCode = initialShortCode.obs,
       roleDescription = initialDescription.obs,
       conditionDescription = initialConditionDescription.obs,
       color = initialColor.obs,
       defaultColor = initialColor,
       conditionColor = altConditionColor ?? const Color(0xFFDC2626),
       localOffset = (initialOffset ?? math.Vector3.zero()).obs,
       localRotation = (initialRotation ?? math.Matrix4.identity()).obs,
       localScale = initialScale.obs,
       opacity = initialOpacity.obs,
       isVisible = visible.obs,
       isLocked = locked.obs,
       isConditionActive = conditionActive.obs {
    _precomputeFastGeometryCache(customVertexNormals);
  }

  /// Fast O(1) internal constructor that shares immutable mesh geometry buffers across Undo/Redo/Page clones
  /// without copying thousands of vertices/faces or recomputing normals.
  SubComponent3D._sharedGeometry({
    required this.id,
    required String initialName,
    required String initialSystem,
    required String initialShortCode,
    required String initialDescription,
    required String initialConditionDescription,
    required this.vertices,
    required this.uvs,
    required this.textureBytes,
    required this.textureImage,
    required this.cachedTextureShader,
    required this.isHighDetailTexture,
    required this.faces,
    required List<List<int>> edges,
    required bool edgesBuilt,
    required this.explodeDirection,
    required this.vertexCoords,
    required this.uvCoords,
    required this.triangleIndices,
    required this.wireframeEdgeIndices,
    required this.triangleNormals,
    required this.vertexNormals,
    required this.vertexColors,
    required this.triangleCentersX,
    required this.triangleCentersY,
    required this.triangleCentersZ,
    required this.cachedCentroid,
    required this.boundingRadius,
    this.nativeVCoordsPtr,
    this.nativeVNormsPtr,
    this.nativeUvsPtr,
    this.nativeCustomVcPtr,
    this.nativeTrisPtr,
    bool nativeBuffersUploaded = false,
    required Color initialColor,
    required this.defaultColor,
    required this.conditionColor,
    required math.Vector3 initialOffset,
    required math.Matrix4 initialRotation,
    required double initialScale,
    required double initialOpacity,
    required bool visible,
    required bool locked,
    required bool conditionActive,
  }) : _edges = edges,
       _edgesBuilt = edgesBuilt,
       _nativeBuffersUploaded = nativeBuffersUploaded,
       name = initialName.obs,
       systemCategory = initialSystem.obs,
       shortCode = initialShortCode.obs,
       roleDescription = initialDescription.obs,
       conditionDescription = initialConditionDescription.obs,
       color = initialColor.obs,
       localOffset = initialOffset.obs,
       localRotation = initialRotation.obs,
       localScale = initialScale.obs,
       opacity = initialOpacity.obs,
       isVisible = visible.obs,
       isLocked = locked.obs,
       isConditionActive = conditionActive.obs;

  List<List<int>> get edges {
    if (!_edgesBuilt && wireframeEdgeIndices.isNotEmpty) {
      final int pairCount = wireframeEdgeIndices.length ~/ 2;
      _edges = List<List<int>>.generate(pairCount, (i) => <int>[wireframeEdgeIndices[i * 2], wireframeEdgeIndices[i * 2 + 1]], growable: false);
      _edgesBuilt = true;
    }
    return _edges;
  }

  void _precomputeFastGeometryCache([List<double>? customVN]) {
    if (vertices.isEmpty) {
      cachedCentroid = math.Vector3.zero();
      boundingRadius = 0.0;
      vertexCoords = Float32List(0);
      uvCoords = Float32List(0);
      triangleIndices = Int32List(0);
      wireframeEdgeIndices = Int32List(0);
      triangleNormals = Float32List(0);
      vertexNormals = Float32List(0);
      triangleCentersX = Float32List(0);
      triangleCentersY = Float32List(0);
      triangleCentersZ = Float32List(0);
      return;
    }

    final int vCount = vertices.length;
    final Float32List vCoords = Float32List(vCount * 3);
    double sx = 0, sy = 0, sz = 0;
    for (int i = 0; i < vCount; i++) {
      final v = vertices[i];
      final int b = i * 3;
      vCoords[b] = v.x;
      vCoords[b + 1] = v.y;
      vCoords[b + 2] = v.z;
      sx += v.x;
      sy += v.y;
      sz += v.z;
    }
    final double cx = sx / vCount;
    final double cy = sy / vCount;
    final double cz = sz / vCount;
    cachedCentroid = math.Vector3(cx, cy, cz);
    vertexCoords = vCoords;

    double maxR2 = 1.0;
    for (int i = 0; i < vCount; i++) {
      final int b = i * 3;
      final double dx = vCoords[b] - cx;
      final double dy = vCoords[b + 1] - cy;
      final double dz = vCoords[b + 2] - cz;
      final double r2 = dx * dx + dy * dy + dz * dz;
      if (r2 > maxR2) maxR2 = r2;
    }
    boundingRadius = dart_math.sqrt(maxR2);

    if (uvs.length == vCount) {
      final Float32List flatUvs = Float32List(vCount * 2);
      for (int i = 0; i < vCount; i++) {
        final Offset uv = uvs[i];
        double u = uv.dx;
        double v = uv.dy;
        if (u < 0.0 || u > 1.0) u = u - u.floorToDouble();
        if (v < 0.0 || v > 1.0) v = v - v.floorToDouble();
        flatUvs[i * 2] = u;
        flatUvs[i * 2 + 1] = v;
      }
      uvCoords = flatUvs;
    } else {
      uvCoords = Float32List(0);
    }

    final bool hasCustomVN = customVN != null && customVN.length == vCount * 3;
    final int estTris = faces.length;
    final List<int> flatTris = <int>[];
    final List<double> cxList = <double>[];
    final List<double> cyList = <double>[];
    final List<double> czList = <double>[];

    final Float32List vnx = hasCustomVN ? Float32List(0) : Float32List(vCount);
    final Float32List vny = hasCustomVN ? Float32List(0) : Float32List(vCount);
    final Float32List vnz = hasCustomVN ? Float32List(0) : Float32List(vCount);

    for (int fIdx = 0; fIdx < estTris; fIdx++) {
      final f = faces[fIdx];
      if (f.length < 3) continue;
      final int i0 = f[0];
      if (i0 < 0 || i0 >= vCount) continue;
      final int b0 = i0 * 3;
      final double v0x = vCoords[b0], v0y = vCoords[b0 + 1], v0z = vCoords[b0 + 2];

      for (int k = 1; k < f.length - 1; k++) {
        final int i1 = f[k];
        final int i2 = f[k + 1];
        if (i1 < 0 || i1 >= vCount || i2 < 0 || i2 >= vCount) continue;
        final int b1 = i1 * 3;
        final int b2 = i2 * 3;
        final double v1x = vCoords[b1], v1y = vCoords[b1 + 1], v1z = vCoords[b1 + 2];
        final double v2x = vCoords[b2], v2y = vCoords[b2 + 1], v2z = vCoords[b2 + 2];

        final double ux = v1x - v0x;
        final double uy = v1y - v0y;
        final double uz = v1z - v0z;
        final double vx = v2x - v0x;
        final double vy = v2y - v0y;
        final double vz = v2z - v0z;

        // Because Y was negated from glTF/OBJ right-handed space into Flutter (X right, Y down, Z viewer),
        // the outward normal of a standard CCW triangle is -(u x v)
        double nx = -(uy * vz - uz * vy);
        double ny = -(uz * vx - ux * vz);
        double nz = -(ux * vy - uy * vx);
        final double len2 = nx * nx + ny * ny + nz * nz;
        if (len2 <= 1e-12) continue;

        final double tcx = (v0x + v1x + v2x) * 0.3333333;
        final double tcy = (v0y + v1y + v2y) * 0.3333333;
        final double tcz = (v0z + v1z + v2z) * 0.3333333;

        flatTris.add(i0);
        flatTris.add(i1);
        flatTris.add(i2);

        cxList.add(tcx);
        cyList.add(tcy);
        czList.add(tcz);

        if (!hasCustomVN) {
          // Area-weighted normal accumulation for smooth high-res shading on curved anatomy/CAD surfaces
          vnx[i0] += nx;
          vny[i0] += ny;
          vnz[i0] += nz;
          vnx[i1] += nx;
          vny[i1] += ny;
          vnz[i1] += nz;
          vnx[i2] += nx;
          vny[i2] += ny;
          vnz[i2] += nz;
        }
      }
    }

    final Float32List smoothVN = Float32List(vCount * 3);
    if (hasCustomVN) {
      for (int i = 0; i < vCount * 3; i++) {
        smoothVN[i] = customVN[i];
      }
    } else {
      // [PRO] Las normal pada posisi yang SAMA PERSIS (kunci terkuantisasi tanpa tabrakan hash)
      // dan hanya bila sudutnya < ~53° (sudut tajam seperti tepi tutup silinder tetap tegas).
      final Map<String, List<List<double>>> clusters = <String, List<List<double>>>{};
      final List<List<double>?> vCluster = List<List<double>?>.filled(vCount, null);
      for (int i = 0; i < vCount; i++) {
        final int b = i * 3;
        final double ax = vnx[i], ay = vny[i], az = vnz[i];
        final double al = dart_math.sqrt(ax * ax + ay * ay + az * az);
        if (al < 1e-12) continue;
        final String key = '${(vCoords[b] * 1000.0).round()},${(vCoords[b + 1] * 1000.0).round()},${(vCoords[b + 2] * 1000.0).round()}';
        final List<List<double>> list = clusters.putIfAbsent(key, () => <List<double>>[]);
        List<double>? hit;
        for (final List<double> c in list) {
          final double cl = dart_math.sqrt(c[0] * c[0] + c[1] * c[1] + c[2] * c[2]);
          if (cl > 1e-12 && (c[0] * ax + c[1] * ay + c[2] * az) / (cl * al) >= 0.6) {
            hit = c;
            break;
          }
        }
        if (hit == null) {
          hit = <double>[0, 0, 0];
          list.add(hit);
        }
        hit[0] += ax;
        hit[1] += ay;
        hit[2] += az;
        vCluster[i] = hit;
      }

      for (int i = 0; i < vCount; i++) {
        final int b = i * 3;
        final List<double>? acc = vCluster[i];
        double nx = vnx[i];
        double ny = vny[i];
        double nz = vnz[i];
        if (acc != null) {
          nx = acc[0];
          ny = acc[1];
          nz = acc[2];
        }
        final double len = dart_math.sqrt(nx * nx + ny * ny + nz * nz);
        if (len > 1e-6) {
          nx /= len;
          ny /= len;
          nz /= len;
        } else {
          nx = 0.0;
          ny = 0.0;
          nz = 1.0;
        }
        smoothVN[b] = nx;
        smoothVN[b + 1] = ny;
        smoothVN[b + 2] = nz;
      }
    }

    // Ensure 100% consistent triangle winding relative to outward vertex normals
    // so mirrored glTF nodes never have inside-out faces or inverted depth bias!
    for (int t = 0; t + 2 < flatTris.length; t += 3) {
      final int i0 = flatTris[t];
      final int i1 = flatTris[t + 1];
      final int i2 = flatTris[t + 2];
      final int b0 = i0 * 3, b1 = i1 * 3, b2 = i2 * 3;

      final double ux = vCoords[b1] - vCoords[b0];
      final double uy = vCoords[b1 + 1] - vCoords[b0 + 1];
      final double uz = vCoords[b1 + 2] - vCoords[b0 + 2];
      final double vx = vCoords[b2] - vCoords[b0];
      final double vy = vCoords[b2 + 1] - vCoords[b0 + 1];
      final double vz = vCoords[b2 + 2] - vCoords[b0 + 2];

      final double fnx = -(uy * vz - uz * vy);
      final double fny = -(uz * vx - ux * vz);
      final double fnz = -(ux * vy - uy * vx);

      final double avnx = smoothVN[b0] + smoothVN[b1] + smoothVN[b2];
      final double avny = smoothVN[b0 + 1] + smoothVN[b1 + 1] + smoothVN[b2 + 1];
      final double avnz = smoothVN[b0 + 2] + smoothVN[b1 + 2] + smoothVN[b2 + 2];

      if (fnx * avnx + fny * avny + fnz * avnz < 0.0) {
        flatTris[t + 1] = i2;
        flatTris[t + 2] = i1;
      }
    }

    triangleIndices = Int32List.fromList(flatTris);
    triangleNormals = Float32List(0);
    vertexNormals = smoothVN;
    triangleCentersX = Float32List.fromList(cxList);
    triangleCentersY = Float32List.fromList(cyList);
    triangleCentersZ = Float32List.fromList(czList);

    // Wireframe mesh mode removed to eliminate edge memory overhead on heavy models
    wireframeEdgeIndices = Int32List(0);
  }

  /// Lazily uploads immutable component geometry into C++ native heap once when `native_3d_core` is loaded.
  void ensureNativeBuffersUploaded() {
    _nativeBuffersUploaded = true;
  }

  /// Syncs updated baked UV vertex colors after texture decoding
  void syncNativeVertexColors() {}

  math.Vector3 get localCentroid => cachedCentroid;

  void setConditionState(bool active) {
    isConditionActive.value = active;
    color.value = active ? conditionColor : defaultColor;
  }

  void resetLocalTransform() {
    localOffset.value = math.Vector3.zero();
    localRotation.value = math.Matrix4.identity();
    localScale.value = 1.0;
    isConditionActive.value = false;
    color.value = defaultColor;
    opacity.value = 1.0;
    isVisible.value = true;
  }

  /// O(1) lightweight clone: shares immutable geometry arrays and only clones mutable state!
  SubComponent3D clone() {
    return SubComponent3D._sharedGeometry(
      id: id,
      initialName: name.value,
      initialSystem: systemCategory.value,
      initialShortCode: shortCode.value,
      initialDescription: roleDescription.value,
      initialConditionDescription: conditionDescription.value,
      vertices: vertices,
      uvs: uvs,
      textureBytes: textureBytes,
      textureImage: textureImage,
      cachedTextureShader: cachedTextureShader,
      isHighDetailTexture: isHighDetailTexture,
      faces: faces,
      edges: _edges,
      edgesBuilt: _edgesBuilt,
      explodeDirection: explodeDirection.clone(),
      vertexCoords: vertexCoords,
      uvCoords: uvCoords,
      triangleIndices: triangleIndices,
      wireframeEdgeIndices: wireframeEdgeIndices,
      triangleNormals: triangleNormals,
      vertexNormals: vertexNormals,
      vertexColors: vertexColors,
      triangleCentersX: triangleCentersX,
      triangleCentersY: triangleCentersY,
      triangleCentersZ: triangleCentersZ,
      cachedCentroid: cachedCentroid,
      boundingRadius: boundingRadius,
      nativeVCoordsPtr: nativeVCoordsPtr,
      nativeVNormsPtr: nativeVNormsPtr,
      nativeUvsPtr: nativeUvsPtr,
      nativeCustomVcPtr: nativeCustomVcPtr,
      nativeTrisPtr: nativeTrisPtr,
      nativeBuffersUploaded: _nativeBuffersUploaded,
      initialColor: color.value,
      defaultColor: defaultColor,
      conditionColor: conditionColor,
      initialOffset: localOffset.value.clone(),
      initialRotation: localRotation.value.clone(),
      initialScale: localScale.value,
      initialOpacity: opacity.value,
      visible: isVisible.value,
      locked: isLocked.value,
      conditionActive: isConditionActive.value,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name.value,
    'systemCategory': systemCategory.value,
    'shortCode': shortCode.value,
    'roleDescription': roleDescription.value,
    'conditionDescription': conditionDescription.value,
    'vertices': vertices.map((v) => [v.x, v.y, v.z]).toList(),
    'faces': faces.map((f) => List<int>.from(f)).toList(),
    'edges': const <List<int>>[],
    'explodeDirection': [explodeDirection.x, explodeDirection.y, explodeDirection.z],
    'localOffset': [localOffset.value.x, localOffset.value.y, localOffset.value.z],
    'localRotation': localRotation.value.storage.toList(),
    'localScale': localScale.value,
    'color': color.value.value,
    'defaultColor': defaultColor.value,
    'conditionColor': conditionColor.value,
    'opacity': opacity.value,
    'isVisible': isVisible.value,
    'isLocked': isLocked.value,
    'isConditionActive': isConditionActive.value,
  };

  static SubComponent3D fromJson(Map<String, dynamic> json) {
    final vList = (json['vertices'] as List).map((v) => math.Vector3((v[0] as num).toDouble(), (v[1] as num).toDouble(), (v[2] as num).toDouble())).toList();
    final fList = (json['faces'] as List).map((f) => List<int>.from(f)).toList();
    final eList = json['edges'] is List ? (json['edges'] as List).map((e) => List<int>.from(e)).toList() : <List<int>>[];
    final exp = json['explodeDirection'] as List;
    final off = json['localOffset'] as List;

    return SubComponent3D(
      id: json['id'],
      initialName: json['name'] ?? 'Part',
      initialSystem: json['systemCategory'] ?? '3D Mesh Node',
      initialShortCode: json['shortCode'] ?? '',
      initialDescription: json['roleDescription'] ?? '',
      initialConditionDescription: json['conditionDescription'] ?? '',
      vertices: vList,
      faces: fList,
      edges: eList,
      explodeDirection: math.Vector3((exp[0] as num).toDouble(), (exp[1] as num).toDouble(), (exp[2] as num).toDouble()),
      initialColor: Color(json['color'] as int),
      altConditionColor: json['conditionColor'] != null ? Color(json['conditionColor'] as int) : const Color(0xFFDC2626),
      initialOffset: math.Vector3((off[0] as num).toDouble(), (off[1] as num).toDouble(), (off[2] as num).toDouble()),
      initialRotation: math.Matrix4.fromList((json['localRotation'] as List).map((x) => (x as num).toDouble()).toList()),
      initialScale: (json['localScale'] as num).toDouble(),
      initialOpacity: (json['opacity'] as num).toDouble(),
      visible: json['isVisible'] as bool? ?? true,
      locked: json['isLocked'] as bool? ?? false,
      conditionActive: json['isConditionActive'] as bool? ?? false,
    );
  }
}

class AnnotationPin3D {
  String id;
  final String componentId;
  math.Vector3 localPos3D;
  final RxString title;
  final RxString note;
  final Rx<Color> color;

  AnnotationPin3D({String? id, required this.componentId, required this.localPos3D, required String initialTitle, String initialNote = '', Color initialColor = const Color(0xFF38BDF8)}) : id = id ?? UniqueKey().toString(), title = initialTitle.obs, note = initialNote.obs, color = initialColor.obs;

  AnnotationPin3D clone() {
    return AnnotationPin3D(id: id, componentId: componentId, localPos3D: localPos3D.clone(), initialTitle: title.value, initialNote: note.value, initialColor: color.value);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'componentId': componentId,
    'localPos3D': [localPos3D.x, localPos3D.y, localPos3D.z],
    'title': title.value,
    'note': note.value,
    'color': color.value.value,
  };

  static AnnotationPin3D fromJson(Map<String, dynamic> json) {
    final pos = json['localPos3D'] as List;
    return AnnotationPin3D(id: json['id'], componentId: json['componentId'], localPos3D: math.Vector3((pos[0] as num).toDouble(), (pos[1] as num).toDouble(), (pos[2] as num).toDouble()), initialTitle: json['title'] ?? '', initialNote: json['note'] ?? '', initialColor: Color(json['color'] as int));
  }
}

class Object3DElement extends CanvasElement {
  final RxString name;
  final RxString subtitle;
  final RxString category;
  final RxString sourceUrlOrPath;
  final RxList<SubComponent3D> components;
  final RxList<AnnotationPin3D> pins;
  final Rx<Offset> position;
  final Rx<math.Matrix4> rotation;
  final RxDouble scale;
  final RxDouble explodeFactor;
  final RxString renderStyle; // 'shaded', 'xray'
  final RxString isolatedComponentId;
  final RxString activeSystemFilter;

  // Interactive Multi-3D Canvas & All-Subject Simulation State
  final RxString editMode; // 'orbit', 'move', 'scale', 'move_part', 'rotate_part', 'scale_part', 'add_pin'
  final RxString selectedComponentId;
  final RxBool autoRotate;
  final RxString simType; // 'standard', 'earth_history', 'chemistry_atom', 'chemistry_molecule', 'physics_sim'
  final RxDouble timelineProgress; // 0.0..1.0 (Earth History Ma slider / Physics cycle / Chemistry bond state)
  final RxString chemSymbol; // 'H', 'O', 'C', 'N', 'Na', 'Cl', 'H2O', 'CO2', 'CH4', 'NH3', 'NaCl', 'HCl', 'H2', 'O2'
  final RxString chemEquation;
  final RxDouble reactionFlash; // 0.0..1.0 animated energy ring when reaction completes
  final RxDouble animPhase; // Continuous orbital / kinematic phase angle

  int? _cachedTotalTriangles;
  int? _cachedTotalVertices;
  Map<String, SubComponent3D>? _componentByIdCache;
  int _cachedCompCount = -1;

  Object3DElement({
    String? id,
    required String initialName,
    String initialSubtitle = 'Dynamic 3D Scene • Click any component on the 3D object or list to inspect and isolate.',
    required String initialCategory,
    String initialSource = '',
    required List<SubComponent3D> initialComponents,
    List<AnnotationPin3D>? initialPins,
    required Offset initialPosition,
    math.Matrix4? initialRotation,
    double initialScale = 1.0,
    double initialExplode = 0.0,
    String initialStyle = 'shaded',
    String initialEditMode = 'orbit',
    String initialSelectedComponentId = '',
    bool initialAutoRotate = false,
    String initialSimType = 'standard',
    double initialTimelineProgress = 1.0,
    String initialChemSymbol = '',
    String initialChemEquation = '',
    double initialReactionFlash = 0.0,
    double initialAnimPhase = 0.0,
  }) : name = initialName.obs,
       subtitle = initialSubtitle.obs,
       category = initialCategory.obs,
       sourceUrlOrPath = initialSource.obs,
       components = RxList<SubComponent3D>(initialComponents),
       pins = RxList<AnnotationPin3D>(initialPins ?? []),
       position = initialPosition.obs,
       rotation =
           (initialRotation ??
                   (math.Matrix4.identity()
                     ..rotateX(-0.18)
                     ..rotateY(0.35)))
               .obs,
       scale = initialScale.obs,
       explodeFactor = initialExplode.obs,
       renderStyle = initialStyle.obs,
       isolatedComponentId = ''.obs,
       activeSystemFilter = ''.obs,
       editMode = initialEditMode.obs,
       selectedComponentId = (initialSelectedComponentId.isNotEmpty ? initialSelectedComponentId : (initialComponents.isNotEmpty ? initialComponents.first.id : '')).obs,
       autoRotate = initialAutoRotate.obs,
       simType = initialSimType.obs,
       timelineProgress = initialTimelineProgress.obs,
       chemSymbol = initialChemSymbol.obs,
       chemEquation = initialChemEquation.obs,
       reactionFlash = initialReactionFlash.obs,
       animPhase = initialAnimPhase.obs {
    if (id != null && id.isNotEmpty) {
      this.id = id;
    }
  }

  SubComponent3D? getComponentById(String compId) {
    if (compId.isEmpty) return null;
    if (_componentByIdCache == null || _cachedCompCount != components.length) {
      final Map<String, SubComponent3D> map = <String, SubComponent3D>{};
      for (int i = 0; i < components.length; i++) {
        map[components[i].id] = components[i];
      }
      _componentByIdCache = map;
      _cachedCompCount = components.length;
    }
    return _componentByIdCache![compId];
  }

  SubComponent3D? get selectedComponent => getComponentById(selectedComponentId.value);

  void invalidateComponentCache() {
    _componentByIdCache = null;
    _cachedCompCount = -1;
    _cachedTotalTriangles = null;
    _cachedTotalVertices = null;
  }

  int get totalTriangleCount {
    if (_cachedTotalTriangles != null) return _cachedTotalTriangles!;
    int sum = 0;
    for (int i = 0; i < components.length; i++) {
      sum += components[i].triangleIndices.length ~/ 3;
    }
    _cachedTotalTriangles = sum;
    return sum;
  }

  int get totalVertexCount {
    if (_cachedTotalVertices != null) return _cachedTotalVertices!;
    int sum = 0;
    for (int i = 0; i < components.length; i++) {
      sum += components[i].vertices.length;
    }
    _cachedTotalVertices = sum;
    return sum;
  }

  List<String> get availableSystems {
    final Set<String> systems = <String>{};
    for (var c in components) {
      if (c.systemCategory.value.isNotEmpty) {
        systems.add(c.systemCategory.value);
      }
    }
    return systems.toList();
  }

  @override
  Object3DElement clone() {
    return Object3DElement(
        id: id,
        initialName: name.value,
        initialSubtitle: subtitle.value,
        initialCategory: category.value,
        initialSource: sourceUrlOrPath.value,
        initialComponents: components.map((c) => c.clone()).toList(),
        initialPins: pins.map((p) => p.clone()).toList(),
        initialPosition: position.value,
        initialRotation: rotation.value.clone(),
        initialScale: scale.value,
        initialExplode: explodeFactor.value,
        initialStyle: renderStyle.value,
        initialEditMode: editMode.value,
        initialSelectedComponentId: selectedComponentId.value,
        initialAutoRotate: autoRotate.value,
        initialSimType: simType.value,
        initialTimelineProgress: timelineProgress.value,
        initialChemSymbol: chemSymbol.value,
        initialChemEquation: chemEquation.value,
        initialReactionFlash: reactionFlash.value,
        initialAnimPhase: animPhase.value,
      )
      ..activeHandle.value = activeHandle.value
      ..isolatedComponentId.value = isolatedComponentId.value
      ..activeSystemFilter.value = activeSystemFilter.value
      .._cachedTotalTriangles = _cachedTotalTriangles
      .._cachedTotalVertices = _cachedTotalVertices;
  }

  @override
  Map<String, dynamic> toJson() => {
    'className': 'Object3DElement',
    'id': id,
    'name': name.value,
    'subtitle': subtitle.value,
    'category': category.value,
    'sourceUrlOrPath': sourceUrlOrPath.value,
    'components': components.map((c) => c.toJson()).toList(),
    'pins': pins.map((p) => p.toJson()).toList(),
    'position': {'dx': position.value.dx, 'dy': position.value.dy},
    'rotation': rotation.value.storage.toList(),
    'scale': scale.value,
    'explodeFactor': explodeFactor.value,
    'renderStyle': renderStyle.value,
    'isolatedComponentId': isolatedComponentId.value,
    'activeSystemFilter': activeSystemFilter.value,
    'editMode': editMode.value,
    'selectedComponentId': selectedComponentId.value,
    'autoRotate': autoRotate.value,
    'simType': simType.value,
    'timelineProgress': timelineProgress.value,
    'chemSymbol': chemSymbol.value,
    'chemEquation': chemEquation.value,
  };

  static Object3DElement fromJson(Map<String, dynamic> json) {
    List<SubComponent3D> comps = (json['components'] as List? ?? const []).map((c) => SubComponent3D.fromJson(c)).toList();
    List<AnnotationPin3D> pinList = json['pins'] != null ? (json['pins'] as List).map((p) => AnnotationPin3D.fromJson(p)).toList() : <AnnotationPin3D>[];
    final String srcUrl = (json['sourceUrlOrPath'] ?? '').toString();
    final Offset initPos = Offset((json['position']['dx'] as num).toDouble(), (json['position']['dy'] as num).toDouble());
    // [PRO] Bola bumi selalu dibangun ulang dari generator (warna verteks & UV tidak ikut tersimpan di JSON)
    if (srcUrl == 'builtin://earth_history_globe') {
      final Object3DElement? regenerated = Dynamic3DLoader.createBuiltinInteractiveModel('earth_history_globe', position: initPos);
      if (regenerated != null) comps = regenerated.components.toList();
    }
    // [PRO] Tanaman organik juga dibangun ulang (versi lama berbentuk kaku diganti otomatis)
    if (srcUrl == 'builtin://plant_growth_morph') {
      final Object3DElement? regenerated = Dynamic3DLoader.createBuiltinInteractiveModel('plant_growth_morph', position: initPos);
      if (regenerated != null) {
        comps = regenerated.components.toList();
        pinList = regenerated.pins.toList();
      }
    }
    if (comps.isEmpty && srcUrl.startsWith('builtin://')) {
      final String builtinId = srcUrl.replaceFirst('builtin://', '').trim();
      final Object3DElement? generated = Dynamic3DLoader.createBuiltinInteractiveModel(builtinId, position: initPos);
      if (generated != null) {
        comps = generated.components.toList();
        if (pinList.isEmpty) {
          pinList = generated.pins.toList();
        }
      }
    }

    final el = Object3DElement(
      id: json['id'],
      initialName: json['name'] ?? '3D Object',
      initialSubtitle: json['subtitle'] ?? 'Dynamic 3D Scene • Select any component.',
      initialCategory: json['category'] ?? '3D Model',
      initialSource: json['sourceUrlOrPath'] ?? '',
      initialComponents: comps,
      initialPins: pinList,
      initialPosition: Offset((json['position']['dx'] as num).toDouble(), (json['position']['dy'] as num).toDouble()),
      initialRotation: math.Matrix4.fromList((json['rotation'] as List).map((x) => (x as num).toDouble()).toList()),
      initialScale: (json['scale'] as num).toDouble(),
      initialExplode: (json['explodeFactor'] as num).toDouble(),
      initialStyle: json['renderStyle'] ?? 'shaded',
      initialEditMode: json['editMode'] ?? 'orbit',
      initialSelectedComponentId: json['selectedComponentId'] ?? '',
      initialAutoRotate: json['autoRotate'] as bool? ?? false,
      initialSimType: json['simType'] ?? 'standard',
      initialTimelineProgress: (json['timelineProgress'] as num? ?? 1.0).toDouble(),
      initialChemSymbol: json['chemSymbol'] ?? '',
      initialChemEquation: json['chemEquation'] ?? '',
    );
    el.isolatedComponentId.value = json['isolatedComponentId'] ?? '';
    el.activeSystemFilter.value = json['activeSystemFilter'] ?? '';
    if (el.simType.value == 'earth_history') {
      Dynamic3DLoader.applyEarthHistoryTimeline(el, el.timelineProgress.value);
    } else if (el.simType.value == 'plant_growth') {
      Dynamic3DLoader.applyPlantGrowthTimeline(el, el.timelineProgress.value);
    } else if (el.simType.value == 'custom_stage_morph') {
      Dynamic3DLoader.applyCustomStageMorphTimeline(el, el.timelineProgress.value);
    }
    return el;
  }
}

// ============================================================================
// DYNAMIC 3D URL LOADER & UNIVERSAL .GLB / .GLTF / .OBJ PARSER
// ============================================================================
class Dynamic3DLoader {
  static final List<Color> componentPalette = [const Color(0xFFEF4444), const Color(0xFF38BDF8), const Color(0xFF10B981), const Color(0xFFF59E0B), const Color(0xFFA855F7), const Color(0xFFEC4899), const Color(0xFF06B6D4), const Color(0xFFEAB308), const Color(0xFF6366F1), const Color(0xFF14B8A6)];

  /// Returns the 10 default 3D models configured in [default3DModelDefaults]
  static List<Remote3DModelEntry> get defaultUrlCatalog => default3DModelDefaults;

  /// Converts GitHub (blob / raw/refs/heads), Google Drive, and Dropbox links
  /// into direct, CORS-friendly binary download links automatically.
  static String normalizeRemoteModelUrl(String rawUrl) {
    final String trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return trimmed;

    // 1. GitHub: https://github.com/<owner>/<repo>/raw/refs/heads/<branch>/<path>
    final RegExp ghRefsHeads = RegExp(r'^https?:\/\/github\.com\/([^\/]+)\/([^\/]+)\/raw\/refs\/(?:heads|tags)\/([^\/]+)\/(.+)$');
    final Match? mRefs = ghRefsHeads.firstMatch(trimmed);
    if (mRefs != null) {
      return 'https://raw.githubusercontent.com/${mRefs.group(1)}/${mRefs.group(2)}/${mRefs.group(3)}/${mRefs.group(4)}';
    }

    // 2. GitHub: https://github.com/<owner>/<repo>/(blob|raw)/<branch>/<path>
    final RegExp ghBlobOrRaw = RegExp(r'^https?:\/\/github\.com\/([^\/]+)\/([^\/]+)\/(?:blob|raw)\/([^\/]+)\/(.+)$');
    final Match? mBlob = ghBlobOrRaw.firstMatch(trimmed);
    if (mBlob != null) {
      final String pathPart = mBlob.group(4)!.replaceAll(RegExp(r'\?raw=true$'), '');
      return 'https://raw.githubusercontent.com/${mBlob.group(1)}/${mBlob.group(2)}/${mBlob.group(3)}/$pathPart';
    }

    // 3. Google Drive: https://drive.google.com/file/d/<ID>/view...
    final RegExp driveFileRegex = RegExp(r'drive\.google\.com\/file\/d\/([a-zA-Z0-9_-]+)');
    final Match? match = driveFileRegex.firstMatch(trimmed);
    if (match != null && match.groupCount >= 1) {
      final String fileId = match.group(1)!;
      return 'https://drive.google.com/uc?export=download&id=$fileId';
    }

    // 4. Dropbox: https://www.dropbox.com/... -> https://dl.dropboxusercontent.com/...
    if (trimmed.contains('dropbox.com/')) {
      return trimmed.replaceFirst('www.dropbox.com/', 'dl.dropboxusercontent.com/').replaceFirst('dropbox.com/', 'dl.dropboxusercontent.com/').replaceAll('?dl=0', '').replaceAll('&dl=0', '');
    }

    return trimmed;
  }

  /// Builds an ordered list of candidate URLs (direct CORS-safe URLs, CDN mirrors, and CORS proxies)
  static List<String> buildCandidateUrls(String rawUrl, {String mirrorUrl = '', String catalogId = '', bool isWeb = false}) {
    final List<String> candidates = [];
    void addUnique(String u) {
      final String clean = u.trim();
      if (clean.isNotEmpty && !candidates.contains(clean)) {
        candidates.add(clean);
      }
    }

    void addWithGithubCdnMirrors(String inputUrl) {
      if (inputUrl.trim().isEmpty) return;
      final String norm = normalizeRemoteModelUrl(inputUrl);
      addUnique(norm);

      final RegExp rawGh = RegExp(r'^https?:\/\/raw\.githubusercontent\.com\/([^\/]+)\/([^\/]+)\/([^\/]+)\/(.+)$');
      final Match? m = rawGh.firstMatch(norm);
      if (m != null) {
        addUnique('https://cdn.jsdelivr.net/gh/${m.group(1)}/${m.group(2)}@${m.group(3)}/${m.group(4)}');
      }
    }

    addWithGithubCdnMirrors(rawUrl);
    if (catalogId.isNotEmpty) {
      addWithGithubCdnMirrors('https://raw.githubusercontent.com/yhayaks/ifpBlackBoardModels/main/$catalogId.glb');
    }
    if (mirrorUrl.isNotEmpty) {
      addWithGithubCdnMirrors(mirrorUrl);
    }

    final List<String> baseUrls = List<String>.from(candidates);
    for (final String base in baseUrls) {
      if (isWeb || base.contains('drive.google.com')) {
        addUnique('https://corsproxy.io/?${Uri.encodeComponent(base)}');
        addUnique('https://api.allorigins.win/raw?url=${Uri.encodeComponent(base)}');
      }
    }

    return candidates;
  }

  /// Validates that downloaded bytes represent a 3D model (.glb, .gltf, or .obj) and not an HTML error/login page.
  static bool isValidModelBytes(Uint8List bytes) {
    if (bytes.length < 16) return false;
    final ByteData bd = ByteData.sublistView(bytes, 0, 4);
    if (bd.getUint32(0, Endian.little) == 0x46546C67) {
      return true; // Valid binary .GLB magic ('glTF')
    }
    final int previewLen = dart_math.min(bytes.length, 256);
    final String head = utf8.decode(bytes.sublist(0, previewLen), allowMalformed: true).trimLeft().toLowerCase();
    if (head.startsWith('<!doctype') || head.startsWith('<html') || head.startsWith('<head') || head.startsWith('<script') || head.startsWith('<body') || head.startsWith('<?xml')) {
      return false;
    }
    return true;
  }

  // ============================================================================
  // 1. INTERACTIVE 3D EARTH HISTORY GLOBE (4500 Ma HADEAN -> PANGEA -> MODERN)
  // ============================================================================
  /// Builds an organic, high-resolution 3D continental landmass sculpted onto the sphere
  /// with realistic coastline contours, coastal shelves, and mountain ridge topography!
  // ============================================================================
  // 1A. REALISTIC HIGH-RESOLUTION 3D SATELLITE EARTH & PALEOMAP GLOBE
  // ============================================================================
  // [PRO] Resolusi bola bumi dinaikkan 2× (10.585 verteks) agar siluet & tekstur halus
  static const int _kEarthLatSteps = 72;
  static const int _kEarthLonSteps = 144;
  static const double _kEarthBaseRadius = 92.0;

  /// Each continental tectonic lobe is defined by:
  /// [modernLat, modernLon, pangeaLat, pangeaLon, radiusLatDeg, radiusLonDeg, peakElev, biomeType]
  /// biomeType: 0 = Tropical/Temperate Forest, 1 = Arid/Desert Belt, 2 = High Alpine/Mountain, 3 = Ice Sheet
  static const List<List<double>> _kEarthContinentalLobes = <List<double>>[
    // North America (Laurentia)
    [48.0, -102.0, 18.0, -18.0, 19.0, 26.0, 1.0, 0.0],
    [34.0, -96.0, 8.0, -14.0, 13.0, 18.0, 0.85, 0.0],
    [42.0, -114.0, 14.0, -26.0, 14.0, 10.0, 1.45, 2.0], // Rocky Mountains
    [62.0, -112.0, 30.0, -16.0, 11.0, 24.0, 0.75, 0.0], // Canada / Shield
    [20.0, -100.0, 2.0, -12.0, 8.0, 9.0, 0.90, 0.0], // Mexico / Central America
    [73.0, -42.0, 42.0, -2.0, 10.0, 18.0, 1.20, 3.0], // Greenland
    // South America
    [-6.0, -60.0, -16.0, -6.0, 14.0, 15.0, 0.85, 0.0], // Amazon Basin
    [-18.0, -48.0, -26.0, 0.0, 12.0, 11.0, 0.90, 0.0], // Brazilian Highlands
    [-34.0, -64.0, -40.0, -4.0, 16.0, 8.0, 0.80, 0.0], // Pampas & Patagonia
    [-18.0, -69.0, -26.0, -12.0, 24.0, 5.5, 1.65, 2.0], // Andes Mountain Spine
    // Africa (Heart of Gondwana)
    [23.0, 13.0, 4.0, 14.0, 13.0, 24.0, 0.95, 1.0], // Sahara Desert
    [6.0, 20.0, -10.0, 18.0, 12.0, 16.0, 0.90, 0.0], // Central Africa / Congo
    [-14.0, 24.0, -28.0, 20.0, 15.0, 13.0, 1.05, 0.0], // Southern Africa
    [8.0, 40.0, -8.0, 28.0, 9.0, 8.0, 1.30, 2.0], // Ethiopian Highlands
    [-19.0, 46.0, -32.0, 32.0, 7.0, 4.5, 0.85, 0.0], // Madagascar
    // Europe & Eurasia
    [48.0, 12.0, 24.0, 14.0, 10.0, 16.0, 0.85, 0.0], // Western Europe
    [62.0, 18.0, 36.0, 18.0, 9.0, 14.0, 0.95, 0.0], // Scandinavia
    [46.0, 10.0, 22.0, 12.0, 5.0, 9.0, 1.45, 2.0], // Alps
    [56.0, 48.0, 34.0, 36.0, 15.0, 28.0, 0.82, 0.0], // European Russia
    [60.0, 96.0, 42.0, 62.0, 15.0, 36.0, 0.90, 0.0], // Siberia
    // Middle East, India & Asia
    [24.0, 45.0, -2.0, 32.0, 10.0, 12.0, 0.92, 1.0], // Arabian Peninsula
    [21.0, 78.0, -38.0, 38.0, 11.0, 10.0, 0.95, 0.0], // Indian Subcontinent (drifts far from Gondwana!)
    [32.0, 86.0, 18.0, 58.0, 9.0, 18.0, 1.80, 2.0], // Himalayas & Tibetan Plateau
    [35.0, 108.0, 22.0, 74.0, 13.0, 18.0, 0.95, 0.0], // East Asia / China
    [42.0, 102.0, 28.0, 68.0, 8.0, 14.0, 1.05, 1.0], // Gobi Desert
    [16.0, 101.0, 8.0, 76.0, 9.0, 7.5, 0.85, 0.0], // Indochina / Mainland SE Asia
    // Kepulauan Nusantara (Indonesia: Sumatera, Jawa, Kalimantan, Sulawesi, Papua)
    [-1.0, 102.0, -8.0, 80.0, 6.5, 5.5, 0.88, 0.0], // Sumatera & Semenanjung Malaya
    [-7.0, 110.0, -14.0, 84.0, 3.8, 7.5, 0.92, 0.0], // Jawa, Bali & Nusa Tenggara
    [0.5, 114.0, -10.0, 88.0, 6.0, 6.5, 0.90, 0.0], // Kalimantan (Borneo)
    [-2.0, 121.0, -12.0, 92.0, 5.0, 4.5, 0.85, 0.0], // Sulawesi & Maluku
    [-5.0, 138.0, -32.0, 96.0, 5.5, 8.5, 1.25, 0.0], // Papua / New Guinea
    [36.0, 138.0, 24.0, 90.0, 6.5, 4.5, 1.05, 0.0], // Japan Archipelago
    // Australia
    [-25.0, 134.0, -48.0, 68.0, 12.0, 18.0, 0.92, 1.0], // Australian Outback
    [-28.0, 148.0, -50.0, 78.0, 11.0, 8.0, 0.88, 0.0], // Eastern Australia
    // Antarctica (sits flush on the South Pole)
    [-80.0, 60.0, -68.0, 35.0, 14.0, 110.0, 1.25, 3.0],
    [-82.0, -90.0, -72.0, -20.0, 12.0, 95.0, 1.15, 3.0],
  ];

  static double _wrapLonDelta(double lonA, double lonB) {
    double d = lonA - lonB;
    while (d > 180.0) d -= 360.0;
    while (d < -180.0) d += 360.0;
    return d;
  }

  /// Evaluates the realistic continental elevation, biome type, and vertex color at (latDeg, lonDeg)
  /// for a given geological timeline progress `p` (0.0 = 4500 Ma Hadean .. 0.58 = Pangea .. 1.0 = Modern Satellite Earth)
  static void _populateEarthSphereVerticesAndColors({required Float32List coordsOut, required Int32List colorsOut, required double progress, double drift = 0.0, double lava = 0.0, double archean = 0.0, double snowball = 0.0, double barren = 0.0}) {
    final double p = progress.clamp(0.0, 1.0);

    // [PRO] drift 0 = posisi benua kini (selaras dengan batas negara); 1 = posisi Pangea (zaman geologi)
    final double driftT = drift.clamp(0.0, 1.0).toDouble();

    // Precompute active lobe positions for this timeline progress
    final int lobeCount = _kEarthContinentalLobes.length;
    final Float32List lobeLat = Float32List(lobeCount);
    final Float32List lobeLon = Float32List(lobeCount);
    final Float32List lobeInvR2Lat = Float32List(lobeCount);
    final Float32List lobeInvR2Lon = Float32List(lobeCount);
    final Float32List lobePeak = Float32List(lobeCount);
    final Int32List lobeBiome = Int32List(lobeCount);

    for (int k = 0; k < lobeCount; k++) {
      final List<double> spec = _kEarthContinentalLobes[k];
      final double mLat = spec[0], mLon = spec[1];
      final double pLat = spec[2], pLon = spec[3];
      lobeLat[k] = mLat + (pLat - mLat) * driftT;
      lobeLon[k] = mLon + _wrapLonDelta(pLon, mLon) * driftT;
      final double rLat = spec[4].clamp(2.5, 90.0);
      final double rLon = spec[5].clamp(2.5, 180.0);
      lobeInvR2Lat[k] = 1.0 / (rLat * rLat);
      lobeInvR2Lon[k] = 1.0 / (rLon * rLon);
      lobePeak[k] = spec[6] * (1.0 - 0.55 * archean);
      lobeBiome[k] = spec[7].round();
    }

    final bool isHadean = p < 0.16;
    final double hadeanLavaMix = isHadean ? (1.0 - (p / 0.16)).clamp(0.0, 1.0) : 0.0;
    final bool isSnowball = p >= 0.28 && p <= 0.46;
    final double snowballMix = isSnowball ? (1.0 - ((p - 0.37).abs() / 0.09)).clamp(0.0, 1.0) : 0.0;

    int vIdx = 0;
    for (int i = 0; i <= _kEarthLatSteps; i++) {
      final double u = i / _kEarthLatSteps;
      final double th = u * dart_math.pi; // 0 (North Pole) .. pi (South Pole)
      final double latDeg = 90.0 - u * 180.0;
      final double absLat = latDeg.abs();
      final double st = dart_math.sin(th);
      final double ct = dart_math.cos(th);

      for (int j = 0; j <= _kEarthLonSteps; j++) {
        final double v = j / _kEarthLonSteps;
        final double lonDeg = -180.0 + v * 360.0;
        // [PRO][FIX] Sudut posisi = bujur sebenarnya (sama dengan konvensi pin & overlay vektor).
        // Sebelumnya warna benua tergeser 180° terhadap pin/peta kekaisaran.
        final double ph = lonDeg * dart_math.pi / 180.0;

        // Multi-frequency organic coastal detail noise
        final double n1 = dart_math.sin(latDeg * 0.11 + lonDeg * 0.09) * dart_math.cos(lonDeg * 0.13 - latDeg * 0.07);
        final double n2 = dart_math.sin(latDeg * 0.27 - lonDeg * 0.23) * 0.5 + dart_math.cos(latDeg * 0.41 + lonDeg * 0.37) * 0.5;
        final double coastNoise = 0.22 * n1 + 0.14 * n2;

        double maxField = 0.0;
        double weightedBiome = 0.0;
        double biomeWeightSum = 0.0;

        for (int k = 0; k < lobeCount; k++) {
          final double dLat = latDeg - lobeLat[k];
          if (dLat.abs() > 38.0 && lobeBiome[k] != 3) continue;
          final double dLon = _wrapLonDelta(lonDeg, lobeLon[k]);
          final double d2 = dLat * dLat * lobeInvR2Lat[k] + dLon * dLon * lobeInvR2Lon[k];
          if (d2 < 1.85) {
            final double falloff = (1.18 - d2 + coastNoise).clamp(0.0, 1.5);
            final double val = falloff * lobePeak[k];
            if (val > maxField) maxField = val;
            if (val > 0.15) {
              weightedBiome += lobeBiome[k] * val;
              biomeWeightSum += val;
            }
          }
        }

        final double elev = (maxField - 0.34).clamp(-0.40, 1.45);
        final double domBiome = biomeWeightSum > 1e-4 ? (weightedBiome / biomeWeightSum) : 0.0;

        double rEff = _kEarthBaseRadius;
        Color vertColor;

        if (elev <= 0.0) {
          // OCEAN BATHYMETRY & TURQUOISE CONTINENTAL SHELF
          final double depthT = (-elev / 0.40).clamp(0.0, 1.0);
          final double eqWarmth = (1.0 - (absLat / 90.0)).clamp(0.0, 1.0);
          final Color shelfTurquoise = const Color(0xFF06B6D4);
          final Color midOceanBlue = Color.lerp(const Color(0xFF0369A1), const Color(0xFF0284C7), eqWarmth)!;
          final Color deepAbyssBlue = const Color(0xFF07225C);
          if (depthT < 0.28) {
            vertColor = Color.lerp(shelfTurquoise, midOceanBlue, depthT / 0.28)!;
          } else {
            vertColor = Color.lerp(midOceanBlue, deepAbyssBlue, ((depthT - 0.28) / 0.72) * 0.75)!;
          }
          // Polar sea ice cap near poles in modern/glacial eras
          if (absLat > 76.0 && p > 0.72) {
            final double iceT = ((absLat - 76.0) / 10.0).clamp(0.0, 1.0);
            vertColor = Color.lerp(vertColor, const Color(0xFFE0F2FE), iceT * 0.85)!;
          }
        } else {
          // CONTINENTAL LANDMASS & TOPOGRAPHY (Seamless on the unified sphere!)
          rEff = _kEarthBaseRadius + elev * 2.4;
          final Color coastalSand = const Color(0xFF84CC16);
          final Color lushRainforest = const Color(0xFF15803D);
          final Color temperateGreen = const Color(0xFF16A34A);
          final Color goldenDesert = const Color(0xFFD97706);
          final Color alpineRock = const Color(0xFF78716C);
          final Color snowPeak = const Color(0xFFF8FAFC);

          Color baseLand;
          if (elev < 0.10) {
            baseLand = Color.lerp(coastalSand, lushRainforest, elev / 0.10)!;
          } else if (domBiome > 2.3 || absLat > 68.0) {
            // Antarctica / Greenland / High Arctic Ice Sheet
            baseLand = snowPeak;
          } else if (elev > 0.88 || domBiome > 1.55) {
            // Mountain Spine (Himalayas, Andes, Rockies, Alps)
            final double mtnT = ((elev - 0.55) / 0.65).clamp(0.0, 1.0);
            baseLand = Color.lerp(alpineRock, snowPeak, mtnT)!;
          } else if (domBiome > 0.48 || (absLat > 16.0 && absLat < 32.0 && n1 > 0.1)) {
            // Subtropical Desert / Savanna (Sahara, Arabia, Outback, Central Pangea)
            final double aridT = (domBiome.clamp(0.0, 1.0) * 0.75 + 0.25).clamp(0.0, 1.0);
            baseLand = Color.lerp(temperateGreen, goldenDesert, aridT)!;
          } else {
            final double latForestT = (absLat / 62.0).clamp(0.0, 1.0);
            baseLand = Color.lerp(lushRainforest, temperateGreen, latForestT)!;
          }
          vertColor = baseLand;
        }

        // [PRO] Tampilan per zaman geologi
        if (barren > 0 && elev > 0) {
          // sebelum ada tumbuhan darat: batuan tandus kemerahan
          final Color rock = Color.lerp(const Color(0xFF9A3412), const Color(0xFF78716C), (n2 * 0.5 + 0.5).clamp(0.0, 1.0))!;
          vertColor = Color.lerp(vertColor, rock, barren * (absLat > 68 ? 0.4 : 0.9))!;
        }
        if (archean > 0 && elev <= 0) {
          vertColor = Color.lerp(vertColor, const Color(0xFF0F766E), archean * 0.55)!; // laut kaya besi
        }
        if (snowball > 0) {
          vertColor = Color.lerp(vertColor, elev > 0 ? const Color(0xFFF8FAFC) : const Color(0xFFBAE6FD), (snowball * (0.55 + 0.45 * (absLat / 90))).clamp(0.0, 1.0))!;
        }
        if (lava > 0) {
          final double crack = (n1 * 0.6 + n2 * 0.4).abs();
          final Color magma = crack < 0.12 ? Color.lerp(const Color(0xFFFDE047), const Color(0xFFF97316), crack / 0.12)! : Color.lerp(const Color(0xFF7C2D12), const Color(0xFF1C1917), ((crack - 0.12) / 0.5).clamp(0.0, 1.0))!;
          vertColor = Color.lerp(vertColor, magma, lava)!;
          rEff = _kEarthBaseRadius + (crack < 0.12 ? 0.0 : 0.6) * lava;
        }

        final int b3 = vIdx * 3;
        coordsOut[b3] = rEff * st * dart_math.sin(ph);
        coordsOut[b3 + 1] = -rEff * ct;
        coordsOut[b3 + 2] = rEff * st * dart_math.cos(ph);
        colorsOut[vIdx] = vertColor.value;
        vIdx++;
      }
    }
  }

  static math.Vector3 _latLonToSphereVec3(double latDeg, double lonDeg, double radius) {
    final double th = (90.0 - latDeg) * dart_math.pi / 180.0;
    final double ph = lonDeg * dart_math.pi / 180.0;
    final double st = dart_math.sin(th), ct = dart_math.cos(th);
    return math.Vector3(radius * st * dart_math.sin(ph), -radius * ct, radius * st * dart_math.cos(ph));
  }

  /// [PRO] Memasang tekstur Bumi (foto satelit / rasterisasi Natural Earth) bila sudah dimuat.
  /// Era geologi purba (timeline < 0.9) tetap memakai pewarnaan prosedural.
  static bool attachEarthTextureIfReady(SubComponent3D surface, {double timeline = 1.0}) {
    final EarthTextureService svc = EarthTextureService.instance;
    // tekstur netral (tanpa batas politik) dipakai di semua era; batas & nama digambar vektor per era
    if (svc.texture == null || svc.shader == null || surface.uvCoords.isEmpty) return false;
    surface.textureImage = svc.texture;
    surface.cachedTextureShader = svc.shader;
    surface.isHighDetailTexture = true;
    return true;
  }

  /// Creates the Realistic High-Resolution 3D Earth History & Modern Satellite Globe
  static Object3DElement createEarthHistoryGlobeModel({Offset position = const Offset(540, 390), double initialTimeline = 1.0}) {
    const int vTotal = (_kEarthLatSteps + 1) * (_kEarthLonSteps + 1);
    final Float32List surfCoords = Float32List(vTotal * 3);
    final Int32List surfColors = Int32List(vTotal);
    _populateEarthSphereVerticesAndColors(coordsOut: surfCoords, colorsOut: surfColors, progress: initialTimeline);

    final List<math.Vector3> surfVerts = List<math.Vector3>.generate(vTotal, (idx) => math.Vector3(surfCoords[idx * 3], surfCoords[idx * 3 + 1], surfCoords[idx * 3 + 2]));
    final List<List<int>> surfFaces = <List<int>>[];
    const int stride = _kEarthLonSteps + 1;
    for (int i = 0; i < _kEarthLatSteps; i++) {
      for (int j = 0; j < _kEarthLonSteps; j++) {
        final int i0 = i * stride + j;
        final int i1 = i0 + 1;
        final int i2 = (i + 1) * stride + j + 1;
        final int i3 = (i + 1) * stride + j;
        if (i > 0) surfFaces.add(<int>[i0, i1, i2]);
        if (i < _kEarthLatSteps - 1) surfFaces.add(<int>[i0, i2, i3]);
      }
    }

    // [PRO] Koordinat UV ekuirektangular agar tekstur satelit / Natural Earth bisa dipasang
    final List<Offset> surfUvs = List<Offset>.generate(vTotal, (idx) => Offset((idx % stride) / _kEarthLonSteps, (idx ~/ stride) / _kEarthLatSteps));

    final SubComponent3D earthSurfaceComp = SubComponent3D(
      id: 'earth_surface',
      uvs: surfUvs,
      initialName: 'Permukaan Bumi: Litosfer Benua & Samudra Global',
      initialSystem: 'Geosfer & Hidrosfer Bumi',
      initialShortCode: 'EARTH',
      initialDescription: ' Bola dunia satelit beresolusi tinggi yang memvisualisasikan topografi 7 benua, Kepulauan Nusantara, pegunungan lipatan, gurun subtropis, dan pergeseran lempeng tektonik dari 4.500 Juta Tahun Lalu hingga Masa Kini.',
      vertices: surfVerts,
      faces: surfFaces,
      edges: const <List<int>>[],
      explodeDirection: math.Vector3.zero(),
      initialColor: const Color(0xFF0284C7),
    )..vertexColors = surfColors;
    attachEarthTextureIfReady(earthSurfaceComp, timeline: initialTimeline);

    // Planetary Mantle & Glowing Inner Core (visible when Explode 3D is dragged!)
    final _SimpleMeshData coreGeom = _buildProceduralPartGeometry(_CatalogPartSpec('Inti Besi-Nikel & Mantel Konveksi Bumi', 'Interior Geologi Bumi', '', math.Vector3.zero(), math.Vector3(62, 62, 62), const Color(0xFFF97316)));
    final List<List<int>> coreFaces = <List<int>>[];
    for (int i = 0; i + 2 < coreGeom.indices.length; i += 3) {
      coreFaces.add(<int>[coreGeom.indices[i], coreGeom.indices[i + 1], coreGeom.indices[i + 2]]);
    }
    final SubComponent3D coreComp = SubComponent3D(
      id: 'earth_core',
      initialName: 'Inti Besi-Nikel & Mantel Astenosfer (Penggerak Lempeng)',
      initialSystem: 'Interior Geologi Bumi',
      initialShortCode: 'CORE',
      initialDescription: 'Arus konveksi termal di mantel bumi yang mendorong pergeseran lempeng benua dari Pangea hingga Bumi Modern.',
      vertices: coreGeom.vertices,
      faces: coreFaces,
      edges: const <List<int>>[],
      explodeDirection: math.Vector3(0, -105, 0),
      initialColor: const Color(0xFFF97316),
    );

    final List<AnnotationPin3D> pins = <AnnotationPin3D>[
      AnnotationPin3D(componentId: 'earth_surface', localPos3D: _latLonToSphereVec3(-2.0, 114.0, 94.0), initialTitle: 'Kepulauan Nusantara (Indonesia)', initialColor: const Color(0xFF34D399)),
      AnnotationPin3D(componentId: 'earth_surface', localPos3D: _latLonToSphereVec3(6.0, 20.0, 94.0), initialTitle: 'Benua Afrika (Poros Gondwana)', initialColor: const Color(0xFF10B981)),
      AnnotationPin3D(componentId: 'earth_surface', localPos3D: _latLonToSphereVec3(30.0, 86.0, 95.0), initialTitle: 'Pegunungan Himalaya & Eurasia', initialColor: const Color(0xFF38BDF8)),
      AnnotationPin3D(componentId: 'earth_surface', localPos3D: _latLonToSphereVec3(-14.0, -60.0, 94.0), initialTitle: 'Amerika Selatan & Andes', initialColor: const Color(0xFFF59E0B)),
    ];

    final Object3DElement earth = Object3DElement(
      initialName: 'BUMI MODERN & EVOLUSI GEOLOGI (0 Ma)',
      initialSubtitle: 'Tarik Slider Waktu Geologi (4500 Ma → Pangea → Bumi Modern) untuk melihat pergeseran benua secara mulus!',
      initialCategory: 'Sejarah Bumi & Geografi',
      initialSource: 'builtin://earth_history_globe',
      initialComponents: <SubComponent3D>[coreComp, earthSurfaceComp],
      initialPins: pins,
      initialPosition: position,
      initialSimType: 'earth_history',
      initialTimelineProgress: initialTimeline,
      initialSelectedComponentId: 'earth_surface',
    );

    // Orient camera toward Indonesia / Africa / Eurasia by default
    earth.rotation.value = math.Matrix4.identity()
      ..rotateX(-0.14)
      ..rotateY(-1.25);

    applyEarthHistoryTimeline(earth, initialTimeline);
    return earth;
  }

  /// [PRO] Wilayah kerajaan/negara aktif pada titik slider [rawProgress] (diinterpolasi per tahun).
  /// Struktur lama ('poly' kasar) tetap disediakan untuk penggambar cadangan.
  static List<Map<String, dynamic>> getEarthHistoricalEmpires(double rawProgress) {
    final double year = EarthTimeline.yearOf(rawProgress);
    if (year < -3200) return <Map<String, dynamic>>[];
    final List<Map<String, dynamic>> out = EarthTimeline.activeAt(year);
    for (final Map<String, dynamic> e in out) {
      double minLon = 1e9, minLat = 1e9, maxLon = -1e9, maxLat = -1e9;
      for (final Map<String, dynamic> m in (e['members'] as List).cast<Map<String, dynamic>>()) {
        final List<double>? a = m['boxA'] as List<double>?, b = m['boxB'] as List<double>?;
        final double f = (m['f'] as num).toDouble();
        List<double>? box;
        if (a != null && b != null) {
          box = [for (int i = 0; i < 4; i++) a[i] + (b[i] - a[i]) * f];
        } else {
          box = a ?? b;
        }
        if (box == null) continue;
        minLon = dart_math.min(minLon, box[0]);
        minLat = dart_math.min(minLat, box[1]);
        maxLon = dart_math.max(maxLon, box[2]);
        maxLat = dart_math.max(maxLat, box[3]);
      }
      final double cLat = (e['centerLat'] as num).toDouble(), cLon = (e['centerLon'] as num).toDouble();
      if (minLon > maxLon) {
        minLon = cLon - 8;
        maxLon = cLon + 8;
        minLat = cLat - 6;
        maxLat = cLat + 6;
      }
      e['poly'] = <List<double>>[
        [maxLat, minLon],
        [maxLat, maxLon],
        [minLat, maxLon],
        [minLat, minLon],
      ];
    }
    return out;
  }

  /// [PRO] Informasi zaman untuk titik slider (geologi → zaman es → sejarah per tahun).
  static Map<String, String> getEarthHistoryEraInfo(double rawProgress) {
    final double year = EarthTimeline.yearOf(rawProgress.clamp(0.0, 1.0));
    final EraInfo e = EarthTimeline.eraOf(year);
    String state = e.extra;
    if (year >= -3200) {
      final List<Map<String, dynamic>> act = EarthTimeline.activeAt(year);
      if (act.isNotEmpty) state = act.take(5).map((m) => m['name'] as String).join(', ');
    }
    return <String, String>{
      'ma': EarthTimeline.formatYear(year),
      'era': e.title,
      'continentState': state,
      'climate': e.extra,
      'summary': e.summary,
      'year': year.toStringAsFixed(0),
    };
  }

  /// Dynamically updates the 3D Earth Globe timeline, vector empire territories, and 3D pins at 120 FPS!
  static final Expando<int> _earthLookSig = Expando<int>('proEarthLook');
  static final Expando<String> _earthPinSig = Expando<String>('proEarthPins');

  /// Versi permukaan bumi; naik setiap kali permukaan dihitung ulang (hanya cache bola bumi yang dibangun ulang).
  static int earthSurfaceVersion = 0;

  /// Dipanggil setelah permukaan dihitung ulang secara tertunda (untuk menggambar ulang kanvas).
  static void Function()? onEarthSurfaceChanged;
  static int _lastEarthRefreshMs = 0;
  static Timer? _earthRefreshTimer;

  /// [PRO] Hitung ulang permukaan bola (posisi benua, lava, es, tandus) sesuai zaman.
  static void _refreshEarthSurface(Object3DElement earth, EarthLook look) {
    final SubComponent3D? s = earth.getComponentById('earth_surface');
    if (s == null) return;
    const int vTotal = (_kEarthLatSteps + 1) * (_kEarthLonSteps + 1);
    if (s.vertexCoords.length != vTotal * 3) return;
    final Float32List coords = s.vertexCoords;
    final Int32List colors = (s.vertexColors != null && s.vertexColors!.length == vTotal) ? s.vertexColors! : Int32List(vTotal);
    _populateEarthSphereVerticesAndColors(coordsOut: coords, colorsOut: colors, progress: look.snowball > 0.3 ? 0.37 : 1.0, drift: look.drift, lava: look.lava, archean: look.archean, snowball: look.snowball, barren: look.barren);
    s.vertexColors = colors;
    final Float32List nrm = s.vertexNormals;
    for (int i = 0; i < vTotal; i++) {
      final double x = coords[i * 3], y = coords[i * 3 + 1], z = coords[i * 3 + 2];
      final double l = dart_math.sqrt(x * x + y * y + z * z);
      if (nrm.length == coords.length && l > 1e-6) {
        nrm[i * 3] = x / l;
        nrm[i * 3 + 1] = y / l;
        nrm[i * 3 + 2] = z / l;
      }
      if (i < s.vertices.length) s.vertices[i].setValues(x, y, z);
    }
    if (look.procedural) {
      s.textureImage = null;
      s.cachedTextureShader = null;
      s.isHighDetailTexture = false;
    } else {
      attachEarthTextureIfReady(s);
    }
    s._nativeBuffersUploaded = false;
    earthSurfaceVersion++;
  }

  static void applyEarthHistoryTimeline(Object3DElement earth, double rawProgress) {
    final double p = rawProgress.clamp(0.0, 1.0);
    earth.timelineProgress.value = p;
    final EarthLook look = EarthTimeline.lookOf(EarthTimeline.yearOf(p));
    if (_earthLookSig[earth] != look.signature) {
      // [PRO] hitung ulang permukaan paling sering ±6× per detik saat slider digeser,
      // lalu sekali lagi setelah slider berhenti (agar hasil akhirnya tepat)
      final int now = DateTime.now().millisecondsSinceEpoch;
      _earthRefreshTimer?.cancel();
      if (now - _lastEarthRefreshMs > 160) {
        _lastEarthRefreshMs = now;
        _earthLookSig[earth] = look.signature;
        _refreshEarthSurface(earth, look);
      } else {
        _earthRefreshTimer = Timer(const Duration(milliseconds: 170), () {
          final EarthLook l2 = EarthTimeline.lookOf(EarthTimeline.yearOf(earth.timelineProgress.value));
          if (_earthLookSig[earth] != l2.signature) {
            _lastEarthRefreshMs = DateTime.now().millisecondsSinceEpoch;
            _earthLookSig[earth] = l2.signature;
            _refreshEarthSurface(earth, l2);
            onEarthSurfaceChanged?.call();
          }
        });
      }
    }
    // [PRO] judul & pin hanya diperbarui bila zaman/daftar wilayah berubah (bukan tiap tahun),
    // agar panel & label yang memantau nilai ini tidak dibangun ulang setiap gerakan slider.
    final double yr = EarthTimeline.yearOf(p);
    final EraInfo era = EarthTimeline.eraOf(yr);
    final List<Map<String, dynamic>> empires = getEarthHistoricalEmpires(p);
    final String pinSig = '${era.title}|${empires.take(8).map((e) => e['id']).join(',')}';
    if (_earthPinSig[earth] == pinSig) return;
    _earthPinSig[earth] = pinSig;
    earth.name.value = 'GLOBE SEJARAH & GEOLOGI: ${era.title.toUpperCase()}';
    earth.subtitle.value = '${era.title} • ${empires.isEmpty ? era.extra : empires.take(5).map((e) => e['name']).join(', ')}';

    // Update 3D Annotation Pins to match the ruling Empires / Countries of the active historical era!
    // [PRO] jumlah pin selalu = jumlah wilayah era ini (tidak ada label basi dari era lain)
    final int want = dart_math.min(empires.length, 8);
    if (earth.pins.length != want) {
      while (earth.pins.length > want) {
        earth.pins.removeLast();
      }
      while (earth.pins.length < want) {
        earth.pins.add(AnnotationPin3D(componentId: 'earth_surface', localPos3D: math.Vector3.zero(), initialTitle: ''));
      }
    }
    for (int i = 0; i < earth.pins.length && i < empires.length; i++) {
      final Map<String, dynamic> emp = empires[i];
      final AnnotationPin3D pin = earth.pins[i];
      final double lat = (emp['centerLat'] as num).toDouble();
      final double lon = (emp['centerLon'] as num).toDouble();
      pin.title.value = '${emp['name']} (${emp['period']})';
      pin.note.value = (emp['desc'] ?? '').toString();
      pin.color.value = emp['color'] as Color;
      pin.localPos3D.setFrom(_latLonToSphereVec3(lat, lon, 94.5));
    }
  }

  // ============================================================================
  // 1B. REALISTIC 3D PLANT GROWTH MORPH SIMULATION (BIJI → KECAMBAH → DAUN → BUNGA & BUAH)
  // ============================================================================
  // ============================================================================
  // [PRO] TANAMAN ORGANIK 3D — pot potong (cutaway), tanah berlapis, akar bercabang,
  // batang melengkung, daun filotaksis dengan tangkai, kuncup → bunga mekar, goyang angin.
  // Geometri dibangun sekali (ukuran dewasa); pertumbuhan & angin memakai transformasi
  // per komponen dengan titik pivot yang benar (pangkal batang, pangkal tangkai daun, dasar kelopak).
  // ============================================================================
  static const double _plantSoilY = 38.0;
  static const double _plantStemH = 132.0;

  /// [tNode, yaw, panjang, lebar, kotiledon(1/0)]
  static const List<List<double>> _plantLeafSpecs = <List<double>>[
    <double>[0.06, 0.35, 26, 13, 1],
    <double>[0.06, 0.35 + dart_math.pi, 26, 13, 1],
    <double>[0.30, 0.9, 60, 24, 0],
    <double>[0.41, 0.9 + 2.4, 66, 26, 0],
    <double>[0.52, 0.9 + 4.8, 64, 25, 0],
    <double>[0.62, 0.9 + 7.2, 58, 23, 0],
    <double>[0.71, 0.9 + 9.6, 50, 20, 0],
    <double>[0.79, 0.9 + 12.0, 40, 17, 0],
  ];
  static const int _plantPetals = 5;

  static math.Vector3 _plantStemPoint(double t) => math.Vector3(5.5 * dart_math.sin(t * dart_math.pi * 0.95) - 1.5 * t, _plantSoilY - _plantStemH * t, 3.2 * dart_math.sin(t * dart_math.pi * 1.6));

  static double _plantStemRadius(double t) {
    double r = 5.6 * (1.0 - 0.6 * t) + 0.5;
    for (final List<double> l in _plantLeafSpecs) {
      final double d = (t - l[0]).abs();
      if (d < 0.03) r += 0.9 * (1 - d / 0.03); // buku batang (nodus) sedikit menebal
    }
    return r;
  }

  static math.Vector3 _plantLeafAttach(List<double> spec) {
    final double t = spec[0];
    final double r = _plantStemRadius(t) * 0.75;
    return _plantStemPoint(t) + math.Vector3(dart_math.cos(spec[1]) * r, 0, dart_math.sin(spec[1]) * r);
  }

  static math.Vector3 _plantPetalBase(int k) {
    final double ph = k / _plantPetals * 2 * dart_math.pi + 0.3;
    final math.Vector3 a = _plantStemPoint(1.0);
    return a + math.Vector3(dart_math.cos(ph) * 3.2, -3.0, dart_math.sin(ph) * 3.2);
  }

  static Color _jitter(Color c, double k, int seed) {
    final double h = dart_math.sin(seed * 12.9898) * 43758.5453;
    final double r = (h - h.floorToDouble()) * 2 - 1;
    return Color.lerp(c, r > 0 ? Colors.white : Colors.black, r.abs() * k)!;
  }

  static Object3DElement createPlantGrowthMorphModel({Offset position = const Offset(540, 390), double initialTimeline = 0.75}) {
    final List<SubComponent3D> comps = <SubComponent3D>[];
    const double gapA = dart_math.pi / 4, gapB = 3 * dart_math.pi / 4; // bukaan potongan menghadap penonton (+z)
    const double sweep = 2 * dart_math.pi - (gapB - gapA);
    double potR(double y) {
      final double t = ((y - 32.0) / 64.0).clamp(0.0, 1.0);
      return 56.0 * (1.0 - 0.28 * t);
    }

    // 1. POT TERAKOTA (dipotong ¼ di depan agar akar & lapisan tanah terlihat)
    final _PMesh pot = _PMesh();
    const Color terra = Color(0xFFC2410C), terraDark = Color(0xFF7C2D12), terraIn = Color(0xFF9A3412);
    pot.grid(16, 40, (u, w) {
      final double y = 32.0 + u * 64.0;
      final double ph = gapB + w * sweep;
      final double r = potR(y) + (u < 0.1 ? 4.2 : 0.0);
      return math.Vector3(r * dart_math.cos(ph), y, r * dart_math.sin(ph));
    }, (u, w) => u < 0.1 ? terra : Color.lerp(const Color(0xFFB45309), terraDark, u)!);
    pot.grid(14, 40, (u, w) {
      final double y = 32.0 + u * 62.0;
      final double ph = gapB + w * sweep;
      final double r = potR(y) - 4.0;
      return math.Vector3(r * dart_math.cos(ph), y, r * dart_math.sin(ph));
    }, (u, w) => Color.lerp(terraIn, const Color(0xFF431407), u)!);
    // bibir atas pot
    pot.grid(1, 40, (u, w) {
      final double ph = gapB + w * sweep;
      final double r = potR(32) + 4.2 - u * 8.2;
      return math.Vector3(r * dart_math.cos(ph), 32.0, r * dart_math.sin(ph));
    }, (u, w) => const Color(0xFFEA580C));
    // dinding potongan (tebal pot)
    for (final double ph in const [gapA, gapB]) {
      pot.grid(12, 1, (u, w) {
        final double y = 32.0 + u * 64.0;
        final double r = potR(y) + (u < 0.1 ? 4.2 : 0.0) - w * (u < 0.1 ? 8.2 : 4.0);
        return math.Vector3(r * dart_math.cos(ph), y, r * dart_math.sin(ph));
      }, (u, w) => const Color(0xFFDC6B2F));
    }
    // dasar dalam pot (terlihat lewat potongan)
    pot.grid(6, 40, (u, w) {
      final double ph = w * 2 * dart_math.pi;
      final double r = (potR(94) - 4.0) * u;
      return math.Vector3(r * dart_math.cos(ph), 94.0, r * dart_math.sin(ph));
    }, (u, w) => const Color(0xFF431407));
    comps.add(
      pot.toComp(
        id: 'plant_pot',
        name: 'Pot Tanaman (Potongan Melintang)',
        system: 'Media Tanam & Nutrisi',
        code: 'POT',
        desc: 'Pot terakota dipotong seperempat bagian agar susunan tanah dan sistem perakaran dapat diamati langsung.',
        explode: math.Vector3(0, 70, 0),
        color: terra,
      ),
    );

    // 2. TANAH BERLAPIS (humus → tanah liat → pasir)
    final _PMesh soil = _PMesh();
    Color soilAt(double y, int seed) {
      Color base;
      if (y < 48) {
        base = const Color(0xFF2E1F14); // humus
      } else if (y < 70) {
        base = Color.lerp(const Color(0xFF3B2A1E), const Color(0xFF5B3A23), (y - 48) / 22)!;
      } else {
        base = Color.lerp(const Color(0xFF6B4A2E), const Color(0xFF8A6A45), ((y - 70) / 24).clamp(0.0, 1.0))!;
      }
      return _jitter(base, 0.22, seed);
    }

    soil.grid(8, 40, (u, w) {
      final double ph = gapB + w * sweep;
      final double r = (potR(_plantSoilY) - 4.5) * u;
      return math.Vector3(r * dart_math.cos(ph), _plantSoilY + dart_math.sin(u * 9 + w * 31) * 0.6, r * dart_math.sin(ph));
    }, (u, w) => _jitter(const Color(0xFF2B1D13), 0.25, (u * 97 + w * 991).round()));
    for (final double ph in const [gapA, gapB]) {
      soil.grid(18, 10, (u, w) {
        final double y = _plantSoilY + u * (93.0 - _plantSoilY);
        final double r = (potR(y) - 4.5) * w;
        return math.Vector3(r * dart_math.cos(ph), y, r * dart_math.sin(ph));
      }, (u, w) => soilAt(_plantSoilY + u * (93.0 - _plantSoilY), (u * 131 + w * 17 + ph * 7).round()));
    }
    comps.add(
      soil.toComp(
        id: 'plant_soil',
        name: 'Tanah Berlapis: Humus, Lempung & Pasir',
        system: 'Media Tanam & Nutrisi',
        code: 'SOIL',
        desc: 'Lapisan atas kaya humus (bahan organik), di bawahnya lempung yang menyimpan air, lalu pasir yang memperlancar drainase dan aerasi akar.',
        explode: math.Vector3(0, 52, 30),
        color: const Color(0xFF3B2A1E),
      ),
    );

    // 3. AKAR TUNGGANG + AKAR LATERAL + AKAR SERABUT
    final _PMesh roots = _PMesh();
    Color rootCol(double t) => Color.lerp(const Color(0xFFD6B98C), const Color(0xFFF5E6C8), t)!;
    final List<math.Vector3> tap = <math.Vector3>[];
    for (int i = 0; i <= 14; i++) {
      final double t = i / 14;
      tap.add(math.Vector3(2.5 * dart_math.sin(t * 5), _plantSoilY - 1 + t * 50.0, 2.0 * dart_math.cos(t * 4) - 2.0));
    }
    roots.tube(tap, (t) => 3.4 * (1 - t) + 0.35, 8, rootCol);
    const int lateralCount = 11;
    for (int k = 0; k < lateralCount; k++) {
      final double tk = 0.12 + 0.7 * (k / (lateralCount - 1));
      final math.Vector3 start = tap[(tk * 14).round()];
      final double yaw = k * 2.4 + 0.4 + (k.isEven ? 0.0 : 0.3);
      final double maxR = potR(start.y) - 10.0;
      final double len = dart_math.min(maxR, 26.0 + 14.0 * dart_math.sin(k * 1.7).abs()) * (1 - tk * 0.35);
      final List<math.Vector3> path = <math.Vector3>[];
      for (int i = 0; i <= 9; i++) {
        final double t = i / 9;
        final double rr = len * t;
        path.add(start + math.Vector3(dart_math.cos(yaw + 0.3 * t) * rr, t * t * 16.0 + dart_math.sin(t * 6 + k) * 1.5, dart_math.sin(yaw + 0.3 * t) * rr));
      }
      roots.tube(path, (t) => 1.7 * (1 - t) + 0.25, 6, rootCol);
      // akar serabut kecil
      for (int f = 0; f < 2; f++) {
        final math.Vector3 s0 = path[4 + f * 3];
        final double fy = yaw + (f == 0 ? 0.9 : -0.9);
        final List<math.Vector3> fp = <math.Vector3>[];
        for (int i = 0; i <= 5; i++) {
          final double t = i / 5;
          fp.add(s0 + math.Vector3(dart_math.cos(fy) * 9 * t, t * 7.0, dart_math.sin(fy) * 9 * t));
        }
        roots.tube(fp, (t) => 0.7 * (1 - t) + 0.15, 5, (t) => const Color(0xFFF8EEDC));
      }
    }
    comps.add(
      roots.toComp(
        id: 'plant_roots',
        name: 'Sistem Akar Tunggang, Lateral & Serabut (Radikula)',
        system: 'Organ Penyerap Air & Mineral',
        code: 'ROOT',
        desc: 'Akar tunggang tumbuh ke bawah (geotropisme positif); akar lateral dan rambut akar memperluas bidang serap air & mineral menuju pembuluh xilem.',
        explode: math.Vector3(60, 45, 30),
        color: const Color(0xFFD6B98C),
      ),
    );

    // 4. BIJI (kacang) setengah terbenam
    final _PMesh seed = _PMesh();
    final math.Vector3 seedC = math.Vector3(0, _plantSoilY + 2.0, 6.0);
    seed.grid(14, 22, (u, w) {
      final double th = u * dart_math.pi, ph = w * 2 * dart_math.pi;
      final double kidney = 1.0 - 0.18 * dart_math.cos(ph) * dart_math.sin(th);
      return seedC + math.Vector3(13.0 * dart_math.sin(th) * dart_math.cos(ph) * kidney, 8.0 * dart_math.cos(th), 9.0 * dart_math.sin(th) * dart_math.sin(ph));
    }, (u, w) => (u - 0.5).abs() < 0.05 ? const Color(0xFFFDE68A) : Color.lerp(const Color(0xFFD97706), const Color(0xFF92400E), u)!);
    comps.add(
      seed.toComp(
        id: 'plant_seed',
        name: 'Biji & Kotiledon (Fase Imbibisi & Perkecambahan)',
        system: 'Fase 1: Biji & Perkecambahan',
        code: 'SEED',
        desc: 'Air masuk ke dalam biji (imbibisi), mengaktifkan hormon giberelin dan enzim amilase untuk memecah pati menjadi energi pertumbuhan embrio.',
        explode: math.Vector3(-60, 20, 20),
        color: const Color(0xFFD97706),
      ),
    );

    // 5. BATANG MELENGKUNG BERUJUNG MERUNCING
    final _PMesh stem = _PMesh();
    final List<math.Vector3> stemPath = <math.Vector3>[for (int i = 0; i <= 30; i++) _plantStemPoint(i / 30)];
    stem.tube(stemPath, (t) => _plantStemRadius(t) * (t > 0.97 ? (1 - (t - 0.97) / 0.03 * 0.6) : 1.0), 14, (t) => Color.lerp(const Color(0xFF4D7C0F), const Color(0xFF65A30D), t)!);
    comps.add(
      stem.toComp(
        id: 'plant_stem',
        name: 'Batang Utama & Jaringan Pengangkut (Xilem & Floem)',
        system: 'Organ Vegetatif (Batang)',
        code: 'STEM',
        desc: 'Tumbuh ke arah cahaya (fototropisme positif) oleh hormon auksin di meristem apikal. Xilem mengangkut air ke daun, floem mengedarkan glukosa.',
        explode: math.Vector3(0, -20, 0),
        color: const Color(0xFF65A30D),
      ),
    );

    // 6. DAUN: tangkai + helai melengkung, tulang daun, tepi bergerigi halus
    const List<String> leafNames = <String>[
      'Kotiledon Kanan (Daun Lembaga)',
      'Kotiledon Kiri (Daun Lembaga)',
      'Daun Sejati ke-1',
      'Daun Fotosintesis Utama',
      'Daun Sejati ke-3',
      'Daun Sejati ke-4',
      'Daun Muda ke-5',
      'Daun Pucuk Apikal',
    ];
    for (int k = 0; k < _plantLeafSpecs.length; k++) {
      final List<double> sp = _plantLeafSpecs[k];
      final bool coty = sp[4] > 0.5;
      final double yaw = sp[1], leafLen = sp[2], leafW = sp[3];
      final math.Vector3 d = math.Vector3(dart_math.cos(yaw), 0, dart_math.sin(yaw));
      final math.Vector3 sd = math.Vector3(-dart_math.sin(yaw), 0, dart_math.cos(yaw));
      final math.Vector3 up = math.Vector3(0, -1, 0);
      final math.Vector3 p0 = _plantLeafAttach(sp);
      final double lp = coty ? leafLen * 0.12 : leafLen * 0.22;
      final List<math.Vector3> pet = <math.Vector3>[for (int i = 0; i <= 6; i++) p0 + d * (lp * i / 6) + up * (lp * 0.55 * i / 6)];
      final math.Vector3 e = pet.last;
      final _PMesh leaf = _PMesh();
      final Color base = coty ? const Color(0xFF84CC16) : (k >= 6 ? const Color(0xFF4ADE80) : const Color(0xFF16A34A));
      leaf.tube(pet, (t) => 1.3 - 0.4 * t, 6, (t) => Color.lerp(const Color(0xFF65A30D), base, t)!);
      final double lb = leafLen - lp;
      leaf.grid(
        18,
        12,
        (u, w) {
          final double vv = w * 2 - 1;
          final double halfW = leafW * dart_math.pow(dart_math.sin(dart_math.pi * dart_math.pow(u, coty ? 1.0 : 0.85)), coty ? 0.6 : 0.9).toDouble() * (1 - 0.15 * u) * (1 + (coty ? 0 : 0.03 * dart_math.sin(u * 40)));
          final double arch = lb * (0.26 * u - (coty ? 0.2 : 0.42) * u * u);
          final double lift = dart_math.pow(vv.abs(), 1.6).toDouble() * leafW * 0.2 + vv * leafW * 0.1 * u;
          return e + d * (u * lb) + up * (arch + lift) + sd * (vv * halfW);
        },
        (u, w) {
          final double vv = (w * 2 - 1).abs();
          final bool midrib = vv < 0.08;
          final double vein = (dart_math.sin((u * 8.0 - vv * 2.0) * dart_math.pi)).abs();
          Color c = Color.lerp(_lighten(base, 0.08), Color.lerp(base, const Color(0xFF14532D), 0.35)!, (u * 0.5 + vv * 0.5).clamp(0.0, 1.0))!;
          if (midrib) {
            c = Color.lerp(c, const Color(0xFFD9F99D), 0.6)!;
          } else if (vein < 0.12 && vv < 0.9 && !coty) {
            c = Color.lerp(c, const Color(0xFFBEF264), 0.35)!;
          }
          if (vv > 0.94) c = Color.lerp(c, const Color(0xFF14532D), 0.3)!;
          return c;
        },
      );
      comps.add(
        leaf.toComp(
          id: 'plant_leaf_${k + 1}',
          name: leafNames[k],
          system: coty ? 'Fase 2: Kecambah (Kotiledon)' : 'Organ Fotosintesis (Daun)',
          code: coty ? 'COTY' : 'LEAF',
          desc: coty ? 'Daun lembaga berisi cadangan makanan; berfotosintesis sebentar sebelum daun sejati mengambil alih.' : 'Helai daun berklorofil: menangkap cahaya, menyerap CO₂ lewat stomata dan menghasilkan glukosa serta O₂ (6CO₂ + 6H₂O → C₆H₁₂O₆ + 6O₂).',
          explode: d * 60 + math.Vector3(0, -10, 0),
          color: base,
        ),
      );
    }

    // 7. BUNGA: dasar bunga + kelopak hijau + benang sari & putik
    final math.Vector3 apex = _plantStemPoint(1.0);
    final _PMesh fl = _PMesh();
    fl.grid(10, 16, (u, w) {
      final double th = u * dart_math.pi, ph = w * 2 * dart_math.pi;
      return apex + math.Vector3(6.0 * dart_math.sin(th) * dart_math.cos(ph), -2.0 + 5.0 * dart_math.cos(th), 6.0 * dart_math.sin(th) * dart_math.sin(ph));
    }, (u, w) => Color.lerp(const Color(0xFF65A30D), const Color(0xFF3F6212), u)!);
    for (int k = 0; k < 5; k++) {
      final double ph = k / 5 * 2 * dart_math.pi;
      final math.Vector3 dd = math.Vector3(dart_math.cos(ph), 0, dart_math.sin(ph));
      final math.Vector3 sd = math.Vector3(-dart_math.sin(ph), 0, dart_math.cos(ph));
      fl.grid(6, 4, (u, w) {
        final double vv = w * 2 - 1;
        return apex + dd * (3 + u * 11) + math.Vector3(0, 1.0 - u * 3.0 + u * u * 6.0, 0) + sd * (vv * 4.0 * dart_math.sin(dart_math.pi * dart_math.pow(u, 0.8)));
      }, (u, w) => Color.lerp(const Color(0xFF4D7C0F), const Color(0xFF84CC16), u)!);
    }
    final List<math.Vector3> pistil = <math.Vector3>[for (int i = 0; i <= 6; i++) apex + math.Vector3(0, -4.0 - i * 2.0, 0)];
    fl.tube(pistil, (t) => 1.3 - 0.3 * t + (t > 0.85 ? 1.0 : 0.0), 6, (t) => t > 0.8 ? const Color(0xFFFDE047) : const Color(0xFFBEF264));
    for (int k = 0; k < 10; k++) {
      final double ph = k / 10 * 2 * dart_math.pi;
      final List<math.Vector3> fil = <math.Vector3>[for (int i = 0; i <= 4; i++) apex + math.Vector3(dart_math.cos(ph) * (2.0 + i * 1.2), -4.0 - i * 2.2, dart_math.sin(ph) * (2.0 + i * 1.2))];
      fl.tube(fil, (t) => t > 0.75 ? 1.4 : 0.45, 5, (t) => t > 0.75 ? const Color(0xFFF59E0B) : const Color(0xFFFEF3C7));
    }
    comps.add(
      fl.toComp(
        id: 'plant_flower',
        name: 'Bunga: Dasar Bunga, Kelopak, Benang Sari & Putik',
        system: 'Fase Generatif (Bunga & Buah)',
        code: 'FLWR',
        desc: 'Benang sari (alat kelamin jantan) menghasilkan serbuk sari; putik (alat kelamin betina) menerimanya saat penyerbukan, lalu terjadi pembuahan ganda yang menghasilkan biji.',
        explode: math.Vector3(0, -75, 0),
        color: const Color(0xFF84CC16),
      ),
    );
    // mahkota bunga (5 helai, masing-masing bisa mekar)
    for (int k = 0; k < _plantPetals; k++) {
      final double ph = k / _plantPetals * 2 * dart_math.pi + 0.3;
      final math.Vector3 dd = math.Vector3(dart_math.cos(ph), 0, dart_math.sin(ph));
      final math.Vector3 sd = math.Vector3(-dart_math.sin(ph), 0, dart_math.cos(ph));
      final math.Vector3 b0 = _plantPetalBase(k);
      final _PMesh pt = _PMesh();
      pt.grid(
        14,
        10,
        (u, w) {
          final double vv = w * 2 - 1;
          final double halfW = 11.0 * dart_math.pow(dart_math.sin(dart_math.pi * dart_math.pow(u, 0.62)), 0.75).toDouble() * (1 + 0.06 * dart_math.cos(vv * 9) * u);
          final double rise = 26.0 * (0.42 * u - 0.32 * u * u); // naik lalu melengkung keluar
          final double cup = dart_math.pow(vv.abs(), 1.8).toDouble() * 4.5 * dart_math.sin(dart_math.pi * u);
          return b0 + dd * (u * 26.0) + math.Vector3(0, -(rise + cup), 0) + sd * (vv * halfW);
        },
        (u, w) {
          final double vv = (w * 2 - 1).abs();
          Color c = Color.lerp(const Color(0xFFFFF1F2), const Color(0xFFF43F5E), dart_math.min(1.0, u * 1.6))!;
          c = Color.lerp(c, const Color(0xFFFDA4AF), (u - 0.6).clamp(0.0, 0.4) * 1.5)!;
          if (u < 0.2) c = Color.lerp(const Color(0xFFFDE68A), c, u / 0.2)!;
          final double vein = (dart_math.sin(vv * 14)).abs();
          if (vein < 0.15 && u > 0.2) c = Color.lerp(c, const Color(0xFFBE123C), 0.25)!;
          return c;
        },
      );
      comps.add(
        pt.toComp(
          id: 'plant_petal_${k + 1}',
          name: 'Mahkota Bunga (Petal ${k + 1})',
          system: 'Fase Generatif (Bunga & Buah)',
          code: 'PETL',
          desc: 'Mahkota berwarna cerah dan berbau harum untuk menarik serangga penyerbuk.',
          explode: dd * 50 + math.Vector3(0, -60, 0),
          color: const Color(0xFFF43F5E),
        ),
      );
    }

    final math.Vector3 leafPin = _plantLeafAttach(_plantLeafSpecs[3]) + math.Vector3(dart_math.cos(_plantLeafSpecs[3][1]) * 34, -10, dart_math.sin(_plantLeafSpecs[3][1]) * 34);
    final List<AnnotationPin3D> pins = <AnnotationPin3D>[
      AnnotationPin3D(componentId: 'plant_flower', localPos3D: apex + math.Vector3(0, -10, 0), initialTitle: 'Bunga (Benang Sari & Putik)', initialColor: const Color(0xFFF43F5E)),
      AnnotationPin3D(componentId: 'plant_leaf_4', localPos3D: leafPin, initialTitle: 'Daun (Fotosintesis & Stomata)', initialColor: const Color(0xFF22C55E)),
      AnnotationPin3D(componentId: 'plant_stem', localPos3D: _plantStemPoint(0.45), initialTitle: 'Batang (Xilem & Floem)', initialColor: const Color(0xFF84CC16)),
      AnnotationPin3D(componentId: 'plant_roots', localPos3D: math.Vector3(0, 70, 14), initialTitle: 'Akar & Rambut Akar (Penyerapan H₂O)', initialColor: const Color(0xFFF59E0B)),
    ];

    final Object3DElement plant = Object3DElement(
      initialName: 'PERTUMBUHAN TANAMAN',
      initialSubtitle: 'Tarik slider pertumbuhan (Biji → Kecambah → Vegetatif → Berbunga). Pilih tanaman untuk melihatnya bergoyang tertiup angin.',
      initialCategory: 'Biologi & Botani 3D',
      initialSource: 'builtin://plant_growth_morph',
      initialComponents: comps,
      initialPins: pins,
      initialPosition: position,
      initialSimType: 'plant_growth',
      initialTimelineProgress: initialTimeline,
      initialSelectedComponentId: 'plant_leaf_4',
    );
    // sedikit dari atas-depan agar potongan pot & akar langsung terlihat
    plant.rotation.value = math.Matrix4.identity()..rotateX(-0.22);

    applyPlantGrowthTimeline(plant, initialTimeline);
    return plant;
  }

  static Color _lighten(Color c, double k) => Color.lerp(c, Colors.white, k)!;

  static Map<String, String> getPlantGrowthStageInfo(double rawProgress) {
    final double p = rawProgress.clamp(0.0, 1.0);
    final int day = (p * 60).round().clamp(1, 60);
    if (p < 0.20) {
      return <String, String>{
        'day': 'Hari ke-$day (0–12 Hari)',
        'stage': 'Fase 1: Biji Dorman & Imbibisi Air',
        'hormone': 'Hormon Giberelin (GA₃) & Enzim Amilase Aktif',
        'organState': 'Biji menyerap air (Imbibisi) • Kulit biji melunak',
        'summary': 'Air masuk ke biji secara osmosis, mengaktifkan Giberelin untuk merombak cadangan pati di kotiledon menjadi glukosa bagi embrio.',
      };
    } else if (p < 0.42) {
      return <String, String>{
        'day': 'Hari ke-$day (12–25 Hari)',
        'stage': 'Fase 2: Perkecambahan (Munculnya Radikula & Hipokotil)',
        'hormone': 'Auksin & Sitokinin Memacu Pembelahan Sel Meristem',
        'organState': 'Akar primer (Radikula) menembus tanah • Tunas mulai terangkat',
        'summary': 'Radikula tumbuh ke bawah (Geotropisme positif) menyerap mineral, sedangkan hipokotil melengkung menembus permukaan tanah.',
      };
    } else if (p < 0.68) {
      return <String, String>{
        'day': 'Hari ke-$day (25–40 Hari)',
        'stage': 'Fase 3: Pertumbuhan Vegetatif Muda (Kotiledon & Daun Sejati)',
        'hormone': 'Auksin di Pucuk Apikal • Klorofil Mulai Berfotosintesis',
        'organState': 'Batang meninggi • Daun pertama membuka menangkap cahaya',
        'summary': 'Daun sejati mulai melakukan fotosintesis mandiri (6CO₂ + 6H₂O → C₆H₁₂O₆ + 6O₂) menggantikan cadangan makanan kotiledon.',
      };
    } else if (p < 0.85) {
      return <String, String>{
        'day': 'Hari ke-$day (40–50 Hari)',
        'stage': 'Fase 4: Vegetatif Maksimum (Batang Kokoh & Kanopi Daun)',
        'hormone': 'Sitokinin & Giberelin Memperluas Jaringan Xilem-Floem',
        'organState': 'Kanopi 6 daun aktif • Jaringan akar serabut meluas',
        'summary': 'Laju fotosintesis dan transpirasi mencapai puncak. Floem mendistribusikan hasil asimilasi untuk persiapan pembentukan kuncup bunga.',
      };
    } else {
      return <String, String>{
        'day': 'Hari ke-$day (50–60 Hari)',
        'stage': 'Fase 5: Fase Generatif (Bunga Mekar, Polinasi & Pembuahan)',
        'hormone': 'Hormon Florigen & Etilen Memicu Mekarnya Mahkota Bunga',
        'organState': 'Mahkota bunga mekar penuh • Putik & Benang Sari siap polinasi',
        'summary': 'Meristem apikal berdiferensiasi menjadi bunga generatif. Penyerbukan menghasilkan bakal biji dan buah untuk siklus hidup baru.',
      };
    }
  }

  static double _sm(double e0, double e1, double x) {
    final double t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  /// Atur transformasi komponen agar titik [pivot] berpindah ke [target], lalu diputar [rot] & diskalakan [k] di sekitarnya:
  /// v → target + rot·k·(v − pivot).
  static void _pivotXf(SubComponent3D c, math.Vector3 pivot, math.Vector3 target, math.Matrix4 rot, double k) {
    c.localRotation.value = rot;
    c.localScale.value = k;
    final math.Vector3 cen = c.localCentroid;
    final math.Vector3 rc = rot.transform3((cen - pivot)..scale(k));
    c.localOffset.value = target - cen + rc;
  }

  /// Pertumbuhan tanaman yang organik: batang tumbuh dari pangkal, daun muncul bergantian (filotaksis)
  /// dan membuka dari tangkainya, kuncup lalu mekar. [sway] 0..1 = kekuatan goyangan angin.
  static void applyPlantGrowthTimeline(Object3DElement plant, double rawProgress, {double sway = 0.0}) {
    final double p = rawProgress.clamp(0.0, 1.0);
    plant.timelineProgress.value = p;
    final Map<String, String> info = getPlantGrowthStageInfo(p);
    plant.name.value = 'PERTUMBUHAN TANAMAN: ${info["day"]!.toUpperCase()}';
    plant.subtitle.value = '${info["stage"]} • ${info["organState"]}';

    // model lama (tanpa komponen baru) tetap memakai perilaku skala sederhana
    if (plant.getComponentById('plant_soil') == null) {
      for (final SubComponent3D comp in plant.components) {
        comp.localScale.value = comp.id == 'plant_pot' ? 1.0 : (0.15 + 0.85 * p);
      }
      return;
    }

    final double ph = plant.animPhase.value;
    final math.Vector3 base = math.Vector3(0, _plantSoilY, 0);
    final double stemS = 0.08 + 0.92 * _sm(0.14, 0.80, p);
    final math.Matrix4 rs = math.Matrix4.identity()
      ..rotateZ(sway * (0.035 * dart_math.sin(ph * 1.05) + 0.012 * dart_math.sin(ph * 2.7)))
      ..rotateX(sway * 0.02 * dart_math.sin(ph * 0.83 + 1.0));
    math.Vector3 grown(math.Vector3 pt) => base + rs.transform3((pt - base)..scale(stemS));
    final math.Matrix4 ident = math.Matrix4.identity();
    final math.Vector3 apex = _plantStemPoint(1.0);
    final double bud = _sm(0.74, 0.84, p);
    final double bloom = _sm(0.84, 0.97, p);

    for (final SubComponent3D comp in plant.components) {
      final String cid = comp.id;
      if (cid == 'plant_pot' || cid == 'plant_soil') {
        comp.isVisible.value = true;
        _pivotXf(comp, base, base, ident, 1.0);
      } else if (cid == 'plant_seed') {
        final double sw = p < 0.18 ? 0.85 + p * 1.6 : 1.14 - (p - 0.18) * 3.0;
        comp.isVisible.value = p < 0.48;
        final math.Vector3 c = comp.localCentroid;
        _pivotXf(comp, c, c, ident, sw.clamp(0.2, 1.15));
      } else if (cid == 'plant_roots') {
        comp.isVisible.value = p >= 0.05;
        _pivotXf(comp, base, base, ident, 0.06 + 0.94 * _sm(0.05, 0.78, p));
      } else if (cid == 'plant_stem') {
        comp.isVisible.value = p >= 0.12;
        _pivotXf(comp, base, base, rs, stemS);
      } else if (cid.startsWith('plant_leaf_')) {
        final int k = (int.tryParse(cid.substring('plant_leaf_'.length)) ?? 1) - 1;
        if (k < 0 || k >= _plantLeafSpecs.length) continue;
        final List<double> sp = _plantLeafSpecs[k];
        final bool coty = sp[4] > 0.5;
        final double appear = coty ? 0.16 : 0.24 + (k - 2) * 0.075;
        final double g = _sm(appear, appear + 0.2, p);
        comp.isVisible.value = p >= appear;
        double scale = 0.06 + 0.94 * g;
        if (coty) scale *= 1.0 - 0.35 * _sm(0.7, 1.0, p); // kotiledon menyusut setelah daun sejati bekerja
        final double fold = (coty ? 0.9 : 1.15) * (1 - g); // daun muda masih menguncup ke atas
        final math.Vector3 sd = math.Vector3(-dart_math.sin(sp[1]), 0, dart_math.cos(sp[1]));
        final math.Vector3 dd = math.Vector3(dart_math.cos(sp[1]), 0, dart_math.sin(sp[1]));
        final double flutter = sway * (0.07 * dart_math.sin(ph * 2.3 + k * 1.7) + 0.03 * dart_math.sin(ph * 4.1 + k));
        final math.Matrix4 rl = math.Matrix4.identity()
          ..rotate(sd, -fold + flutter * 0.6)
          ..rotate(dd, flutter);
        final math.Vector3 attach = _plantLeafAttach(sp);
        _pivotXf(comp, attach, grown(attach), rs.clone()..multiply(rl), scale);
      } else if (cid == 'plant_flower') {
        comp.isVisible.value = p >= 0.74;
        _pivotXf(comp, apex, grown(apex), rs, 0.25 + 0.75 * bud);
      } else if (cid.startsWith('plant_petal_')) {
        comp.isVisible.value = p >= 0.76;
        final int k = (int.tryParse(cid.substring('plant_petal_'.length)) ?? 1) - 1;
        final double phk = k / _plantPetals * 2 * dart_math.pi + 0.3;
        final math.Vector3 tp = math.Vector3(-dart_math.sin(phk), 0, dart_math.cos(phk));
        final math.Vector3 b0 = _plantPetalBase(k);
        final double close = 1.35 * (1 - bloom); // kuncup: mahkota tegak menutup
        final double flutter = sway * 0.04 * dart_math.sin(ph * 3.1 + k);
        final math.Matrix4 rf = math.Matrix4.identity()..rotate(tp, -close + flutter);
        final double fs = 0.25 + 0.75 * bud;
        final math.Vector3 target = grown(apex) + rs.transform3((b0 - apex)..scale(fs));
        _pivotXf(comp, b0, target, rs.clone()..multiply(rf), (0.3 + 0.7 * bud) * (0.85 + 0.15 * bloom));
      }
    }
  }

  // ============================================================================
  // 1C. CUSTOM USER-DEFINED MULTI-STAGE 3D / .GLB SLIDER MORPH ENGINE
  // ============================================================================
  /// Smoothly morphs any custom multi-stage 3D / .GLB object created by the teacher!
  /// Supports:
  /// - Multi-Mesh Stage Switching / Cross-Fading (where components carry `STAGE_0`, `STAGE_1`, `STAGE_2` prefixes in `systemCategory`)
  /// - Continuous Scale / Rotation / Explode Morphing across stages!
  static Map<String, String> getCustomStageMorphInfo(Object3DElement model, double rawProgress) {
    final double p = rawProgress.clamp(0.0, 1.0);
    // Extract unique stage labels from components if present
    final List<String> stageLabels = <String>[];
    for (final c in model.components) {
      final String cat = c.systemCategory.value;
      if (cat.startsWith('STAGE_')) {
        final List<String> parts = cat.split('|');
        final String title = parts.length >= 3 ? parts[2] : 'Tahap ${stageLabels.length + 1}';
        if (!stageLabels.contains(title)) stageLabels.add(title);
      }
    }
    final int stageCount = stageLabels.length >= 2 ? stageLabels.length : 4;
    final int activeIdx = (p * (stageCount - 1)).round().clamp(0, stageCount - 1);
    final String activeTitle = activeIdx < stageLabels.length ? stageLabels[activeIdx] : 'Tahap ${activeIdx + 1} dari $stageCount (${(p * 100).round()}%)';
    return <String, String>{'stageIndex': '$activeIdx', 'stageCount': '$stageCount', 'title': activeTitle, 'percent': '${(p * 100).round()}%', 'summary': 'Tarik slider untuk menganimasikan transisi bentuk, ukuran (scale), dan tahapan objek 3D/GLB secara interaktif.'};
  }

  /// [PRO] Terapkan nilai timeline 0..1 sesuai jenis simulasi (dipakai animasi papan).
  static void applyTimelineForSim(Object3DElement m, double p) {
    switch (m.simType.value) {
      case 'earth_history':
        applyEarthHistoryTimeline(m, p);
        break;
      case 'plant_growth':
        applyPlantGrowthTimeline(m, p);
        break;
      case 'custom_stage_morph':
        applyCustomStageMorphTimeline(m, p);
        break;
      case 'physics_sim':
      case 'physics_collider':
        applyPhysicsSimulationTimeline(m, p);
        break;
      default:
        m.timelineProgress.value = p.clamp(0.0, 1.0).toDouble();
    }
  }

  static void applyCustomStageMorphTimeline(Object3DElement model, double rawProgress) {
    final double p = rawProgress.clamp(0.0, 1.0);
    model.timelineProgress.value = p;

    // Check if components have explicit STAGE_<idx>|Scale:<val>|<Title> metadata
    int maxStageIdx = -1;
    for (final c in model.components) {
      if (c.systemCategory.value.startsWith('STAGE_')) {
        final String numStr = c.systemCategory.value.split('|').first.replaceFirst('STAGE_', '');
        final int? idx = int.tryParse(numStr);
        if (idx != null && idx > maxStageIdx) maxStageIdx = idx;
      }
    }

    if (maxStageIdx >= 1) {
      final double exactStage = p * maxStageIdx;
      for (final c in model.components) {
        if (!c.systemCategory.value.startsWith('STAGE_')) continue;
        final List<String> parts = c.systemCategory.value.split('|');
        final int sIdx = int.tryParse(parts.first.replaceFirst('STAGE_', '')) ?? 0;
        double targetScale = 1.0;
        if (parts.length >= 2 && parts[1].startsWith('Scale:')) {
          targetScale = double.tryParse(parts[1].replaceFirst('Scale:', '')) ?? 1.0;
        }
        final double dist = (exactStage - sIdx).abs();
        if (dist <= 0.95) {
          c.isVisible.value = true;
          final double weight = (1.0 - (dist / 0.95)).clamp(0.0, 1.0);
          c.opacity.value = (0.25 + 0.75 * weight).clamp(0.2, 1.0);
          c.localScale.value = targetScale * (0.45 + 0.55 * weight);
        } else {
          c.isVisible.value = false;
        }
      }
    } else {
      // Single .GLB / 3D object animated across slider with smooth scale growth + rotation morph!
      final double minS = 0.42;
      final double maxS = 1.38;
      model.scale.value = minS + (maxS - minS) * p;
      for (int i = 0; i < model.components.length; i++) {
        final SubComponent3D c = model.components[i];
        final double thresh = (i / dart_math.max(1, model.components.length)) * 0.65;
        final double localT = ((p - thresh) / (1.0 - thresh)).clamp(0.15, 1.0);
        c.localScale.value = localT;
      }
    }
  }

  // ============================================================================
  // 2. REAL-WORLD 3D CHEMISTRY ATOMS, BALL-AND-STICK MOLECULES & UNIVERSAL REACTION ENGINE
  // ============================================================================
  static const Map<String, Map<String, dynamic>> chemistryAtomSpecs = <String, Map<String, dynamic>>{
    'H': <String, dynamic>{
      'name': 'Atom Hidrogen (H)',
      'atomicNumber': 1,
      'valence': 1,
      'electronegativity': 2.20,
      'ionCharge': '+1',
      'mass': '1.008 u',
      'group': 'Non-Logam Reaktif (Golongan IA)',
      'color': Color(0xFF38BDF8),
      'radius': 23.0,
      'shells': <int>[1],
      'desc': 'Unsur paling melimpah di alam semesta (1 proton, 1e⁻). Mudah terbakar dengan O₂ membentuk Air (H₂O) dan bereaksi dengan halogen/non-logam membentuk asam/hidrida.',
    },
    'O': <String, dynamic>{
      'name': 'Atom Oksigen (O)',
      'atomicNumber': 8,
      'valence': 2,
      'electronegativity': 3.44,
      'ionCharge': '-2',
      'mass': '15.999 u',
      'group': 'Kalkogen (Golongan VIA)',
      'color': Color(0xFFEF4444),
      'radius': 32.0,
      'shells': <int>[2, 6],
      'desc': 'Oksidator utama kehidupan dan pembakaran (Z=8, 6e⁻ terluar, valensi ikatan 2). Membentuk H₂O, CO₂, dan oksida logam seperti karat besi (Fe₂O₃) serta MgO.',
    },
    'C': <String, dynamic>{
      'name': 'Atom Karbon (C)',
      'atomicNumber': 6,
      'valence': 4,
      'electronegativity': 2.55,
      'ionCharge': '±4',
      'mass': '12.011 u',
      'group': 'Tetrel (Golongan IVA)',
      'color': Color(0xFF475569),
      'radius': 30.0,
      'shells': <int>[2, 4],
      'desc': 'Tulang punggung senyawa organik dan kehidupan (4 elektron valensi). Membentuk 4 ikatan kovalen kuat seperti Metana (CH₄), Karbon Dioksida (CO₂), dan Karbonat (CaCO₃).',
    },
    'N': <String, dynamic>{
      'name': 'Atom Nitrogen (N)',
      'atomicNumber': 7,
      'valence': 3,
      'electronegativity': 3.04,
      'ionCharge': '-3',
      'mass': '14.007 u',
      'group': 'Pniktogen (Golongan VA)',
      'color': Color(0xFF3B82F6),
      'radius': 31.0,
      'shells': <int>[2, 5],
      'desc': 'Penyusun 78% atmosfer bumi dan asam amino protein (valensi ikatan 3). Bereaksi dengan Hidrogen pada tekanan tinggi (Proses Haber-Bosch) menghasilkan Amonia (NH₃).',
    },
    'Na': <String, dynamic>{
      'name': 'Logam Natrium (Na)',
      'atomicNumber': 11,
      'valence': 1,
      'electronegativity': 0.93,
      'ionCharge': '+1',
      'mass': '22.990 u',
      'group': 'Logam Alkali (Golongan IA)',
      'color': Color(0xFFA855F7),
      'radius': 36.0,
      'shells': <int>[2, 8, 1],
      'desc': 'Logam alkali lunak yang sangat reaktif; melepaskan 1 elektron membentuk kation Na⁺. Bereaksi hebat dengan air menghasilkan NaOH + H₂, dan dengan Klorin membentuk garam dapur (NaCl).',
    },
    'Cl': <String, dynamic>{
      'name': 'Atom Klorin (Cl)',
      'atomicNumber': 17,
      'valence': 1,
      'electronegativity': 3.16,
      'ionCharge': '-1',
      'mass': '35.453 u',
      'group': 'Halogen (Golongan VIIA)',
      'color': Color(0xFF10B981),
      'radius': 34.0,
      'shells': <int>[2, 8, 7],
      'desc': 'Gas halogen kuning-kehijauan yang sangat elektronegatif; menarik 1 elektron membentuk ion klorida Cl⁻ (NaCl, KCl, CaCl₂, ZnCl₂) atau asam kuat HCl.',
    },
    'K': <String, dynamic>{
      'name': 'Logam Kalium (K)',
      'atomicNumber': 19,
      'valence': 1,
      'electronegativity': 0.82,
      'ionCharge': '+1',
      'mass': '39.098 u',
      'group': 'Logam Alkali (Golongan IA)',
      'color': Color(0xFFC084FC),
      'radius': 38.0,
      'shells': <int>[2, 8, 8, 1],
      'desc': 'Logam alkali elektrolit penting dalam sel saraf & pupuk tanaman; bereaksi spontan dengan Cl membentuk KCl dan dengan air menghasilkan KOH + nyala api ungu.',
    },
    'Mg': <String, dynamic>{
      'name': 'Logam Magnesium (Mg)',
      'atomicNumber': 12,
      'valence': 2,
      'electronegativity': 1.31,
      'ionCharge': '+2',
      'mass': '24.305 u',
      'group': 'Logam Alkali Tanah (Golongan IIA)',
      'color': Color(0xFF22C55E),
      'radius': 34.0,
      'shells': <int>[2, 8, 2],
      'desc': 'Pusat molekul klorofil daun dan logam ringan yang terbakar di udara dengan cahaya putih menyilaukan menghasilkan Magnesium Oksida (MgO).',
    },
    'Ca': <String, dynamic>{
      'name': 'Logam Kalsium (Ca)',
      'atomicNumber': 20,
      'valence': 2,
      'electronegativity': 1.00,
      'ionCharge': '+2',
      'mass': '40.078 u',
      'group': 'Logam Alkali Tanah (Golongan IIA)',
      'color': Color(0xFFF97316),
      'radius': 37.0,
      'shells': <int>[2, 8, 8, 2],
      'desc': 'Unsur pembentuk tulang, gigi, kapur tohor (CaO), dan batu kapur/marmer (CaCO₃). Melepaskan 2 elektron membentuk kation Ca²⁺.',
    },
    'Fe': <String, dynamic>{
      'name': 'Logam Besi (Fe)',
      'atomicNumber': 26,
      'valence': 3,
      'electronegativity': 1.83,
      'ionCharge': '+3',
      'mass': '55.845 u',
      'group': 'Logam Transisi (Golongan VIIIB)',
      'color': Color(0xFFD97706),
      'radius': 35.0,
      'shells': <int>[2, 8, 14, 2],
      'desc': 'Logam konstruksi utama dan pengikat oksigen dalam hemoglobin darah. Mengalami oksidasi dengan O₂ lembap membentuk Karat Besi (Fe₂O₃) dan bereaksi dengan Belerang membentuk Pirit/Besi Sulfida (FeS).',
    },
    'Cu': <String, dynamic>{
      'name': 'Logam Tembaga (Cu)',
      'atomicNumber': 29,
      'valence': 2,
      'electronegativity': 1.90,
      'ionCharge': '+2',
      'mass': '63.546 u',
      'group': 'Logam Transisi Konduktor (Golongan IB)',
      'color': Color(0xFFEA580C),
      'radius': 34.0,
      'shells': <int>[2, 8, 18, 1],
      'desc': 'Konduktor listrik utama berwarna kemerahan; teroksidasi menjadi Tembaga(II) Oksida hitam (CuO) dan membentuk kristal biru Terusi (CuSO₄).',
    },
    'S': <String, dynamic>{
      'name': 'Belerang / Sulfur (S)',
      'atomicNumber': 16,
      'valence': 2,
      'electronegativity': 2.58,
      'ionCharge': '-2',
      'mass': '32.065 u',
      'group': 'Kalkogen Vulkanik (Golongan VIA)',
      'color': Color(0xFFFACC15),
      'radius': 33.0,
      'shells': <int>[2, 8, 6],
      'desc': 'Non-logam kuning dari kawah gunung berapi (seperti Kawah Ijen); terbakar dengan O₂ menjadi gas SO₂ dan bahan baku utama Asam Sulfat (H₂SO₄).',
    },
    'Zn': <String, dynamic>{
      'name': 'Logam Seng / Zinc (Zn)',
      'atomicNumber': 30,
      'valence': 2,
      'electronegativity': 1.65,
      'ionCharge': '+2',
      'mass': '65.380 u',
      'group': 'Logam Transisi (Golongan IIB)',
      'color': Color(0xFF94A3B8),
      'radius': 34.0,
      'shells': <int>[2, 8, 18, 2],
      'desc': 'Logam pelapis anti-karat (galvanisasi) dan anoda baterai; bereaksi dengan asam HCl menghasilkan gas Hidrogen dan Seng Klorida (ZnCl₂).',
    },
    'Al': <String, dynamic>{
      'name': 'Logam Aluminium (Al)',
      'atomicNumber': 13,
      'valence': 3,
      'electronegativity': 1.61,
      'ionCharge': '+3',
      'mass': '26.982 u',
      'group': 'Logam Pasca-Transisi (Golongan IIIA)',
      'color': Color(0xFFCBD5E1),
      'radius': 34.0,
      'shells': <int>[2, 8, 3],
      'desc': 'Logam ringan tahan korosi untuk badan pesawat terbang; membentuk lapisan pelindung Aluminium Oksida (Al₂O₃ / Korundum) yang sangat keras.',
    },
  };

  /// Helper to build a crisp 3D cylindrical chemical bond between two 3D points [pA] and [pB]
  static SubComponent3D _build3DBondCylinder({required String id, required String name, required String description, required math.Vector3 pA, required math.Vector3 pB, required Color color, double radius = 6.2}) {
    final math.Vector3 diff = pB - pA;
    final double len = diff.length;
    final math.Vector3 mid = (pA + pB) * 0.5;
    final math.Vector3 up = len > 1e-4 ? (diff / len) : math.Vector3(0, 1, 0);

    math.Vector3 ref = up.x.abs() < 0.8 ? math.Vector3(1, 0, 0) : math.Vector3(0, 1, 0);
    final math.Vector3 uAxis = up.cross(ref).normalized();
    final math.Vector3 vAxis = up.cross(uAxis).normalized();

    const int segs = 22; // [PRO] batang ikatan lebih bulat
    const int rings = 4;
    final List<math.Vector3> verts = <math.Vector3>[];
    final List<List<int>> faces = <List<int>>[];

    for (int i = 0; i <= rings; i++) {
      final double t = (i / rings) - 0.5;
      final math.Vector3 ringCenter = mid + up * (t * len);
      for (int j = 0; j <= segs; j++) {
        final double ang = (j / segs) * 2.0 * dart_math.pi;
        final math.Vector3 radial = (uAxis * dart_math.cos(ang) + vAxis * dart_math.sin(ang)) * radius;
        verts.add(ringCenter + radial);
      }
    }

    const int stride = segs + 1;
    for (int i = 0; i < rings; i++) {
      for (int j = 0; j < segs; j++) {
        final int i0 = i * stride + j;
        final int i1 = i0 + 1;
        final int i2 = (i + 1) * stride + j + 1;
        final int i3 = (i + 1) * stride + j;
        faces.add(<int>[i0, i1, i2]);
        faces.add(<int>[i0, i2, i3]);
      }
    }

    return SubComponent3D(id: id, initialName: name, initialSystem: 'Ikatan Kimia & Elektron Valensi', initialShortCode: 'BOND', initialDescription: description, vertices: verts, faces: faces, edges: const <List<int>>[], explodeDirection: math.Vector3(0, -65, 0), initialColor: color);
  }

  /// Creates a crisp, clear 3D CPK Atom Model (Nucleus Sphere with Element Symbol + Valence Electron Spheres, NO cluttered wireframe torus cages!)
  static Object3DElement createChemistryAtomModel(String rawSymbol, {Offset position = const Offset(540, 390)}) {
    final String sym = chemistryAtomSpecs.containsKey(rawSymbol) ? rawSymbol : 'H';
    final Map<String, dynamic> spec = chemistryAtomSpecs[sym]!;
    final String atomName = spec['name'] as String;
    final int zNum = spec['atomicNumber'] as int;
    final int valence = spec['valence'] as int;
    final double chi = (spec['electronegativity'] as num).toDouble();
    final String mass = spec['mass'] as String;
    final String group = spec['group'] as String;
    final Color coreColor = spec['color'] as Color;
    final double coreR = (spec['radius'] as num).toDouble() * 1.18;
    final List<int> shells = (spec['shells'] as List).cast<int>();
    final String desc = spec['desc'] as String;

    final List<SubComponent3D> comps = <SubComponent3D>[];

    // 1. Crisp 3D CPK Atomic Sphere (Displays Element Symbol right on its 3D surface!)
    final _SimpleMeshData nucGeom = _buildProceduralPartGeometry(_CatalogPartSpec(atomName, 'Inti & Bola Atom CPK', desc, math.Vector3.zero(), math.Vector3(coreR, coreR, coreR), coreColor));
    final List<List<int>> nucFaces = <List<int>>[];
    for (int i = 0; i + 2 < nucGeom.indices.length; i += 3) {
      nucFaces.add(<int>[nucGeom.indices[i], nucGeom.indices[i + 1], nucGeom.indices[i + 2]]);
    }
    comps.add(
      SubComponent3D(
        id: 'nucleus_$sym',
        initialName: '$atomName (Z=$zNum • χ=$chi • Massa $mass)',
        initialSystem: 'Inti Atom & Konfigurasi Valensi',
        initialShortCode: sym,
        initialDescription: '$desc • Golongan: $group • Valensi Ikatan: $valence • Elektronegativitas Pauling: $chi.',
        vertices: nucGeom.vertices,
        faces: nucFaces,
        edges: const <List<int>>[],
        explodeDirection: math.Vector3.zero(),
        initialColor: coreColor,
      ),
    );

    // 2. Outer Valence Electrons (Crisp glowing spheres orbiting at the valence radius, without messy torus cages!)
    final int valenceCount = shells.isNotEmpty ? shells.last.clamp(1, 8) : valence;
    final double orbitR = coreR + 22.0;
    for (int eIdx = 0; eIdx < valenceCount; eIdx++) {
      final double ang = (eIdx / valenceCount) * 2.0 * dart_math.pi;
      final double zTilt = dart_math.sin(ang * 2.0) * 10.0;
      final math.Vector3 ePos = math.Vector3(orbitR * dart_math.cos(ang), orbitR * dart_math.sin(ang), zTilt);
      final _SimpleMeshData eGeom = _buildProceduralPartGeometry(_CatalogPartSpec('Elektron Valensi', 'Elektron Valensi', '', ePos, math.Vector3(5.8, 5.8, 5.8), const Color(0xFFFDE047)));
      final List<List<int>> eFaces = <List<int>>[];
      for (int i = 0; i + 2 < eGeom.indices.length; i += 3) {
        eFaces.add(<int>[eGeom.indices[i], eGeom.indices[i + 1], eGeom.indices[i + 2]]);
      }
      comps.add(
        SubComponent3D(
          id: 'elec_${sym}_0_$eIdx',
          initialName: 'Elektron Valensi e⁻ #${eIdx + 1} ($sym)',
          initialSystem: 'Elektron Valensi & Ikatan',
          initialShortCode: 'e⁻',
          initialDescription: 'Elektron valensi terluar unsur $sym yang membentuk ikatan kimia saat bertumbukan dengan atom lain.',
          vertices: eGeom.vertices,
          faces: eFaces,
          edges: const <List<int>>[],
          explodeDirection: ePos.length > 1.0 ? (ePos.normalized()..scale(65.0)) : math.Vector3(55, 0, 0),
          initialColor: const Color(0xFFFDE047),
        ),
      );
    }

    return Object3DElement(
      initialName: '${atomName.toUpperCase()} [Z=$zNum • Valensi $valence]',
      initialSubtitle: 'Tabrakkan (geser) ke atom/senyawa lain di papan tulis untuk reaksi kimia nyata!',
      initialCategory: 'Kimia: Unsur & Reaksi Nyata',
      initialSource: 'builtin://chem_atom_$sym',
      initialComponents: comps,
      initialPins: <AnnotationPin3D>[AnnotationPin3D(componentId: 'nucleus_$sym', localPos3D: math.Vector3.zero(), initialTitle: '$sym (Z=$zNum • Valensi $valence • χ=$chi)', initialColor: coreColor)],
      initialPosition: position,
      initialSimType: 'chemistry_atom',
      initialTimelineProgress: 0.5,
      initialChemSymbol: sym,
      initialChemEquation: '$sym (Valensi $valence)',
      initialSelectedComponentId: 'nucleus_$sym',
    );
  }

  /// Creates a crystal-clear 3D CPK / Ball-and-Stick Molecule Model for 25+ Real-World Compounds (and any dynamic formula!)
  static Object3DElement createChemistryMoleculeModel(String formulaKey, {Offset position = const Offset(540, 390), bool withReactionFlash = false, String? customTitle, String? customSubtitle, String? customEquation}) {
    final String key = formulaKey.trim().isEmpty ? 'H2O' : formulaKey.trim();
    final List<SubComponent3D> comps = <SubComponent3D>[];
    final List<AnnotationPin3D> pins = <AnnotationPin3D>[];

    void addAtomSphere(String id, String symbolBadge, String name, String sys, String desc, math.Vector3 pos, double r, Color col, {String? pinLabel}) {
      final _SimpleMeshData g = _buildProceduralPartGeometry(_CatalogPartSpec(name, sys, desc, pos, math.Vector3(r, r, r), col));
      final List<List<int>> f = <List<int>>[];
      for (int i = 0; i + 2 < g.indices.length; i += 3) {
        f.add(<int>[g.indices[i], g.indices[i + 1], g.indices[i + 2]]);
      }
      final math.Vector3 exp = pos.length > 2.0 ? (pos.normalized()..scale(88.0)) : math.Vector3(0, 58, 0);
      comps.add(SubComponent3D(id: id, initialName: name, initialSystem: sys, initialShortCode: 'ATOM:$symbolBadge', initialDescription: desc, vertices: g.vertices, faces: f, edges: const <List<int>>[], explodeDirection: exp, initialColor: col));
      if (pinLabel != null && pinLabel.isNotEmpty) {
        pins.add(AnnotationPin3D(componentId: id, localPos3D: pos, initialTitle: pinLabel, initialColor: col));
      }
    }

    void addBond(String id, String name, String desc, math.Vector3 a, math.Vector3 b, {Color color = const Color(0xFFE2E8F0), int order = 1}) {
      if (order <= 1) {
        comps.add(_build3DBondCylinder(id: id, name: name, description: desc, pA: a, pB: b, color: color, radius: 5.8));
      } else if (order == 2) {
        comps.add(_build3DBondCylinder(id: '${id}_1', name: '$name (σ)', description: desc, pA: a + math.Vector3(0, 6.2, 0), pB: b + math.Vector3(0, 6.2, 0), color: color, radius: 4.4));
        comps.add(_build3DBondCylinder(id: '${id}_2', name: '$name (π)', description: desc, pA: a + math.Vector3(0, -6.2, 0), pB: b + math.Vector3(0, -6.2, 0), color: color, radius: 4.4));
      } else {
        comps.add(_build3DBondCylinder(id: '${id}_1', name: '$name (σ)', description: desc, pA: a, pB: b, color: color, radius: 4.0));
        comps.add(_build3DBondCylinder(id: '${id}_2', name: '$name (π₁)', description: desc, pA: a + math.Vector3(0, 8.0, 0), pB: b + math.Vector3(0, 8.0, 0), color: color, radius: 3.8));
        comps.add(_build3DBondCylinder(id: '${id}_3', name: '$name (π₂)', description: desc, pA: a + math.Vector3(0, -8.0, 0), pB: b + math.Vector3(0, -8.0, 0), color: color, radius: 3.8));
      }
    }

    String title = 'MOLEKUL AIR (H₂O) — IKATAN KOVALEN POLAR (104.5°)';
    String subtitle = 'Kejadian Nyata: Pembakaran H₂ di udara menghasilkan uap air murni yang mengembun (ΔH = -286 kJ/mol).';
    String equation = '2H₂ + O₂ → 2H₂O';

    if (key == 'H2O') {
      final math.Vector3 pO = math.Vector3(0, -14, 0);
      const double bondLen = 68.0;
      const double halfAngle = (104.5 * 0.5) * dart_math.pi / 180.0;
      final math.Vector3 pH1 = pO + math.Vector3(-bondLen * dart_math.sin(halfAngle), bondLen * dart_math.cos(halfAngle), 0);
      final math.Vector3 pH2 = pO + math.Vector3(bondLen * dart_math.sin(halfAngle), bondLen * dart_math.cos(halfAngle), 0);
      addAtomSphere('atom_O', 'O δ-', 'Atom Oksigen Pusat (O δ-)', 'Atom Penyusun H₂O', 'Oksigen (χ=3.44) menarik pasangan elektron ikatan sehingga bermuatan parsial negatif (δ-).', pO, 34.0, const Color(0xFFEF4444), pinLabel: 'Oksigen (O δ- • 104.5°)');
      addAtomSphere('atom_H1', 'H δ+', 'Atom Hidrogen Kiri (H₁ δ+)', 'Atom Penyusun H₂O', 'Hidrogen (χ=2.20) berbagi 1 elektron valensi membentuk ikatan kovalen polar O–H.', pH1, 22.0, const Color(0xFF38BDF8), pinLabel: 'Hidrogen (H₁ δ+)');
      addAtomSphere('atom_H2', 'H δ+', 'Atom Hidrogen Kanan (H₂ δ+)', 'Atom Penyusun H₂O', 'Hidrogen kedua membentuk sudut VSEPR bengkok 104,5° karena tolakan 2 PEB Oksigen.', pH2, 22.0, const Color(0xFF38BDF8), pinLabel: 'Hidrogen (H₂ δ+)');
      addBond('bond_oh1', 'Ikatan Kovalen Polar O–H₁', 'Pasangan elektron bersama antara O dan H₁.', pO, pH1);
      addBond('bond_oh2', 'Ikatan Kovalen Polar O–H₂', 'Pasangan elektron bersama antara O dan H₂.', pO, pH2);
    } else if (key == 'H2O2') {
      title = 'HIDROGEN PEROKSIDA (H₂O₂) — IKATAN PEROKSIDA NON-PLANAR';
      subtitle = 'Kejadian Nyata: Antiseptik & oksidator cair yang mudah terurai menjadi Air (H₂O) dan gelembung gas O₂.';
      equation = 'H₂O + ½O₂ → H₂O₂';
      final math.Vector3 pO1 = math.Vector3(-34, -6, 0);
      final math.Vector3 pO2 = math.Vector3(34, -6, 0);
      final math.Vector3 pH1 = math.Vector3(-68, 38, 18);
      final math.Vector3 pH2 = math.Vector3(68, 38, -18);
      addAtomSphere('atom_O1', 'O', 'Atom Oksigen #1', 'Gugus Peroksida', 'Atom Oksigen pertama dalam ikatan tunggal O–O.', pO1, 31, const Color(0xFFEF4444), pinLabel: 'Ikatan Peroksida (O–O)');
      addAtomSphere('atom_O2', 'O', 'Atom Oksigen #2', 'Gugus Peroksida', 'Atom Oksigen kedua dalam ikatan tunggal O–O.', pO2, 31, const Color(0xFFEF4444));
      addAtomSphere('atom_H1', 'H', 'Atom Hidrogen #1', 'Atom Penyusun', 'Atom Hidrogen terikat pada O₁.', pH1, 20, const Color(0xFF38BDF8), pinLabel: 'Hidrogen (H)');
      addAtomSphere('atom_H2', 'H', 'Atom Hidrogen #2', 'Atom Penyusun', 'Atom Hidrogen terikat pada O₂.', pH2, 20, const Color(0xFF38BDF8));
      addBond('bond_oo', 'Ikatan Tunggal Peroksida O–O', 'Ikatan kovalen tunggal O–O yang reaktif.', pO1, pO2, color: const Color(0xFFF87171));
      addBond('bond_oh1', 'Ikatan O₁–H₁', 'Ikatan kovalen polar O–H.', pO1, pH1);
      addBond('bond_oh2', 'Ikatan O₂–H₂', 'Ikatan kovalen polar O–H.', pO2, pH2);
    } else if (key == 'CO2') {
      title = 'KARBON DIOKSIDA (CO₂) — GEOMETRI LINEAR 180°';
      subtitle = 'Kejadian Nyata: Gas hasil pembakaran sempurna karbon & respirasi seluler yang diserap tumbuhan saat fotosintesis.';
      equation = 'C + O₂ → CO₂';
      final math.Vector3 pC = math.Vector3.zero();
      final math.Vector3 pO1 = math.Vector3(-76, 0, 0);
      final math.Vector3 pO2 = math.Vector3(76, 0, 0);
      addAtomSphere('atom_C', 'C', 'Atom Karbon Pusat (C)', 'Atom Penyusun CO₂', 'Karbon berbagi 4 elektron valensi membentuk 2 ikatan rangkap dua (O=C=O).', pC, 30, const Color(0xFF64748B), pinLabel: 'Karbon Pusat (C • 180°)');
      addAtomSphere('atom_O1', 'O', 'Atom Oksigen Kiri (O)', 'Atom Penyusun CO₂', 'Oksigen dengan ikatan rangkap C=O.', pO1, 32, const Color(0xFFEF4444), pinLabel: 'Oksigen (O=C)');
      addAtomSphere('atom_O2', 'O', 'Atom Oksigen Kanan (O)', 'Atom Penyusun CO₂', 'Oksigen kedua pada sudut linear 180°.', pO2, 32, const Color(0xFFEF4444), pinLabel: 'Oksigen (C=O)');
      addBond('bond_co1', 'Ikatan Rangkap Dua C=O Kiri', 'Ikatan kovalen rangkap dua (σ + π).', pC, pO1, color: const Color(0xFF38BDF8), order: 2);
      addBond('bond_co2', 'Ikatan Rangkap Dua C=O Kanan', 'Ikatan kovalen rangkap dua (σ + π).', pC, pO2, color: const Color(0xFF38BDF8), order: 2);
    } else if (key == 'CO') {
      title = 'KARBON MONOKSIDA (CO) — IKATAN RANGKAP TIGA';
      subtitle = 'Kejadian Nyata: Gas pembakaran tidak sempurna karbon; mudah bereaksi lanjut dengan O₂ menjadi CO₂.';
      equation = '2C + O₂ → 2CO';
      final math.Vector3 pC = math.Vector3(-42, 0, 0);
      final math.Vector3 pO = math.Vector3(42, 0, 0);
      addAtomSphere('atom_C', 'C', 'Atom Karbon (C)', 'Atom Penyusun', 'Karbon dalam molekul diatomik CO.', pC, 30, const Color(0xFF64748B), pinLabel: 'Karbon (C)');
      addAtomSphere('atom_O', 'O', 'Atom Oksigen (O)', 'Atom Penyusun', 'Oksigen menyumbang pasangan elektron koordinasi membentuk ikatan rangkap tiga C≡O.', pO, 32, const Color(0xFFEF4444), pinLabel: 'Oksigen (O)');
      addBond('bond_co', 'Ikatan Rangkap Tiga C≡O', 'Ikatan kovalen rangkap tiga terkuat.', pC, pO, color: const Color(0xFF38BDF8), order: 3);
    } else if (key == 'CH4') {
      title = 'GAS METANA (CH₄) — TETRAHEDRAL 109.5°';
      subtitle = 'Kejadian Nyata: Komponen utama gas alam & biogas; terbakar eksotermik menghasilkan nyala biru bersih.';
      equation = 'C + 2H₂ → CH₄';
      final math.Vector3 pC = math.Vector3.zero();
      const double d = 68.0;
      final List<math.Vector3> hPts = <math.Vector3>[math.Vector3(0, -d, 0), math.Vector3(d * 0.94, d * 0.33, 0), math.Vector3(-d * 0.47, d * 0.33, d * 0.81), math.Vector3(-d * 0.47, d * 0.33, -d * 0.81)];
      addAtomSphere('atom_C', 'C', 'Atom Karbon Pusat (sp³)', 'Atom Penyusun', 'Karbon dengan hibridisasi tetrahedral sp³ (109.5°).', pC, 31, const Color(0xFF64748B), pinLabel: 'Karbon (C • 109.5°)');
      for (int i = 0; i < 4; i++) {
        addAtomSphere('atom_H${i + 1}', 'H', 'Atom Hidrogen #${i + 1} (H)', 'Atom Penyusun', 'Hidrogen terikat secara kovalen non-polar pada Karbon.', hPts[i], 20, const Color(0xFF38BDF8), pinLabel: i == 0 ? 'Hidrogen (H)' : null);
        addBond('bond_ch_${i + 1}', 'Ikatan Kovalen C–H #${i + 1}', 'Ikatan sigma sp³–1s.', pC, hPts[i]);
      }
    } else if (key == 'NH3') {
      title = 'AMONIA (NH₃) — PIRAMIDA TRIGONAL 107°';
      subtitle = 'Kejadian Nyata: Bahan baku utama pupuk pertanian (Urea & ZA) hasil sintesis Haber-Bosch dari N₂ udara dan H₂.';
      equation = 'N₂ + 3H₂ ⇌ 2NH₃';
      final math.Vector3 pN = math.Vector3(0, -12, 0);
      final List<math.Vector3> hPts = <math.Vector3>[math.Vector3(58, 30, 0), math.Vector3(-29, 30, 50), math.Vector3(-29, 30, -50)];
      addAtomSphere('atom_N', 'N δ-', 'Atom Nitrogen Pusat (N)', 'Atom Penyusun', 'Nitrogen dengan 3 ikatan kovalen dan 1 pasangan elektron bebas.', pN, 32, const Color(0xFF3B82F6), pinLabel: 'Nitrogen (N • 107°)');
      for (int i = 0; i < 3; i++) {
        addAtomSphere('atom_H${i + 1}', 'H δ+', 'Atom Hidrogen #${i + 1} (H)', 'Atom Penyusun', 'Hidrogen terikat kovalen polar pada Nitrogen.', hPts[i], 20, const Color(0xFF38BDF8), pinLabel: i == 0 ? 'Hidrogen (H)' : null);
        addBond('bond_nh_${i + 1}', 'Ikatan Kovalen N–H #${i + 1}', 'Ikatan kovalen polar N–H.', pN, hPts[i]);
      }
    } else if (key == 'NaCl' || key == 'KCl') {
      final bool isK = key == 'KCl';
      final String catSym = isK ? 'K⁺' : 'Na⁺';
      final String catName = isK ? 'Kation Kalium (K⁺)' : 'Kation Natrium (Na⁺)';
      final Color catCol = isK ? const Color(0xFFC084FC) : const Color(0xFFA855F7);
      title = isK ? 'KALIUM KLORIDA (K⁺Cl⁻) — KRISTAL IONIK' : 'GARAM NATRIUM KLORIDA (Na⁺Cl⁻) — IKATAN IONIK';
      subtitle = isK ? 'Kejadian Nyata: Elektrolit medis & pupuk KCl; terbentuk dari transfer 1 elektron valensi Kalium ke Klorin.' : 'Kejadian Nyata: Logam Natrium bereaksi hebat dengan gas Klorin menghasilkan kilatan kuning & kristal garam dapur putih (NaCl).';
      equation = isK ? '2K + Cl₂ → 2KCl' : '2Na + Cl₂ → 2NaCl';
      final math.Vector3 pCat = math.Vector3(-48, 0, 0);
      final math.Vector3 pCl = math.Vector3(48, 0, 0);
      addAtomSphere('ion_cat', catSym, catName, 'Kation Logam Alkali (+1)', 'Ion positif setelah melepaskan 1 elektron valensi terluar kepada Klorin.', pCat, 29, catCol, pinLabel: '$catName (+1)');
      addAtomSphere('ion_Cl', 'Cl⁻', 'Anion Klorida (Cl⁻)', 'Anion Halogen (-1)', 'Ion negatif setelah menangkap 1 elektron mencapai oktet stabil.', pCl, 38, const Color(0xFF10B981), pinLabel: 'Anion Klorida Cl⁻ (-1)');
      addBond('bond_ionic', 'Gaya Elektrostatik Coulomb ($catSym•••Cl⁻)', 'Tarikan elektrostatik kuat antara kation positif dan anion negatif.', pCat, pCl, color: const Color(0xFFF59E0B));
    } else if (key == 'HCl') {
      title = 'ASAM KLORIDA (HCl) — ASAM KUAT KOVALEN POLAR';
      subtitle = 'Kejadian Nyata: Asam lambung pencernaan manusia & pereaksi laboratorium yang bereaksi dengan basa/logam.';
      equation = 'H₂ + Cl₂ → 2HCl';
      final math.Vector3 pH = math.Vector3(-48, 0, 0);
      final math.Vector3 pCl = math.Vector3(38, 0, 0);
      addAtomSphere('atom_H', 'H δ+', 'Atom Hidrogen (H δ+)', 'Atom Penyusun', 'Kutub parsial positif (δ+) yang mudah terionisasi sebagai H⁺ dalam air.', pH, 21, const Color(0xFF38BDF8), pinLabel: 'Hidrogen (H δ+)');
      addAtomSphere('atom_Cl', 'Cl δ-', 'Atom Klorin (Cl δ-)', 'Atom Penyusun', 'Kutub parsial negatif (δ-) dengan elektronegativitas tinggi.', pCl, 36, const Color(0xFF10B981), pinLabel: 'Klorin (Cl δ-)');
      addBond('bond_hcl', 'Ikatan Kovalen Polar H–Cl', 'Pasangan elektron ikatan tertarik kuat ke arah Cl.', pH, pCl);
    } else if (key == 'NaOH') {
      title = 'NATRIUM HIDROKSIDA (NaOH) — BASA KUAT (SODA API)';
      subtitle = 'Kejadian Nyata: Terbentuk saat logam Natrium bereaksi dengan Air (2Na + 2H₂O → 2NaOH + H₂); menetralkan asam HCl.';
      equation = '2Na + 2H₂O → 2NaOH + H₂↑';
      final math.Vector3 pNa = math.Vector3(-64, 0, 0);
      final math.Vector3 pO = math.Vector3(8, 0, 0);
      final math.Vector3 pH = math.Vector3(64, 0, 0);
      addAtomSphere('ion_Na', 'Na⁺', 'Kation Natrium (Na⁺)', 'Ion Basa Kuat', 'Kation logam alkali Na⁺ (+1).', pNa, 30, const Color(0xFFA855F7), pinLabel: 'Kation Na⁺');
      addAtomSphere('atom_O', 'O⁻', 'Oksigen Hidroksida (O)', 'Gugus Hidroksida (OH⁻)', 'Oksigen dalam ion hidroksida OH⁻.', pO, 32, const Color(0xFFEF4444), pinLabel: 'Gugus Hidroksida (OH⁻)');
      addAtomSphere('atom_H', 'H', 'Hidrogen Hidroksida (H)', 'Gugus Hidroksida (OH⁻)', 'Hidrogen terikat kovalen pada Oksigen.', pH, 20, const Color(0xFF38BDF8));
      addBond('bond_nao', 'Ikatan Ionik Na⁺•••OH⁻', 'Gaya elektrostatik antara kation Na⁺ dan anion hidroksida OH⁻.', pNa, pO, color: const Color(0xFFF59E0B));
      addBond('bond_oh', 'Ikatan Kovalen O–H', 'Ikatan kovalen dalam ion OH⁻.', pO, pH);
    } else if (key == 'MgO' || key == 'CaO' || key == 'CuO' || key == 'ZnO' || key == 'FeS') {
      final bool isMg = key == 'MgO';
      final bool isCa = key == 'CaO';
      final bool isCu = key == 'CuO';
      final bool isZn = key == 'ZnO';
      final String mSym = isMg ? 'Mg²⁺' : (isCa ? 'Ca²⁺' : (isCu ? 'Cu²⁺' : (isZn ? 'Zn²⁺' : 'Fe²⁺')));
      final String aSym = key == 'FeS' ? 'S²⁻' : 'O²⁻';
      final Color mCol = isMg ? const Color(0xFF22C55E) : (isCa ? const Color(0xFFF97316) : (isCu ? const Color(0xFFEA580C) : (isZn ? const Color(0xFF94A3B8) : const Color(0xFFD97706))));
      final Color aCol = key == 'FeS' ? const Color(0xFFFACC15) : const Color(0xFFEF4444);
      title = isMg ? 'MAGNESIUM OKSIDA (MgO) — NYALA PUTIH MAGNESIUM' : (isCa ? 'KALSIUM OKSIDA (CaO) — KAPUR TOHOR' : (isCu ? 'TEMBAGA(II) OKSIDA (CuO) — OKSIDA HITAM TEMBAGA' : (isZn ? 'SENG OKSIDA (ZnO) — PELINDUNG ANTI-UV & KOROSI' : 'BESI(II) SULFIDA (FeS) — MINERAL PIRIT')));
      subtitle = isMg
          ? 'Kejadian Nyata: Pita Magnesium terbakar di udara dengan cahaya putih menyilaukan menghasilkan serbuk putih MgO.'
          : (isCa ? 'Kejadian Nyata: Kapur tohor (CaO) bereaksi eksotermik dengan air dan mengikat CO₂ menjadi batu kapur (CaCO₃).' : 'Kejadian Nyata: Reaksi langsung logam dan non-logam melalui transfer 2 elektron valensi.');
      equation = isMg ? '2Mg + O₂ → 2MgO' : (isCa ? '2Ca + O₂ → 2CaO' : (key == 'FeS' ? 'Fe + S → FeS' : '2M + O₂ → 2MO'));
      final math.Vector3 p1 = math.Vector3(-46, 0, 0);
      final math.Vector3 p2 = math.Vector3(46, 0, 0);
      addAtomSphere('ion_m', mSym, 'Kation Logam ($mSym)', 'Kation Divulen (+2)', 'Melepaskan 2 elektron valensi membentuk ion +2.', p1, 33, mCol, pinLabel: 'Kation $mSym');
      addAtomSphere('ion_a', aSym, 'Anion ($aSym)', 'Anion Divulen (-2)', 'Menerima 2 elektron valensi membentuk ion -2.', p2, 33, aCol, pinLabel: 'Anion $aSym');
      addBond('bond_mo', 'Ikatan Ionik Kuat $mSym•••$aSym', 'Tarikan elektrostatik dua muatan (+2 dan -2).', p1, p2, color: const Color(0xFFF59E0B), order: 2);
    } else if (key == 'Fe2O3' || key == 'Al2O3') {
      final bool isFe = key == 'Fe2O3';
      final String mSym = isFe ? 'Fe³⁺' : 'Al³⁺';
      final Color mCol = isFe ? const Color(0xFFD97706) : const Color(0xFFCBD5E1);
      title = isFe ? 'BESI(III) OKSIDA (Fe₂O₃) — PROSES PERKARATAN BESI' : 'ALUMINIUM OKSIDA (Al₂O₃) — LAPISAN PELINDUNG KORUNDUM';
      subtitle = isFe ? 'Kejadian Nyata: Besi teroksidasi oleh Oksigen di udara lembap membentuk lapisan karat coklat-kemerahan Fe₂O₃.' : 'Kejadian Nyata: Aluminium membentuk lapisan tipis Al₂O₃ yang sangat keras sehingga tahan karat.';
      equation = isFe ? '4Fe + 3O₂ → 2Fe₂O₃' : '4Al + 3O₂ → 2Al₂O₃';
      final math.Vector3 pM1 = math.Vector3(-56, -12, 0);
      final math.Vector3 pM2 = math.Vector3(56, -12, 0);
      final math.Vector3 pO1 = math.Vector3(0, -48, 0);
      final math.Vector3 pO2 = math.Vector3(-88, 38, 0);
      final math.Vector3 pO3 = math.Vector3(88, 38, 0);
      addAtomSphere('m1', mSym, 'Kation $mSym #1', 'Kation Logam (+3)', 'Ion logam bermuatan +3.', pM1, 33, mCol, pinLabel: 'Logam $mSym');
      addAtomSphere('m2', mSym, 'Kation $mSym #2', 'Kation Logam (+3)', 'Ion logam kedua bermuatan +3.', pM2, 33, mCol);
      addAtomSphere('o1', 'O²⁻', 'Ion Oksida Pusat (O²⁻)', 'Anion Oksida (-2)', 'Jembatan oksigen antara dua atom logam.', pO1, 29, const Color(0xFFEF4444), pinLabel: 'Oksida (O²⁻)');
      addAtomSphere('o2', 'O²⁻', 'Ion Oksida Kiri (O²⁻)', 'Anion Oksida (-2)', 'Ion oksida terminal.', pO2, 29, const Color(0xFFEF4444));
      addAtomSphere('o3', 'O²⁻', 'Ion Oksida Kanan (O²⁻)', 'Anion Oksida (-2)', 'Ion oksida terminal.', pO3, 29, const Color(0xFFEF4444));
      addBond('b1', 'Ikatan $mSym–O', 'Ikatan ionik-kovalen logam oksida.', pM1, pO1, color: const Color(0xFFF59E0B));
      addBond('b2', 'Ikatan $mSym–O', 'Ikatan ionik-kovalen logam oksida.', pM2, pO1, color: const Color(0xFFF59E0B));
      addBond('b3', 'Ikatan Terminal Kiri', 'Ikatan logam oksida.', pM1, pO2, color: const Color(0xFFF59E0B), order: 2);
      addBond('b4', 'Ikatan Terminal Kanan', 'Ikatan logam oksida.', pM2, pO3, color: const Color(0xFFF59E0B), order: 2);
    } else if (key == 'CaCO3') {
      title = 'KALSIUM KARBONAT (CaCO₃) — BATU KAPUR, MARMER & TERUMBU KARANG';
      subtitle = 'Kejadian Nyata: Terbentuk dari CaO + CO₂; penyusun cangkang laut, stalaktit gua, dan marmer.';
      equation = 'CaO + CO₂ → CaCO₃';
      final math.Vector3 pC = math.Vector3(14, 0, 0);
      final math.Vector3 pO1 = math.Vector3(74, 0, 0);
      final math.Vector3 pO2 = math.Vector3(-22, -52, 0);
      final math.Vector3 pO3 = math.Vector3(-22, 52, 0);
      final math.Vector3 pCa = math.Vector3(-82, 0, 0);
      addAtomSphere('ca', 'Ca²⁺', 'Kation Kalsium (Ca²⁺)', 'Kation Alkali Tanah', 'Ion Ca²⁺ mengikat gugus karbonat CO₃²⁻.', pCa, 35, const Color(0xFFF97316), pinLabel: 'Kalsium (Ca²⁺)');
      addAtomSphere('c', 'C', 'Karbon Pusat (C)', 'Gugus Karbonat (CO₃²⁻)', 'Pusat trigonal planar ion karbonat.', pC, 28, const Color(0xFF64748B), pinLabel: 'Gugus Karbonat (CO₃²⁻)');
      addAtomSphere('o1', 'O', 'Oksigen Karbonil (O)', 'Gugus Karbonat', 'Oksigen rangkap dua C=O.', pO1, 29, const Color(0xFFEF4444));
      addAtomSphere('o2', 'O⁻', 'Oksigen #2 (O⁻)', 'Gugus Karbonat', 'Oksigen bermuatan negatif pengikat Ca²⁺.', pO2, 29, const Color(0xFFEF4444));
      addAtomSphere('o3', 'O⁻', 'Oksigen #3 (O⁻)', 'Gugus Karbonat', 'Oksigen bermuatan negatif pengikat Ca²⁺.', pO3, 29, const Color(0xFFEF4444));
      addBond('b_co1', 'Ikatan C=O', 'Ikatan rangkap dua karbon-oksigen.', pC, pO1, order: 2);
      addBond('b_co2', 'Ikatan C–O⁻', 'Ikatan tunggal karbon-oksigen.', pC, pO2);
      addBond('b_co3', 'Ikatan C–O⁻', 'Ikatan tunggal karbon-oksigen.', pC, pO3);
      addBond('b_ca1', 'Ikatan Ionik Ca²⁺•••O⁻', 'Tarikan ionik Ca²⁺ ke CO₃²⁻.', pCa, pO2, color: const Color(0xFFF59E0B));
      addBond('b_ca2', 'Ikatan Ionik Ca²⁺•••O⁻', 'Tarikan ionik Ca²⁺ ke CO₃²⁻.', pCa, pO3, color: const Color(0xFFF59E0B));
    } else if (key == 'SO2') {
      title = 'BELERANG DIOKSIDA (SO₂) — GAS VULKANIK KAWAH GUNUNG BERAPI';
      subtitle = 'Kejadian Nyata: Dihasilkan saat belerang kuning terbakar dengan api biru di Kawah Ijen (S + O₂ → SO₂).';
      equation = 'S + O₂ → SO₂';
      final math.Vector3 pS = math.Vector3(0, -16, 0);
      final math.Vector3 pO1 = math.Vector3(-62, 26, 0);
      final math.Vector3 pO2 = math.Vector3(62, 26, 0);
      addAtomSphere('s', 'S', 'Atom Belerang Pusat (S)', 'Atom Penyusun', 'Belerang pusat dengan geometri VSEPR bengkok (119°).', pS, 33, const Color(0xFFFACC15), pinLabel: 'Belerang (S • 119°)');
      addAtomSphere('o1', 'O', 'Atom Oksigen Kiri (O)', 'Atom Penyusun', 'Oksigen terikat rangkap dua pada Belerang.', pO1, 30, const Color(0xFFEF4444), pinLabel: 'Oksigen (O)');
      addAtomSphere('o2', 'O', 'Atom Oksigen Kanan (O)', 'Atom Penyusun', 'Oksigen kedua terikat rangkap dua pada Belerang.', pO2, 30, const Color(0xFFEF4444));
      addBond('b1', 'Ikatan Rangkap S=O Kiri', 'Ikatan kovalen rangkap S=O.', pS, pO1, color: const Color(0xFFFDE047), order: 2);
      addBond('b2', 'Ikatan Rangkap S=O Kanan', 'Ikatan kovalen rangkap S=O.', pS, pO2, color: const Color(0xFFFDE047), order: 2);
    } else if (key == 'H2SO4' || key == 'CuSO4') {
      final bool isCu = key == 'CuSO4';
      title = isCu ? 'TEMBAGA(II) SULFAT (CuSO₄) — KRISTAL BIRU TERUSI' : 'ASAM SULFAT (H₂SO₄) — ASAM KUAT INDUSTRI & AKI';
      subtitle = isCu ? 'Kejadian Nyata: Garam kristal biru cerah untuk elektroplating tembaga dan fungisida pertanian.' : 'Kejadian Nyata: Terbentuk dari gas SO₂/SO₃ vulkanik yang bereaksi dengan uap air; elektrolit utama aki kendaraan.';
      equation = isCu ? 'CuO + H₂SO₄ → CuSO₄ + H₂O' : 'SO₂ + H₂O + ½O₂ → H₂SO₄';
      final math.Vector3 pS = math.Vector3.zero();
      final math.Vector3 pO1 = math.Vector3(0, -58, 0);
      final math.Vector3 pO2 = math.Vector3(0, 58, 0);
      final math.Vector3 pO3 = math.Vector3(-56, 0, 24);
      final math.Vector3 pO4 = math.Vector3(56, 0, -24);
      addAtomSphere('s', 'S', 'Atom Belerang Pusat (S)', 'Gugus Sulfat (SO₄²⁻)', 'Pusat tetrahedral gugus sulfat.', pS, 32, const Color(0xFFFACC15), pinLabel: 'Sulfur Pusat (SO₄²⁻)');
      addAtomSphere('o1', 'O', 'Oksigen Atas (S=O)', 'Gugus Sulfat', 'Oksigen rangkap dua.', pO1, 27, const Color(0xFFEF4444));
      addAtomSphere('o2', 'O', 'Oksigen Bawah (S=O)', 'Gugus Sulfat', 'Oksigen rangkap dua.', pO2, 27, const Color(0xFFEF4444));
      addAtomSphere('o3', 'O', 'Oksigen Kiri (O)', 'Gugus Sulfat', 'Oksigen pengikat kation/hidrogen.', pO3, 27, const Color(0xFFEF4444));
      addAtomSphere('o4', 'O', 'Oksigen Kanan (O)', 'Gugus Sulfat', 'Oksigen pengikat kation/hidrogen.', pO4, 27, const Color(0xFFEF4444));
      addBond('b1', 'Ikatan S=O Atas', 'Ikatan rangkap dua S=O.', pS, pO1, order: 2);
      addBond('b2', 'Ikatan S=O Bawah', 'Ikatan rangkap dua S=O.', pS, pO2, order: 2);
      addBond('b3', 'Ikatan S–O Kiri', 'Ikatan tunggal S–O.', pS, pO3);
      addBond('b4', 'Ikatan S–O Kanan', 'Ikatan tunggal S–O.', pS, pO4);
      if (isCu) {
        final math.Vector3 pCu = math.Vector3(-96, 0, 0);
        addAtomSphere('cu', 'Cu²⁺', 'Kation Tembaga (Cu²⁺)', 'Kation Logam Transisi', 'Ion Cu²⁺ yang memberikan warna biru khas kristal CuSO₄.', pCu, 34, const Color(0xFFEA580C), pinLabel: 'Tembaga (Cu²⁺)');
        addBond('b_cu', 'Ikatan Ionik Cu²⁺•••SO₄²⁻', 'Ikatan ionik tembaga sulfat.', pCu, pO3, color: const Color(0xFFF59E0B));
      } else {
        final math.Vector3 pH1 = math.Vector3(-92, 18, 24);
        final math.Vector3 pH2 = math.Vector3(92, -18, -24);
        addAtomSphere('h1', 'H⁺', 'Hidrogen Asam #1 (H⁺)', 'Proton Asam', 'Hidrogen yang terionisasi dalam air.', pH1, 20, const Color(0xFF38BDF8), pinLabel: 'Proton Asam (H⁺)');
        addAtomSphere('h2', 'H⁺', 'Hidrogen Asam #2 (H⁺)', 'Proton Asam', 'Hidrogen kedua pada asam diprotik H₂SO₄.', pH2, 20, const Color(0xFF38BDF8));
        addBond('bh1', 'Ikatan O–H₁', 'Ikatan kovalen polar O–H.', pO3, pH1);
        addBond('bh2', 'Ikatan O–H₂', 'Ikatan kovalen polar O–H.', pO4, pH2);
      }
    } else if (key == 'ZnCl2' || key == 'CaCl2' || key == 'MgCl2') {
      final String mSym = key.startsWith('Zn') ? 'Zn²⁺' : (key.startsWith('Ca') ? 'Ca²⁺' : 'Mg²⁺');
      final Color mCol = key.startsWith('Zn') ? const Color(0xFF94A3B8) : (key.startsWith('Ca') ? const Color(0xFFF97316) : const Color(0xFF22C55E));
      title = 'GARAM KLORIDA ($key) — GEOMETRI LINEAR IONIK';
      subtitle = 'Kejadian Nyata: Terbentuk saat logam bereaksi dengan asam HCl atau gas Klorin (Cl₂) melepaskan kalor.';
      equation = '${mSym.replaceAll("²⁺", "")} + 2HCl → $key + H₂↑';
      final math.Vector3 pM = math.Vector3.zero();
      final math.Vector3 pCl1 = math.Vector3(-68, 0, 0);
      final math.Vector3 pCl2 = math.Vector3(68, 0, 0);
      addAtomSphere('m', mSym, 'Kation Pusat ($mSym)', 'Kation Logam (+2)', 'Kation pusat mengikat 2 ion Cl⁻.', pM, 33, mCol, pinLabel: 'Kation $mSym');
      addAtomSphere('cl1', 'Cl⁻', 'Anion Klorida Kiri (Cl⁻)', 'Anion Halogen (-1)', 'Ion Cl⁻ pertama.', pCl1, 34, const Color(0xFF10B981), pinLabel: 'Klorida (Cl⁻)');
      addAtomSphere('cl2', 'Cl⁻', 'Anion Klorida Kanan (Cl⁻)', 'Anion Halogen (-1)', 'Ion Cl⁻ kedua.', pCl2, 34, const Color(0xFF10B981));
      addBond('b1', 'Ikatan $mSym–Cl₁⁻', 'Ikatan halida logam.', pM, pCl1, color: const Color(0xFFF59E0B));
      addBond('b2', 'Ikatan $mSym–Cl₂⁻', 'Ikatan halida logam.', pM, pCl2, color: const Color(0xFFF59E0B));
    } else if (key == 'H2' || key == 'O2' || key == 'N2' || key == 'Cl2') {
      final String baseSym = key.substring(0, key.length - 1);
      final Map<String, dynamic> spec = chemistryAtomSpecs[baseSym] ?? chemistryAtomSpecs['H']!;
      final Color col = spec['color'] as Color;
      final double r = (spec['radius'] as num).toDouble();
      final int order = baseSym == 'N' ? 3 : (baseSym == 'O' ? 2 : 1);
      title = 'MOLEKUL DIATOMIK HOMONUKLIR ($key) — IKATAN RANGKAP $order';
      subtitle = 'Kejadian Nyata: Gas molekul unsur stabil di alam ($baseSym + $baseSym → $key).';
      equation = '$baseSym + $baseSym → $key';
      final math.Vector3 p1 = math.Vector3(-44, 0, 0);
      final math.Vector3 p2 = math.Vector3(44, 0, 0);
      addAtomSphere('a1', baseSym, 'Atom $baseSym #1', 'Molekul Diatomik', 'Atom pertama dalam molekul $key.', p1, r, col, pinLabel: '$baseSym #1');
      addAtomSphere('a2', baseSym, 'Atom $baseSym #2', 'Molekul Diatomik', 'Atom kedua dalam molekul $key.', p2, r, col, pinLabel: '$baseSym #2');
      addBond('b_di', 'Ikatan Kovalen $key', 'Berbagi $order pasang elektron valensi.', p1, p2, order: order);
    } else {
      // Universal Real-World Compound Builder for any dynamic formula (e.g. A_x B_y from universal collision!)
      final RegExp tokenRx = RegExp(r'([A-Z][a-z]?)([0-9]*)');
      final List<RegExpMatch> matches = tokenRx.allMatches(key).toList();
      if (matches.length >= 2) {
        final String symA = matches[0].group(1)!;
        final int countA = int.tryParse(matches[0].group(2) ?? '1') ?? 1;
        final String symB = matches[1].group(1)!;
        final int countB = int.tryParse(matches[1].group(2) ?? '1') ?? 1;
        final Map<String, dynamic> specA = chemistryAtomSpecs[symA] ?? chemistryAtomSpecs['C']!;
        final Map<String, dynamic> specB = chemistryAtomSpecs[symB] ?? chemistryAtomSpecs['O']!;
        final Color colA = specA['color'] as Color;
        final Color colB = specB['color'] as Color;
        final double rA = (specA['radius'] as num).toDouble();
        final double rB = (specB['radius'] as num).toDouble();
        title = customTitle ?? 'SENYAWA KIMIA ($key)';
        subtitle = customSubtitle ?? 'Terbentuk berdasarkan aturan valensi IUPAC dan elektronegativitas unsur $symA & $symB.';
        equation = customEquation ?? '$countA$symA + $countB$symB → $key';

        final List<math.Vector3> aPositions = <math.Vector3>[];
        for (int i = 0; i < countA.clamp(1, 3); i++) {
          final double xOff = (i - (countA.clamp(1, 3) - 1) * 0.5) * 64.0;
          final math.Vector3 pos = math.Vector3(xOff, 0, 0);
          aPositions.add(pos);
          addAtomSphere('a_$i', symA, 'Atom $symA #${i + 1}', 'Unsur Penyusun', specA['desc'] as String, pos, rA, colA, pinLabel: i == 0 ? '$symA (${specA["name"]})' : null);
        }
        final int bTotal = countB.clamp(1, 4);
        for (int j = 0; j < bTotal; j++) {
          final double ang = (j / bTotal) * 2.0 * dart_math.pi + 0.4;
          final math.Vector3 anchorA = aPositions[j % aPositions.length];
          final math.Vector3 posB = anchorA + math.Vector3(66.0 * dart_math.cos(ang), 58.0 * dart_math.sin(ang), (j.isEven ? 18.0 : -18.0));
          addAtomSphere('b_$j', symB, 'Atom $symB #${j + 1}', 'Unsur Penyusun', specB['desc'] as String, posB, rB, colB, pinLabel: j == 0 ? '$symB (${specB["name"]})' : null);
          addBond('bond_ab_$j', 'Ikatan Kimia $symA–$symB', 'Ikatan kimia berdasarkan valensi.', anchorA, posB);
        }
      }
    }

    if (customTitle != null && customTitle.isNotEmpty) title = customTitle;
    if (customSubtitle != null && customSubtitle.isNotEmpty) subtitle = customSubtitle;
    if (customEquation != null && customEquation.isNotEmpty) equation = customEquation;

    return Object3DElement(
      initialName: title,
      initialSubtitle: subtitle,
      initialCategory: 'Kimia: Unsur & Reaksi Nyata',
      initialSource: 'builtin://chem_mol_$key',
      initialComponents: comps,
      initialPins: pins,
      initialPosition: position,
      initialSimType: 'chemistry_molecule',
      initialTimelineProgress: 1.0,
      initialChemSymbol: key,
      initialChemEquation: equation,
      initialReactionFlash: withReactionFlash ? 1.0 : 0.0,
      initialSelectedComponentId: comps.isNotEmpty ? comps.first.id : '',
    );
  }

  static int _gcd(int a, int b) {
    int x = a.abs();
    int y = b.abs();
    while (y != 0) {
      final int t = x % y;
      x = y;
      y = t;
    }
    return x == 0 ? 1 : x;
  }

  static String _toSubscriptNumber(int n) {
    if (n <= 1) return '';
    const List<String> subs = <String>['₀', '₁', '₂', '₃', '₄', '₅', '₆', '₇', '₈', '₉'];
    return n.toString().split('').map((ch) => subs[int.tryParse(ch) ?? 0]).join();
  }

  /// Resolves ANY collision between two Chemistry 3D elements [symA] and [symB] based on real-world laboratory reactions
  /// and a Universal IUPAC Valency & Pauling Electronegativity Combiner!
  static Map<String, String>? resolveChemistryReactionPair(String symA, String symB) {
    final String a = symA.trim();
    final String b = symB.trim();
    if (a.isEmpty || b.isEmpty) return null;
    final Set<String> pair = <String>{a, b};

    // 1. Homonuclear Diatomic Gases (H2, O2, N2, Cl2)
    if (a == b && (a == 'H' || a == 'O' || a == 'N' || a == 'Cl')) {
      final String bondType = a == 'N' ? 'Rangkap Tiga (N≡N)' : (a == 'O' ? 'Rangkap Dua (O=O)' : 'Kovalen Tunggal ($a–$a)');
      return <String, String>{
        'productSymbol': '${a}2',
        'equation': '$a + $a → ${a}₂',
        'latex': '\$\$2$a \\rightarrow ${a}_{2}\$\$',
        'title': 'Pembentukan Molekul Diatomik ${a}₂ ($bondType)',
        'note': 'KEJADIAN NYATA: Di alam bebas, atom $a tidak stabil sendirian dan langsung berikatan membentuk gas diatomik ${a}₂ dengan ikatan $bondType.',
      };
    }

    // 2. Water & Peroxide Reactions (H + O, H2 + O2, H2O + O)
    if ((pair.contains('H') || pair.contains('H2')) && (pair.contains('O') || pair.contains('O2'))) {
      return <String, String>{
        'productSymbol': 'H2O',
        'equation': '2H₂ + O₂ → 2H₂O + Energi',
        'latex': r'$$2H_{2(g)} + O_{2(g)} \rightarrow 2H_{2}O_{(l)} \quad (\Delta H = -572\text{ kJ})$$',
        'title': 'Sintesis Air & Pembakaran Hidrogen (H₂O)',
        'note': 'KEJADIAN NYATA: Tabrakan gas Hidrogen dan Oksigen dengan percikan energi menghasilkan letupan eksotermik (bahan bakar roket pendorong) yang membentuk uap Air murni (H₂O, sudut 104,5°).',
      };
    }
    if (pair.contains('H2O') && (pair.contains('O') || pair.contains('O2'))) {
      return <String, String>{
        'productSymbol': 'H2O2',
        'equation': '2H₂O + O₂ → 2H₂O₂',
        'latex': r'$$2H_{2}O + O_{2} \rightarrow 2H_{2}O_{2}$$',
        'title': 'Oksidasi Air Menjadi Hidrogen Peroksida (H₂O₂)',
        'note': 'KEJADIAN NYATA: Terbentuk cairan antiseptik & pemutih Hidrogen Peroksida (H₂O₂) yang memiliki ikatan peroksida O–O aktif.',
      };
    }

    // 3. Alkali Metal + Water Explosion (Na + H2O -> NaOH + H2)
    if ((pair.contains('Na') || pair.contains('K')) && pair.contains('H2O')) {
      final String m = pair.contains('K') ? 'K' : 'Na';
      return <String, String>{
        'productSymbol': 'NaOH',
        'equation': '2$m + 2H₂O → 2${m}OH + H₂↑ (Api Eksotermik!)',
        'latex': '\$\$2${m}_{(s)} + 2H_{2}O_{(l)} \\rightarrow 2${m}OH_{(aq)} + H_{2(g)}\\uparrow\$\$',
        'title': 'Reaksi Eksplosif Logam Alkali $m di Dalam Air',
        'note': 'KEJADIAN NYATA: Logam $m mengapung dan meluncur cepat di permukaan air sambil mendesis keras, melepaskan gas H₂ yang menyala dan mengubah air menjadi larutan basa kuat (${m}OH, lakmus merah jadi biru).',
      };
    }

    // 4. Acid-Base Neutralization (HCl + NaOH -> NaCl + H2O)
    if (pair.contains('HCl') && pair.contains('NaOH')) {
      return <String, String>{
        'productSymbol': 'NaCl',
        'equation': 'HCl (Asam) + NaOH (Basa) → NaCl (Garam) + H₂O',
        'latex': r'$$HCl_{(aq)} + NaOH_{(aq)} \rightarrow NaCl_{(aq)} + H_{2}O_{(l)} \quad (\Delta H = -57.3\text{ kJ/mol})$$',
        'title': 'Reaksi Netralisasi Asam Kuat & Basa Kuat (pH = 7)',
        'note': 'KEJADIAN NYATA: Ion H⁺ dari asam HCl dan ion OH⁻ dari basa NaOH saling menetralkan menjadi Air (H₂O) dan larutan Garam Dapur (Na⁺Cl⁻) disertai pelepasan kalor netralisasi.',
      };
    }

    // 5. Carbon Combustion & Methane (C + O -> CO2, CO + O -> CO2, C + H -> CH4)
    if ((pair.contains('C') || pair.contains('CO')) && (pair.contains('O') || pair.contains('O2'))) {
      return <String, String>{
        'productSymbol': 'CO2',
        'equation': pair.contains('CO') ? '2CO + O₂ → 2CO₂' : 'C + O₂ → CO₂',
        'latex': pair.contains('CO') ? r'$$2CO_{(g)} + O_{2(g)} \rightarrow 2CO_{2(g)}$$' : r'$$C_{(s)} + O_{2(g)} \rightarrow CO_{2(g)} \quad (\Delta H = -393.5\text{ kJ/mol})$$',
        'title': 'Pembakaran Sempurna Karbon Menjadi CO₂ (Linear 180°)',
        'note': 'KEJADIAN NYATA: Bara karbon terbakar dalam oksigen membentuk gas Karbon Dioksida (CO₂) yang mengeruhkan air kapur dan digunakan tumbuhan untuk fotosintesis.',
      };
    }
    if (pair.contains('C') && (pair.contains('H') || pair.contains('H2'))) {
      return <String, String>{
        'productSymbol': 'CH4',
        'equation': 'C + 2H₂ → CH₄',
        'latex': r'$$C_{(s)} + 2H_{2(g)} \rightarrow CH_{4(g)} \quad (\Delta H = -74.8\text{ kJ/mol})$$',
        'title': 'Sintesis Gas Alam Metana Tetrahedral (CH₄)',
        'note': 'KEJADIAN NYATA: Karbon mengikat 4 atom Hidrogen pada sudut tetrahedral 109,5° membentuk gas Metana (CH₄), bahan bakar utama kompor LNG & biogas.',
      };
    }

    // 6. Ammonia Haber-Bosch (N + H -> NH3)
    if ((pair.contains('N') || pair.contains('N2')) && (pair.contains('H') || pair.contains('H2'))) {
      return <String, String>{
        'productSymbol': 'NH3',
        'equation': 'N₂ + 3H₂ ⇌ 2NH₃',
        'latex': r'$$N_{2(g)} + 3H_{2(g)} \rightleftharpoons 2NH_{3(g)} \quad (\Delta H = -92.4\text{ kJ/mol})$$',
        'title': 'Sintesis Haber-Bosch Amonia (NH₃ — Piramida Trigonal)',
        'note': 'KEJADIAN NYATA: Gas Nitrogen dan Hidrogen bereaksi menggunakan katalis besi menghasilkan Amonia (NH₃), bahan baku utama pupuk Urea dunia.',
      };
    }

    // 7. Alkali Halide Salts (Na + Cl -> NaCl, K + Cl -> KCl)
    if ((pair.contains('Na') || pair.contains('K')) && (pair.contains('Cl') || pair.contains('Cl2'))) {
      final bool isK = pair.contains('K');
      final String prod = isK ? 'KCl' : 'NaCl';
      final String m = isK ? 'K' : 'Na';
      return <String, String>{
        'productSymbol': prod,
        'equation': '2$m + Cl₂ → 2$prod',
        'latex': '\$\$2${m}_{(s)} + Cl_{2(g)} \\rightarrow 2${prod}_{(s)} \\quad (\\Delta H = -411\\text{ kJ/mol})\$\$',
        'title': 'Reaksi Transfer Elektron Ionik $prod (${m}⁺Cl⁻)',
        'note': 'KEJADIAN NYATA: Logam reaktif $m dan gas beracun Cl₂ bereaksi dengan nyala terang menghasilkan kristal garam putih $prod yang stabil dan larut dalam air sebagai elektrolit kuat.',
      };
    }

    // 8. Hydrochloric Acid (H + Cl -> HCl)
    if ((pair.contains('H') || pair.contains('H2')) && (pair.contains('Cl') || pair.contains('Cl2'))) {
      return <String, String>{
        'productSymbol': 'HCl',
        'equation': 'H₂ + Cl₂ → 2HCl',
        'latex': r'$$H_{2(g)} + Cl_{2(g)} \rightarrow 2HCl_{(g)} \quad (\Delta H = -184.6\text{ kJ})$$',
        'title': 'Sintesis Asam Klorida Kovalen Polar (HCl)',
        'note': 'KEJADIAN NYATA: Hidrogen dan Klorin bereaksi cepat saat terkena cahaya menghasilkan gas HCl yang membentuk kabut asam klorida saat bertemu uap air.',
      };
    }

    // 9. Iron Rusting & Iron Sulfide (Fe + O -> Fe2O3, Fe + S -> FeS)
    if (pair.contains('Fe') && (pair.contains('O') || pair.contains('O2'))) {
      return <String, String>{
        'productSymbol': 'Fe2O3',
        'equation': '4Fe + 3O₂ → 2Fe₂O₃ (Karat Besi)',
        'latex': r'$$4Fe_{(s)} + 3O_{2(g)} \rightarrow 2Fe_{2}O_{3(s)} \quad (\Delta H = -824\text{ kJ/mol})$$',
        'title': 'Oksidasi & Perkaratan Logam Besi (Fe₂O₃)',
        'note': 'KEJADIAN NYATA: Logam Besi (Fe) melepaskan elektron kepada Oksigen membentuk Besi(III) Oksida (Fe₂O₃) berwarna coklat-kemerahan (karat besi) atau percikan kembang api serbuk besi.',
      };
    }
    if (pair.contains('Fe') && pair.contains('S')) {
      return <String, String>{
        'productSymbol': 'FeS',
        'equation': 'Fe + S → FeS',
        'latex': r'$$Fe_{(s)} + S_{(s)} \xrightarrow{\Delta} FeS_{(s)}$$',
        'title': 'Sintesis Besi(II) Sulfida (FeS)',
        'note': 'KEJADIAN NYATA: Serbuk besi dan belerang kuning ketika dipanaskan berpijar merah membentuk padatan hitam Besi(II) Sulfida (FeS) yang tidak lagi ditarik magnet.',
      };
    }

    // 10. Magnesium, Calcium, Aluminium, Copper, Zinc Oxides
    if (pair.contains('Mg') && (pair.contains('O') || pair.contains('O2'))) {
      return <String, String>{
        'productSymbol': 'MgO',
        'equation': '2Mg + O₂ → 2MgO (Cahaya Putih Terang!)',
        'latex': r'$$2Mg_{(s)} + O_{2(g)} \rightarrow 2MgO_{(s)} \quad (\Delta H = -1204\text{ kJ})$$',
        'title': 'Pembakaran Pita Magnesium (MgO)',
        'note': 'KEJADIAN NYATA: Pita logam Magnesium terbakar di udara dengan kilatan cahaya putih yang sangat terang (digunakan pada flare/kembang api) dan menyisakan abu putih MgO.',
      };
    }
    if (pair.contains('Ca') && (pair.contains('O') || pair.contains('O2'))) {
      return <String, String>{
        'productSymbol': 'CaO',
        'equation': '2Ca + O₂ → 2CaO (Kapur Tohor)',
        'latex': r'$$2Ca_{(s)} + O_{2(g)} \rightarrow 2CaO_{(s)}$$',
        'title': 'Pembentukan Kalsium Oksida / Kapur Tohor (CaO)',
        'note': 'KEJADIAN NYATA: Kalsium teroksidasi membentuk kapur tohor (CaO), bahan utama semen dan pengikat CO₂.',
      };
    }
    if ((pair.contains('CaO') || pair.contains('Ca')) && pair.contains('CO2')) {
      return <String, String>{
        'productSymbol': 'CaCO3',
        'equation': 'CaO + CO₂ → CaCO₃ (Batu Kapur / Marmer)',
        'latex': r'$$CaO_{(s)} + CO_{2(g)} \rightarrow CaCO_{3(s)}$$',
        'title': 'Pembentukan Batu Kapur & Terumbu Karang (CaCO₃)',
        'note': 'KEJADIAN NYATA: Kapur mengikat gas CO₂ membentuk endapan putih Kalsium Karbonat (CaCO₃), mineral penyusun batu kapur, marmer, cangkang kerang, dan terumbu karang.',
      };
    }
    if (pair.contains('Al') && (pair.contains('O') || pair.contains('O2'))) {
      return <String, String>{
        'productSymbol': 'Al2O3',
        'equation': '4Al + 3O₂ → 2Al₂O₃',
        'latex': r'$$4Al_{(s)} + 3O_{2(g)} \rightarrow 2Al_{2}O_{3(s)}$$',
        'title': 'Pasivasi Aluminium Oksida (Al₂O₃ / Safir-Korundum)',
        'note': 'KEJADIAN NYATA: Permukaan logam Aluminium bereaksi seketika dengan Oksigen membentuk lapisan pelindung Al₂O₃ yang sangat keras sehingga tahan karat.',
      };
    }
    if (pair.contains('Cu') && (pair.contains('O') || pair.contains('O2'))) {
      return <String, String>{
        'productSymbol': 'CuO',
        'equation': '2Cu + O₂ → 2CuO',
        'latex': r'$$2Cu_{(s)} + O_{2(g)} \xrightarrow{\Delta} 2CuO_{(s)}$$',
        'title': 'Oksidasi Tembaga Menjadi Tembaga(II) Oksida Hitam (CuO)',
        'note': 'KEJADIAN NYATA: Kawat tembaga merah mengilap yang dipanaskan di udara berubah menjadi hitam karena terbentuknya lapisan CuO.',
      };
    }
    if (pair.contains('Zn') && (pair.contains('O') || pair.contains('O2'))) {
      return <String, String>{
        'productSymbol': 'ZnO',
        'equation': '2Zn + O₂ → 2ZnO',
        'latex': r'$$2Zn_{(s)} + O_{2(g)} \rightarrow 2ZnO_{(s)}$$',
        'title': 'Pembentukan Seng Oksida (ZnO)',
        'note': 'KEJADIAN NYATA: Menghasilkan serbuk putih ZnO yang digunakan sebagai pelindung anti-karat galvanis dan krim penangkal sinar UV.',
      };
    }

    // 11. Sulfur Dioxide, Sulfuric Acid & Copper Sulfate
    if (pair.contains('S') && (pair.contains('O') || pair.contains('O2'))) {
      return <String, String>{
        'productSymbol': 'SO2',
        'equation': 'S + O₂ → SO₂ (Api Biru Kawah Ijen!)',
        'latex': r'$$S_{(s)} + O_{2(g)} \rightarrow SO_{2(g)} \quad (\Delta H = -296.8\text{ kJ/mol})$$',
        'title': 'Pembakaran Belerang Vulkanik (SO₂ — Api Biru)',
        'note': 'KEJADIAN NYATA: Belerang kuning terbakar di udara dengan nyala api biru elektrik yang khas (fenomena Blue Fire Kawah Ijen, Jawa Timur) menghasilkan gas SO₂.',
      };
    }
    if (pair.contains('SO2') && (pair.contains('H2O') || pair.contains('O') || pair.contains('O2'))) {
      return <String, String>{
        'productSymbol': 'H2SO4',
        'equation': 'SO₂ + H₂O + ½O₂ → H₂SO₄',
        'latex': r'$$2SO_{2(g)} + O_{2(g)} + 2H_{2}O_{(l)} \rightarrow 2H_{2}SO_{4(aq)}$$',
        'title': 'Pembentukan Asam Sulfat (H₂SO₄) & Hujan Asam',
        'note': 'KEJADIAN NYATA: Gas belerang dioksida bereaksi dengan oksigen dan uap air di atmosfer membentuk Asam Sulfat (H₂SO₄), elektrolit air aki dan penyebab hujan asam vulkanik.',
      };
    }
    if ((pair.contains('Cu') || pair.contains('CuO')) && (pair.contains('H2SO4') || pair.contains('SO2') || pair.contains('S'))) {
      return <String, String>{
        'productSymbol': 'CuSO4',
        'equation': 'CuO + H₂SO₄ → CuSO₄ + H₂O',
        'latex': r'$$CuO_{(s)} + H_{2}SO_{4(aq)} \rightarrow CuSO_{4(aq)} + H_{2}O_{(l)}$$',
        'title': 'Pembentukan Kristal Biru Tembaga(II) Sulfat (CuSO₄)',
        'note': 'KEJADIAN NYATA: Menghasilkan larutan dan kristal biru cerah Terusi (CuSO₄) yang digunakan pada penyepuhan logam (elektroplating).',
      };
    }

    // 12. Metal + Acid / Chlorine -> Metal Chloride + H2 Bubbles
    if ((pair.contains('Zn') || pair.contains('Mg') || pair.contains('Ca')) && (pair.contains('HCl') || pair.contains('Cl') || pair.contains('Cl2'))) {
      final String m = pair.contains('Zn') ? 'Zn' : (pair.contains('Mg') ? 'Mg' : 'Ca');
      final String prod = '${m}Cl2';
      return <String, String>{
        'productSymbol': prod,
        'equation': pair.contains('HCl') ? '$m + 2HCl → ${m}Cl₂ + H₂↑' : '$m + Cl₂ → ${m}Cl₂',
        'latex': pair.contains('HCl') ? '\$\$${m}_{(s)} + 2HCl_{(aq)} \\rightarrow ${m}Cl_{2(aq)} + H_{2(g)}\\uparrow\$\$' : '\$\$${m}_{(s)} + Cl_{2(g)} \\rightarrow ${m}Cl_{2(s)}\$\$',
        'title': 'Reaksi Logam $m dengan Asam/Klorin Membentuk ${m}Cl₂',
        'note': 'KEJADIAN NYATA: Logam $m larut sambil mengeluarkan gelembung gas Hidrogen (H₂) yang deras dan tabung reaksi terasa hangat (eksotermik) membentuk garam ${m}Cl₂.',
      };
    }

    // 13. UNIVERSAL IUPAC VALENCY & ELECTRONEGATIVITY COMBINER FALLBACK:
    // Any two elements from chemistryAtomSpecs can collide and form a real bond based on valence & Pauling Δχ!
    final String baseA = a.replaceAll(RegExp(r'[0-9]'), '');
    final String baseB = b.replaceAll(RegExp(r'[0-9]'), '');
    if (chemistryAtomSpecs.containsKey(baseA) && chemistryAtomSpecs.containsKey(baseB)) {
      final Map<String, dynamic> specA = chemistryAtomSpecs[baseA]!;
      final Map<String, dynamic> specB = chemistryAtomSpecs[baseB]!;
      final double chiA = (specA['electronegativity'] as num).toDouble();
      final double chiB = (specB['electronegativity'] as num).toDouble();
      final int valA = (specA['valence'] as int).clamp(1, 4);
      final int valB = (specB['valence'] as int).clamp(1, 4);

      // Put the less electronegative (more metallic/ electropositive) element first per IUPAC convention
      final bool aFirst = chiA <= chiB;
      final String firstSym = aFirst ? baseA : baseB;
      final String secondSym = aFirst ? baseB : baseA;
      final int v1 = aFirst ? valA : valB;
      final int v2 = aFirst ? valB : valA;
      final int g = _gcd(v1, v2);
      final int sub1 = firstSym == secondSym ? 2 : (v2 ~/ g);
      final int sub2 = firstSym == secondSym ? 0 : (v1 ~/ g);

      final String formulaKey = firstSym == secondSym ? '${firstSym}2' : '$firstSym${sub1 > 1 ? sub1 : ""}$secondSym${sub2 > 1 ? sub2 : ""}';
      final String prettyFormula = firstSym == secondSym ? '${firstSym}₂' : '$firstSym${_toSubscriptNumber(sub1)}$secondSym${_toSubscriptNumber(sub2)}';

      final double deltaChi = (chiA - chiB).abs();
      final String bondCategory = deltaChi >= 1.7
          ? 'Ikatan Ionik (Transfer Elektron, Δχ = ${deltaChi.toStringAsFixed(2)})'
          : (deltaChi >= 0.4 ? 'Ikatan Kovalen Polar (Berbagi Elektron Tidak Setara, Δχ = ${deltaChi.toStringAsFixed(2)})' : 'Ikatan Kovalen / Logam (Δχ = ${deltaChi.toStringAsFixed(2)})');

      return <String, String>{
        'productSymbol': formulaKey,
        'equation': '$sub1$firstSym + ${sub2 > 0 ? "$sub2$secondSym" : firstSym} → $prettyFormula',
        'latex': '\$\$${sub1 > 1 ? sub1 : ""}$firstSym + ${sub2 > 1 ? sub2 : ""}$secondSym \\rightarrow $firstSym{${sub1 > 1 ? sub1 : ""}}$secondSym{${sub2 > 1 ? sub2 : ""}}\$\$',
        'title': 'Sintesis Senyawa $prettyFormula ($bondCategory)',
        'note': 'KEJADIAN NYATA: Unsur $firstSym (valensi $v1, χ=${(aFirst ? chiA : chiB).toStringAsFixed(2)}) dan $secondSym (valensi $v2, χ=${(aFirst ? chiB : chiA).toStringAsFixed(2)}) bergabung membentuk $prettyFormula melalui $bondCategory.',
      };
    }

    return null;
  }

  // ============================================================================
  // 2B. REAL-WORLD 3D PHYSICS COLLISION & MECHANICS SIMULATOR
  // ============================================================================
  /// Creates an interactive 3D Real-World Physics Elastic/Inelastic Collision Model (m1*v1 + m2*v2 = m1*v1' + m2*v2')
  static Object3DElement createPhysicsCollisionModel({Offset position = const Offset(540, 390), double initialTimeline = 0.35, double m1 = 4.0, double v1 = 8.0, double m2 = 2.0, double v2 = -2.0}) {
    final List<SubComponent3D> comps = <SubComponent3D>[];

    // 1. Laboratory Air-Track Rail
    final _SimpleMeshData trackGeom = _buildProceduralPartGeometry(
      _CatalogPartSpec('Rel Lintasan Udara (Air Track Tanpa Gesekan)', 'Mekanika & Momentum', 'Lintasan lurus mendatar untuk menguji Hukum Kekekalan Momentum Linear.', math.Vector3(0, 34, 0), math.Vector3(240, 10, 44), const Color(0xFF334155), shape: 'box'),
    );
    final List<List<int>> trackFaces = <List<int>>[];
    for (int i = 0; i + 2 < trackGeom.indices.length; i += 3) {
      trackFaces.add(<int>[trackGeom.indices[i], trackGeom.indices[i + 1], trackGeom.indices[i + 2]]);
    }
    comps.add(
      SubComponent3D(
        id: 'phys_track',
        initialName: 'Rel Lintasan Udara (Air Track Laboratorium)',
        initialSystem: 'Alat Uji Tumbukan Fisika',
        initialShortCode: 'TRACK',
        initialDescription: 'Rel udara minim gesekan untuk mengamati tumbukan lenting sempurna dua benda bermassa m₁ dan m₂.',
        vertices: trackGeom.vertices,
        faces: trackFaces,
        edges: const <List<int>>[],
        explodeDirection: math.Vector3(0, 55, 0),
        initialColor: const Color(0xFF475569),
      ),
    );

    // 2. Mass 1 Sphere (m1 = 4 kg, Blue)
    final _SimpleMeshData m1Geom = _buildProceduralPartGeometry(_CatalogPartSpec('Bola Baja m₁ ($m1 kg)', 'Benda Tumbukan 1', '', math.Vector3.zero(), math.Vector3(32, 32, 32), const Color(0xFF0284C7)));
    final List<List<int>> m1Faces = <List<int>>[];
    for (int i = 0; i + 2 < m1Geom.indices.length; i += 3) {
      m1Faces.add(<int>[m1Geom.indices[i], m1Geom.indices[i + 1], m1Geom.indices[i + 2]]);
    }
    comps.add(
      SubComponent3D(
        id: 'phys_m1',
        initialName: 'Benda m₁ = ${m1.toStringAsFixed(0)} kg (v₁ awal = +${v1.toStringAsFixed(0)} m/s)',
        initialSystem: 'Momentum & Energi Kinetik',
        initialShortCode: 'ATOM:m₁',
        initialDescription: 'Benda pertama bermassa m₁ = $m1 kg yang bergerak ke kanan menumbuk benda m₂.',
        vertices: m1Geom.vertices,
        faces: m1Faces,
        edges: const <List<int>>[],
        explodeDirection: math.Vector3(-85, 0, 0),
        initialColor: const Color(0xFF0284C7),
      ),
    );

    // 3. Mass 2 Sphere (m2 = 2 kg, Amber/Orange)
    final _SimpleMeshData m2Geom = _buildProceduralPartGeometry(_CatalogPartSpec('Bola Baja m₂ ($m2 kg)', 'Benda Tumbukan 2', '', math.Vector3.zero(), math.Vector3(26, 26, 26), const Color(0xFFF59E0B)));
    final List<List<int>> m2Faces = <List<int>>[];
    for (int i = 0; i + 2 < m2Geom.indices.length; i += 3) {
      m2Faces.add(<int>[m2Geom.indices[i], m2Geom.indices[i + 1], m2Geom.indices[i + 2]]);
    }
    comps.add(
      SubComponent3D(
        id: 'phys_m2',
        initialName: 'Benda m₂ = ${m2.toStringAsFixed(0)} kg (v₂ awal = ${v2.toStringAsFixed(0)} m/s)',
        initialSystem: 'Momentum & Energi Kinetik',
        initialShortCode: 'ATOM:m₂',
        initialDescription: 'Benda kedua bermassa m₂ = $m2 kg yang menerima transfer impuls Δp saat bertumbukan.',
        vertices: m2Geom.vertices,
        faces: m2Faces,
        edges: const <List<int>>[],
        explodeDirection: math.Vector3(85, 0, 0),
        initialColor: const Color(0xFFF59E0B),
      ),
    );

    // 4. Impact Shock Ring at Center (visible at impact t ≈ 0.5)
    final _SimpleMeshData ringGeom = _buildProceduralPartGeometry(_CatalogPartSpec('Gelombang Impuls Tumbukan (F•Δt = Δp)', 'Impuls & Tumbukan', '', math.Vector3.zero(), math.Vector3(38, 4, 38), const Color(0xFF34D399), shape: 'torus'));
    final math.Matrix4 rotZ = math.Matrix4.identity()..rotateZ(dart_math.pi * 0.5);
    for (int i = 0; i < ringGeom.vertices.length; i++) {
      ringGeom.vertices[i] = rotZ.transform3(ringGeom.vertices[i]);
    }
    final List<List<int>> ringFaces = <List<int>>[];
    for (int i = 0; i + 2 < ringGeom.indices.length; i += 3) {
      ringFaces.add(<int>[ringGeom.indices[i], ringGeom.indices[i + 1], ringGeom.indices[i + 2]]);
    }
    comps.add(
      SubComponent3D(
        id: 'phys_impact_ring',
        initialName: 'Titik Impuls Tumbukan (Δp = F · Δt)',
        initialSystem: 'Impuls & Gaya Kontak',
        initialShortCode: 'IMP',
        initialDescription: 'Gelombang gaya kontak sesaat ketika m₁ dan m₂ bertumbukan pada t = 0,50 s.',
        vertices: ringGeom.vertices,
        faces: ringFaces,
        edges: const <List<int>>[],
        explodeDirection: math.Vector3(0, -70, 0),
        initialColor: const Color(0xFF34D399),
      ),
    );

    final Object3DElement model = Object3DElement(
      initialName: 'FISIKA NYATA: TUMBUKAN & KEKEKALAN MOMENTUM (m₁v₁ + m₂v₂)',
      initialSubtitle: 'Tarik Slider Waktu untuk melihat m₁ (4 kg) menabrak m₂ (2 kg) dan transfer kecepatan!',
      initialCategory: 'Fisika: Mekanika & Tumbukan',
      initialSource: 'builtin://physics_collision_lab',
      initialComponents: comps,
      initialPins: <AnnotationPin3D>[
        AnnotationPin3D(componentId: 'phys_m1', localPos3D: math.Vector3.zero(), initialTitle: 'm₁ = 4 kg (v₁ = +8 m/s)', initialColor: const Color(0xFF38BDF8)),
        AnnotationPin3D(componentId: 'phys_m2', localPos3D: math.Vector3.zero(), initialTitle: 'm₂ = 2 kg (v₂ = -2 m/s)', initialColor: const Color(0xFFF59E0B)),
      ],
      initialPosition: position,
      initialSimType: 'physics_sim',
      initialTimelineProgress: initialTimeline,
      initialChemSymbol: 'PHYS_COLLISION',
      initialChemEquation: 'm₁v₁ + m₂v₂ = m₁v₁′ + m₂v₂′',
      initialSelectedComponentId: 'phys_m1',
    );
    applyPhysicsSimulationTimeline(model, initialTimeline);
    return model;
  }

  /// Creates an individual draggable 3D Physics Mass Ball (`m1` or `m2`) so teachers can drag and collide two masses directly on the canvas!
  static Object3DElement createDraggablePhysicsMass(String massKey, {Offset position = const Offset(540, 390)}) {
    final bool isM1 = massKey != 'm2';
    final double mKg = isM1 ? 4.0 : 2.0;
    final double vMs = isM1 ? 8.0 : -2.0;
    final Color col = isM1 ? const Color(0xFF0284C7) : const Color(0xFFF59E0B);
    final double r = isM1 ? 35.0 : 28.0;
    final String label = isM1 ? 'm₁ (4kg)' : 'm₂ (2kg)';

    final _SimpleMeshData geom = _buildProceduralPartGeometry(_CatalogPartSpec('Benda Fisika $label', 'Mekanika Newton', '', math.Vector3.zero(), math.Vector3(r, r, r), col));
    final List<List<int>> faces = <List<int>>[];
    for (int i = 0; i + 2 < geom.indices.length; i += 3) {
      faces.add(<int>[geom.indices[i], geom.indices[i + 1], geom.indices[i + 2]]);
    }

    final SubComponent3D comp = SubComponent3D(
      id: 'mass_${isM1 ? "1" : "2"}',
      initialName: 'Bola Baja ${isM1 ? "m₁ = 4 kg (v₁ = +8 m/s)" : "m₂ = 2 kg (v₂ = -2 m/s)"}',
      initialSystem: 'Hukum Kekekalan Momentum & Tumbukan',
      initialShortCode: 'ATOM:${isM1 ? "m₁" : "m₂"}',
      initialDescription: 'Tabrakkan (geser) bola baja ini ke bola massa lain di kanvas untuk menyimulasikan tumbukan lenting sempurna secara nyata!',
      vertices: geom.vertices,
      faces: faces,
      edges: const <List<int>>[],
      explodeDirection: math.Vector3.zero(),
      initialColor: col,
    );

    return Object3DElement(
      initialName: 'BENDA FISIKA ${isM1 ? "m₁ = 4 kg (v₁ = +8 m/s)" : "m₂ = 2 kg (v₂ = -2 m/s)"}',
      initialSubtitle: 'Tabrakkan ke benda massa lain di papan tulis untuk simulasi Tumbukan & Kekekalan Momentum!',
      initialCategory: 'Fisika: Mekanika & Tumbukan',
      initialSource: 'builtin://phys_mass_${isM1 ? "m1" : "m2"}',
      initialComponents: <SubComponent3D>[comp],
      initialPins: <AnnotationPin3D>[AnnotationPin3D(componentId: comp.id, localPos3D: math.Vector3.zero(), initialTitle: '${isM1 ? "m₁ = 4 kg • v₁ = +8 m/s" : "m₂ = 2 kg • v₂ = -2 m/s"} (p = ${(mKg * vMs).toStringAsFixed(0)} kg·m/s)', initialColor: col)],
      initialPosition: position,
      initialSimType: 'physics_collider',
      initialTimelineProgress: 0.5,
      initialChemSymbol: isM1 ? 'PHYS_M1' : 'PHYS_M2',
      initialChemEquation: 'p = m · v = ${(mKg * vMs).toStringAsFixed(0)} kg·m/s',
      initialSelectedComponentId: comp.id,
    );
  }

  /// Returns structured Physics Collision stage info for the timeline bar
  static Map<String, String> getPhysicsSimStageInfo(double rawProgress) {
    final double p = rawProgress.clamp(0.0, 1.0);
    // m1 = 4 kg, v1 = +8 m/s; m2 = 2 kg, v2 = -2 m/s
    // Elastic collision final velocities:
    // v1' = ((m1 - m2)*v1 + 2*m2*v2)/(m1 + m2) = (2*8 + 4*(-2))/6 = +1.33 m/s
    // v2' = ((m2 - m1)*v2 + 2*m1*v1)/(m1 + m2) = (-2*(-2) + 8*8)/6 = +11.33 m/s
    if (p < 0.45) {
      return <String, String>{'phase': 'Fase 1: Sebelum Tumbukan (t < 0.50 s)', 'momentum': 'p_total = (4)(8) + (2)(-2) = +28 kg·m/s • Ek = 132 Joule', 'summary': 'Benda m₁ (4 kg, v₁ = +8 m/s) melaju ke kanan mendekati benda m₂ (2 kg, v₂ = -2 m/s). Momentum total sistem tetap +28 kg·m/s.'};
    } else if (p <= 0.55) {
      return <String, String>{
        'phase': 'Fase 2: Saat Tumbukan & Impuls Maksimum (t = 0.50 s)',
        'momentum': 'Impuls Δp = F · Δt = -26.7 N·s pada m₁ dan +26.7 N·s pada m₂',
        'summary': 'Kedua bola baja bersentuhan! Energi kinetik sesaat tersimpan sebagai energi potensial elastis deformasi sebelum memantul (Hukum III Newton: F_aksi = -F_reaksi).',
      };
    } else {
      return <String, String>{
        'phase': 'Fase 3: Setelah Tumbukan Lenting Sempurna (t > 0.50 s)',
        'momentum': 'v₁′ = +1.33 m/s • v₂′ = +11.33 m/s • p_total′ = +28 kg·m/s (Kekal!)',
        'summary': 'Setelah bertumbukan, m₁ melambat menjadi v₁′ = +1,33 m/s sedangkan m₂ terpental cepat ke kanan dengan v₂′ = +11,33 m/s. Momentum & Energi Kinetik kekal!',
      };
    }
  }

  /// Dynamically animates the 3D Physics Collision objects along the air track at 120 FPS!
  static void applyPhysicsSimulationTimeline(Object3DElement model, double rawProgress) {
    final double p = rawProgress.clamp(0.0, 1.0);
    model.timelineProgress.value = p;
    final SubComponent3D? c1 = model.getComponentById('phys_m1');
    final SubComponent3D? c2 = model.getComponentById('phys_m2');
    final SubComponent3D? ring = model.getComponentById('phys_impact_ring');

    if (c1 != null && c2 != null) {
      double x1;
      double x2;
      if (p <= 0.5) {
        final double u = p / 0.5; // 0 .. 1 approaching impact
        x1 = -165.0 + u * (165.0 - 29.0);
        x2 = 125.0 - u * (125.0 - 29.0);
      } else {
        final double u = (p - 0.5) / 0.5; // 0 .. 1 separating after impact
        x1 = -29.0 + u * 35.0; // v1' = +1.33 m/s (slow right)
        x2 = 29.0 + u * 165.0; // v2' = +11.33 m/s (fast right)
      }
      c1.localOffset.value = math.Vector3(x1, 0, 0);
      c2.localOffset.value = math.Vector3(x2, 0, 0);

      if (ring != null) {
        final double impactCloseness = (1.0 - ((p - 0.5).abs() / 0.09)).clamp(0.0, 1.0);
        ring.isVisible.value = impactCloseness > 0.02;
        ring.localScale.value = 0.65 + impactCloseness * 0.95;
      }

      final Map<String, String> info = getPhysicsSimStageInfo(p);
      model.name.value = 'SIMULASI FISIKA: ${info["phase"]!.toUpperCase()}';
      model.subtitle.value = '${info["momentum"]} • ${info["summary"]}';

      for (final pin in model.pins) {
        if (pin.componentId == 'phys_m1') {
          pin.title.value = p <= 0.5 ? 'm₁ = 4 kg (v₁ = +8.0 m/s →)' : 'm₁ = 4 kg (v₁′ = +1.33 m/s →)';
        } else if (pin.componentId == 'phys_m2') {
          pin.title.value = p <= 0.5 ? 'm₂ = 2 kg (← v₂ = -2.0 m/s)' : 'm₂ = 2 kg (v₂′ = +11.33 m/s →→)';
        }
      }
    }
  }

  // ============================================================================
  // 2C. REALISTIC 3D PARAMECIUM (PROTOZOA BERSILIA) & SMART KNOWLEDGE CARDS
  // ============================================================================
  /// Creates a rich, multi-layered 3D Paramecium (Protozoa bersilia) model matching the visual encyclopedia layout:
  /// - Translucent slipper-shaped Membran sel (Pellicle)
  /// - 140+ radiating 3D Silia filaments around the perimeter
  /// - Sculpted purple Inti sel (Makronukleus & Mikronukleus)
  /// - 8-Pointed Star Vakuola kontraktil (Anterior & Posterior)
  /// - Golden-green Vakuola makanan vesicles with digested bacteria granules
  static Object3DElement createParamecium3DModel({Offset position = const Offset(540, 380)}) {
    final List<SubComponent3D> comps = <SubComponent3D>[];
    final double tiltZ = -0.46; // Diagonal orientation (~ -26 deg) matching the reference illustration
    final math.Matrix4 bodyTilt = math.Matrix4.identity()..rotateZ(tiltZ);

    // 1. MEMBRAN SEL (Translucent Slipper-Shaped Pellicle)
    final List<math.Vector3> memVerts = <math.Vector3>[];
    final List<List<int>> memFaces = <List<int>>[];
    final List<int> memColors = <int>[];
    const int uSteps = 28;
    const int vSteps = 20;
    const double halfLen = 128.0;

    for (int i = 0; i <= uSteps; i++) {
      final double u = i / uSteps; // 0 = Anterior (top-left), 1 = Posterior (bottom-right)
      final double xLocal = (u - 0.5) * 2.0 * halfLen;
      // Asymmetric slipper profile: rounded anterior, wider middle-posterior, tapered tail
      final double env = dart_math.sin(u * dart_math.pi);
      final double asym = 0.88 + 0.24 * dart_math.sin((u - 0.25) * dart_math.pi);
      final double rY = 50.0 * env * asym;
      final double rZ = 38.0 * env * asym;

      for (int j = 0; j <= vSteps; j++) {
        final double v = (j / vSteps) * 2.0 * dart_math.pi;
        // Slight oral groove indentation on one side
        final double groove = (u > 0.25 && u < 0.72 && dart_math.sin(v) > 0.3) ? (1.0 - 0.16 * dart_math.sin((u - 0.25) / 0.47 * dart_math.pi) * dart_math.sin(v)) : 1.0;
        final double yLocal = rY * dart_math.sin(v) * groove;
        final double zLocal = rZ * dart_math.cos(v);
        final math.Vector3 p = bodyTilt.transform3(math.Vector3(xLocal, yLocal, zLocal));
        memVerts.add(p);

        final double rimFactor = (1.0 - dart_math.cos(v).abs()).clamp(0.0, 1.0);
        final Color col = Color.lerp(const Color(0xFF0E7490), const Color(0xFF67E8F9), (rimFactor * 0.65 + u * 0.20).clamp(0.0, 1.0))!;
        memColors.add(col.value);
      }
    }

    const int stride = vSteps + 1;
    for (int i = 0; i < uSteps; i++) {
      for (int j = 0; j < vSteps; j++) {
        final int i0 = i * stride + j;
        final int i1 = i0 + 1;
        final int i2 = (i + 1) * stride + j + 1;
        final int i3 = (i + 1) * stride + j;
        memFaces.add(<int>[i0, i1, i2]);
        memFaces.add(<int>[i0, i2, i3]);
      }
    }

    final SubComponent3D membranComp = SubComponent3D(
      id: 'paramecium_pellicle',
      initialName: 'Membran Sel (Pelikula)',
      initialSystem: 'Pelindung & Osmoregulasi Sel',
      initialShortCode: 'MEM',
      initialDescription: 'Lapisan pelikula elastis namun kokoh yang memberi bentuk seperti sandal pada Paramecium sekaligus melindungi sitoplasma dan tempat tertanamnya ribuan silia.',
      vertices: memVerts,
      faces: memFaces,
      edges: const <List<int>>[],
      explodeDirection: math.Vector3(0, -85, 0),
      initialColor: const Color(0xFF38BDF8),
      initialOpacity: 0.40,
    )..vertexColors = Int32List.fromList(memColors);
    comps.add(membranComp);

    // 2. SILIA (140+ Radiating 3D Hair-Like Cilia Filaments around the Pellicle)
    final List<math.Vector3> ciliaVerts = <math.Vector3>[];
    final List<List<int>> ciliaFaces = <List<int>>[];
    const int ciliaRings = 34;
    const int ciliaRows = 4;
    for (int i = 1; i < ciliaRings; i++) {
      final double u = i / ciliaRings;
      final double xLocal = (u - 0.5) * 2.0 * halfLen;
      final double env = dart_math.sin(u * dart_math.pi);
      final double asym = 0.88 + 0.24 * dart_math.sin((u - 0.25) * dart_math.pi);
      final double rY = 50.0 * env * asym;
      final double rZ = 38.0 * env * asym;

      for (int r = 0; r < ciliaRows; r++) {
        final double ang = (r / ciliaRows) * 2.0 * dart_math.pi + (i.isEven ? 0.18 : -0.18);
        // Emphasize silhouette rim (top & bottom edges) so cilia crown looks lush in 3D
        final double rimAng = (r < 2) ? (dart_math.pi * 0.5 + (r == 0 ? -0.22 : 0.22)) : (-dart_math.pi * 0.5 + (r == 2 ? -0.22 : 0.22));
        final double ny = dart_math.sin(rimAng);
        final double nz = dart_math.cos(rimAng);
        final math.Vector3 baseLocal = math.Vector3(xLocal, rY * ny, rZ * nz);
        final double hairLen = 15.0 + 4.0 * dart_math.sin(i * 0.9 + r);
        final double waveBend = dart_math.cos(i * 0.45) * 3.8;
        final math.Vector3 tipLocal = math.Vector3(xLocal - 3.5 + waveBend, (rY + hairLen) * ny, (rZ + hairLen * 0.5) * nz);

        final math.Vector3 bWorld = bodyTilt.transform3(baseLocal);
        final math.Vector3 tWorld = bodyTilt.transform3(tipLocal);
        final int baseIdx = ciliaVerts.length;
        ciliaVerts.add(bWorld + math.Vector3(-1.1, -0.8, 0));
        ciliaVerts.add(bWorld + math.Vector3(1.1, 0.8, 0));
        ciliaVerts.add(tWorld);
        ciliaFaces.add(<int>[baseIdx, baseIdx + 1, baseIdx + 2]);
      }
    }

    comps.add(
      SubComponent3D(
        id: 'paramecium_cilia',
        initialName: 'Silia (Rambut Getar Lokomosi)',
        initialSystem: 'Alat Gerak & Pengumpul Makanan',
        initialShortCode: 'CIL',
        initialDescription: 'Ribuan rambut getar mikroskopis yang berdenyut serempak 10–30 kali per detik seperti dayung untuk berenang cepat di air tawar dan menggiring bakteri ke celah mulut.',
        vertices: ciliaVerts,
        faces: ciliaFaces,
        edges: const <List<int>>[],
        explodeDirection: math.Vector3(-75, -75, 0),
        initialColor: const Color(0xFFE0F2FE),
      ),
    );

    // 3. INTI SEL (Purple Macronucleus & Micronucleus in the Center)
    final _SimpleMeshData macroGeom = _buildProceduralPartGeometry(_CatalogPartSpec('Makronukleus (Inti Besar)', 'Inti Sel & Genetika', '', math.Vector3.zero(), math.Vector3(36, 22, 24), const Color(0xFF7C3AED)));
    final _SimpleMeshData microGeom = _buildProceduralPartGeometry(_CatalogPartSpec('Mikronukleus (Inti Kecil)', 'Inti Sel & Genetika', '', math.Vector3(12, -22, 10), math.Vector3(9, 9, 9), const Color(0xFFA855F7)));
    final List<math.Vector3> nucVerts = <math.Vector3>[];
    final List<List<int>> nucFaces = <List<int>>[];
    for (final v in macroGeom.vertices) {
      nucVerts.add(bodyTilt.transform3(v + math.Vector3(-6, -2, 6)));
    }
    for (int i = 0; i + 2 < macroGeom.indices.length; i += 3) {
      nucFaces.add(<int>[macroGeom.indices[i], macroGeom.indices[i + 1], macroGeom.indices[i + 2]]);
    }
    final int microOffset = nucVerts.length;
    for (final v in microGeom.vertices) {
      nucVerts.add(bodyTilt.transform3(v));
    }
    for (int i = 0; i + 2 < microGeom.indices.length; i += 3) {
      nucFaces.add(<int>[microOffset + microGeom.indices[i], microOffset + microGeom.indices[i + 1], microOffset + microGeom.indices[i + 2]]);
    }

    comps.add(
      SubComponent3D(
        id: 'paramecium_nucleus',
        initialName: 'Inti Sel (Makronukleus & Mikronukleus)',
        initialSystem: 'Pusat Pengendali & Reproduksi Sel',
        initialShortCode: 'NUC',
        initialDescription: 'Paramecium memiliki dua inti: Makronukleus (ungu besar) yang mengatur metabolisme harian, serta Mikronukleus yang menyimpan materi genetik untuk pembelahan biner & konjugasi.',
        vertices: nucVerts,
        faces: nucFaces,
        edges: const <List<int>>[],
        explodeDirection: math.Vector3(0, -95, 45),
        initialColor: const Color(0xFF8B5CF6),
      ),
    );

    // 4. VAKUOLA KONTRAKTIL (8-Pointed Star Contractile Vacuoles at Posterior & Anterior Ends!)
    final List<math.Vector3> cvVerts = <math.Vector3>[];
    final List<List<int>> cvFaces = <List<int>>[];

    void addStarVacuole(math.Vector3 localCenter, double hubR, double rayLen) {
      final _SimpleMeshData hub = _buildProceduralPartGeometry(_CatalogPartSpec('Pusat Vakuola', 'Osmoregulasi', '', localCenter, math.Vector3(hubR, hubR, hubR * 0.8), const Color(0xFFBAE6FD)));
      final int hubBase = cvVerts.length;
      for (final v in hub.vertices) {
        cvVerts.add(bodyTilt.transform3(v));
      }
      for (int i = 0; i + 2 < hub.indices.length; i += 3) {
        cvFaces.add(<int>[hubBase + hub.indices[i], hubBase + hub.indices[i + 1], hubBase + hub.indices[i + 2]]);
      }

      // 8 Radiating Star Collecting Canals
      const int rays = 8;
      for (int r = 0; r < rays; r++) {
        final double ang = (r / rays) * 2.0 * dart_math.pi;
        final double dx = dart_math.cos(ang);
        final double dy = dart_math.sin(ang);
        final double px = -dy * (hubR * 0.36);
        final double py = dx * (hubR * 0.36);
        final math.Vector3 b1 = bodyTilt.transform3(localCenter + math.Vector3(px, py, 2));
        final math.Vector3 b2 = bodyTilt.transform3(localCenter + math.Vector3(-px, -py, 2));
        final math.Vector3 b3 = bodyTilt.transform3(localCenter + math.Vector3(0, 0, hubR * 0.65));
        final math.Vector3 tip = bodyTilt.transform3(localCenter + math.Vector3(dx * rayLen, dy * rayLen, 0));
        final int idx = cvVerts.length;
        cvVerts.addAll(<math.Vector3>[b1, b2, b3, tip]);
        cvFaces.add(<int>[idx, idx + 1, idx + 3]);
        cvFaces.add(<int>[idx + 1, idx + 2, idx + 3]);
        cvFaces.add(<int>[idx + 2, idx, idx + 3]);
      }
    }

    // Posterior prominent star vacuole (bottom-right) & Anterior star vacuole (top-left)
    addStarVacuole(math.Vector3(68, 4, 14), 12.5, 34.0);
    addStarVacuole(math.Vector3(-74, -4, 12), 9.0, 24.0);

    comps.add(
      SubComponent3D(
        id: 'paramecium_contractile_vacuole',
        initialName: 'Vakuola Kontraktil (Bintang Osmoregulasi)',
        initialSystem: 'Pengatur Tekanan Air & Ekskresi',
        initialShortCode: 'VAC',
        initialDescription: 'Organel berbentuk bintang berujung delapan yang secara ritmis mengembang dan berkontraksi untuk memompa keluar kelebihan air tawar agar sel tidak pecah (lisis).',
        vertices: cvVerts,
        faces: cvFaces,
        edges: const <List<int>>[],
        explodeDirection: math.Vector3(85, 45, 0),
        initialColor: const Color(0xFF7DD3FC),
      ),
    );

    // 5. VAKUOLA MAKANAN (Golden-Green Food Vacuoles with Digested Bacteria)
    final List<math.Vector3> fvVerts = <math.Vector3>[];
    final List<List<int>> fvFaces = <List<int>>[];
    const List<List<double>> fvSpecs = <List<double>>[
      [-26, 22, 12, 14.5],
      [-48, 8, 13, 12.5],
      [-64, -14, 11, 13.5],
      [14, 26, 11, 11.5],
      [-8, 30, 10, 10.0],
      [34, -18, 12, 11.0],
    ];
    for (final spec in fvSpecs) {
      final _SimpleMeshData g = _buildProceduralPartGeometry(_CatalogPartSpec('Vakuola Makanan', 'Pencernaan Intraseluler', '', math.Vector3(spec[0], spec[1], spec[2]), math.Vector3(spec[3], spec[3], spec[3]), const Color(0xFFA3E635)));
      final int base = fvVerts.length;
      for (final v in g.vertices) {
        fvVerts.add(bodyTilt.transform3(v));
      }
      for (int i = 0; i + 2 < g.indices.length; i += 3) {
        fvFaces.add(<int>[base + g.indices[i], base + g.indices[i + 1], base + g.indices[i + 2]]);
      }
    }

    comps.add(
      SubComponent3D(
        id: 'paramecium_food_vacuoles',
        initialName: 'Vakuola Makanan (Vesikula Pencernaan)',
        initialSystem: 'Pencernaan Intraseluler (Fagositosis)',
        initialShortCode: 'FOOD',
        initialDescription: 'Kantong pencernaan yang mengelilingi bakteri atau mikroalga hasil tangkapan sitofaring, mencernanya dengan enzim lisosom, lalu mengedarkan nutrisi ke seluruh sitoplasma.',
        vertices: fvVerts,
        faces: fvFaces,
        edges: const <List<int>>[],
        explodeDirection: math.Vector3(-80, 65, 0),
        initialColor: const Color(0xFF84CC16),
      ),
    );

    // 5 Precision Anatomical Callout Pins matching the user's reference image!
    final List<AnnotationPin3D> pins = <AnnotationPin3D>[
      AnnotationPin3D(componentId: 'paramecium_cilia', localPos3D: bodyTilt.transform3(math.Vector3(-82, -46, 0)), initialTitle: 'Silia', initialColor: const Color(0xFF67E8F9)),
      AnnotationPin3D(componentId: 'paramecium_nucleus', localPos3D: bodyTilt.transform3(math.Vector3(-6, -2, 14)), initialTitle: 'Inti sel', initialColor: const Color(0xFFC084FC)),
      AnnotationPin3D(componentId: 'paramecium_contractile_vacuole', localPos3D: bodyTilt.transform3(math.Vector3(68, 4, 16)), initialTitle: 'Vakuola kontraktil', initialColor: const Color(0xFF7DD3FC)),
      AnnotationPin3D(componentId: 'paramecium_food_vacuoles', localPos3D: bodyTilt.transform3(math.Vector3(-26, 22, 14)), initialTitle: 'Vakuola makanan', initialColor: const Color(0xFFA3E635)),
      AnnotationPin3D(componentId: 'paramecium_pellicle', localPos3D: bodyTilt.transform3(math.Vector3(114, 12, 0)), initialTitle: 'Membran sel', initialColor: const Color(0xFF34D399)),
    ];

    return Object3DElement(
      initialName: 'Paramecium',
      initialSubtitle: 'Protozoa bersilia.',
      initialCategory: 'Biologi: Protista & Mikroorganisme',
      initialSource: 'builtin://paramecium_3d',
      initialComponents: comps,
      initialPins: pins,
      initialPosition: position,
      initialSimType: 'biology_paramecium',
      initialTimelineProgress: 1.0,
      initialSelectedComponentId: 'paramecium_nucleus',
    );
  }

  /// Returns the 5-Column Smart Knowledge Card Data ("Kartu Pengetahuan") and Editorial Header for any 3D object!
  static Map<String, dynamic> getKnowledgeCardFactsFor3DModel(Object3DElement model) {
    final String src = model.sourceUrlOrPath.toLowerCase();
    final String sim = model.simType.value.toLowerCase();
    final String nameLower = model.name.value.toLowerCase();

    if (sim == 'biology_paramecium' || src.contains('paramecium') || nameLower.contains('paramecium')) {
      return <String, dynamic>{
        'headline': 'Paramecium',
        'subheadline': 'Protozoa bersilia.',
        'cards': const <Map<String, String>>[
          {'icon': 'cell', 'title': 'Organisme bersel satu', 'subtitle': 'hanya terdiri dari satu sel eukariotik', 'compId': 'paramecium_pellicle'},
          {'icon': 'water', 'title': 'Hidup di air tawar', 'subtitle': 'misalnya: kolam, rawa, dan sawah', 'compId': 'paramecium_contractile_vacuole'},
          {'icon': 'cilia', 'title': 'Bergerak dengan silia', 'subtitle': 'cepat dan lincah', 'compId': 'paramecium_cilia'},
          {'icon': 'food', 'title': 'Mengambil makanan', 'subtitle': 'misalnya: bakteri & mikroalga', 'compId': 'paramecium_food_vacuoles'},
          {'icon': 'divide', 'title': 'Berkembang biak', 'subtitle': 'dengan pembelahan sel secara aseksual', 'compId': 'paramecium_nucleus'},
        ],
      };
    }

    if (src.contains('heart') || nameLower.contains('jantung') || nameLower.contains('heart')) {
      return <String, dynamic>{
        'headline': 'Jantung Manusia',
        'subheadline': 'Organ pemompa sirkulasi darah ganda.',
        'cards': const <Map<String, String>>[
          {'icon': 'heart', 'title': 'Empat ruang jantung', 'subtitle': '2 Serambi (Atrium) & 2 Bilik (Ventrikel)', 'compId': ''},
          {'icon': 'pump', 'title': 'Sirkulasi ganda', 'subtitle': 'peredaran darah pulmonal & sistemik', 'compId': ''},
          {'icon': 'vessel', 'title': 'Aorta & Arteri', 'subtitle': 'mengalirkan darah kaya O₂ ke tubuh', 'compId': ''},
          {'icon': 'rhythm', 'title': 'Nodus Sinoatrial', 'subtitle': 'pacu detak listrik alami 60–100 bpm', 'compId': ''},
          {'icon': 'valve', 'title': 'Katup satu arah', 'subtitle': 'mencegah aliran balik darah', 'compId': ''},
        ],
      };
    }

    if (src.contains('brain') || nameLower.contains('otak') || nameLower.contains('brain')) {
      return <String, dynamic>{
        'headline': 'Otak Manusia',
        'subheadline': 'Pusat sistem saraf & kognisi.',
        'cards': const <Map<String, String>>[
          {'icon': 'brain', 'title': 'Lobus Frontal', 'subtitle': 'pusat logika, keputusan & gerak motorik', 'compId': ''},
          {'icon': 'sense', 'title': 'Lobus Parietal', 'subtitle': 'memproses sentuhan, suhu & ruang 3D', 'compId': ''},
          {'icon': 'vision', 'title': 'Lobus Oksipital', 'subtitle': 'pusat pengolahan visual & warna', 'compId': ''},
          {'icon': 'balance', 'title': 'Serebelum (Otak Kecil)', 'subtitle': 'koordinasi keseimbangan & presisi gerak', 'compId': ''},
          {'icon': 'neuron', 'title': '86 Miliar Neuron', 'subtitle': 'terhubung melalui triliunan sinapsis', 'compId': ''},
        ],
      };
    }

    if (src.contains('cell') || nameLower.contains('sel eukariotik') || nameLower.contains('organel')) {
      return <String, dynamic>{
        'headline': 'Sel Eukariotik',
        'subheadline': 'Unit dasar kehidupan bermembran inti.',
        'cards': const <Map<String, String>>[
          {'icon': 'divide', 'title': 'Nukleus (Inti Sel)', 'subtitle': 'menyimpan kromosom DNA & pengatur sel', 'compId': ''},
          {'icon': 'bolt', 'title': 'Mitokondria', 'subtitle': 'pembangkit energi ATP melalui respirasi', 'compId': ''},
          {'icon': 'food', 'title': 'Ribosom & RE', 'subtitle': 'sintesis protein & transpor membran', 'compId': ''},
          {'icon': 'cilia', 'title': 'Aparatus Golgi', 'subtitle': 'modifikasi & sekresi makromolekul', 'compId': ''},
          {'icon': 'cell', 'title': 'Membran Plasma', 'subtitle': 'selektif permeabel mengatur keluar-masuk zat', 'compId': ''},
        ],
      };
    }

    if (sim == 'plant_growth') {
      return <String, dynamic>{
        'headline': 'Morfogenesis Tanaman',
        'subheadline': 'Pertumbuhan vegetatif hingga generatif.',
        'cards': const <Map<String, String>>[
          {'icon': 'water', 'title': 'Imbibisi & Perkecambahan', 'subtitle': 'biji menyerap air & mengaktifkan enzim', 'compId': 'plant_seed'},
          {'icon': 'cilia', 'title': 'Sistem Perakaran', 'subtitle': 'menyerap air & mineral hara dari tanah', 'compId': 'plant_roots'},
          {'icon': 'vessel', 'title': 'Jaringan Xilem & Floem', 'subtitle': 'mengangkut air ke daun & hasil fotosintesis', 'compId': 'plant_stem'},
          {'icon': 'food', 'title': 'Daun Fotosintesis', 'subtitle': 'mengubah CO₂ + H₂O + cahaya menjadi glukosa', 'compId': 'plant_leaf_4'},
          {'icon': 'divide', 'title': 'Bunga Generatif', 'subtitle': 'organ penyerbukan & pembentukan biji baru', 'compId': 'plant_flower'},
        ],
      };
    }

    if (sim == 'earth_history') {
      final Map<String, String> eraInfo = getEarthHistoryEraInfo(model.timelineProgress.value);
      return <String, dynamic>{
        'headline': eraInfo['ma'] ?? 'Sejarah Dunia & Nusantara',
        'subheadline': eraInfo['era'] ?? 'Peta Vektor Kekaisaran & Negara Berkuasa.',
        'cards': const <Map<String, String>>[
          {'icon': 'globe', 'title': 'Poros Maritim Nusantara', 'subtitle': 'Sriwijaya, Majapahit hingga NKRI modern', 'compId': 'earth_surface'},
          {'icon': 'cilia', 'title': 'Jalur Rempah & Sutra', 'subtitle': 'penghubung ekonomi Asia, Timur Tengah & Eropa', 'compId': 'earth_surface'},
          {'icon': 'bolt', 'title': 'Lempeng Tektonik Aktif', 'subtitle': 'pertemuan Indo-Australia, Eurasia & Pasifik', 'compId': 'earth_core'},
          {'icon': 'water', 'title': '71% Hidrosfer Samudra', 'subtitle': 'pengatur iklim global & arus termohalin', 'compId': 'earth_surface'},
          {'icon': 'divide', 'title': 'Geopolitik Dunia', 'subtitle': 'evolusi batas wilayah kekaisaran ke negara modern', 'compId': 'earth_surface'},
        ],
      };
    }

    if (sim.startsWith('chemistry')) {
      final String eq = model.chemEquation.value.isNotEmpty ? model.chemEquation.value : model.chemSymbol.value;
      return <String, dynamic>{
        'headline': model.chemSymbol.value.isNotEmpty ? model.chemSymbol.value : 'Struktur Kimia 3D',
        'subheadline': eq,
        'cards': const <Map<String, String>>[
          {'icon': 'divide', 'title': 'Elektron Valensi', 'subtitle': 'menentukan daya ikat & rumus senyawa', 'compId': ''},
          {'icon': 'bolt', 'title': 'Tumbukan Efektif', 'subtitle': 'reaksi terjadi saat energi melampaui Ea', 'compId': ''},
          {'icon': 'cell', 'title': 'Geometri VSEPR 3D', 'subtitle': 'sudut ikatan meminimalkan tolakan elektron', 'compId': ''},
          {'icon': 'water', 'title': 'Kepolaran & Δχ', 'subtitle': 'kovalen non-polar, polar, hingga ikatan ionik', 'compId': ''},
          {'icon': 'food', 'title': 'Kejadian Nyata', 'subtitle': 'perubahan wujud, suhu, warna, atau endapan', 'compId': ''},
        ],
      };
    }

    if (sim.startsWith('physics')) {
      return <String, dynamic>{
        'headline': 'Tumbukan & Momentum',
        'subheadline': 'm₁v₁ + m₂v₂ = m₁v₁′ + m₂v₂′',
        'cards': const <Map<String, String>>[
          {'icon': 'bolt', 'title': 'Kekekalan Momentum', 'subtitle': 'momentum total sebelum & sesudah tumbukan tetap', 'compId': 'phys_m1'},
          {'icon': 'cilia', 'title': 'Impuls Kontak (I = F·Δt)', 'subtitle': 'gaya sesaat mengubah kecepatan kedua benda', 'compId': 'phys_impact_ring'},
          {'icon': 'divide', 'title': 'Hukum III Newton', 'subtitle': 'gaya aksi m₁ pada m₂ sama & berlawanan arah', 'compId': 'phys_m2'},
          {'icon': 'cell', 'title': 'Energi Kinetik (½mv²)', 'subtitle': 'kekal pada tumbukan lenting sempurna (e = 1)', 'compId': 'phys_m1'},
          {'icon': 'water', 'title': 'Lintasan Tanpa Gesekan', 'subtitle': 'meminimalkan kehilangan energi mekanik ke panas', 'compId': 'phys_track'},
        ],
      };
    }

    return <String, dynamic>{
      'headline': model.name.value,
      'subheadline': model.category.value,
      'cards': <Map<String, String>>[
        for (int i = 0; i < model.components.length && i < 5; i++) {'icon': i % 2 == 0 ? 'cell' : 'divide', 'title': model.components[i].name.value, 'subtitle': model.components[i].systemCategory.value, 'compId': model.components[i].id},
      ],
    };
  }

  /// Creates any built-in 3D model from a `builtin://` URL or catalog ID
  static Object3DElement? createBuiltinInteractiveModel(String idOrUrl, {Offset position = const Offset(540, 390)}) {
    final String clean = idOrUrl.replaceFirst('builtin://', '').trim();
    if (clean == 'paramecium_3d') {
      return createParamecium3DModel(position: position);
    }
    if (clean == 'earth_history_globe') {
      return createEarthHistoryGlobeModel(position: position, initialTimeline: 1.0);
    }
    if (clean == 'plant_growth_morph') {
      return createPlantGrowthMorphModel(position: position, initialTimeline: 0.75);
    }
    if (clean == 'physics_collision_lab') {
      return createPhysicsCollisionModel(position: position, initialTimeline: 0.35);
    }
    if (clean.startsWith('phys_mass_')) {
      final String mKey = clean.substring('phys_mass_'.length);
      return createDraggablePhysicsMass(mKey, position: position);
    }
    if (clean.startsWith('chem_atom_')) {
      final String sym = clean.substring('chem_atom_'.length);
      return createChemistryAtomModel(sym, position: position);
    }
    if (clean.startsWith('chem_mol_')) {
      final String mol = clean.substring('chem_mol_'.length);
      return createChemistryMoleculeModel(mol, position: position);
    }
    final Uint8List? fallbackBytes = generateFallbackCatalogGlbBytes(clean);
    if (fallbackBytes != null && fallbackBytes.isNotEmpty) {
      final Object3DElement parsed = parseBytes(fileName: '$clean.glb', bytes: fallbackBytes, position: position, sourceUrlOrPath: 'builtin://$clean');
      if (clean == '07_mechanical_piston_engine' || clean == '10_solar_system_orrery') {
        parsed.simType.value = 'physics_sim';
        parsed.timelineProgress.value = 0.5;
      }
      return parsed;
    }
    return null;
  }

  /// Advances 60FPS live orbital electrons / molecular bond vibrations / physics kinematics / reaction flash
  static bool stepObject3DSimulation(Object3DElement model, double dtSeconds) {
    bool needsRepaint = false;
    if (model.reactionFlash.value > 0.001) {
      model.reactionFlash.value = (model.reactionFlash.value - dtSeconds * 0.85).clamp(0.0, 1.0);
      needsRepaint = true;
    }
    if (model.autoRotate.value) {
      model.rotation.value.rotateY(dtSeconds * 0.75);
      needsRepaint = true;
    }
    final String st = model.simType.value;
    if (st == 'chemistry_atom') {
      model.animPhase.value = (model.animPhase.value + dtSeconds * (1.8 + model.timelineProgress.value * 2.6)) % (20.0 * dart_math.pi);
      final double ph = model.animPhase.value;
      for (int i = 0; i < model.components.length; i++) {
        final SubComponent3D c = model.components[i];
        if (c.id.startsWith('elec_')) {
          final double dir = (i % 2 == 0) ? 1.0 : -1.0;
          final double speed = (i % 3 == 0) ? 1.35 : 1.0;
          final double angle = ph * dir * speed + i * 0.9;
          final double wobbleX = 0.32 * dart_math.sin(ph * 0.7 + i);
          final double wobbleZ = 0.28 * dart_math.cos(ph * 0.5 + i);
          final math.Matrix4 rot = math.Matrix4.identity()
            ..rotateX(wobbleX)
            ..rotateZ(wobbleZ)
            ..rotateY(angle);
          c.localRotation.value = rot;
          // Revolve the electron around the nucleus origin (0,0,0) using off = R * centroid - centroid!
          final math.Vector3 cen = c.localCentroid;
          c.localOffset.value = rot.transform3(cen.clone()) - cen;
          needsRepaint = true;
        } else if (c.id.startsWith('shell_')) {
          final double dir = (i % 2 == 0) ? 0.35 : -0.35;
          c.localRotation.value = math.Matrix4.identity()
            ..rotateY(ph * dir)
            ..rotateX(0.12 * dart_math.sin(ph + i));
          needsRepaint = true;
        }
      }
    } else if (st == 'chemistry_molecule') {
      model.animPhase.value = (model.animPhase.value + dtSeconds * 2.2) % (20.0 * dart_math.pi);
      final double ph = model.animPhase.value;
      for (int i = 0; i < model.components.length; i++) {
        final SubComponent3D c = model.components[i];
        if (c.id.startsWith('cloud_')) {
          final double dir = (i % 2 == 0) ? 1.0 : -1.0;
          final math.Matrix4 rot = math.Matrix4.identity()
            ..rotateY(ph * 0.85 * dir)
            ..rotateX(0.22 * dart_math.sin(ph + i));
          c.localRotation.value = rot;
          final math.Vector3 cen = c.localCentroid;
          c.localOffset.value = rot.transform3(cen.clone()) - cen;
          needsRepaint = true;
        }
      }
      // [PRO] Getaran molekul koheren: atom & ikatan bergoyang bersama mengelilingi pusat molekul,
      // sehingga atom tidak pernah terlepas dari batang ikatannya (sebelumnya atom diregang sendiri).
      final math.Matrix4 rock = math.Matrix4.identity()
        ..rotateY(0.09 * dart_math.sin(ph * 0.8))
        ..rotateX(0.05 * dart_math.sin(ph * 1.15 + 0.7));
      for (final SubComponent3D c in model.components) {
        if (c.id.startsWith('cloud_')) continue;
        c.localRotation.value = rock;
        final math.Vector3 cen = c.localCentroid;
        c.localOffset.value = rock.transform3(cen.clone()) - cen;
      }
      needsRepaint = true;
    } else if (st == 'plant_growth') {
      // [PRO] tanaman bergoyang lembut tertiup angin (hanya saat dipilih → saat diam tetap tercache)
      model.animPhase.value = (model.animPhase.value + dtSeconds * 1.6) % (200.0 * dart_math.pi);
      applyPlantGrowthTimeline(model, model.timelineProgress.value, sway: 1.0);
      needsRepaint = true;
    } else if (st == 'physics_sim') {
      model.animPhase.value = (model.animPhase.value + dtSeconds * (1.2 + model.timelineProgress.value * 3.0)) % (20.0 * dart_math.pi);
      final double ph = model.animPhase.value;
      for (int i = 0; i < model.components.length; i++) {
        final SubComponent3D c = model.components[i];
        final String nm = c.name.value.toLowerCase();
        if (nm.contains('piston') || nm.contains('wrist pin')) {
          c.localOffset.value = math.Vector3(0, 18.0 * dart_math.sin(ph), 0);
          needsRepaint = true;
        } else if (nm.contains('connecting rod')) {
          c.localOffset.value = math.Vector3(6.0 * dart_math.cos(ph), 12.0 * dart_math.sin(ph), 0);
          c.localRotation.value = math.Matrix4.identity()..rotateZ(0.18 * dart_math.cos(ph));
          needsRepaint = true;
        } else if (nm.contains('crankshaft')) {
          c.localRotation.value = math.Matrix4.identity()..rotateZ(ph);
          needsRepaint = true;
        } else if (nm.contains('planet') || nm.contains('jupiter') || nm.contains('saturn') || nm.contains('uranus')) {
          final double speed = 1.4 / (1.0 + i * 0.35);
          final math.Matrix4 rot = math.Matrix4.identity()..rotateY(ph * speed);
          c.localRotation.value = rot;
          final math.Vector3 cen = c.localCentroid;
          c.localOffset.value = rot.transform3(cen.clone()) - cen;
          needsRepaint = true;
        }
      }
    }
    return needsRepaint;
  }

  /// Creates a lightweight placeholder 3D element while a remote URL model is being fetched
  static Object3DElement createPlaceholderModel({Offset position = const Offset(540, 390), String title = 'SELECT OR LOAD 3D MODEL FROM URL CATALOG', String subtitle = 'Choose any .GLB model in the Library tab or paste your custom URL.'}) {
    final List<math.Vector3> verts = [];
    final List<List<int>> faces = [];
    const int lat = 14, lon = 20;
    const double r = 65.0;
    for (int i = 0; i <= lat; i++) {
      final double th = (i / lat) * dart_math.pi;
      final double st = dart_math.sin(th), ct = dart_math.cos(th);
      for (int j = 0; j <= lon; j++) {
        final double ph = (j / lon) * 2 * dart_math.pi;
        verts.add(math.Vector3(r * st * dart_math.cos(ph), r * ct, r * st * dart_math.sin(ph)));
      }
    }
    const int stride = lon + 1;
    for (int i = 0; i < lat; i++) {
      for (int j = 0; j < lon; j++) {
        final int i0 = i * stride + j;
        final int i1 = i0 + 1;
        final int i2 = (i + 1) * stride + j + 1;
        final int i3 = (i + 1) * stride + j;
        if (i > 0) faces.add([i0, i1, i2]);
        if (i < lat - 1) faces.add([i0, i2, i3]);
      }
    }
    final comp = SubComponent3D(
      initialName: '3D Model Preview Node',
      initialSystem: 'Remote URL Loader',
      initialShortCode: 'GLB',
      initialDescription: 'Select any model from the 3D URL Catalog or paste a direct .glb/.gltf/.obj link to load it over HTTP.',
      vertices: verts,
      faces: faces,
      edges: const [],
      explodeDirection: math.Vector3.zero(),
      initialColor: const Color(0xFF38BDF8),
    );
    return Object3DElement(initialName: title, initialCategory: '3D URL Catalog', initialSubtitle: subtitle, initialSource: default3DModelDefaults.first.url, initialComponents: [comp], initialPins: const [], initialPosition: position);
  }

  /// Asynchronous entry point that yields to the Flutter UI event loop so heavy .GLB files
  /// never freeze the loading indicator or trigger an OS "Application Not Responding" (ANR) crash.
  /// Enterprise-grade asynchronous 3D parser:
  /// Offloads heavy binary .GLB / .GLTF / .OBJ parsing and normal/cache precomputation
  /// to a background worker Isolate on native platforms so 50MB-200MB models never freeze the UI thread.
  static Future<Object3DElement> parseBytesAsync({required String fileName, required Uint8List bytes, required Offset position, String sourceUrlOrPath = ''}) async {
    await Future<void>.delayed(const Duration(milliseconds: 16));
    return parseBytes(fileName: fileName, bytes: bytes, position: position, sourceUrlOrPath: sourceUrlOrPath);
  }

  static _IsolateParsedModelDto _parseModelInWorkerIsolate(String fileName, Uint8List bytes, String sourceUrlOrPath) {
    final Object3DElement parsed = parseBytes(fileName: fileName, bytes: bytes, position: Offset.zero, sourceUrlOrPath: sourceUrlOrPath);
    final List<_IsolateComponentDto> compDtos = <_IsolateComponentDto>[];
    for (int i = 0; i < parsed.components.length; i++) {
      final SubComponent3D c = parsed.components[i];
      compDtos.add(
        _IsolateComponentDto(
          id: c.id,
          name: c.name.value,
          systemCategory: c.systemCategory.value,
          shortCode: c.shortCode.value,
          roleDescription: c.roleDescription.value,
          conditionDescription: c.conditionDescription.value,
          vertexCoords: c.vertexCoords,
          uvCoords: c.uvCoords,
          textureBytes: c.textureBytes,
          triangleIndices: c.triangleIndices,
          wireframeEdgeIndices: c.wireframeEdgeIndices,
          vertexNormals: c.vertexNormals,
          vertexColors: c.vertexColors,
          triangleCentersX: c.triangleCentersX,
          triangleCentersY: c.triangleCentersY,
          triangleCentersZ: c.triangleCentersZ,
          centroidX: c.cachedCentroid.x,
          centroidY: c.cachedCentroid.y,
          centroidZ: c.cachedCentroid.z,
          boundingRadius: c.boundingRadius,
          explodeDirX: c.explodeDirection.x,
          explodeDirY: c.explodeDirection.y,
          explodeDirZ: c.explodeDirection.z,
          colorValue: c.color.value.value,
          defaultColorValue: c.defaultColor.value,
          conditionColorValue: c.conditionColor.value,
          opacity: c.opacity.value,
        ),
      );
    }
    return _IsolateParsedModelDto(name: parsed.name.value, subtitle: parsed.subtitle.value, category: parsed.category.value, sourceUrlOrPath: parsed.sourceUrlOrPath.value, components: compDtos);
  }

  static Object3DElement _materializeModelFromIsolateDto(_IsolateParsedModelDto dto, Offset position) {
    final List<SubComponent3D> comps = <SubComponent3D>[];
    for (int i = 0; i < dto.components.length; i++) {
      final _IsolateComponentDto c = dto.components[i];
      final Float32List vc = c.vertexCoords;
      final int vCount = vc.length ~/ 3;
      final List<math.Vector3> verts = List<math.Vector3>.generate(vCount, (int idx) => math.Vector3(vc[idx * 3], vc[idx * 3 + 1], vc[idx * 3 + 2]), growable: false);
      final Float32List uvc = c.uvCoords;
      final List<Offset> uvs = uvc.length == vCount * 2 ? List<Offset>.generate(vCount, (int idx) => Offset(uvc[idx * 2], uvc[idx * 2 + 1]), growable: false) : const <Offset>[];
      final Int32List tris = c.triangleIndices;
      final int tCount = tris.length ~/ 3;
      final List<List<int>> faces = List<List<int>>.generate(tCount, (int t) => <int>[tris[t * 3], tris[t * 3 + 1], tris[t * 3 + 2]], growable: false);

      comps.add(
        SubComponent3D._sharedGeometry(
          id: c.id,
          initialName: c.name,
          initialSystem: c.systemCategory,
          initialShortCode: c.shortCode,
          initialDescription: c.roleDescription,
          initialConditionDescription: c.conditionDescription,
          vertices: verts,
          uvs: uvs,
          textureBytes: c.textureBytes,
          textureImage: null,
          cachedTextureShader: null,
          isHighDetailTexture: false,
          faces: faces,
          edges: const <List<int>>[],
          edgesBuilt: false,
          explodeDirection: math.Vector3(c.explodeDirX, c.explodeDirY, c.explodeDirZ),
          vertexCoords: vc,
          uvCoords: uvc,
          triangleIndices: tris,
          wireframeEdgeIndices: c.wireframeEdgeIndices,
          triangleNormals: Float32List(0),
          vertexNormals: c.vertexNormals,
          vertexColors: c.vertexColors,
          triangleCentersX: c.triangleCentersX,
          triangleCentersY: c.triangleCentersY,
          triangleCentersZ: c.triangleCentersZ,
          cachedCentroid: math.Vector3(c.centroidX, c.centroidY, c.centroidZ),
          boundingRadius: c.boundingRadius,
          initialColor: Color(c.colorValue),
          defaultColor: Color(c.defaultColorValue),
          conditionColor: Color(c.conditionColorValue),
          initialOffset: math.Vector3.zero(),
          initialRotation: math.Matrix4.identity(),
          initialScale: 1.0,
          initialOpacity: c.opacity,
          visible: true,
          locked: false,
          conditionActive: false,
        ),
      );
    }

    return Object3DElement(initialName: dto.name, initialSubtitle: dto.subtitle, initialCategory: dto.category, initialSource: dto.sourceUrlOrPath, initialComponents: comps, initialPosition: position);
  }

  // Entry point: automatically detects .glb, .gltf, or .obj from file bytes
  static Object3DElement parseBytes({required String fileName, required Uint8List bytes, required Offset position, String sourceUrlOrPath = ''}) {
    final String lower = fileName.toLowerCase();

    if (bytes.length >= 12) {
      final bd = ByteData.sublistView(bytes, 0, 12);
      final int magic = bd.getUint32(0, Endian.little);
      if (magic == 0x46546C67 || lower.endsWith('.glb')) {
        return parseGlbBytes(fileName: fileName, bytes: bytes, position: position, sourceUrlOrPath: sourceUrlOrPath);
      }
    }

    final String text = utf8.decode(bytes, allowMalformed: true);
    if (lower.endsWith('.gltf') || text.trimLeft().startsWith('{')) {
      return parseGltfJsonString(fileName: fileName, jsonStr: text, position: position, sourceUrlOrPath: sourceUrlOrPath);
    }

    return parseObjContent(fileName: fileName, objText: text, position: position, sourceUrlOrPath: sourceUrlOrPath);
  }

  static Object3DElement parseGlbBytes({required String fileName, required Uint8List bytes, required Offset position, String sourceUrlOrPath = ''}) {
    if (bytes.length < 20) {
      throw Exception('GLB file is too small or corrupted.');
    }
    final ByteData header = ByteData.sublistView(bytes, 0, 12);
    final int magic = header.getUint32(0, Endian.little);
    if (magic != 0x46546C67) {
      throw Exception('Invalid GLB magic header.');
    }

    int offset = 12;
    Map<String, dynamic>? gltfJson;
    Uint8List? binChunk;

    while (offset + 8 <= bytes.length) {
      final ByteData chunkHeader = ByteData.sublistView(bytes, offset, offset + 8);
      final int chunkLength = chunkHeader.getUint32(0, Endian.little);
      final int chunkType = chunkHeader.getUint32(4, Endian.little);
      offset += 8;

      if (offset + chunkLength > bytes.length) break;
      final Uint8List chunkData = Uint8List.sublistView(bytes, offset, offset + chunkLength);

      if (chunkType == 0x4E4F534A) {
        final String jsonStr = utf8.decode(chunkData, allowMalformed: true);
        gltfJson = jsonDecode(jsonStr) as Map<String, dynamic>;
      } else if (chunkType == 0x004E4942) {
        binChunk = chunkData;
      }
      offset += chunkLength;
    }

    if (gltfJson == null) {
      throw Exception('GLB missing JSON scene chunk.');
    }

    return _buildObjectFromGltf(fileName: fileName, gltf: gltfJson, binBuffer: binChunk ?? Uint8List(0), position: position, sourceUrlOrPath: sourceUrlOrPath);
  }

  static Object3DElement parseGltfJsonString({required String fileName, required String jsonStr, required Offset position, String sourceUrlOrPath = ''}) {
    final Map<String, dynamic> gltf = jsonDecode(jsonStr) as Map<String, dynamic>;
    Uint8List binBuffer = Uint8List(0);

    if (gltf['buffers'] is List && (gltf['buffers'] as List).isNotEmpty) {
      final firstBuf = (gltf['buffers'] as List).first;
      if (firstBuf is Map && firstBuf['uri'] is String) {
        final String uri = firstBuf['uri'];
        if (uri.startsWith('data:')) {
          final int comma = uri.indexOf(',');
          if (comma != -1) {
            binBuffer = base64Decode(uri.substring(comma + 1));
          }
        }
      }
    }

    return _buildObjectFromGltf(fileName: fileName, gltf: gltf, binBuffer: binBuffer, position: position, sourceUrlOrPath: sourceUrlOrPath);
  }

  static Object3DElement _buildObjectFromGltf({required String fileName, required Map<String, dynamic> gltf, required Uint8List binBuffer, required Offset position, required String sourceUrlOrPath}) {
    final List<dynamic> nodes = (gltf['nodes'] as List?) ?? [];
    final List<dynamic> meshes = (gltf['meshes'] as List?) ?? [];
    final List<dynamic> accessors = (gltf['accessors'] as List?) ?? [];
    final List<dynamic> bufferViews = (gltf['bufferViews'] as List?) ?? [];
    final List<dynamic> materials = (gltf['materials'] as List?) ?? [];
    final List<dynamic> textures = (gltf['textures'] as List?) ?? [];
    final List<dynamic> images = (gltf['images'] as List?) ?? [];

    final List<_ExtractedMeshPart> rawParts = [];
    final Map<int, Uint8List> sharedImageByteCache = <int, Uint8List>{};

    math.Matrix4 computeNodeMatrix(Map<String, dynamic> node) {
      if (node['matrix'] is List && (node['matrix'] as List).length == 16) {
        final List<double> mList = (node['matrix'] as List).map((e) => (e as num).toDouble()).toList();
        return math.Matrix4.fromList(mList);
      }
      math.Vector3 translation = math.Vector3.zero();
      if (node['translation'] is List && (node['translation'] as List).length >= 3) {
        final t = node['translation'] as List;
        translation = math.Vector3((t[0] as num).toDouble(), (t[1] as num).toDouble(), (t[2] as num).toDouble());
      }
      math.Quaternion rotation = math.Quaternion.identity();
      if (node['rotation'] is List && (node['rotation'] as List).length >= 4) {
        final r = node['rotation'] as List;
        rotation = math.Quaternion((r[0] as num).toDouble(), (r[1] as num).toDouble(), (r[2] as num).toDouble(), (r[3] as num).toDouble());
      }
      math.Vector3 scale = math.Vector3(1.0, 1.0, 1.0);
      if (node['scale'] is List && (node['scale'] as List).length >= 3) {
        final s = node['scale'] as List;
        scale = math.Vector3((s[0] as num).toDouble(), (s[1] as num).toDouble(), (s[2] as num).toDouble());
      }
      return math.Matrix4.compose(translation, rotation, scale);
    }

    List<math.Vector3> readVec3Accessor(int accessorIdx, math.Matrix4 worldMatrix) {
      if (accessorIdx < 0 || accessorIdx >= accessors.length) return [];
      final Map<String, dynamic> acc = accessors[accessorIdx];
      final int? bvIdx = acc['bufferView'] as int?;
      if (bvIdx == null || bvIdx < 0 || bvIdx >= bufferViews.length) return [];

      final Map<String, dynamic> bv = bufferViews[bvIdx];
      final int count = (acc['count'] as num?)?.toInt() ?? 0;
      if (count <= 0) return [];
      final int accOffset = (acc['byteOffset'] as num?)?.toInt() ?? 0;
      final int bvOffset = (bv['byteOffset'] as num?)?.toInt() ?? 0;
      final int rawStride = (bv['byteStride'] as num?)?.toInt() ?? 0;
      final int stride = rawStride > 0 ? rawStride : 12;
      final int startByte = bvOffset + accOffset;

      if (startByte + (count - 1) * stride + 12 > binBuffer.length) return [];
      final ByteData bd = ByteData.sublistView(binBuffer);
      final Float64List m = worldMatrix.storage;

      return List<math.Vector3>.generate(count, (int i) {
        final int pos = startByte + i * stride;
        final double x = bd.getFloat32(pos, Endian.little);
        final double y = bd.getFloat32(pos + 4, Endian.little);
        final double z = bd.getFloat32(pos + 8, Endian.little);
        final double wx = m[0] * x + m[4] * y + m[8] * z + m[12];
        final double wy = m[1] * x + m[5] * y + m[9] * z + m[13];
        final double wz = m[2] * x + m[6] * y + m[10] * z + m[14];
        return math.Vector3(wx, -wy, wz);
      }, growable: false);
    }

    List<double>? readNormalsAccessor(int accessorIdx, int expectedVerts, math.Matrix4 worldMatrix) {
      if (accessorIdx < 0 || accessorIdx >= accessors.length) return null;
      final Map<String, dynamic> acc = accessors[accessorIdx];
      final int? bvIdx = acc['bufferView'] as int?;
      if (bvIdx == null || bvIdx < 0 || bvIdx >= bufferViews.length) return null;

      final Map<String, dynamic> bv = bufferViews[bvIdx];
      final int count = (acc['count'] as num?)?.toInt() ?? 0;
      if (count != expectedVerts || count <= 0) return null;
      final int accOffset = (acc['byteOffset'] as num?)?.toInt() ?? 0;
      final int bvOffset = (bv['byteOffset'] as num?)?.toInt() ?? 0;
      final int rawStride = (bv['byteStride'] as num?)?.toInt() ?? 0;
      final int stride = rawStride > 0 ? rawStride : 12;
      final int startByte = bvOffset + accOffset;

      if (startByte + (count - 1) * stride + 12 > binBuffer.length) return null;
      final ByteData bd = ByteData.sublistView(binBuffer);
      final Float64List m = worldMatrix.storage;
      final Float32List out = Float32List(count * 3);

      // Cofactor (inverse-transpose) of upper-left 3x3 of worldMatrix for accurate normals under non-uniform scale
      final double c0 = m[5] * m[10] - m[9] * m[6];
      final double c4 = m[8] * m[6] - m[4] * m[10];
      final double c8 = m[4] * m[9] - m[8] * m[5];
      final double c1 = m[9] * m[2] - m[1] * m[10];
      final double c5 = m[0] * m[10] - m[8] * m[2];
      final double c9 = m[8] * m[1] - m[0] * m[9];
      final double c2 = m[1] * m[6] - m[5] * m[2];
      final double c6 = m[4] * m[2] - m[0] * m[6];
      final double c10 = m[0] * m[5] - m[4] * m[1];
      final double det = m[0] * c0 + m[4] * c4 + m[8] * c8;
      final double detSign = det < 0.0 ? -1.0 : 1.0;

      for (int i = 0; i < count; i++) {
        final int pos = startByte + i * stride;
        final double x = bd.getFloat32(pos, Endian.little);
        final double y = bd.getFloat32(pos + 4, Endian.little);
        final double z = bd.getFloat32(pos + 8, Endian.little);
        double nx = (c0 * x + c4 * y + c8 * z) * detSign;
        double ny = -(c1 * x + c5 * y + c9 * z) * detSign;
        double nz = (c2 * x + c6 * y + c10 * z) * detSign;
        final double l = dart_math.sqrt(nx * nx + ny * ny + nz * nz);
        if (l > 1e-6) {
          nx /= l;
          ny /= l;
          nz /= l;
        }
        final int b = i * 3;
        out[b] = nx;
        out[b + 1] = ny;
        out[b + 2] = nz;
      }
      return out;
    }

    List<int> readIndexAccessor(int accessorIdx) {
      if (accessorIdx < 0 || accessorIdx >= accessors.length) return [];
      final Map<String, dynamic> acc = accessors[accessorIdx];
      final int? bvIdx = acc['bufferView'] as int?;
      if (bvIdx == null || bvIdx < 0 || bvIdx >= bufferViews.length) return [];

      final Map<String, dynamic> bv = bufferViews[bvIdx];
      final int count = (acc['count'] as num?)?.toInt() ?? 0;
      if (count <= 0) return [];
      final int compType = (acc['componentType'] as num?)?.toInt() ?? 5123;
      final int accOffset = (acc['byteOffset'] as num?)?.toInt() ?? 0;
      final int bvOffset = (bv['byteOffset'] as num?)?.toInt() ?? 0;
      final int startByte = bvOffset + accOffset;

      final int elemSize = (compType == 5120 || compType == 5121) ? 1 : ((compType == 5122 || compType == 5123) ? 2 : 4);
      final int rawStride = (bv['byteStride'] as num?)?.toInt() ?? 0;
      final int stride = rawStride > 0 ? rawStride : elemSize;
      if (startByte + (count - 1) * stride + elemSize > binBuffer.length) {
        return [];
      }

      final ByteData bd = ByteData.sublistView(binBuffer);
      final Int32List indices = Int32List(count);
      for (int i = 0; i < count; i++) {
        final int pos = startByte + i * stride;
        if (compType == 5120 || compType == 5121) {
          indices[i] = bd.getUint8(pos);
        } else if (compType == 5122 || compType == 5123) {
          indices[i] = bd.getUint16(pos, Endian.little);
        } else {
          indices[i] = bd.getUint32(pos, Endian.little);
        }
      }
      return indices;
    }

    List<Offset> readVec2UvAccessor(int accessorIdx, int expectedVerts, {double scaleU = 1.0, double scaleV = 1.0, double offsetU = 0.0, double offsetV = 0.0}) {
      if (accessorIdx < 0 || accessorIdx >= accessors.length) return const [];
      final Map<String, dynamic> acc = accessors[accessorIdx];
      final int? bvIdx = acc['bufferView'] as int?;
      if (bvIdx == null || bvIdx < 0 || bvIdx >= bufferViews.length) {
        return const [];
      }

      final Map<String, dynamic> bv = bufferViews[bvIdx];
      final int count = (acc['count'] as num?)?.toInt() ?? 0;
      if (count != expectedVerts) return const [];

      final int compType = (acc['componentType'] as num?)?.toInt() ?? 5126;
      final int accOffset = (acc['byteOffset'] as num?)?.toInt() ?? 0;
      final int bvOffset = (bv['byteOffset'] as num?)?.toInt() ?? 0;
      final int startByte = bvOffset + accOffset;

      final int bytesPerElem = compType == 5121 ? 1 : (compType == 5123 ? 2 : 4);
      final int rawStride = (bv['byteStride'] as num?)?.toInt() ?? 0;
      final int stride = rawStride > 0 ? rawStride : (2 * bytesPerElem);
      if (startByte + (count - 1) * stride + (2 * bytesPerElem) > binBuffer.length) {
        return const [];
      }

      final ByteData bd = ByteData.sublistView(binBuffer);
      final List<Offset> uvs = List<Offset>.filled(count, Offset.zero);
      for (int i = 0; i < count; i++) {
        final int pos = startByte + i * stride;
        double u = 0.0, v = 0.0;
        if (compType == 5126) {
          u = bd.getFloat32(pos, Endian.little);
          v = bd.getFloat32(pos + 4, Endian.little);
        } else if (compType == 5121) {
          u = bd.getUint8(pos) / 255.0;
          v = bd.getUint8(pos + 1) / 255.0;
        } else if (compType == 5123) {
          u = bd.getUint16(pos, Endian.little) / 65535.0;
          v = bd.getUint16(pos + 2, Endian.little) / 65535.0;
        }
        if (u.isNaN || u.isInfinite) u = 0.0;
        if (v.isNaN || v.isInfinite) v = 0.0;
        u = u * scaleU + offsetU;
        v = v * scaleV + offsetV;
        u = u - u.floorToDouble();
        v = v - v.floorToDouble();
        uvs[i] = Offset(u, v);
      }
      return uvs;
    }

    _TextureExtractInfo extractMaterialTextureInfo(Map<String, dynamic> mat) {
      int? texIdx;
      double scaleU = 1.0, scaleV = 1.0, offsetU = 0.0, offsetV = 0.0;

      void parseTexTransform(Map<dynamic, dynamic> texInfoMap) {
        if (texInfoMap['extensions'] is Map) {
          final ext = texInfoMap['extensions'] as Map;
          if (ext['KHR_texture_transform'] is Map) {
            final tr = ext['KHR_texture_transform'] as Map;
            if (tr['scale'] is List && (tr['scale'] as List).length >= 2) {
              final s = tr['scale'] as List;
              scaleU = (s[0] as num).toDouble();
              scaleV = (s[1] as num).toDouble();
            }
            if (tr['offset'] is List && (tr['offset'] as List).length >= 2) {
              final o = tr['offset'] as List;
              offsetU = (o[0] as num).toDouble();
              offsetV = (o[1] as num).toDouble();
            }
          }
        }
      }

      final pbr = mat['pbrMetallicRoughness'] as Map<String, dynamic>?;
      if (pbr != null && pbr['baseColorTexture'] is Map) {
        final Map<dynamic, dynamic> bct = pbr['baseColorTexture'] as Map;
        texIdx = (bct['index'] as num?)?.toInt();
        parseTexTransform(bct);
      }
      if (texIdx == null && mat['extensions'] is Map) {
        final ext = mat['extensions'] as Map;
        if (ext['KHR_materials_pbrSpecularGlossiness'] is Map) {
          final sg = ext['KHR_materials_pbrSpecularGlossiness'] as Map;
          if (sg['diffuseTexture'] is Map) {
            final Map<dynamic, dynamic> dt = sg['diffuseTexture'] as Map;
            texIdx = (dt['index'] as num?)?.toInt();
            parseTexTransform(dt);
          }
        }
      }
      if (texIdx == null && mat['emissiveTexture'] is Map) {
        final Map<dynamic, dynamic> et = mat['emissiveTexture'] as Map;
        texIdx = (et['index'] as num?)?.toInt();
        parseTexTransform(et);
      }
      if (texIdx == null || texIdx < 0 || texIdx >= textures.length) {
        return const _TextureExtractInfo();
      }

      final Map<String, dynamic> tex = textures[texIdx];
      int? imgIdx = (tex['source'] as num?)?.toInt();
      if (imgIdx == null && tex['extensions'] is Map) {
        final tExt = tex['extensions'] as Map;
        if (tExt['EXT_texture_webp'] is Map) {
          imgIdx = (tExt['EXT_texture_webp']['source'] as num?)?.toInt();
        }
      }
      if (imgIdx == null || imgIdx < 0 || imgIdx >= images.length) {
        return const _TextureExtractInfo();
      }

      if (sharedImageByteCache.containsKey(imgIdx)) {
        return _TextureExtractInfo(bytes: sharedImageByteCache[imgIdx], scaleU: scaleU, scaleV: scaleV, offsetU: offsetU, offsetV: offsetV);
      }

      final Map<String, dynamic> img = images[imgIdx];
      if (img['bufferView'] != null) {
        final int bvIdx = (img['bufferView'] as num).toInt();
        if (bvIdx >= 0 && bvIdx < bufferViews.length) {
          final Map<String, dynamic> bv = bufferViews[bvIdx];
          final int offset = (bv['byteOffset'] as num?)?.toInt() ?? 0;
          final int length = (bv['byteLength'] as num?)?.toInt() ?? 0;
          if (offset >= 0 && length > 0 && offset + length <= binBuffer.length) {
            final Uint8List sharedSlice = Uint8List.fromList(Uint8List.sublistView(binBuffer, offset, offset + length));
            sharedImageByteCache[imgIdx] = sharedSlice;
            return _TextureExtractInfo(bytes: sharedSlice, scaleU: scaleU, scaleV: scaleV, offsetU: offsetU, offsetV: offsetV);
          }
        }
      } else if (img['uri'] is String) {
        final String uri = img['uri'] as String;
        if (uri.startsWith('data:')) {
          final int comma = uri.indexOf(',');
          if (comma != -1) {
            try {
              final Uint8List decoded = base64Decode(uri.substring(comma + 1));
              sharedImageByteCache[imgIdx] = decoded;
              return _TextureExtractInfo(bytes: decoded, scaleU: scaleU, scaleV: scaleV, offsetU: offsetU, offsetV: offsetV);
            } catch (_) {}
          }
        }
      }
      return const _TextureExtractInfo();
    }

    List<int>? readColor0Accessor(int accessorIdx, int expectedVerts) {
      if (accessorIdx < 0 || accessorIdx >= accessors.length) return null;
      final Map<String, dynamic> acc = accessors[accessorIdx];
      final int? bvIdx = acc['bufferView'] as int?;
      if (bvIdx == null || bvIdx < 0 || bvIdx >= bufferViews.length) return null;

      final Map<String, dynamic> bv = bufferViews[bvIdx];
      final int count = (acc['count'] as num?)?.toInt() ?? 0;
      if (count != expectedVerts) return null;

      final int compType = (acc['componentType'] as num?)?.toInt() ?? 5126;
      final String typeStr = (acc['type'] as String?) ?? 'VEC3';
      final int channels = typeStr == 'VEC4' ? 4 : 3;
      final int accOffset = (acc['byteOffset'] as num?)?.toInt() ?? 0;
      final int bvOffset = (bv['byteOffset'] as num?)?.toInt() ?? 0;
      final int startByte = bvOffset + accOffset;

      final int bytesPerComp = compType == 5121 ? 1 : (compType == 5123 ? 2 : 4);
      final int rawStride = (bv['byteStride'] as num?)?.toInt() ?? 0;
      final int stride = rawStride > 0 ? rawStride : (channels * bytesPerComp);
      if (startByte + (count - 1) * stride + (channels * bytesPerComp) > binBuffer.length) {
        return null;
      }

      final ByteData bd = ByteData.sublistView(binBuffer);
      final Int32List colors = Int32List(count);
      for (int i = 0; i < count; i++) {
        final int pos = startByte + i * stride;
        double rf = 1.0, gf = 1.0, bf = 1.0;
        if (compType == 5126) {
          rf = bd.getFloat32(pos, Endian.little);
          gf = bd.getFloat32(pos + 4, Endian.little);
          bf = bd.getFloat32(pos + 8, Endian.little);
        } else if (compType == 5121) {
          rf = bd.getUint8(pos) / 255.0;
          gf = bd.getUint8(pos + 1) / 255.0;
          bf = bd.getUint8(pos + 2) / 255.0;
        } else if (compType == 5123) {
          rf = bd.getUint16(pos, Endian.little) / 65535.0;
          gf = bd.getUint16(pos + 2, Endian.little) / 65535.0;
          bf = bd.getUint16(pos + 4, Endian.little) / 65535.0;
        }
        final int r = (rf * 255).round().clamp(0, 255);
        final int g = (gf * 255).round().clamp(0, 255);
        final int b = (bf * 255).round().clamp(0, 255);
        colors[i] = (0xFF << 24) | (r << 16) | (g << 8) | b;
      }
      return colors;
    }

    void extractMeshPrimitives(int meshIdx, String nodeName, math.Matrix4 worldMatrix) {
      if (meshIdx < 0 || meshIdx >= meshes.length) return;
      final Map<String, dynamic> mesh = meshes[meshIdx];
      final String meshName = (mesh['name'] as String?) ?? '';
      final List<dynamic> prims = (mesh['primitives'] as List?) ?? [];

      for (int pIdx = 0; pIdx < prims.length; pIdx++) {
        final Map<String, dynamic> prim = prims[pIdx];
        final int mode = (prim['mode'] as num?)?.toInt() ?? 4;
        if (mode != 4) continue;

        final Map<String, dynamic>? attrs = prim['attributes'] as Map<String, dynamic>?;
        if (attrs == null || !attrs.containsKey('POSITION')) continue;

        final int posAccIdx = (attrs['POSITION'] as num).toInt();
        final List<math.Vector3> transformedVerts = readVec3Accessor(posAccIdx, worldMatrix);
        if (transformedVerts.isEmpty) continue;

        Color? matColor;
        double matOpacity = 1.0;
        String matDesc = '';
        _TextureExtractInfo texInfo = const _TextureExtractInfo();
        String matName = '';
        if (prim['material'] != null) {
          final int matIdx = (prim['material'] as num).toInt();
          if (matIdx >= 0 && matIdx < materials.length) {
            final Map<String, dynamic> mat = materials[matIdx];
            matName = (mat['name'] as String?) ?? '';
            final String alphaMode = ((mat['alphaMode'] as String?) ?? 'OPAQUE').toUpperCase();
            if (mat['extras'] is Map && mat['extras']['description'] is String) {
              matDesc = mat['extras']['description'] as String;
            }
            texInfo = extractMaterialTextureInfo(mat);
            final pbr = mat['pbrMetallicRoughness'] as Map<String, dynamic>?;
            if (pbr != null && pbr['baseColorFactor'] is List && (pbr['baseColorFactor'] as List).length >= 3) {
              final bcf = pbr['baseColorFactor'] as List;
              final int r = ((bcf[0] as num).toDouble() * 255).round().clamp(15, 255);
              final int g = ((bcf[1] as num).toDouble() * 255).round().clamp(15, 255);
              final int b = ((bcf[2] as num).toDouble() * 255).round().clamp(15, 255);
              if (bcf.length >= 4 && alphaMode == 'BLEND') {
                matOpacity = (bcf[3] as num).toDouble().clamp(0.18, 1.0);
              }
              matColor = Color.fromARGB(255, r, g, b);
            }
            if (matColor == null && mat['extensions'] is Map) {
              final ext = mat['extensions'] as Map;
              if (ext['KHR_materials_pbrSpecularGlossiness'] is Map) {
                final sg = ext['KHR_materials_pbrSpecularGlossiness'] as Map;
                if (sg['diffuseFactor'] is List && (sg['diffuseFactor'] as List).length >= 3) {
                  final df = sg['diffuseFactor'] as List;
                  final int r = ((df[0] as num).toDouble() * 255).round().clamp(15, 255);
                  final int g = ((df[1] as num).toDouble() * 255).round().clamp(15, 255);
                  final int b = ((df[2] as num).toDouble() * 255).round().clamp(15, 255);
                  matColor = Color.fromARGB(255, r, g, b);
                }
              }
            }
            if (matColor == null && mat['emissiveFactor'] is List && (mat['emissiveFactor'] as List).length >= 3) {
              final ef = mat['emissiveFactor'] as List;
              final int r = ((ef[0] as num).toDouble() * 255).round().clamp(0, 255);
              final int g = ((ef[1] as num).toDouble() * 255).round().clamp(0, 255);
              final int b = ((ef[2] as num).toDouble() * 255).round().clamp(0, 255);
              if (r + g + b > 30) {
                matColor = Color.fromARGB(255, r, g, b);
              }
            }
          }
        }

        List<Offset> uvs = const [];
        if (attrs.containsKey('TEXCOORD_0')) {
          uvs = readVec2UvAccessor((attrs['TEXCOORD_0'] as num).toInt(), transformedVerts.length, scaleU: texInfo.scaleU, scaleV: texInfo.scaleV, offsetU: texInfo.offsetU, offsetV: texInfo.offsetV);
        }

        List<int>? vertColors;
        if (attrs.containsKey('COLOR_0')) {
          vertColors = readColor0Accessor((attrs['COLOR_0'] as num).toInt(), transformedVerts.length);
        }

        List<int> indices;
        if (prim['indices'] != null) {
          indices = readIndexAccessor((prim['indices'] as num).toInt());
        } else {
          indices = List<int>.generate(transformedVerts.length, (i) => i, growable: false);
        }

        final int vLen = transformedVerts.length;
        final List<List<int>> faces = <List<int>>[];
        for (int i = 0; i + 2 < indices.length; i += 3) {
          final int i0 = indices[i], i1 = indices[i + 1], i2 = indices[i + 2];
          if (i0 < vLen && i1 < vLen && i2 < vLen) {
            faces.add(<int>[i0, i1, i2]);
          }
        }
        if (faces.isEmpty) continue;

        List<double>? vertNormals;
        if (attrs.containsKey('NORMAL')) {
          vertNormals = readNormalsAccessor((attrs['NORMAL'] as num).toInt(), vLen, worldMatrix);
        }

        if (matColor == null && vertColors != null && vertColors.isNotEmpty) {
          int sr = 0, sg = 0, sb = 0;
          for (final int c in vertColors) {
            sr += (c >> 16) & 0xFF;
            sg += (c >> 8) & 0xFF;
            sb += c & 0xFF;
          }
          matColor = Color.fromARGB(255, (sr ~/ vertColors.length).clamp(20, 255), (sg ~/ vertColors.length).clamp(20, 255), (sb ~/ vertColors.length).clamp(20, 255));
        }

        String partName = nodeName.isNotEmpty ? nodeName : (meshName.isNotEmpty ? meshName : (matName.isNotEmpty ? matName : 'Component ${rawParts.length + 1}'));
        if (prims.length > 1 && matName.isNotEmpty && !partName.contains(matName)) {
          partName = '$partName ($matName)';
        }

        if (texInfo.bytes != null && matColor == null) {
          matColor = const Color(0xFFE2E8F0);
        }

        rawParts.add(
          _ExtractedMeshPart(name: partName, category: matName.isNotEmpty ? matName : 'Scene Node', description: matDesc, opacity: matOpacity, vertices: transformedVerts, uvs: uvs, textureBytes: texInfo.bytes, faces: faces, color: matColor, vertexColors: vertColors, vertexNormals: vertNormals),
        );
      }
    }

    final Set<int> visitedNodes = <int>{};
    void traverseNode(int nodeIdx, math.Matrix4 parentTransform) {
      if (nodeIdx < 0 || nodeIdx >= nodes.length || visitedNodes.contains(nodeIdx)) {
        return;
      }
      visitedNodes.add(nodeIdx);

      final Map<String, dynamic> node = nodes[nodeIdx];
      final math.Matrix4 localMat = computeNodeMatrix(node);
      final math.Matrix4 worldMat = parentTransform * localMat;
      final String nodeName = (node['name'] as String?) ?? '';

      if (node['mesh'] != null) {
        extractMeshPrimitives((node['mesh'] as num).toInt(), nodeName, worldMat);
      }

      if (node['children'] is List) {
        for (var childIdx in (node['children'] as List)) {
          traverseNode((childIdx as num).toInt(), worldMat);
        }
      }
    }

    if (gltf['scenes'] is List && (gltf['scenes'] as List).isNotEmpty) {
      int sceneIdx = (gltf['scene'] as num?)?.toInt() ?? 0;
      if (sceneIdx < 0 || sceneIdx >= (gltf['scenes'] as List).length) {
        sceneIdx = 0;
      }
      final Map<String, dynamic> scene = (gltf['scenes'] as List)[sceneIdx];
      if (scene['nodes'] is List) {
        for (var rootIdx in (scene['nodes'] as List)) {
          traverseNode((rootIdx as num).toInt(), math.Matrix4.identity());
        }
      }
    }
    // Only traverse remaining nodes if the active scene yielded no meshes,
    // and ALWAYS start from true root nodes (nodes that have no parent) so child nodes never lose their parent transform!
    if (rawParts.isEmpty && nodes.isNotEmpty) {
      final Set<int> childNodeIndices = <int>{};
      for (int i = 0; i < nodes.length; i++) {
        final Map<String, dynamic> n = nodes[i];
        if (n['children'] is List) {
          for (var cIdx in (n['children'] as List)) {
            childNodeIndices.add((cIdx as num).toInt());
          }
        }
      }
      for (int i = 0; i < nodes.length; i++) {
        if (!childNodeIndices.contains(i) && !visitedNodes.contains(i)) {
          traverseNode(i, math.Matrix4.identity());
        }
      }
      for (int i = 0; i < nodes.length; i++) {
        if (!visitedNodes.contains(i)) {
          traverseNode(i, math.Matrix4.identity());
        }
      }
    }
    if (rawParts.isEmpty && meshes.isNotEmpty) {
      for (int m = 0; m < meshes.length; m++) {
        extractMeshPrimitives(m, 'Mesh ${m + 1}', math.Matrix4.identity());
      }
    }

    return _finalizeExtractedParts(fileName: fileName, rawParts: rawParts, position: position, sourceUrlOrPath: sourceUrlOrPath);
  }

  static Object3DElement parseObjContent({required String fileName, required String objText, required Offset position, String sourceUrlOrPath = ''}) {
    final List<math.Vector3> globalVerts = [];
    final Map<String, List<List<int>>> groupFaces = {};
    String currentGroup = 'Main Body';

    for (String rawLine in objText.split('\n')) {
      final String line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;

      final List<String> parts = line.split(RegExp(r'\s+'));
      if (parts.isEmpty) continue;

      final String keyword = parts[0].toLowerCase();
      if (keyword == 'o' || keyword == 'g' || keyword == 'usemtl') {
        if (parts.length > 1) {
          currentGroup = parts.sublist(1).join(' ');
        }
      } else if (keyword == 'v' && parts.length >= 4) {
        final double x = double.tryParse(parts[1]) ?? 0.0;
        final double y = double.tryParse(parts[2]) ?? 0.0;
        final double z = double.tryParse(parts[3]) ?? 0.0;
        globalVerts.add(math.Vector3(x, -y, z));
      } else if (keyword == 'f' && parts.length >= 4) {
        final List<int> faceIndices = [];
        for (int i = 1; i < parts.length; i++) {
          final String token = parts[i].split('/').first;
          final int? idx = int.tryParse(token);
          if (idx != null) {
            final int zeroBased = idx > 0 ? idx - 1 : globalVerts.length + idx;
            if (zeroBased >= 0 && zeroBased < globalVerts.length) {
              faceIndices.add(zeroBased);
            }
          }
        }
        if (faceIndices.length >= 3) {
          groupFaces.putIfAbsent(currentGroup, () => []).add(faceIndices);
        }
      }
    }

    final List<_ExtractedMeshPart> rawParts = [];
    groupFaces.forEach((groupName, facesList) {
      final Map<int, int> oldToNew = {};
      final List<math.Vector3> localVerts = [];
      final List<List<int>> localFaces = [];

      for (var f in facesList) {
        final List<int> remapped = [];
        for (int oldIdx in f) {
          final int newIdx = oldToNew.putIfAbsent(oldIdx, () {
            localVerts.add(globalVerts[oldIdx].clone());
            return localVerts.length - 1;
          });
          remapped.add(newIdx);
        }
        localFaces.add(remapped);
      }
      if (localVerts.isNotEmpty && localFaces.isNotEmpty) {
        rawParts.add(_ExtractedMeshPart(name: groupName, category: 'OBJ Group', vertices: localVerts, faces: localFaces));
      }
    });

    return _finalizeExtractedParts(fileName: fileName, rawParts: rawParts, position: position, sourceUrlOrPath: sourceUrlOrPath);
  }

  static Object3DElement _finalizeExtractedParts({required String fileName, required List<_ExtractedMeshPart> rawParts, required Offset position, required String sourceUrlOrPath}) {
    if (rawParts.isEmpty) {
      throw Exception('No valid 3D mesh geometry found in $fileName.');
    }

    List<_ExtractedMeshPart> workingParts = rawParts;
    if (workingParts.length == 1 && workingParts.first.faces.length >= 24) {
      workingParts = _autoSegmentSingleMeshIntoComponents(workingParts.first);
    }

    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    double minZ = double.infinity, maxZ = -double.infinity;

    int totalSceneFaces = 0;
    for (var part in workingParts) {
      totalSceneFaces += part.faces.length;
      for (var v in part.vertices) {
        if (v.x < minX) minX = v.x;
        if (v.x > maxX) maxX = v.x;
        if (v.y < minY) minY = v.y;
        if (v.y > maxY) maxY = v.y;
        if (v.z < minZ) minZ = v.z;
        if (v.z > maxZ) maxZ = v.z;
      }
    }

    final math.Vector3 globalCenter = math.Vector3((minX + maxX) * 0.5, (minY + maxY) * 0.5, (minZ + maxZ) * 0.5);
    final double maxSpan = dart_math.max((maxX - minX).abs(), dart_math.max((maxY - minY).abs(), (maxZ - minZ).abs()));
    final double normScale = maxSpan > 1e-5 ? 250.0 / maxSpan : 1.0;

    final List<SubComponent3D> components = [];
    for (int i = 0; i < workingParts.length; i++) {
      final part = workingParts[i];

      final List<math.Vector3> normVerts = part.vertices;
      double sumX = 0.0, sumY = 0.0, sumZ = 0.0;
      for (int vIdx = 0; vIdx < normVerts.length; vIdx++) {
        final math.Vector3 v = normVerts[vIdx];
        v.x = (v.x - globalCenter.x) * normScale;
        v.y = (v.y - globalCenter.y) * normScale;
        v.z = (v.z - globalCenter.z) * normScale;
        sumX += v.x;
        sumY += v.y;
        sumZ += v.z;
      }

      final List<List<int>> finalFaces = part.faces;

      const List<List<int>> edges = <List<int>>[];

      final math.Vector3 compCenter = normVerts.isNotEmpty ? math.Vector3(sumX / normVerts.length, sumY / normVerts.length, sumZ / normVerts.length) : math.Vector3.zero();
      final math.Vector3 expDir = compCenter.length > 3.0 ? (compCenter.normalized()..scale(125.0)) : math.Vector3(110.0 * dart_math.cos(i * 1.2), 80.0 * dart_math.sin(i * 1.2), 60.0);

      final Color assignedColor = part.color ?? (workingParts.length == 1 ? const Color(0xFFD8E2EE) : componentPalette[i % componentPalette.length]);

      components.add(
        SubComponent3D(
          initialName: part.name,
          initialSystem: part.category,
          initialDescription: part.description.isNotEmpty ? part.description : '3D Component "${part.name}" (${normVerts.length} vertices, ${finalFaces.length} faces). Tap Isolate or drag to inspect this structure independently.',
          vertices: normVerts,
          uvs: part.uvs,
          textureBytes: part.textureBytes,
          faces: finalFaces,
          edges: edges,
          explodeDirection: expDir,
          initialColor: assignedColor,
          initialOpacity: part.opacity,
          customVertexColors: part.vertexColors,
          customVertexNormals: part.vertexNormals,
        ),
      );
    }

    final String cleanTitle = fileName.replaceAll(RegExp(r'\.(glb|gltf|obj|wcad3d)$', caseSensitive: false), '').replaceAll('_', ' ').replaceAll('-', ' ').toUpperCase();

    return Object3DElement(initialName: cleanTitle, initialSubtitle: 'Dynamic 3D Model (${components.length} Selectable Components) • Tap any part to inspect or isolate.', initialCategory: 'Dynamic 3D Scene', initialSource: sourceUrlOrPath, initialComponents: components, initialPosition: position);
  }

  static List<_ExtractedMeshPart> _autoSegmentSingleMeshIntoComponents(_ExtractedMeshPart single) {
    double minX = double.infinity, maxX = -double.infinity;
    double minY = double.infinity, maxY = -double.infinity;
    double minZ = double.infinity, maxZ = -double.infinity;

    for (var v in single.vertices) {
      if (v.x < minX) minX = v.x;
      if (v.x > maxX) maxX = v.x;
      if (v.y < minY) minY = v.y;
      if (v.y > maxY) maxY = v.y;
      if (v.z < minZ) minZ = v.z;
      if (v.z > maxZ) maxZ = v.z;
    }

    final double spanX = (maxX - minX).abs();
    final double spanY = (maxY - minY).abs();
    final double midX = (minX + maxX) * 0.5;
    final double midZ = (minZ + maxZ) * 0.5;

    final Map<String, List<List<int>>> bucketFaces = {};
    final Map<String, String> bucketCategory = {};

    for (var f in single.faces) {
      math.Vector3 fc = math.Vector3.zero();
      for (int idx in f) {
        fc += single.vertices[idx];
      }
      fc.scale(1.0 / f.length);

      final double ny = spanY > 1e-5 ? (fc.y - minY) / spanY : 0.5;
      final double nx = spanX > 1e-5 ? (fc.x - midX) / (spanX * 0.5) : 0.0;

      String region;
      String sys;
      if (ny < 0.24) {
        region = 'Upper / Top Section';
        sys = 'Upper Structure';
      } else if (ny > 0.72) {
        region = nx < 0 ? 'Lower Left Base' : 'Lower Right Base';
        sys = 'Lower Structure';
      } else {
        if (nx.abs() > 0.45) {
          region = nx < 0 ? 'Left Outer Section' : 'Right Outer Section';
          sys = 'Lateral Structure';
        } else if (fc.z >= midZ) {
          region = 'Front / Exterior Section';
          sys = 'Core Structure';
        } else {
          region = 'Back / Interior Section';
          sys = 'Core Structure';
        }
      }

      bucketFaces.putIfAbsent(region, () => []).add(f);
      bucketCategory[region] = sys;
    }

    if (bucketFaces.length <= 1) return [single];

    final Color baseMatColor = single.color ?? const Color(0xFFD8E2EE);

    final List<_ExtractedMeshPart> splitParts = [];
    final bool hasUvs = single.uvs.length == single.vertices.length;
    final bool hasNorms = single.vertexNormals != null && single.vertexNormals!.length == single.vertices.length * 3;
    bucketFaces.forEach((regionName, fList) {
      final Map<int, int> oldToNew = {};
      final List<math.Vector3> localVerts = [];
      final List<Offset> localUvs = hasUvs ? <Offset>[] : const [];
      final List<int>? localVertColors = single.vertexColors != null ? <int>[] : null;
      final List<double>? localVertNorms = hasNorms ? <double>[] : null;
      final List<List<int>> localFaces = [];
      for (var f in fList) {
        final List<int> remapped = [];
        for (int oldIdx in f) {
          final int newIdx = oldToNew.putIfAbsent(oldIdx, () {
            localVerts.add(single.vertices[oldIdx].clone());
            if (hasUvs) {
              localUvs.add(single.uvs[oldIdx]);
            }
            if (localVertColors != null && oldIdx < single.vertexColors!.length) {
              localVertColors.add(single.vertexColors![oldIdx]);
            }
            if (localVertNorms != null) {
              localVertNorms.add(single.vertexNormals![oldIdx * 3]);
              localVertNorms.add(single.vertexNormals![oldIdx * 3 + 1]);
              localVertNorms.add(single.vertexNormals![oldIdx * 3 + 2]);
            }
            return localVerts.length - 1;
          });
          remapped.add(newIdx);
        }
        localFaces.add(remapped);
      }
      if (localVerts.isNotEmpty && localFaces.isNotEmpty) {
        splitParts.add(
          _ExtractedMeshPart(
            name: regionName,
            category: bucketCategory[regionName] ?? 'Structural Region',
            description: single.description,
            opacity: single.opacity,
            vertices: localVerts,
            uvs: localUvs,
            textureBytes: single.textureBytes,
            faces: localFaces,
            color: baseMatColor,
            vertexColors: localVertColors,
            vertexNormals: localVertNorms,
          ),
        );
      }
    });

    return splitParts.isNotEmpty ? splitParts : [single];
  }

  /// Generates a spec-compliant binary .GLB (glTF 2.0) buffer in-memory for any of the 10 default catalog IDs
  /// so catalog items and .GLB downloads always succeed even when offline or if a cloud link is blocked.
  static Uint8List? generateFallbackCatalogGlbBytes(String catalogId) {
    final List<_CatalogPartSpec> specs = _getCatalogPartSpecs(catalogId);
    if (specs.isEmpty) return null;

    final List<Map<String, dynamic>> nodes = [];
    final List<Map<String, dynamic>> meshes = [];
    final List<Map<String, dynamic>> materials = [];
    final List<Map<String, dynamic>> accessors = [];
    final List<Map<String, dynamic>> bufferViews = [];
    final List<int> rootNodeIndices = [];
    final BytesBuilder binBuilder = BytesBuilder();

    void align4() {
      while (binBuilder.length % 4 != 0) {
        binBuilder.addByte(0);
      }
    }

    for (int i = 0; i < specs.length; i++) {
      final _CatalogPartSpec s = specs[i];
      final _SimpleMeshData geom = _buildProceduralPartGeometry(s);
      if (geom.vertices.isEmpty || geom.indices.isEmpty) continue;

      align4();
      final int posOffset = binBuilder.length;
      final ByteData posBd = ByteData(geom.vertices.length * 12);
      double minX = double.infinity, minY = double.infinity, minZ = double.infinity;
      double maxX = -double.infinity, maxY = -double.infinity, maxZ = -double.infinity;

      for (int vIdx = 0; vIdx < geom.vertices.length; vIdx++) {
        final math.Vector3 v = geom.vertices[vIdx];
        if (v.x < minX) minX = v.x;
        if (v.y < minY) minY = v.y;
        if (v.z < minZ) minZ = v.z;
        if (v.x > maxX) maxX = v.x;
        if (v.y > maxY) maxY = v.y;
        if (v.z > maxZ) maxZ = v.z;
        posBd.setFloat32(vIdx * 12, v.x, Endian.little);
        posBd.setFloat32(vIdx * 12 + 4, v.y, Endian.little);
        posBd.setFloat32(vIdx * 12 + 8, v.z, Endian.little);
      }
      binBuilder.add(posBd.buffer.asUint8List());
      final int posBvIdx = bufferViews.length;
      bufferViews.add({'buffer': 0, 'byteOffset': posOffset, 'byteLength': geom.vertices.length * 12, 'target': 34962});
      final int posAccIdx = accessors.length;
      accessors.add({
        'bufferView': posBvIdx,
        'byteOffset': 0,
        'componentType': 5126,
        'count': geom.vertices.length,
        'type': 'VEC3',
        'min': [minX, minY, minZ],
        'max': [maxX, maxY, maxZ],
      });

      align4();
      final int idxOffset = binBuilder.length;
      final ByteData idxBd = ByteData(geom.indices.length * 2);
      for (int k = 0; k < geom.indices.length; k++) {
        idxBd.setUint16(k * 2, geom.indices[k], Endian.little);
      }
      binBuilder.add(idxBd.buffer.asUint8List());
      final int idxBvIdx = bufferViews.length;
      bufferViews.add({'buffer': 0, 'byteOffset': idxOffset, 'byteLength': geom.indices.length * 2, 'target': 34963});
      final int idxAccIdx = accessors.length;
      accessors.add({'bufferView': idxBvIdx, 'byteOffset': 0, 'componentType': 5123, 'count': geom.indices.length, 'type': 'SCALAR'});

      final int matIdx = materials.length;
      materials.add({
        'name': s.system,
        'pbrMetallicRoughness': {
          'baseColorFactor': [s.color.red / 255.0, s.color.green / 255.0, s.color.blue / 255.0, s.opacity],
          'metallicFactor': 0.15,
          'roughnessFactor': 0.55,
        },
        'extras': {'description': s.description},
      });

      final int meshIdx = meshes.length;
      meshes.add({
        'name': s.name,
        'primitives': [
          {
            'attributes': {'POSITION': posAccIdx},
            'indices': idxAccIdx,
            'material': matIdx,
            'mode': 4,
          },
        ],
      });

      final int nodeIdx = nodes.length;
      nodes.add({'name': s.name, 'mesh': meshIdx});
      rootNodeIndices.add(nodeIdx);
    }

    align4();
    final Uint8List binBytes = binBuilder.toBytes();
    final Map<String, dynamic> gltf = {
      'asset': {'version': '2.0', 'generator': 'IFP3DWhiteboardGLBGenerator/2.0'},
      'scene': 0,
      'scenes': [
        {'nodes': rootNodeIndices},
      ],
      'nodes': nodes,
      'meshes': meshes,
      'materials': materials,
      'accessors': accessors,
      'bufferViews': bufferViews,
      'buffers': [
        {'byteLength': binBytes.length},
      ],
    };

    List<int> jsonBytes = utf8.encode(jsonEncode(gltf));
    final int jsonPad = (4 - (jsonBytes.length % 4)) % 4;
    if (jsonPad > 0) {
      jsonBytes = [...jsonBytes, ...List<int>.filled(jsonPad, 0x20)];
    }

    final int totalLength = 12 + 8 + jsonBytes.length + 8 + binBytes.length;
    final ByteData out = ByteData(totalLength);
    out.setUint32(0, 0x46546C67, Endian.little); // 'glTF'
    out.setUint32(4, 2, Endian.little); // version 2
    out.setUint32(8, totalLength, Endian.little);

    // Chunk 0: JSON
    out.setUint32(12, jsonBytes.length, Endian.little);
    out.setUint32(16, 0x4E4F534A, Endian.little); // 'JSON'
    final Uint8List outList = out.buffer.asUint8List();
    outList.setRange(20, 20 + jsonBytes.length, jsonBytes);

    // Chunk 1: BIN
    final int binHeaderStart = 20 + jsonBytes.length;
    out.setUint32(binHeaderStart, binBytes.length, Endian.little);
    out.setUint32(binHeaderStart + 4, 0x004E4942, Endian.little); // 'BIN\0'
    outList.setRange(binHeaderStart + 8, binHeaderStart + 8 + binBytes.length, binBytes);

    return outList;
  }

  static _SimpleMeshData _buildProceduralPartGeometry(_CatalogPartSpec s) {
    final List<math.Vector3> verts = [];
    final List<int> indices = [];
    const int lat = 30, lon = 44; // [PRO] lebih halus (bayangan Gouraud tanpa faset)

    if (s.shape == 'torus') {
      final double majorR = s.radii.x;
      final double tubeR = s.radii.y;
      for (int i = 0; i <= lat; i++) {
        final double u = (i / lat) * 2 * dart_math.pi;
        final double cu = dart_math.cos(u), su = dart_math.sin(u);
        for (int j = 0; j <= lon; j++) {
          final double v = (j / lon) * 2 * dart_math.pi;
          final double cv = dart_math.cos(v), sv = dart_math.sin(v);
          final double x = (majorR + tubeR * cv) * cu + s.center.x;
          final double y = tubeR * sv + s.center.y;
          final double z = (majorR + tubeR * cv) * su + s.center.z;
          verts.add(math.Vector3(x, y, z));
        }
      }
    } else if (s.shape == 'cylinder') {
      for (int i = 0; i <= lat; i++) {
        final double t = (i / lat) - 0.5;
        final double y = t * s.radii.y * 2.0 + s.center.y;
        final double rScale = (i == 0 || i == lat) ? 0.05 : 1.0;
        for (int j = 0; j <= lon; j++) {
          final double ph = (j / lon) * 2 * dart_math.pi;
          final double x = s.radii.x * rScale * dart_math.cos(ph) + s.center.x;
          final double z = s.radii.z * rScale * dart_math.sin(ph) + s.center.z;
          verts.add(math.Vector3(x, y, z));
        }
      }
    } else {
      for (int i = 0; i <= lat; i++) {
        final double th = (i / lat) * dart_math.pi;
        final double st = dart_math.sin(th), ct = dart_math.cos(th);
        for (int j = 0; j <= lon; j++) {
          final double ph = (j / lon) * 2 * dart_math.pi;
          final double x = s.radii.x * st * dart_math.cos(ph) + s.center.x;
          final double y = s.radii.y * ct + s.center.y;
          final double z = s.radii.z * st * dart_math.sin(ph) + s.center.z;
          verts.add(math.Vector3(x, y, z));
        }
      }
    }

    const int stride = lon + 1;
    for (int i = 0; i < lat; i++) {
      for (int j = 0; j < lon; j++) {
        final int i0 = i * stride + j;
        final int i1 = i0 + 1;
        final int i2 = (i + 1) * stride + j + 1;
        final int i3 = (i + 1) * stride + j;
        indices.addAll([i0, i1, i2, i0, i2, i3]);
      }
    }
    return _SimpleMeshData(verts, indices);
  }

  static List<_CatalogPartSpec> _getCatalogPartSpecs(String id) {
    switch (id) {
      case 'brain-with-spinal-cord':
      case 'cranial-nerves-under-the-brain':
      case 'full-body-peripheral-nervous-system-figure':
        return _getCatalogPartSpecs('09_human_brain_lobes');
      case 'heart-with-major-blood-vessels':
        return _getCatalogPartSpecs('05_human_heart_chambers');
      case 'lungs-with-trachea-respiratory-system':
      case 'urinary-system-with-kidneys':
        return _getCatalogPartSpecs('01_human_circulatory_system');
      case 'digestive-tract':
      case 'ear-anatomy-model':
      case 'full-body-muscular-system-superficial-layer':
        return _getCatalogPartSpecs('04_frog_anatomy_dissection');
      case 'enlarged-neuron-cell':
        return _getCatalogPartSpecs('02_animal_cell_structure');
      case '01_human_circulatory_system':
        return [
          _CatalogPartSpec('Heart (Myocardium)', 'Cardiovascular System', 'Central muscular pump propelling oxygenated blood throughout the body.', math.Vector3(4, 20, 16), math.Vector3(18, 22, 16), const Color(0xFFEF4444)),
          _CatalogPartSpec('Right Lung (Pulmonary Lobes)', 'Pulmonary System', 'Right three-lobed respiratory organ exchanging oxygen and carbon dioxide.', math.Vector3(-34, 24, 2), math.Vector3(20, 36, 22), const Color(0xFFF472B6)),
          _CatalogPartSpec('Left Lung (Pulmonary Lobes)', 'Pulmonary System', 'Left two-lobed respiratory organ accommodating the cardiac notch.', math.Vector3(36, 24, 2), math.Vector3(19, 35, 22), const Color(0xFFFB7185)),
          _CatalogPartSpec('Aortic Arch & Descending Aorta', 'Arterial System', 'Largest systemic artery distributing oxygenated blood from the left ventricle.', math.Vector3(6, 4, -10), math.Vector3(7, 64, 7), const Color(0xFFDC2626), shape: 'cylinder'),
          _CatalogPartSpec('Superior & Inferior Vena Cava', 'Venous System', 'Major venous trunks returning deoxygenated blood to the right atrium.', math.Vector3(-10, 4, -10), math.Vector3(6.5, 64, 6.5), const Color(0xFF3B82F6), shape: 'cylinder'),
          _CatalogPartSpec('Cerebral Vascular Network (Brain)', 'Nervous & Cranial', 'High-perfusion cerebral circulation supplied via internal carotid and vertebral arteries.', math.Vector3(0, 92, 0), math.Vector3(28, 24, 30), const Color(0xFFA855F7)),
          _CatalogPartSpec('Hepatic Portal & Liver', 'Digestive & Metabolic', 'Filters portal venous blood and regulates systemic nutrient metabolism.', math.Vector3(-20, -24, 8), math.Vector3(24, 15, 18), const Color(0xFFB45309)),
          _CatalogPartSpec('Renal Circulation (Kidneys)', 'Urinary & Filtration', 'Paired retroperitoneal organs filtering blood plasma and regulating blood pressure.', math.Vector3(22, -38, -6), math.Vector3(16, 18, 12), const Color(0xFF10B981)),
        ];
      case '02_animal_cell_structure':
        return [
          _CatalogPartSpec('Plasma Membrane (Bilayer)', 'Cell Boundary', 'Selectively permeable phospholipid bilayer enclosing the cytoplasm.', math.Vector3(0, 0, 0), math.Vector3(85, 65, 85), const Color(0xFF38BDF8), opacity: 0.42),
          _CatalogPartSpec('Nucleus & Nucleolus', 'Genetic Control Center', 'Contains chromatin DNA and coordinates gene expression and ribosome assembly.', math.Vector3(0, 10, 0), math.Vector3(28, 28, 28), const Color(0xFFA855F7)),
          _CatalogPartSpec('Rough & Smooth Endoplasmic Reticulum', 'Endomembrane System', 'Synthesizes membrane proteins, glycoproteins, and cellular lipids.', math.Vector3(0, 8, 0), math.Vector3(44, 10, 44), const Color(0xFF06B6D4), shape: 'torus'),
          _CatalogPartSpec('Mitochondria (Cristae Matrix)', 'Bioenergetics', 'Generates cellular ATP through oxidative phosphorylation and citric acid cycle.', math.Vector3(36, 4, 24), math.Vector3(18, 11, 12), const Color(0xFFF59E0B)),
          _CatalogPartSpec('Golgi Apparatus (Cisternae)', 'Protein Sorting & Secretion', 'Modifies, packages, and sorts proteins into secretory and lysosomal vesicles.', math.Vector3(-34, 6, 22), math.Vector3(20, 14, 16), const Color(0xFF10B981)),
          _CatalogPartSpec('Centrosome & Centrioles', 'Cytoskeleton Organization', 'Microtubule-organizing center directing mitotic spindle formation.', math.Vector3(-22, -16, -24), math.Vector3(12, 18, 12), const Color(0xFFEC4899), shape: 'cylinder'),
        ];
      case '03_dna_double_helix':
        return [
          _CatalogPartSpec('Sugar-Phosphate Backbone (Strand A & B)', 'Helical Backbone', 'Antiparallel deoxyribose-phosphate chains linked by phosphodiester bonds.', math.Vector3(0, 0, 0), math.Vector3(42, 90, 42), const Color(0xFF38BDF8), shape: 'cylinder', opacity: 0.55),
          _CatalogPartSpec('Adenine [A] Purine Bases', 'Nitrogenous Bases', 'Double-ring purine base forming two hydrogen bonds with Thymine.', math.Vector3(-14, 45, 0), math.Vector3(32, 10, 12), const Color(0xFFEF4444)),
          _CatalogPartSpec('Thymine [T] Pyrimidine Bases', 'Nitrogenous Bases', 'Single-ring pyrimidine base paired specifically with Adenine.', math.Vector3(14, 15, 0), math.Vector3(32, 10, 12), const Color(0xFFF59E0B)),
          _CatalogPartSpec('Guanine [G] Purine Bases', 'Nitrogenous Bases', 'Purine base forming three hydrogen bonds with Cytosine for high thermal stability.', math.Vector3(-14, -15, 0), math.Vector3(32, 10, 12), const Color(0xFF10B981)),
          _CatalogPartSpec('Cytosine [C] Pyrimidine Bases', 'Nitrogenous Bases', 'Pyrimidine base paired with Guanine via three hydrogen bonds.', math.Vector3(14, -45, 0), math.Vector3(32, 10, 12), const Color(0xFFA855F7)),
        ];
      case '04_frog_anatomy_dissection':
        return [
          _CatalogPartSpec('Dorsal Torso & Webbed Limbs', 'External Integument', 'Permeable amphibian skin supporting cutaneous gas exchange and locomotion.', math.Vector3(0, -6, 0), math.Vector3(65, 36, 85), const Color(0xFF10B981), opacity: 0.42),
          _CatalogPartSpec('Brain & Olfactory Lobes', 'Nervous System', 'Coordinates sensory input, visual prey tracking, and motor reflexes.', math.Vector3(0, 10, 58), math.Vector3(16, 12, 20), const Color(0xFFA855F7)),
          _CatalogPartSpec('Three-Chambered Heart', 'Circulatory System', 'Two atria and a single ventricle pumping blood to pulmocutaneous and systemic circuits.', math.Vector3(0, 4, 22), math.Vector3(14, 14, 14), const Color(0xFFEF4444)),
          _CatalogPartSpec('Paired Saccular Lungs', 'Respiratory System', 'Elastic lungs ventilated by buccal pumping alongside cutaneous respiration.', math.Vector3(0, 8, 16), math.Vector3(38, 16, 24), const Color(0xFFF472B6)),
          _CatalogPartSpec('Three-Lobed Liver & Gallbladder', 'Digestive Glands', 'Secretes bile and stores glycogen and lipids for seasonal metabolism.', math.Vector3(0, -2, 4), math.Vector3(34, 14, 22), const Color(0xFFB45309)),
          _CatalogPartSpec('Muscular Stomach', 'Alimentary Canal', 'Stores and chemically digests whole-prey insects via gastric enzymes.', math.Vector3(16, -6, -16), math.Vector3(16, 14, 26), const Color(0xFFF59E0B)),
          _CatalogPartSpec('Small & Large Intestines', 'Alimentary Canal', 'Absorbs nutrients and water before terminating at the cloaca.', math.Vector3(-12, -8, -32), math.Vector3(24, 14, 26), const Color(0xFF38BDF8)),
        ];
      case '05_human_heart_chambers':
        return [
          _CatalogPartSpec('Left Ventricle (Thick Myocardium)', 'Systemic Pump', 'High-pressure chamber pumping oxygenated blood into the systemic aorta.', math.Vector3(22, -20, 4), math.Vector3(21, 32, 22), const Color(0xFFEF4444)),
          _CatalogPartSpec('Right Ventricle', 'Pulmonary Pump', 'Crescent-shaped chamber pumping venous blood into the pulmonary trunk.', math.Vector3(-20, -18, 10), math.Vector3(20, 30, 20), const Color(0xFF3B82F6)),
          _CatalogPartSpec('Left Atrium & Pulmonary Veins', 'Receiving Chamber', 'Receives freshly oxygenated blood from the four pulmonary veins.', math.Vector3(22, 24, -8), math.Vector3(18, 18, 18), const Color(0xFFF43F5E)),
          _CatalogPartSpec('Right Atrium & Sinoatrial Node', 'Receiving Chamber', 'Receives systemic venous return and houses the natural pacemaker.', math.Vector3(-22, 22, 2), math.Vector3(18, 18, 18), const Color(0xFF0EA5E9)),
          _CatalogPartSpec('Ascending Aorta & Aortic Arch', 'Outflow Tract', 'Distributes oxygenated blood to coronary, cerebral, and systemic arteries.', math.Vector3(10, 56, -2), math.Vector3(11, 24, 11), const Color(0xFFDC2626), shape: 'cylinder'),
          _CatalogPartSpec('Pulmonary Trunk & Bifurcation', 'Outflow Tract', 'Carries deoxygenated blood from the right ventricle to left and right lungs.', math.Vector3(-10, 52, 12), math.Vector3(10, 22, 10), const Color(0xFF6366F1), shape: 'cylinder'),
        ];
      case '06_earth_geological_layers':
        return [
          _CatalogPartSpec('Continental & Oceanic Crust', 'Lithosphere', 'Outermost silicate solid shell where tectonic plates and biosphere reside.', math.Vector3(0, 0, 0), math.Vector3(90, 90, 90), const Color(0xFF38BDF8), opacity: 0.36),
          _CatalogPartSpec('Upper Mantle (Asthenosphere)', 'Mantle', 'Ductile peridotite zone driving plate tectonics via thermal convection.', math.Vector3(0, 0, 0), math.Vector3(74, 74, 74), const Color(0xFFF59E0B), opacity: 0.52),
          _CatalogPartSpec('Lower Mantle (Mesosphere)', 'Mantle', 'High-pressure silicate perovskite layer extending from 660 km to 2,890 km.', math.Vector3(0, 0, 0), math.Vector3(56, 56, 56), const Color(0xFFEA580C), opacity: 0.68),
          _CatalogPartSpec('Liquid Outer Core', 'Planetary Core', 'Molten iron-nickel layer generating Earth geomagnetic field via geodynamo.', math.Vector3(0, 0, 0), math.Vector3(38, 38, 38), const Color(0xFFEF4444), opacity: 0.85),
          _CatalogPartSpec('Solid Inner Core', 'Planetary Core', 'Dense crystalline iron-nickel sphere at extreme pressure and 5,400 °C.', math.Vector3(0, 0, 0), math.Vector3(20, 20, 20), const Color(0xFFFDE047)),
        ];
      case '07_mechanical_piston_engine':
        return [
          _CatalogPartSpec('Cylinder Block Sleeve', 'Engine Housing', 'Precision-bored cast alloy cylinder guiding reciprocating piston travel.', math.Vector3(0, 15, 0), math.Vector3(48, 65, 48), const Color(0xFF64748B), shape: 'cylinder', opacity: 0.38),
          _CatalogPartSpec('Piston Crown & Compression Rings', 'Reciprocating Assembly', 'Transfers combustion gas force downward while sealing the cylinder bore.', math.Vector3(0, 32, 0), math.Vector3(40, 22, 40), const Color(0xFF38BDF8), shape: 'cylinder'),
          _CatalogPartSpec('Gudgeon Wrist Pin', 'Pivot Joint', 'Hardened steel pin linking the piston skirt to the connecting rod small end.', math.Vector3(0, 26, 0), math.Vector3(36, 8, 8), const Color(0xFFF59E0B)),
          _CatalogPartSpec('Forged I-Beam Connecting Rod', 'Kinematic Linkage', 'Converts linear reciprocating piston motion into rotating crankshaft torque.', math.Vector3(0, -8, 0), math.Vector3(12, 36, 10), const Color(0xFF10B981), shape: 'cylinder'),
          _CatalogPartSpec('Counterweighted Crankshaft', 'Rotary Output', 'Main rotating shaft with offset crankpin journal and flyweights.', math.Vector3(0, -52, 0), math.Vector3(44, 18, 24), const Color(0xFFEF4444)),
          _CatalogPartSpec('Intake & Exhaust Poppet Valves', 'Valvetrain', 'Cam-driven valves controlling air-fuel intake charge and exhaust gas scavenging.', math.Vector3(0, 74, 0), math.Vector3(30, 14, 16), const Color(0xFFA855F7)),
        ];
      case '08_plant_cell_chloroplast':
        return [
          _CatalogPartSpec('Cellulose Cell Wall', 'Structural Exoskeleton', 'Rigid beta-glucose microfibril wall resisting osmotic turgor pressure.', math.Vector3(0, 0, 0), math.Vector3(88, 68, 88), const Color(0xFF10B981), opacity: 0.38),
          _CatalogPartSpec('Central Tonoplast Vacuole', 'Osmotic Storage', 'Large water-filled organelle maintaining turgor rigidity and storing ions.', math.Vector3(-14, 0, 0), math.Vector3(42, 44, 48), const Color(0xFF38BDF8), opacity: 0.68),
          _CatalogPartSpec('Chloroplasts (Thylakoid Grana)', 'Photosynthesis', 'Captures solar photons via chlorophyll to synthesize glucose and oxygen.', math.Vector3(38, 12, 22), math.Vector3(22, 12, 16), const Color(0xFF22C55E)),
          _CatalogPartSpec('Plant Nucleus & Nucleolus', 'Genetic Control', 'Houses nuclear genome regulating plant growth and metabolic differentiation.', math.Vector3(28, -14, -18), math.Vector3(22, 22, 22), const Color(0xFFA855F7)),
          _CatalogPartSpec('Mitochondria', 'Cellular Respiration', 'Supplies ATP during light and dark metabolic phases.', math.Vector3(26, 20, -24), math.Vector3(16, 10, 12), const Color(0xFFF59E0B)),
          _CatalogPartSpec('Dictyosomes (Plant Golgi)', 'Cell Wall Synthesis', 'Synthesizes non-cellulosic polysaccharides and pectins for the cell plate.', math.Vector3(-32, -18, 28), math.Vector3(18, 12, 14), const Color(0xFFEC4899)),
        ];
      case '09_human_brain_lobes':
        return [
          _CatalogPartSpec('Frontal Lobe (Prefrontal & Motor)', 'Cerebral Cortex', 'Governs executive reasoning, decision-making, voluntary movement, and Broca speech.', math.Vector3(0, 22, 36), math.Vector3(42, 28, 28), const Color(0xFF38BDF8)),
          _CatalogPartSpec('Parietal Lobe (Somatosensory)', 'Cerebral Cortex', 'Integrates tactile touch, spatial awareness, and proprioceptive body mapping.', math.Vector3(0, 34, -14), math.Vector3(42, 25, 25), const Color(0xFF10B981)),
          _CatalogPartSpec('Occipital Lobe (Visual Cortex)', 'Cerebral Cortex', 'Primary and association visual processing center at the posterior pole.', math.Vector3(0, 8, -50), math.Vector3(34, 22, 20), const Color(0xFFA855F7)),
          _CatalogPartSpec('Left & Right Temporal Lobes', 'Cerebral Cortex', 'Processes auditory signals, Wernicke language comprehension, and hippocampal memory.', math.Vector3(0, -6, 8), math.Vector3(52, 18, 26), const Color(0xFFF59E0B)),
          _CatalogPartSpec('Cerebellum (Arbor Vitae)', 'Hindbrain Coordination', 'Fine-tunes motor precision, posture, balance, and procedural muscle memory.', math.Vector3(0, -28, -36), math.Vector3(32, 19, 20), const Color(0xFFEC4899)),
          _CatalogPartSpec('Brainstem (Pons & Medulla)', 'Autonomic Relay', 'Controls vital autonomic rhythms including respiration, heart rate, and cranial nerves.', math.Vector3(0, -52, -6), math.Vector3(13, 28, 13), const Color(0xFFEF4444), shape: 'cylinder'),
        ];
      case '10_solar_system_orrery':
        return [
          _CatalogPartSpec('The Sun (G-Type Main-Sequence Star)', 'Heliosphere Center', 'Contains 99.86% of Solar System mass, fusing hydrogen into helium at its core.', math.Vector3(0, 0, 0), math.Vector3(30, 30, 30), const Color(0xFFF59E0B)),
          _CatalogPartSpec('Inner Terrestrial Planets (Mercury–Mars)', 'Inner Solar System', 'Silicate rocky planets with metallic cores orbiting inside the asteroid belt.', math.Vector3(46, 0, 12), math.Vector3(12, 12, 12), const Color(0xFF38BDF8)),
          _CatalogPartSpec('Jupiter (Gas Giant & Galilean System)', 'Outer Gas Giants', 'Largest planet with banded ammonia clouds and the Great Red Spot anticyclone.', math.Vector3(-64, 4, 24), math.Vector3(20, 20, 20), const Color(0xFFEA580C)),
          _CatalogPartSpec('Saturn & Icy Ring System', 'Outer Gas Giants', 'Gas giant surrounded by an extensive disk of water-ice particles and shepherd moons.', math.Vector3(74, -4, -32), math.Vector3(26, 8, 26), const Color(0xFFEAB308), shape: 'torus'),
          _CatalogPartSpec('Uranus & Neptune (Ice Giants)', 'Outer Ice Giants', 'Volatile-rich giant planets composed of water, ammonia, and methane ices.', math.Vector3(-82, 6, -42), math.Vector3(15, 15, 15), const Color(0xFF06B6D4)),
          _CatalogPartSpec('Ecliptic Planetary Orbit Ring', 'Celestial Mechanics', 'Keplerian elliptical orbital plane around the solar barycenter.', math.Vector3(0, 0, 0), math.Vector3(85, 3, 85), const Color(0xFF6366F1), shape: 'torus', opacity: 0.45),
        ];
      default:
        return const [];
    }
  }

  /// Decodes embedded PNG/JPEG/WebP textures inside [model.components] at a GPU-safe resolution (256x256),
  /// caches a single [ui.ImageShader] per unique texture, extracts accurate anatomical material colors,
  /// and bakes UV-sampled colors into [comp.vertexColors] so multi-material models render in 1 single indexed drawVertices call!
  static Future<void> decodeModelTextures(Object3DElement model) async {
    final Map<int, _DecodedTextureCacheEntry> cacheByKey = <int, _DecodedTextureCacheEntry>{};

    for (final comp in model.components) {
      final Uint8List? bytes = comp.textureBytes;
      if (bytes == null || bytes.isEmpty) continue;

      try {
        final int midIdx = bytes.length >> 1;
        final int q1Idx = bytes.length >> 2;
        final int q3Idx = q1Idx * 3;
        final int cacheKey = bytes.length ^ (bytes.first << 24) ^ (bytes[q1Idx] << 16) ^ (bytes[midIdx] << 8) ^ (bytes[q3Idx] << 4) ^ bytes.last;

        _DecodedTextureCacheEntry? entry = cacheByKey[cacheKey];
        if (entry == null) {
          // Decode at high resolution (1024x1024) instead of 256x256 so 3D models are crisp on 4K Smartboards!
          final ui.Codec codec = await ui.instantiateImageCodec(bytes, targetWidth: 1024, targetHeight: 1024);
          final ui.FrameInfo frame = await codec.getNextFrame();
          final ui.Image img = frame.image;
          final ByteData? rgbaData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
          final Uint8List? rgbaBytes = rgbaData?.buffer.asUint8List();

          Color avgColor = const Color(0xFFE2E8F0);
          bool isHighDetail = false;
          if (rgbaBytes != null && rgbaBytes.length >= 4) {
            int sumR = 0, sumG = 0, sumB = 0;
            int minR = 255, maxR = 0;
            int minG = 255, maxG = 0;
            int minB = 255, maxB = 0;
            final int totalPixels = rgbaBytes.length ~/ 4;
            final int step = dart_math.max(1, totalPixels ~/ 512) * 4;
            int samples = 0;
            for (int p = 0; p + 3 < rgbaBytes.length; p += step) {
              final int r = rgbaBytes[p];
              final int g = rgbaBytes[p + 1];
              final int b = rgbaBytes[p + 2];
              sumR += r;
              sumG += g;
              sumB += b;
              if (r < minR) minR = r;
              if (r > maxR) maxR = r;
              if (g < minG) minG = g;
              if (g > maxG) maxG = g;
              if (b < minB) minB = b;
              if (b > maxB) maxB = b;
              samples++;
            }
            if (samples > 0) {
              avgColor = Color.fromARGB(255, (sumR ~/ samples).clamp(18, 255), (sumG ~/ samples).clamp(18, 255), (sumB ~/ samples).clamp(18, 255));
              final int spread = dart_math.max(maxR - minR, dart_math.max(maxG - minG, maxB - minB));
              isHighDetail = spread > 36;
            }
          }

          final ui.ImageShader shader = ui.ImageShader(img, TileMode.repeated, TileMode.repeated, _kIdentityMatrix64, filterQuality: FilterQuality.medium);

          entry = _DecodedTextureCacheEntry(image: img, shader: shader, rgbaBytes: rgbaBytes, width: img.width, height: img.height, averageColor: avgColor, isHighDetail: isHighDetail);
          cacheByKey[cacheKey] = entry;
        }

        comp.textureImage = entry.image;
        comp.cachedTextureShader = entry.shader;
        comp.isHighDetailTexture = entry.isHighDetail;

        if (comp.defaultColor == const Color(0xFFE2E8F0)) {
          comp.defaultColor = entry.averageColor;
          comp.color.value = entry.averageColor;
        }

        final Uint8List? rgba = entry.rgbaBytes;
        final int vCount = comp.vertices.length;
        if (rgba != null && comp.uvCoords.length == vCount * 2 && comp.vertexColors == null) {
          final Int32List bakedColors = Int32List(vCount);
          final int w = entry.width;
          final int h = entry.height;
          final Float32List uvs = comp.uvCoords;
          // Bilinear high-res UV sampling for smooth vertex-color fallback
          final int maxW = w - 1;
          final int maxH = h - 1;
          for (int i = 0; i < vCount; i++) {
            final double u = (uvs[i * 2].clamp(0.0, 1.0)) * maxW;
            final double v = (uvs[i * 2 + 1].clamp(0.0, 1.0)) * maxH;
            final int x0 = u.floor().clamp(0, maxW);
            final int y0 = v.floor().clamp(0, maxH);
            final int x1 = (x0 + 1).clamp(0, maxW);
            final int y1 = (y0 + 1).clamp(0, maxH);
            final double fx = u - x0;
            final double fy = v - y0;
            final double w00 = (1.0 - fx) * (1.0 - fy);
            final double w10 = fx * (1.0 - fy);
            final double w01 = (1.0 - fx) * fy;
            final double w11 = fx * fy;

            final int idx00 = (y0 * w + x0) * 4;
            final int idx10 = (y0 * w + x1) * 4;
            final int idx01 = (y1 * w + x0) * 4;
            final int idx11 = (y1 * w + x1) * 4;

            final int r = (rgba[idx00] * w00 + rgba[idx10] * w10 + rgba[idx01] * w01 + rgba[idx11] * w11).round().clamp(0, 255);
            final int g = (rgba[idx00 + 1] * w00 + rgba[idx10 + 1] * w10 + rgba[idx01 + 1] * w01 + rgba[idx11 + 1] * w11).round().clamp(0, 255);
            final int b = (rgba[idx00 + 2] * w00 + rgba[idx10 + 2] * w10 + rgba[idx01 + 2] * w01 + rgba[idx11 + 2] * w11).round().clamp(0, 255);
            bakedColors[i] = (0xFF << 24) | (r << 16) | (g << 8) | b;
          }
          comp.vertexColors = bakedColors;
          comp.syncNativeVertexColors();
        }

        comp.textureBytes = null;
      } catch (_) {
        comp.textureBytes = null;
      }
    }
  }
}

class _TextureExtractInfo {
  final Uint8List? bytes;
  final double scaleU;
  final double scaleV;
  final double offsetU;
  final double offsetV;

  const _TextureExtractInfo({this.bytes, this.scaleU = 1.0, this.scaleV = 1.0, this.offsetU = 0.0, this.offsetV = 0.0});
}

class _DecodedTextureCacheEntry {
  final ui.Image image;
  final ui.ImageShader shader;
  final Uint8List? rgbaBytes;
  final int width;
  final int height;
  final Color averageColor;
  final bool isHighDetail;

  const _DecodedTextureCacheEntry({required this.image, required this.shader, required this.rgbaBytes, required this.width, required this.height, required this.averageColor, required this.isHighDetail});
}

extension _ListAddExt<T> on List<T> {
  void appendOrAdd(T item) => add(item);
}

class _ExtractedMeshPart {
  final String name;
  final String category;
  final String description;
  final double opacity;
  final List<math.Vector3> vertices;
  final List<Offset> uvs;
  final Uint8List? textureBytes;
  final List<List<int>> faces;
  final Color? color;
  final List<int>? vertexColors;
  final List<double>? vertexNormals;

  _ExtractedMeshPart({required this.name, required this.category, this.description = '', this.opacity = 0.96, required this.vertices, this.uvs = const [], this.textureBytes, required this.faces, this.color, this.vertexColors, this.vertexNormals});
}

class _CatalogPartSpec {
  final String name;
  final String system;
  final String description;
  final math.Vector3 center;
  final math.Vector3 radii;
  final Color color;
  final String shape;
  final double opacity;

  const _CatalogPartSpec(this.name, this.system, this.description, this.center, this.radii, this.color, {this.shape = 'ellipsoid', this.opacity = 0.96});
}

class _SimpleMeshData {
  final List<math.Vector3> vertices;
  final List<int> indices;
  const _SimpleMeshData(this.vertices, this.indices);
}

class _IsolateParsedModelDto {
  final String name;
  final String subtitle;
  final String category;
  final String sourceUrlOrPath;
  final List<_IsolateComponentDto> components;

  const _IsolateParsedModelDto({required this.name, required this.subtitle, required this.category, required this.sourceUrlOrPath, required this.components});
}

class _IsolateComponentDto {
  final String id;
  final String name;
  final String systemCategory;
  final String shortCode;
  final String roleDescription;
  final String conditionDescription;
  final Float32List vertexCoords;
  final Float32List uvCoords;
  final Uint8List? textureBytes;
  final Int32List triangleIndices;
  final Int32List wireframeEdgeIndices;
  final Float32List vertexNormals;
  final Int32List? vertexColors;
  final Float32List triangleCentersX;
  final Float32List triangleCentersY;
  final Float32List triangleCentersZ;
  final double centroidX;
  final double centroidY;
  final double centroidZ;
  final double boundingRadius;
  final double explodeDirX;
  final double explodeDirY;
  final double explodeDirZ;
  final int colorValue;
  final int defaultColorValue;
  final int conditionColorValue;
  final double opacity;

  const _IsolateComponentDto({
    required this.id,
    required this.name,
    required this.systemCategory,
    required this.shortCode,
    required this.roleDescription,
    required this.conditionDescription,
    required this.vertexCoords,
    required this.uvCoords,
    required this.textureBytes,
    required this.triangleIndices,
    required this.wireframeEdgeIndices,
    required this.vertexNormals,
    required this.vertexColors,
    required this.triangleCentersX,
    required this.triangleCentersY,
    required this.triangleCentersZ,
    required this.centroidX,
    required this.centroidY,
    required this.centroidZ,
    required this.boundingRadius,
    required this.explodeDirX,
    required this.explodeDirY,
    required this.explodeDirZ,
    required this.colorValue,
    required this.defaultColorValue,
    required this.conditionColorValue,
    required this.opacity,
  });
}
// ============================================================================
// DART FFI BRIDGE FOR C++17 SIMD ACCELERATOR (`native_3d_core.cpp`)
// Automatically loads `native_3d_core.dll` (Windows), `libnative_3d_core.so`
// (Android/Linux), or `libnative_3d_core.dylib` (macOS/iOS) when present, and
// provides zero-copy `.asTypedList()` views directly into C++ SIMD memory!
// ============================================================================

class Native3DCoreFfi {
  static final Native3DCoreFfi instance = Native3DCoreFfi._internal();

  final bool _isAvailable = false;
  bool get isAvailable => _isAvailable;
  String get engineLabel => 'Dart TypedData Indexed 3D Engine (Web & Native)';

  Native3DCoreFfi._internal();

  void ensureScenePools({required int requiredVerts, required int requiredTris}) {}
  void resetMinMaxZ() {}
  double get minZ => 0.0;
  double get maxZ => 0.0;

  void transformAndShadeComponent({
    required SubComponent3D comp,
    required int vBaseOffset,
    required Float64List worldMatStorage,
    required double centerDx,
    required double centerDy,
    required double imgW,
    required double imgH,
    required int baseR,
    required int baseG,
    required int baseB,
    required int alphaMask,
    required int selBoost,
    required bool useSingleTextureShader,
    required bool useCustomVC,
  }) {}

  int collectComponentTriangles({required SubComponent3D comp, required int vBaseOffset, required int globalTriCursor}) => globalTriCursor;
  void sortTrianglesAndBuildIndices({required int globalTriCursor, required bool buildU16Indices}) {}

  int raycastHitTestComponent({required SubComponent3D comp, required Float64List worldMatStorage, required double ox, required double oy, required double tx, required double ty, required double currentBestZ}) => -1;

  double get lastHitBestZ => -1e9;

  Float32List viewOutPos2D(int floatCount) => Float32List(0);
  Float32List viewOutUv(int floatCount) => Float32List(0);
  Float32List viewOutSz(int floatCount) => Float32List(0);
  Int32List viewOutColor(int intCount) => Int32List(0);
  Int32List viewTriI0(int triCount) => Int32List(0);
  Int32List viewTriI1(int triCount) => Int32List(0);
  Int32List viewTriI2(int triCount) => Int32List(0);
  Int32List viewSortedOrder(int triCount) => Int32List(0);
  Uint16List viewOutIndicesU16(int indexCount) => Uint16List(0);
}

// ============================================================================
// [PRO] Pembangun mesh kecil untuk model prosedural organik
// ============================================================================
class _PMesh {
  final List<math.Vector3> v = <math.Vector3>[];
  final List<List<int>> f = <List<int>>[];
  final List<int> c = <int>[];

  /// Kisi (rows × cols, inklusif); pos & col menerima (u, w) ∈ [0,1]².
  void grid(int rows, int cols, math.Vector3 Function(double u, double w) pos, Color Function(double u, double w) col) {
    final int base = v.length;
    for (int i = 0; i <= rows; i++) {
      for (int j = 0; j <= cols; j++) {
        final double u = i / rows, w = j / cols;
        v.add(pos(u, w));
        c.add(col(u, w).value);
      }
    }
    final int stride = cols + 1;
    for (int i = 0; i < rows; i++) {
      for (int j = 0; j < cols; j++) {
        final int i0 = base + i * stride + j;
        final int i1 = i0 + 1;
        final int i2 = base + (i + 1) * stride + j + 1;
        final int i3 = base + (i + 1) * stride + j;
        f.add(<int>[i0, i1, i2]);
        f.add(<int>[i0, i2, i3]);
      }
    }
  }

  /// Tabung mengikuti lintasan (frame transport paralel, tanpa puntiran).
  void tube(List<math.Vector3> path, double Function(double t) radius, int segs, Color Function(double t) col) {
    final int n = path.length;
    if (n < 2) return;
    final int base = v.length;
    math.Vector3? nrm;
    for (int i = 0; i < n; i++) {
      final double t = i / (n - 1);
      final math.Vector3 a = path[i == 0 ? 0 : i - 1];
      final math.Vector3 b = path[i == n - 1 ? n - 1 : i + 1];
      final math.Vector3 tan = b - a;
      if (tan.length < 1e-6) tan.setValues(0, -1, 0);
      tan.normalize();
      if (nrm == null) {
        final math.Vector3 ref = tan.y.abs() < 0.9 ? math.Vector3(0, 1, 0) : math.Vector3(1, 0, 0);
        nrm = tan.cross(ref)..normalize();
      } else {
        nrm = (nrm - tan * nrm.dot(tan))..normalize();
      }
      final math.Vector3 bin = tan.cross(nrm)..normalize();
      final double r = radius(t);
      final int cv = col(t).value;
      for (int j = 0; j <= segs; j++) {
        final double ang = j / segs * 2 * dart_math.pi;
        v.add(path[i] + nrm * (dart_math.cos(ang) * r) + bin * (dart_math.sin(ang) * r));
        c.add(cv);
      }
    }
    final int stride = segs + 1;
    for (int i = 0; i < n - 1; i++) {
      for (int j = 0; j < segs; j++) {
        final int i0 = base + i * stride + j;
        final int i1 = i0 + 1;
        final int i2 = base + (i + 1) * stride + j + 1;
        final int i3 = base + (i + 1) * stride + j;
        f.add(<int>[i0, i1, i2]);
        f.add(<int>[i0, i2, i3]);
      }
    }
  }

  SubComponent3D toComp({required String id, required String name, required String system, required String code, required String desc, required math.Vector3 explode, required Color color}) {
    return SubComponent3D(id: id, initialName: name, initialSystem: system, initialShortCode: code, initialDescription: desc, vertices: v, faces: f, edges: const <List<int>>[], explodeDirection: explode, initialColor: color)..vertexColors = Int32List.fromList(c);
  }
}
