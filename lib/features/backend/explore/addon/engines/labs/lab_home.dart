// ============================================================================
// BERANDA LAB (dipakai semua lab bawaan)
// Menampilkan materi bawaan yang AKTIF (sesuai pengaturan superadmin:
// content_ids dari dokumen addon) per bab + Materi Tambahan dari paket
// (preset percobaan, model 3D, kuis). Membuka materi = tercatat sebagai progres.
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:skulhub/features/backend/explore/addon/widgets/addon_notify.dart';

import '../engine_api.dart';
import '../games/edu_games_engine.dart';
import '../games/game_kit.dart';
import 'lab_assets.dart';
import 'lab_catalog.dart';
import 'model3d_library.dart';
import 'scene/lab_scene_page.dart';
import 'wb/models/object_3d_models.dart';
import 'wb/modules/whiteboard/controllers/whiteboard_controller.dart';
import 'wb/modules/whiteboard/widgets/model3d_viewer.dart';
import 'wb/theme/board_theme.dart';

/// Gaya lembut lab: warna pastel, sudut membulat, bayangan halus, TANPA garis tepi.
class LabSoft {
  /// Diatur otomatis dari tema aplikasi oleh [LabSoftTheme] / [LabHome].
  static bool dark = false;

  /// Ikut tema aplikasi (ThemeController → MaterialApp.theme). Kecerahan latar
  /// ikut diperiksa, berjaga-jaga bila tema gelap tidak menyetel `brightness`.
  static void sync(BuildContext context) {
    dark = ProTokens.isDarkTheme(Theme.of(context));
    ProTokens.appDark = dark;
  }

  /// Permukaan kartu (putih / abu gelap).
  static Color get surface => dark ? const Color(0xFF1C2030) : Colors.white;

  /// Latar halaman dasar.
  static Color get base => dark ? const Color(0xFF12141C) : Colors.white;

  /// Campuran warna dengan permukaan (0 = permukaan, 1 = warna penuh).
  /// Di tema gelap porsi warnanya diredam supaya tidak menyilaukan.
  static Color tint(Color c, double amount) => Color.lerp(dark ? base : Colors.white, c, dark ? (amount * 0.85).clamp(0.0, 1.0) : amount)!;

  /// Warna teks yang serasi dengan warna aksen.
  static Color ink(Color c) => dark ? Color.lerp(const Color(0xFFF1F5F9), c, 0.22)! : Color.lerp(const Color(0xFF1F2937), c, 0.18)!;

  /// Teks sekunder.
  static Color get sub => dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  /// Garis rambut ala admin dashboard.
  static Color get line => dark ? Colors.white.withOpacity(0.07) : const Color(0xFF0F172A).withOpacity(0.08);

  /// Bayangan minimal (gaya admin) — [c] & [strength] dipertahankan demi kompatibilitas.
  static List<BoxShadow> shadow(Color c, [double strength = 0.10]) => [
        BoxShadow(color: Colors.black.withOpacity(dark ? 0.22 : 0.025), blurRadius: 12, offset: const Offset(0, 4)),
      ];

  static BoxDecoration card(Color c, {double tint = 0, double radius = 16}) => BoxDecoration(
        color: tint > 0 ? Color.lerp(surface, c, dark ? tint * 0.6 : tint * 0.6)! : surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: line),
        boxShadow: shadow(c),
      );
}

