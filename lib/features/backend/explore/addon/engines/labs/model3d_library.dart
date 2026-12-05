// ============================================================================
// PUSTAKA MODEL 3D
// Semua model GLB / model 3D bawaan yang bisa dibuka di penampil lab:
// organ BodyParts3D, model katalog (neuron, jantung, paru-paru, DNA, …),
// atom & tata surya, model GLB dari guru (materi "model_3d"), dan file .glb
// dari perangkat. Dikelompokkan, bisa dicari, ketuk → penampil 3D.
// Tanpa setState: pencarian & kelompok memakai ValueNotifier.
// ============================================================================

import 'package:material_ui/material_ui.dart';

import '../games/game_kit.dart';
import 'lab_home.dart';
import 'wb/models/anatomy_models.dart';
import 'wb/models/object_3d_models.dart';
import 'wb/modules/whiteboard/controllers/whiteboard_controller.dart';

class Model3DLibrary {
  Model3DLibrary._();

  static const String groupBody = 'Tubuh Manusia';
  static const String groupCell = 'Sel & Molekuler';
  static const String groupChem = 'Kimia';
  static const String groupPhys = 'Fisika & Astronomi';
  static const String groupEarth = 'Bumi';
  static const String groupTeacher = 'Dari guru';

  /// Judul berbahasa Indonesia untuk model katalog berbahasa Inggris.
  static const Map<String, String> _titles = {
    'brain-with-spinal-cord': 'Otak & Sumsum Tulang Belakang',
    'cranial-nerves-under-the-brain': 'Saraf Kranial',
    'digestive-tract': 'Saluran Pencernaan',
    'ear-anatomy-model': 'Telinga',
    'enlarged-neuron-cell': 'Sel Saraf (Neuron)',
    'full-body-muscular-system-superficial-layer': 'Otot Rangka Seluruh Tubuh',
    'full-body-peripheral-nervous-system-figure': 'Sistem Saraf Tepi',
    'heart-with-major-blood-vessels': 'Jantung & Pembuluh Besar',
    'lungs-with-trachea-respiratory-system': 'Paru-paru & Trakea',
    'urinary-system-with-kidneys': 'Ginjal & Saluran Kemih',
    '03_dna_double_helix': 'DNA Heliks Ganda',
    'paramecium_3d': 'Paramecium',
  };

  /// Model yang tidak cocok untuk penampil (butuh papan/animasi khusus).
  static const Set<String> _skip = {'earth_history_globe'};

  static String groupOf(Remote3DModelEntry e) {
    final String c = e.category.toLowerCase();
    if (c == 'materi tambahan' || c == groupTeacher.toLowerCase()) return groupTeacher;
    if (c.contains('kimia') || c.contains('atom')) return groupChem;
    if (c.contains('fisika') || c.contains('astronomi')) return groupPhys;
    if (c.contains('bumi') || c.contains('geograf') || c.contains('geolog')) return groupEarth;
    if (c.contains('protista') || c.contains('cell') || c.contains('sel ') || c.contains('mikro') || c.contains('molekul') || e.id.contains('dna') || e.id.contains('neuron')) return groupCell;
    return groupBody;
  }

  static IconData iconOf(String group) => switch (group) {
        groupBody => Icons.accessibility_new_rounded,
        groupCell => Icons.biotech_rounded,
        groupChem => Icons.bubble_chart_rounded,
        groupPhys => Icons.public_rounded,
        groupEarth => Icons.landscape_rounded,
        _ => Icons.school_rounded,
      };

  static String titleOf(Remote3DModelEntry e) {
    final String? t = _titles[e.id];
    if (t != null) return t;
    String s = e.title.replaceAll(' (.GLB)', '').replaceAll('(Kartu Pengetahuan 3D)', '').trim();
    final int dash = s.indexOf(' — ');
    if (dash > 0 && dash < 40) s = s.substring(0, dash);
    if (s.startsWith('Biologi Molekuler: ')) s = s.substring('Biologi Molekuler: '.length);
    if (s.startsWith('Fisika & Astronomi: ')) s = s.substring('Fisika & Astronomi: '.length);
    return s;
  }