/// Tema bersih untuk halaman di dalam lab (alat kimia, Lab Matematika, Sejarah…):
/// latar putih (terang) / gelap (gelap), tombol solid & kontras, chip dan kartu
/// bergaris rambut ala admin dashboard.
class LabSoftTheme extends StatelessWidget {
  final Color color;
  final Widget child;
  const LabSoftTheme({super.key, required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    LabSoft.sync(context);
    final ThemeData base = Theme.of(context);
    final bool dk = LabSoft.dark;
    final Color bg = dk ? LabSoft.base : Colors.white;
    final Color field = dk ? const Color(0xFF1C2030) : const Color(0xFFF3F5F9);
    final Color text = dk ? const Color(0xFFF1F5F9) : const Color(0xFF111827);
    final OutlineInputBorder none = OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none);
    final RoundedRectangleBorder r12 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    const TextStyle btn = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
    return Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: bg,
        canvasColor: bg,
        colorScheme: base.colorScheme.copyWith(primary: color, surface: LabSoft.surface),
        appBarTheme: base.appBarTheme.copyWith(
          backgroundColor: bg,
          foregroundColor: text,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          titleTextStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: text),
        ),
        inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: field, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), border: none, enabledBorder: none, focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: color.withOpacity(0.6), width: 1.2)), disabledBorder: none, errorBorder: none, focusedErrorBorder: none),
        chipTheme: base.chipTheme.copyWith(
          side: BorderSide(color: LabSoft.line),
          shape: const StadiumBorder(),
          backgroundColor: LabSoft.surface,
          selectedColor: color,
          labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: text),
          secondaryLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
          checkmarkColor: Colors.white,
          showCheckmark: false,
        ),
        // tombol sekunder: putih bergaris tipis + teks berwarna (jelas di latar putih)
        outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(side: BorderSide(color: LabSoft.line), backgroundColor: LabSoft.surface, foregroundColor: dk ? Color.lerp(color, Colors.white, 0.35) : color, shape: r12, textStyle: btn, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11))),
        // tombol utama: warna solid
        filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white, elevation: 0, shape: r12, textStyle: btn, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11))),
        elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white, elevation: 0, shape: r12, textStyle: btn)),
        textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: dk ? Color.lerp(color, Colors.white, 0.35) : color, shape: r12, textStyle: btn)),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            side: MaterialStatePropertyAll(BorderSide(color: LabSoft.line)),
            shape: MaterialStatePropertyAll(r12),
            backgroundColor: MaterialStateProperty.resolveWith((s) => s.contains(MaterialState.selected) ? color : LabSoft.surface),
            foregroundColor: MaterialStateProperty.resolveWith((s) => s.contains(MaterialState.selected) ? Colors.white : text),
            textStyle: const MaterialStatePropertyAll(TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
          ),
        ),
        sliderTheme: base.sliderTheme.copyWith(
          activeTrackColor: color,
          inactiveTrackColor: color.withOpacity(0.18),
          thumbColor: color,
          overlayColor: color.withOpacity(0.14),
          trackHeight: 5,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
        ),
        switchTheme: SwitchThemeData(trackOutlineColor: const MaterialStatePropertyAll(Colors.transparent), thumbColor: MaterialStateProperty.resolveWith((s) => s.contains(MaterialState.selected) ? Colors.white : LabSoft.tint(color, 0.5)), trackColor: MaterialStateProperty.resolveWith((s) => s.contains(MaterialState.selected) ? color : LabSoft.tint(color, 0.18))),
        dividerTheme: DividerThemeData(color: LabSoft.line, thickness: 1),
        cardTheme: base.cardTheme.copyWith(elevation: 0, color: LabSoft.surface, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: LabSoft.line))),
        listTileTheme: base.listTileTheme.copyWith(titleTextStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: text), subtitleTextStyle: TextStyle(fontSize: 11.5, color: LabSoft.sub)),
      ),
      child: DefaultTextStyle.merge(style: TextStyle(color: text), child: child),
    );
  }
}

/// Kartu lembut untuk membungkus isi (tanpa garis tepi).
/// Pengganti setState untuk halaman lab.
///  • [mutate] mengubah data lalu memberi tahu pendengar (bukan setState).
///  • [reactive] membungkus bagian yang perlu dibangun ulang.
/// Kanvas/animasi sebaiknya tetap memakai CustomPainter(repaint: …) agar
/// hanya lukisan yang digambar ulang, bukan seluruh widget.
mixin ReactiveState<T extends StatefulWidget> on State<T> {
  final ValueNotifier<int> _reactiveRev = ValueNotifier<int>(0);

  /// Notifier yang bisa dipakai CustomPainter(repaint: changes).
  ValueListenable<int> get changes => _reactiveRev;

  void mutate([VoidCallback? change]) {
    change?.call();
    if (mounted) _reactiveRev.value++;
  }

  Widget reactive(WidgetBuilder builder) => ValueListenableBuilder<int>(valueListenable: _reactiveRev, builder: (c, _, __) => builder(c));

  @override
  void dispose() {
    _reactiveRev.dispose();
    super.dispose();
  }
}

class LabSoftCard extends StatelessWidget {
  final Color color;
  final Widget child;
  final EdgeInsets padding;
  final double tint;
  const LabSoftCard({super.key, required this.color, required this.child, this.padding = const EdgeInsets.all(16), this.tint = 0});
  @override
  Widget build(BuildContext context) => Container(padding: padding, decoration: LabSoft.card(color, tint: tint), child: child);
}