  static Remote3DModelEntry _named(Remote3DModelEntry e) =>
      Remote3DModelEntry(id: e.id, title: titleOf(e), subtitle: e.subtitle, category: e.category, url: e.url, mirrorUrl: e.mirrorUrl, format: e.format);

  /// Semua model (tanpa duplikat), judul sudah diterjemahkan.
  static List<Remote3DModelEntry> all({List<Map<String, dynamic>> teacher = const []}) {
    final List<Remote3DModelEntry> out = <Remote3DModelEntry>[];
    final Set<String> seen = <String>{};
    void add(Remote3DModelEntry e) {
      if (_skip.contains(e.id) || !seen.add(e.id)) return;
      out.add(_named(e));
    }

    for (final Map<String, dynamic> m in teacher) {
      final String url = gStr(m['glb'] ?? m['src'] ?? m['url']);
      if (url.isEmpty) continue;
      add(Remote3DModelEntry(id: gStr(m['id']), title: gStr(m['title'], gStr(m['id'])), subtitle: gStr(m['description']), category: groupTeacher, url: url));
    }
    for (final Remote3DModelEntry e in AnatomyModels.entries) {
      add(e);
    }
    for (final Remote3DModelEntry e in default3DModelDefaults) {
      add(e);
    }
    return out;
  }

  /// Urutan kelompok; kelompok mapel lab ditaruh paling depan.
  static List<String> groupsFor(String engine) {
    const List<String> base = [groupTeacher, groupBody, groupCell, groupChem, groupPhys, groupEarth];
    final String first = switch (engine) {
      'chem_lab' => groupChem,
      'physics_sim' => groupPhys,
      _ => groupBody,
    };
    return [groupTeacher, first, ...base.where((g) => g != first && g != groupTeacher)];
  }

  /// Buka pustaka. [engine] menentukan kelompok yang tampil lebih dulu.
  static Future<void> open(BuildContext context, WhiteboardController wb, {required String engine, Color accent = const Color(0xFF10B981), List<Map<String, dynamic>> teacher = const []}) {
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LabSoftTheme(color: accent, child: _LibraryPage(wb: wb, engine: engine, accent: accent, entries: all(teacher: teacher))),
    ));
  }
}

class _LibraryPage extends StatefulWidget {
  final WhiteboardController wb;
  final String engine;
  final Color accent;
  final List<Remote3DModelEntry> entries;
  const _LibraryPage({required this.wb, required this.engine, required this.accent, required this.entries});