class LabSpec {
  final String engine, title, subtitle, emoji;
  final IconData icon;
  final Color color;
  final Map<String, Color> categoryColors;
  final Map<String, IconData> categoryIcons;
  const LabSpec({required this.engine, required this.title, required this.subtitle, required this.icon, required this.color, this.emoji = '🔬', this.categoryColors = const {}, this.categoryIcons = const {}});
}

typedef LabOpen = Future<void> Function(BuildContext context, WhiteboardController wb, LabItem item);

/// Pembuka "preset percobaan": [experiment] = id materi bawaan.
typedef LabOpenPreset = Future<void> Function(BuildContext context, WhiteboardController wb, String experiment, Map<String, dynamic> module);

class LabHome extends StatefulWidget {
  final AddonEngineContext ctx;
  final LabSpec spec;
  final LabOpen open;
  final LabOpenPreset? openPreset;

  /// Materi tambahan khusus engine (mis. history_event, territory, graph_preset). true = sudah ditangani.
  final Future<bool> Function(BuildContext context, WhiteboardController wb, Map<String, dynamic> module)? openCustom;
  const LabHome({super.key, required this.ctx, required this.spec, required this.open, this.openPreset, this.openCustom});

  @override
  State<LabHome> createState() => _LabHomeState();
}

class _LabHomeState extends State<LabHome> {
  late final List<LabItem> items = _items();
  late final WhiteboardController wb = WhiteboardController(
    visibleIds: items.map((i) => i.id).toSet(),
    assetBytes: widget.ctx.pack.asset,
    assetUrl: widget.ctx.pack.assetUrl,
  );
  late final Map<String, dynamic> _scores = Map<String, dynamic>.from(widget.ctx.scores);
  // state tanpa setState: hanya bagian yang mendengarkan yang dibangun ulang
  final ValueNotifier<String> _cat = ValueNotifier<String>('');
  final ValueNotifier<String> _q = ValueNotifier<String>('');
  final ValueNotifier<int> _rev = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    LabAssets.install();
    final String? first = widget.ctx.initialItem;
    if (first != null && first.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        Map<String, dynamic>? extra;
        for (final Map<String, dynamic> m in widget.ctx.pack.modules) {
          if (gStr(m['id']) == first && gStr(m['type']) != 'lab_item') extra = m;
        }
        if (extra != null) {
          await _openExtra(extra);
        } else {
          // dari jalur Paket Materi: daftar materi addon berisi id langkah, jadi cari di katalog lengkap
          final LabItem item = items.where((i) => i.id == first).firstOrNull ?? LabCatalog.of(widget.spec.engine).where((i) => i.id == first).firstOrNull ?? LabItem(first, first, '');
          await _openItem(item);
        }
        if (mounted) widget.ctx.onInitialItemClosed?.call();
      });
    }
  }

  List<LabItem> _items() {
    final List<LabItem> catalog = LabCatalog.of(widget.spec.engine);
    final List<String> ids = widget.ctx.addon.contentIds;
    if (ids.isEmpty) return catalog; // addon lama: semua materi bawaan
    final Map<String, LabItem> byId = {for (final LabItem i in catalog) i.id: i};
    final List<String> titles = widget.ctx.addon.contentPreview;
    final List<String> cats = widget.ctx.addon.contentCategories;
    final Set<String> pkg = widget.ctx.addon.packageIds.toSet();
    final List<LabItem> out = [
      for (int i = 0; i < ids.length; i++)
        if (!pkg.contains(ids[i]) && (i >= cats.length || cats[i] != 'Materi Tambahan'))
          byId[ids[i]] ?? LabItem(ids[i], i < titles.length ? titles[i] : ids[i], i < cats.length ? cats[i] : 'Lainnya'),
    ];
    // inti lab selalu ada, di posisi sesuai urutan katalog
    final Set<String> have = out.map((i) => i.id).toSet();
    for (final String id in LabCatalog.coreOf(widget.spec.engine)) {
      if (have.contains(id) || byId[id] == null) continue;
      final int at = catalog.indexWhere((c) => c.id == id);
      final int pos = out.indexWhere((o) => catalog.indexWhere((c) => c.id == o.id) > at);
      if (pos < 0) {
        out.add(byId[id]!);
      } else {
        out.insert(pos, byId[id]!);
      }
    }
    return out;
  }

  List<Map<String, dynamic>> get extras => widget.ctx.pack.modules;

  /// Kelompok materi tambahan (tersaring pencarian [q]).
  Map<String, List<Map<String, dynamic>>> _extraGroups(String q) {
    final String other = items.isEmpty ? 'Percobaan' : 'Materi Tambahan dari Guru';
    final Map<String, List<Map<String, dynamic>>> out = <String, List<Map<String, dynamic>>>{};
    for (final Map<String, dynamic> m in extras) {
      if (q.isNotEmpty && !gStr(m['title'], gStr(m['id'])).toLowerCase().contains(q)) continue;
      final String cat = gStr(m['type']) == 'lab_scene' && gStr(m['category']).isNotEmpty ? gStr(m['category']) : other;
      out.putIfAbsent(cat, () => <Map<String, dynamic>>[]).add(m);
    }
    return out;
  }

  void _touch(String key) {
    final Map<String, dynamic> prev = Map<String, dynamic>.from(_scores[key] as Map? ?? const {});
    _scores[key] = {...prev, 'best': 1, 'total': 1, 'played': gInt(prev['played'], 0) + 1};
    widget.ctx.onScore(key, 1, 1);
  }

  Future<void> _openItem(LabItem i) async {
    _touch(i.id);
    wb.context = context;
    wb.initialParams = const <String, double>{};
    await widget.open(context, wb, i);
    _rev.value++;
  }

  Color _catColor(String c) => widget.spec.categoryColors[c] ?? widget.spec.color;

  @override
  void dispose() {
    _cat.dispose();
    _q.dispose();
    _rev.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    wb.context = context;
    LabSoft.sync(context);
    final LabSpec s = widget.spec;
    final List<String> cats = <String>[];
    for (final LabItem i in items) {
      if (!cats.contains(i.category)) cats.add(i.category);
    }
    return AnimatedBuilder(
      animation: Listenable.merge([_cat, _q, _rev]),
      builder: (context, _) => _body(s, cats),
    );
  }

  Widget _body(LabSpec s, List<String> cats) {
    final String q = _q.value.trim().toLowerCase();
    final String cat = _cat.value;
    final List<LabItem> shown = items.where((i) => (cat.isEmpty || i.category == cat) && (q.isEmpty || i.title.toLowerCase().contains(q))).toList();
    // progres: materi bawaan + materi tambahan yang sudah dibuka
    final int total = items.length + extras.length;
    final int done = items.where((i) => _scores.containsKey(i.id)).length + extras.where((m) => _scores.containsKey(gStr(m['id']))).length;
    final double prog = total == 0 ? 0 : done / total;
    return LayoutBuilder(builder: (context, box) {
      final bool list = box.maxWidth < 640; // HP → daftar; tablet/desktop → grid ringkas
      final double hp = list ? 12 : 20;
      return ColoredBox(
        color: LabSoft.dark ? LabSoft.base : const Color(0xFFF7F8FB),
        child: CustomScrollView(slivers: [
          // ---------------------------------------------------------- ringkasan (judul sudah ada di header atas)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hp, 8, hp, 8),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: LabSoft.card(s.color, tint: 0.08, radius: 16),
                child: Row(children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(color: LabSoft.tint(s.color, 0.16), borderRadius: BorderRadius.circular(11)),
                    child: Icon(s.icon, color: s.color, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: LabSoft.sub, fontSize: 11.5)),
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(value: prog, minHeight: 4, color: s.color, backgroundColor: LabSoft.tint(s.color, 0.12)),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Text('$done/$total', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: LabSoft.ink(s.color))),
                ]),
              ),
            ),
          ),
          // ---------------------------------------------------------- cari
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hp, 0, hp, 2),
              child: Container(
                height: 40,
                decoration: BoxDecoration(color: LabSoft.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: LabSoft.line)),
                child: TextField(
                  style: TextStyle(fontSize: 13, color: LabSoft.ink(s.color)),
                  textAlignVertical: TextAlignVertical.center,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    prefixIcon: Icon(Icons.search_rounded, color: LabSoft.sub, size: 18),
                    prefixIconConstraints: const BoxConstraints(minWidth: 38),
                    hintText: 'Cari materi…',
                    hintStyle: TextStyle(fontSize: 12.5, color: LabSoft.sub),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onChanged: (v) => _q.value = v,
                ),
              ),
            ),
          ),
          // ---------------------------------------------------------- pustaka model 3D (Biologi, Fisika, Kimia)
          if (q.isEmpty && const {'bio_lab', 'physics_sim', 'chem_lab'}.contains(s.engine))
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(hp, 8, hp, 0),
                child: Material(
                  color: LabSoft.surface,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Model3DLibrary.open(context, wb, engine: s.engine, accent: s.color, teacher: extras.where((m) => gStr(m['type']) == 'model_3d').toList()),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                      child: Row(children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(color: LabSoft.tint(s.color, 0.14), borderRadius: BorderRadius.circular(11)),
                          child: Icon(Icons.view_in_ar_rounded, size: 18, color: s.color),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Pustaka Model 3D', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: LabSoft.ink(s.color))),
                            Text('Organ, sel, DNA, atom, tata surya — putar, perbesar, urai', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: LabSoft.sub)),
                          ]),
                        ),
                        Icon(Icons.chevron_right_rounded, color: LabSoft.sub),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          // ---------------------------------------------------------- bab
          if (cats.length > 1)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 44,
                child: ListView(scrollDirection: Axis.horizontal, padding: EdgeInsets.fromLTRB(hp, 8, hp, 4), children: [
                  _pill('Semua', cat.isEmpty, s.color, () => _cat.value = ''),
                  for (final String c in cats) _pill(c, cat == c, _catColor(c), () => _cat.value = cat == c ? '' : c, icon: s.categoryIcons[c]),
                ]),
              ),
            ),
          if (shown.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(child: Text('Materi tidak ditemukan', style: TextStyle(fontSize: 12.5, color: LabSoft.sub))),
              ),
            ),
          for (final String c in cats)
            if (shown.any((i) => i.category == c)) ...[
              SliverToBoxAdapter(child: _sectionTitle(c, shown.where((i) => i.category == c).length, hp)),
              if (list)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: hp),
                    child: _group([for (final LabItem i in shown.where((i) => i.category == c)) _row(i)]),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: hp),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 300, mainAxisExtent: 64, mainAxisSpacing: 8, crossAxisSpacing: 8),
                    delegate: SliverChildListDelegate([for (final LabItem i in shown.where((i) => i.category == c)) _card(i)]),
                  ),
                ),
            ],
          // materi tambahan: percobaan dinamis dikelompokkan per "category", sisanya satu kelompok
          for (final MapEntry<String, List<Map<String, dynamic>>> g in _extraGroups(q).entries) ...[
            SliverToBoxAdapter(child: _sectionTitle(g.key, g.value.length, hp, icon: Icons.auto_awesome_rounded, color: s.color)),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: hp),
                child: list ? _group([for (final Map<String, dynamic> m in g.value) _extraTile(m)]) : Wrap(spacing: 8, runSpacing: 8, children: [for (final Map<String, dynamic> m in g.value) SizedBox(width: 300, child: _group([_extraTile(m)]))]),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ]),
      );
    });
  }

  Widget _sectionTitle(String c, int n, double hp, {IconData? icon, Color? color}) {
    final Color col = color ?? _catColor(c);
    return Padding(
      padding: EdgeInsets.fromLTRB(hp + 4, 14, hp, 6),
      child: Row(children: [
        Icon(icon ?? widget.spec.categoryIcons[c] ?? Icons.folder_open_rounded, size: 14, color: col),
        const SizedBox(width: 6),
        Flexible(child: Text(c, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: LabSoft.ink(col)))),
        const SizedBox(width: 6),
        Text('$n', style: TextStyle(fontSize: 11.5, color: LabSoft.sub)),
      ]),
    );
  }

  /// Kartu berkelompok: beberapa baris dalam satu kartu, dipisah garis tipis.
  Widget _group(List<Widget> rows) => Container(
        decoration: BoxDecoration(color: LabSoft.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: LabSoft.line), boxShadow: LabSoft.shadow(widget.spec.color, 0.05)),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: Column(children: [
            for (int k = 0; k < rows.length; k++) ...[
              if (k > 0) Divider(height: 1, thickness: 0.6, indent: 56, color: LabSoft.tint(LabSoft.sub, 0.18)),
              rows[k],
            ],
          ]),
        ),
      );

  Widget _pill(String label, bool sel, Color c, VoidCallback onTap, {IconData? icon}) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: sel ? c : LabSoft.surface, borderRadius: BorderRadius.circular(20), border: sel ? null : Border.all(color: LabSoft.line)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 13, color: sel ? Colors.white : c), const SizedBox(width: 5)],
              Text(label, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: sel ? Colors.white : LabSoft.ink(c))),
            ]),
          ),
        ),
      );

  Widget _status(bool seen, Color c) => seen
      ? const Icon(Icons.check_circle_rounded, size: 18, color: GameColors.good)
      : Icon(Icons.chevron_right_rounded, size: 20, color: LabSoft.tint(LabSoft.sub, 0.7));

  Widget _leading(IconData icon, Color c) => Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(color: LabSoft.tint(c, 0.14), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: c, size: 17),
      );

  /// Baris daftar (HP).
  Widget _row(LabItem i) {
    final Color c = _catColor(i.category);
    final bool seen = _scores.containsKey(i.id);
    return InkWell(
      onTap: () => _openItem(i),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(children: [
          _leading(widget.spec.categoryIcons[i.category] ?? widget.spec.icon, c),
          const SizedBox(width: 12),
          Expanded(child: Text(i.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13, height: 1.3, color: LabSoft.ink(c)))),
          const SizedBox(width: 8),
          _status(seen, c),
        ]),
      ),
    );
  }

  /// Kartu ringkas (tablet/desktop).
  Widget _card(LabItem i) {
    final Color c = _catColor(i.category);
    final bool seen = _scores.containsKey(i.id);
    return Container(
      decoration: BoxDecoration(color: LabSoft.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: LabSoft.line), boxShadow: LabSoft.shadow(c, 0.05)),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _openItem(i),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              _leading(widget.spec.categoryIcons[i.category] ?? widget.spec.icon, c),
              const SizedBox(width: 10),
              Expanded(child: Text(i.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12.5, height: 1.3, color: LabSoft.ink(c)))),
              const SizedBox(width: 6),
              _status(seen, c),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _extraTile(Map<String, dynamic> m) {
    final String type = gStr(m['type']);
    final (IconData ic, String label) = switch (type) {
      'experiment_preset' => (Icons.science_outlined, 'Preset percobaan'),
      'lab_scene' => (Icons.science_rounded, 'Percobaan'),
      'model_3d' => (Icons.view_in_ar_rounded, 'Model 3D'),
      'quiz_set' => (Icons.quiz_outlined, 'Kuis'),
      'graph_preset' => (Icons.show_chart_rounded, 'Grafik'),
      'history_event' => (Icons.event_note_rounded, 'Peristiwa'),
      'territory' => (Icons.map_outlined, 'Wilayah'),
      _ => (Icons.extension_outlined, type),
    };
    final String id = gStr(m['id']);
    final bool seen = _scores.containsKey(id);
    final Color c = widget.spec.color;
    final String sub = gStr(m['objective'] ?? m['description']);
    return InkWell(
      onTap: () => _openExtra(m),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(children: [
          _leading(ic, c),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(gStr(m['title'], id), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: LabSoft.ink(c))),
              const SizedBox(height: 1),
              Text(sub.isEmpty ? label : '$label · $sub', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: LabSoft.sub)),
            ]),
          ),
          const SizedBox(width: 8),
          _status(seen, c),
        ]),
      ),
    );
  }

  Future<void> _openExtra(Map<String, dynamic> m) async {
    final String type = gStr(m['type']);
    final String id = gStr(m['id']);
    wb.context = context;
    switch (type) {
      case 'quiz_set':
        final GameDef? d = EduGames.of('quiz');
        if (d != null) await GamePlayPage.open(context, def: d, data: m, pack: widget.ctx.pack, onOutcome: (o) => widget.ctx.onScore(id, o.score, o.total));
        break;
      case 'model_3d':
        _touch(id);
        await openModelViewer(context, wb, [
          Remote3DModelEntry(id: id, title: gStr(m['title'], id), subtitle: gStr(m['description']), category: 'Materi Tambahan', url: gStr(m['glb'])),
        ], accent: widget.spec.color, info: m);
        break;
      case 'lab_scene':
        _touch(id);
        await LabScenePage.open(context, module: m, pack: widget.ctx.pack, accent: m['accent'] == null ? widget.spec.color : null);
        if (mounted) await _offerQuiz(m, id);
        break;
      case 'experiment_preset':
        if (widget.openPreset == null) break;
        final bool go = await _presetIntro(m);
        if (!go || !mounted) break;
        _touch(id);
        final Map<String, double> params = <String, double>{};
        final dynamic p = m['params'];
        if (p is Map) {
          p.forEach((k, v) {
            if (v is num) params['$k'] = v.toDouble();
          });
        }
        wb.initialParams = params;
        await widget.openPreset!(context, wb, gStr(m['experiment']), m);
        wb.initialParams = const <String, double>{};
        if (mounted) await _offerQuiz(m, id);
        break;
      default:
        if (widget.openCustom != null && await widget.openCustom!(context, wb, m)) {
          _touch(id);
        } else if (mounted) {
          LabToast.show(context, 'Materi "$type" belum didukung versi aplikasi ini.');
        }
    }
    _rev.value++;
  }

  /// Setelah percobaan ditutup: tawarkan kuis bila modul punya "quiz".
  Future<void> _offerQuiz(Map<String, dynamic> m, String id) async {
    final List<GameQuestion> qs = GameQuestion.list(m['quiz']);
    if (qs.isEmpty || !mounted) return;
    final bool quiz = await AddonDialog.confirm(
      context,
      title: 'Uji pemahaman',
      message: 'Ada ${qs.length} soal tentang percobaan ini. Kerjakan sekarang?',
      confirmText: 'Kerjakan',
      cancelText: 'Nanti',
      icon: Icons.quiz_rounded,
      color: widget.spec.color,
    );
    final GameDef? d = EduGames.of('quiz');
    if (quiz && d != null && mounted) {
      await GamePlayPage.open(context, def: d, data: {'title': 'Kuis: ${gStr(m['title'])}', 'questions': m['quiz']}, pack: widget.ctx.pack, onOutcome: (o) => widget.ctx.onScore('$id:quiz', o.score, o.total));
    }
  }

  Future<bool> _presetIntro(Map<String, dynamic> m) async {
    final List<String> steps = gStrs(m['steps']);
    final String obj = gStr(m['objective']);
    final String theory = gStr(m['theory_md'] ?? m['theory']);
    return await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (c) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.8),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
                Text(gStr(m['title']), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                if (obj.isNotEmpty) ...[const SizedBox(height: 12), const Text('Tujuan', style: TextStyle(fontWeight: FontWeight.w600)), Text(obj)],
                if (theory.isNotEmpty) ...[const SizedBox(height: 12), const Text('Dasar teori', style: TextStyle(fontWeight: FontWeight.w600)), Text(theory, style: const TextStyle(height: 1.45))],
                if (steps.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text('Langkah kerja', style: TextStyle(fontWeight: FontWeight.w600)),
                  for (int i = 0; i < steps.length; i++) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${i + 1}. ${steps[i]}')),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(onPressed: () => Navigator.pop(c, true), icon: const Icon(Icons.play_arrow_rounded), label: const Text('Mulai percobaan')),
              ]),
            ),
          ),
        ) ??
        false;
  }
}

/// Penampil model 3D layar penuh (anatomi, model GLB dari guru).
Future<void> openModelViewer(BuildContext context, WhiteboardController wb, List<Remote3DModelEntry> entries, {Color accent = const Color(0xFF10B981), String? initialId, Map<String, dynamic>? info, bool pickFile = false}) {
  return Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (ctx) {
      wb.context = ctx;
      final BoardTheme t = ProTokens.t;
      final List<Map<String, dynamic>> parts = gMaps(info?['parts']);
      return Theme(
        data: ProTokens.materialTheme(t),
        child: Scaffold(
          appBar: AppBar(title: Text(info != null ? gStr(info['title'], 'Model 3D') : (pickFile ? 'Model dari perangkat' : 'Model 3D'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
          body: Column(children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Model3DViewer(controller: wb, entries: entries, initialId: pickFile ? null : (initialId ?? (entries.isNotEmpty ? entries.first.id : null)), accent: accent, pickOnOpen: pickFile),
              ),
            ),
            if (parts.isNotEmpty || gStr(info?['credit']).isNotEmpty)
              Container(
                constraints: const BoxConstraints(maxHeight: 160),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                child: SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final Map<String, dynamic> p in parts) Text('• ${gStr(p['name'])} — ${gStr(p['role'])}'),
                    if (gStr(info?['credit']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Sumber: ${gStr(info?['credit'])}', style: TextStyle(fontSize: 11, color: LabSoft.sub))),
                  ]),
                ),
              ),
          ]),
        ),
      );
    },
  ));
}