  @override
  State<_LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<_LibraryPage> {
  final ValueNotifier<String> _q = ValueNotifier<String>('');
  final ValueNotifier<String> _group = ValueNotifier<String>('');

  @override
  void dispose() {
    _q.dispose();
    _group.dispose();
    super.dispose();
  }

  List<String> get _groups {
    final Set<String> present = {for (final Remote3DModelEntry e in widget.entries) Model3DLibrary.groupOf(e)};
    return Model3DLibrary.groupsFor(widget.engine).where(present.contains).toList();
  }

  void _openModel(Remote3DModelEntry e) {
    // daftar di penampil = model sekelompok, supaya mudah berpindah
    final String g = Model3DLibrary.groupOf(e);
    final List<Remote3DModelEntry> same = widget.entries.where((x) => Model3DLibrary.groupOf(x) == g).toList();
    openModelViewer(context, widget.wb, same, accent: widget.accent, initialId: e.id);
  }

  void _openFile() {
    openModelViewer(context, widget.wb, const <Remote3DModelEntry>[], accent: widget.accent, pickFile: true);
  }

  @override
  Widget build(BuildContext context) {
    LabSoft.sync(context);
    final Color c = widget.accent;
    return Scaffold(
      backgroundColor: LabSoft.dark ? LabSoft.base : const Color(0xFFF7F8FB),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Pustaka Model 3D', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: LabSoft.ink(c))),
      ),
      body: SafeArea(
        top: false,
        child: ValueListenableBuilder<String>(
          valueListenable: _group,
          builder: (context, group, _) => ValueListenableBuilder<String>(
            valueListenable: _q,
            builder: (context, q, __) {
              final String qq = q.trim().toLowerCase();
              final List<String> groups = _groups;
              final List<Remote3DModelEntry> shown = widget.entries
                  .where((e) => (group.isEmpty || Model3DLibrary.groupOf(e) == group) && (qq.isEmpty || e.title.toLowerCase().contains(qq) || e.subtitle.toLowerCase().contains(qq)))
                  .toList();
              return ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 24), children: [
                // cari
                Container(
                  height: 40,
                  decoration: BoxDecoration(color: LabSoft.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: LabSoft.line)),
                  child: TextField(
                    style: TextStyle(fontSize: 13, color: LabSoft.ink(c)),
                    textAlignVertical: TextAlignVertical.center,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      filled: false,
                      prefixIcon: Icon(Icons.search_rounded, color: LabSoft.sub, size: 18),
                      prefixIconConstraints: const BoxConstraints(minWidth: 38),
                      hintText: 'Cari model: jantung, DNA, atom…',
                      hintStyle: TextStyle(fontSize: 12.5, color: LabSoft.sub),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                    onChanged: (v) => _q.value = v,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 34,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    _chip('Semua', group.isEmpty, () => _group.value = ''),
                    for (final String g in groups) _chip(g, group == g, () => _group.value = group == g ? '' : g, icon: Model3DLibrary.iconOf(g)),
                  ]),
                ),
                const SizedBox(height: 10),
                if (widget.wb.canPickFiles && qq.isEmpty)
                  _tile(
                    icon: Icons.folder_open_rounded,
                    title: 'Buka file dari perangkat',
                    subtitle: 'File .glb, .gltf (satu file), atau .obj',
                    color: c,
                    onTap: _openFile,
                  ),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: Text('Model tidak ditemukan', style: TextStyle(fontSize: 12.5, color: LabSoft.sub))),
                  ),
                for (final String g in groups)
                  if (shown.any((e) => Model3DLibrary.groupOf(e) == g)) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
                      child: Text(g, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: LabSoft.ink(c))),
                    ),
                    for (final Remote3DModelEntry e in shown.where((e) => Model3DLibrary.groupOf(e) == g))
                      _tile(
                        icon: Model3DLibrary.iconOf(g),
                        title: e.title,
                        subtitle: e.subtitle,
                        color: c,
                        onTap: () => _openModel(e),
                      ),
                  ],
              ]);
            },
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, bool on, VoidCallback onTap, {IconData? icon}) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: on ? widget.accent : LabSoft.tint(widget.accent, 0.08), borderRadius: BorderRadius.circular(17)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 14, color: on ? Colors.white : LabSoft.ink(widget.accent)), const SizedBox(width: 5)],
              Text(label, style: TextStyle(fontSize: 12, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? Colors.white : LabSoft.ink(widget.accent))),
            ]),
          ),
        ),
      );

  Widget _tile({required IconData icon, required String title, required String subtitle, required Color color, required VoidCallback onTap}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: LabSoft.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              child: Row(children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: LabSoft.tint(color, 0.14), borderRadius: BorderRadius.circular(11)),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: LabSoft.ink(color))),
                    if (subtitle.isNotEmpty) Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, height: 1.35, color: LabSoft.sub)),
                  ]),
                ),
                Icon(Icons.view_in_ar_rounded, size: 18, color: LabSoft.sub),
              ]),
            ),
          ),
        ),
      );
}
