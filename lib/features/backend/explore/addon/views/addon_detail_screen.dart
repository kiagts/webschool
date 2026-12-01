// ============================================================================
// DETAIL ADDON — modern & lembut, mendukung tema gelap, responsif.
//  • HP      : lembar hampir layar penuh (96%), tombol utama menempel di bawah.
//  • Tablet+ : panel besar dua kolom (info & tombol kiri, isi tab kanan).
//  • Halaman : tetap bisa dibuka sebagai halaman biasa (tautan langsung).
// ============================================================================

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';

import '../controllers/addon_detail_controller.dart';
import '../services/addon_manager.dart';
import '../widgets/addon_card.dart';

enum AddonDetailPresentation { page, sheet, dialog }

class AddonDetailScreen extends StatefulWidget {
  final String addonId;
  final AddonDetailPresentation presentation;
  const AddonDetailScreen({super.key, required this.addonId, this.presentation = AddonDetailPresentation.page});

  @override
  State<AddonDetailScreen> createState() => _AddonDetailScreenState();
}

class _AddonDetailScreenState extends State<AddonDetailScreen> {
  late final AddonDetailController controller;
  final RxInt _tab = 0.obs;

  bool get _sheet => widget.presentation == AddonDetailPresentation.sheet;
  bool get _framed => widget.presentation != AddonDetailPresentation.page;

  @override
  void initState() {
    super.initState();
    controller = Get.put(AddonDetailController(addonId: widget.addonId), tag: 'addon_${widget.addonId}');
  }

  @override
  void dispose() {
    Get.delete<AddonDetailController>(tag: 'addon_${widget.addonId}');
    super.dispose();
  }

  void _close() {
    if (_framed) {
      Navigator.of(context).maybePop();
    } else {
      context.canPop() ? context.pop() : context.go(AppUrl.explore);
    }
  }

  // ======================================================================= build
  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    final Widget body = Obx(() {
      if (controller.isLoading.value) return _loading(ui);
      final AddonModel? a = controller.addon.value;
      if (a == null) return _notFound(ui);
      return LayoutBuilder(builder: (context, c) => c.maxWidth >= 860 ? _wide(a, ui) : _narrow(a, ui));
    });

    final Widget framed = Material(
      color: ui.bg,
      clipBehavior: Clip.antiAlias,
      borderRadius: _sheet ? const BorderRadius.vertical(top: Radius.circular(30)) : (_framed ? BorderRadius.circular(30) : BorderRadius.zero),
      child: Column(
        children: [
          if (_sheet)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 2),
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(color: ui.surface3, borderRadius: BorderRadius.circular(3)),
              ),
            ),
          Expanded(child: body),
        ],
      ),
    );
    if (_framed) return framed;
    return Scaffold(
      backgroundColor: ui.bg,
      body: SafeArea(bottom: false, child: framed),
    );
  }

  // ---------------------------------------------------------------- HP: satu kolom + tombol menempel
  Widget _narrow(AddonModel a, AddonUi ui) {
    final double bottomInset = MediaQuery.of(context).padding.bottom;
    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: _cover(a, ui, aspect: 16 / 10),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 0), child: _titleBlock(a, ui)),
            ),
            SliverToBoxAdapter(
              child: Padding(padding: const EdgeInsets.fromLTRB(14, 18, 14, 0), child: _stats(a, ui, columns: 4)),
            ),
            SliverToBoxAdapter(
              child: Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 0), child: _progress(ui)),
            ),
            SliverToBoxAdapter(
              child: Padding(padding: const EdgeInsets.fromLTRB(14, 6, 14, 0), child: _secondaryActions(a, ui)),
            ),
            SliverToBoxAdapter(
              child: Padding(padding: const EdgeInsets.fromLTRB(14, 18, 14, 0), child: _tabs(ui)),
            ),
            SliverToBoxAdapter(
              child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 0), child: Obx(() => _tabBody(a, ui))),
            ),
            SliverToBoxAdapter(child: SizedBox(height: 130 + bottomInset)),
          ],
        ),
        // tombol utama menempel di bawah
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(14, 22, 14, 14 + bottomInset),
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ui.bg.withOpacity(0), ui.bg.withOpacity(0.92), ui.bg], stops: const [0, 0.35, 1]),
            ),
            child: _primary(a, ui),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- tablet/desktop: dua kolom
  Widget _wide(AddonModel a, AddonUi ui) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 400,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 22, 12, 22),
            children: [
              _cover(a, ui, aspect: 4 / 3),
              const SizedBox(height: 20),
              _titleBlock(a, ui),
              const SizedBox(height: 18),
              _stats(a, ui, columns: 2),
              const SizedBox(height: 12),
              _progress(ui),
              const SizedBox(height: 14),
              _primary(a, ui),
              const SizedBox(height: 8),
              _secondaryActions(a, ui),
            ],
          ),
        ),
        Expanded(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 22, 22, 0),
                child: Row(
                  children: [
                    Expanded(child: _tabs(ui)),
                    const SizedBox(width: 12),
                    AddonCircleButton(icon: _framed ? Icons.close_rounded : Remix.arrow_left_s_line, onTap: _close, tooltip: 'Tutup'),
                  ],
                ),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(12, 16, 22, 28), children: [Obx(() => _tabBody(a, ui))]),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- sampul
  Widget _cover(AddonModel a, AddonUi ui, {required double aspect}) {
    final Color sc = AddonSubjectStyle.color(a.subject);
    final bool wide = aspect < 1.5;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [BoxShadow(color: sc.withOpacity(ui.dark ? 0.25 : 0.30), blurRadius: 30, offset: const Offset(0, 14))],
      ),
      child: AspectRatio(
        aspectRatio: aspect,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AddonCover(item: a, radius: 26, iconSize: 56),
            // gelap lembut di bawah agar label terbaca
            ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withOpacity(0.18), Colors.transparent, Colors.black.withOpacity(0.35)], stops: const [0, 0.45, 1]),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              child: AddonPill(AddonKind.label(a.type), color: Colors.black.withOpacity(0.35), icon: AddonSubjectStyle.typeIcon(a), solid: true),
            ),
            if (!wide)
              Positioned(
                top: 10,
                right: 10,
                child: AddonCircleButton(icon: _framed ? Icons.close_rounded : Remix.arrow_left_s_line, onTap: _close, onImage: true, tooltip: 'Tutup'),
              ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- judul
  Widget _titleBlock(AddonModel a, AddonUi ui) {
    final Color sc = AddonSubjectStyle.color(a.subject);
    final AddonManager mgr = controller.manager;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          a.title ?? 'Addon',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ui.text, height: 1.3, letterSpacing: -0.2),
        ),
        if ((a.subtitle ?? '').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(a.subtitle!, style: TextStyle(fontSize: 12.5, color: ui.sub, height: 1.4)),
        ],
        const SizedBox(height: 12),
        Obx(() {
          final bool free = mgr.isFreeForEveryone(a);
          final bool until = a.access == AddonAccessMode.freeUntil && a.freeUntil != null && !mgr.forceFreeAll.value;
          return Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              AddonPill(a.subjectLabel, color: sc, icon: AddonSubjectStyle.icon(a.subject)),
              if (free) AddonPill(until ? 'Gratis s.d. ${_date(a.freeUntil!.toDate())}' : 'Gratis', color: AddonUi.green, icon: Icons.card_giftcard_rounded) else const AddonPill('Premium', color: AddonUi.gold, icon: Remix.vip_crown_2_fill),
              for (final String g in a.gradeLevels.take(3)) AddonPill(g, color: ui.dark ? Colors.white : const Color(0xFF475569)),
            ],
          );
        }),
      ],
    );
  }

  static String _date(DateTime d) {
    const List<String> m = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  // ---------------------------------------------------------------- statistik
  Widget _stats(AddonModel a, AddonUi ui, {required int columns}) {
    final List<(IconData, String, String, Color)> items = [
      (Icons.layers_rounded, a.contentCount > 0 ? '${a.contentCount}' : '—', 'Materi', AddonUi.indigo),
      (AddonSubjectStyle.typeIcon(a), AddonKind.short(a.type), 'Jenis', AddonUi.sky),
      (Icons.school_rounded, a.gradeLevels.isNotEmpty ? a.gradeLevels.first : 'Semua', 'Jenjang', AddonUi.gold),
      (Icons.people_alt_rounded, '${a.totalInstalls}', 'Pengguna', AddonUi.green),
    ];
    Widget tile((IconData, String, String, Color) it) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: ui.card(radius: 18, shadowStrength: 0.6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: ui.soft(it.$4, 0.16), borderRadius: BorderRadius.circular(12)),
            child: Icon(it.$1, size: 16, color: ui.onSoft(it.$4)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    it.$2,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ui.text),
                  ),
                ),
                Text(it.$3, style: TextStyle(fontSize: 10, color: ui.sub)),
              ],
            ),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (_, c) {
        final int cols = columns == 4 && c.maxWidth < 420 ? 2 : columns;
        const double gap = 10;
        final double w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final it in items) SizedBox(width: w, child: tile(it))],
        );
      },
    );
  }

  // ---------------------------------------------------------------- progres belajar
  Widget _progress(AddonUi ui) {
    return Obx(() {
      final UserAddonModel? r = controller.relation.value;
      if (r == null || r.scores.isEmpty) return const SizedBox.shrink();
      final bool ok = controller.access.value == AddonAccess.granted;
      final Color c = ok ? AddonUi.green : AddonUi.gold;
      final double pct = r.progressPercentage;
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: ui.card(radius: 20, color: ui.soft(c, 0.10), shadowStrength: 0),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(value: (pct / 100).clamp(0.0, 1.0), strokeWidth: 5, color: c, backgroundColor: ui.soft(c, 0.22)),
                  Text(
                    '${pct.toStringAsFixed(0)}%',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: ui.onSoft(c)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ok ? 'Progres belajarmu' : 'Riwayat belajar',
                    style: TextStyle(fontWeight: FontWeight.w600, color: ui.text),
                  ),
                  Text(ok ? '${r.scores.length} aktivitas sudah dikerjakan' : 'Akses sedang terkunci', style: TextStyle(fontSize: 12, color: ui.sub)),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  // ---------------------------------------------------------------- tombol utama
  Widget _primary(AddonModel a, AddonUi ui) {
    final AddonManager mgr = controller.manager;
    return Obx(() {
      final AddonAccess acc = controller.access.value;
      final double? p = mgr.progress[widget.addonId];
      final bool installed = mgr.installed.containsKey(widget.addonId);
      final String kind = AddonKind.short(a.type);
      final bool started = (controller.relation.value?.scores.isNotEmpty ?? false);
      String text;
      IconData icon;
      Color bg = AddonSubjectStyle.color(a.subject);
      if (p != null) {
        text = 'Menyiapkan…';
        icon = Icons.hourglass_top_rounded;
      } else if (acc == AddonAccess.needSubscription) {
        text = 'Buka dengan Premium';
        icon = Remix.vip_crown_2_fill;
        bg = AddonUi.gold;
      } else if (acc == AddonAccess.needLogin && !installed) {
        text = 'Masuk untuk mulai';
        icon = Remix.login_circle_line;
      } else if (acc == AddonAccess.needAppUpdate) {
        text = 'Perbarui aplikasi Skulhub';
        icon = Icons.system_update_rounded;
        bg = Colors.blueGrey;
      } else if (acc == AddonAccess.unavailable) {
        text = 'Segera hadir';
        icon = Icons.hourglass_top_rounded;
        bg = Colors.blueGrey;
      } else {
        text = started ? 'Lanjutkan $kind' : 'Mulai $kind';
        icon = Icons.play_arrow_rounded;
      }
      final bool disabled = p != null || acc == AddonAccess.unavailable;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AddonPrimaryButton(text: text, icon: icon, color: bg, progress: p, onTap: disabled ? null : () => controller.primaryAction(context)),
          if (acc == AddonAccess.needSubscription)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Semua addon terbuka untuk member Premium tanpa biaya tambahan.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: ui.sub),
              ),
            ),
        ],
      );
    });
  }

  Widget _secondaryActions(AddonModel a, AddonUi ui) => const SizedBox.shrink();

  // ---------------------------------------------------------------- tab
  Widget _tabs(AddonUi ui) {
    const List<(String, IconData)> tabs = [('Tentang', Icons.info_outline_rounded), ('Isi materi', Icons.list_alt_rounded)];
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: ui.surface2, borderRadius: BorderRadius.circular(18)),
      child: Obx(
        () => Row(
          children: [
            for (int i = 0; i < tabs.length; i++)
              Expanded(
                child: GestureDetector(
                  onTap: () => _tab.value = i,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: _tab.value == i ? ui.surface : Colors.transparent, borderRadius: BorderRadius.circular(14), boxShadow: _tab.value == i ? ui.shadow(null, 0.6) : null),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(tabs[i].$2, size: 15, color: _tab.value == i ? AddonUi.indigo : ui.sub),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            tabs[i].$1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, fontWeight: _tab.value == i ? FontWeight.w600 : FontWeight.w500, color: _tab.value == i ? ui.text : ui.sub),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tabBody(AddonModel a, AddonUi ui) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: KeyedSubtree(key: ValueKey<int>(_tab.value), child: [_about(a, ui), _contents(a, ui)][_tab.value.clamp(0, 1)]),
    );
  }

  Widget _section(AddonUi ui, {String? title, required List<Widget> children}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: ui.card(radius: 20, shadowStrength: 0.5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null) ...[
          Text(
            title,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: ui.text),
          ),
          const SizedBox(height: 10),
        ],
        ...children,
      ],
    ),
  );

  Widget _about(AddonModel a, AddonUi ui) => Column(
    children: [
      _section(
        ui,
        title: 'Tentang ${AddonKind.short(a.type).toLowerCase()} ini',
        children: [
          Text((a.description ?? '').trim().isNotEmpty ? a.description! : 'Belum ada deskripsi.', style: TextStyle(fontSize: 13, height: 1.6, color: ui.text.withOpacity(0.86))),
          if (a.tags.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final String t in a.tags) AddonPill('#$t', color: AddonUi.indigo)]),
          ],
        ],
      ),
      if ((a.changelog ?? '').trim().isNotEmpty) ...[
        const SizedBox(height: 12),
        _section(
          ui,
          title: 'Yang baru',
          children: [Text(a.changelog!.trim(), style: TextStyle(fontSize: 12.5, height: 1.55, color: ui.text.withOpacity(0.86)))],
        ),
      ],
    ],
  );

  Widget _contents(AddonModel a, AddonUi ui) {
    final Color sc = AddonSubjectStyle.color(a.subject);
    final List<String> cats = a.contentCategories;
    if (a.contentPreview.isEmpty) {
      return _section(
        ui,
        title: 'Isi materi',
        children: [Text('Daftar materi akan tampil setelah admin mengunggah paket.', style: TextStyle(color: ui.sub))],
      );
    }
    // kelompokkan per bab
    final List<(String, List<int>)> groups = <(String, List<int>)>[];
    for (int i = 0; i < a.contentPreview.length; i++) {
      final String cat = i < cats.length && cats[i].isNotEmpty ? cats[i] : 'Materi';
      if (groups.isEmpty || groups.last.$1 != cat) groups.add((cat, <int>[]));
      groups.last.$2.add(i);
    }
    return Obx(() {
      final Map<String, dynamic> scs = controller.relation.value?.scores ?? const {};
      bool done(int i) {
        final String mid = i < a.contentIds.length ? a.contentIds[i] : '';
        return mid.isNotEmpty && scs.keys.any((k) => k == mid || k.startsWith('$mid:'));
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              '${a.contentCount} materi · ${groups.length} bab',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ui.sub),
            ),
          ),
          for (final (String, List<int>) g in groups) ...[
            _section(
              ui,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(color: ui.soft(sc, 0.16), borderRadius: BorderRadius.circular(11)),
                      child: Icon(Icons.folder_rounded, size: 15, color: ui.onSoft(sc)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        g.$1,
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: ui.text),
                      ),
                    ),
                    Text(
                      '${g.$2.where(done).length}/${g.$2.length}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ui.sub),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final int i in g.$2)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: done(i) ? AddonUi.green : ui.surface2, shape: BoxShape.circle),
                          child: done(i)
                              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                              : Text(
                                  '${i + 1}',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: ui.sub),
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            a.contentPreview[i],
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: ui.text),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
        ],
      );
    });
  }

  // ---------------------------------------------------------------- memuat / kosong
  Widget _loading(AddonUi ui) => ListView(
    padding: const EdgeInsets.all(16),
    physics: const NeverScrollableScrollPhysics(),
    children: const [
      AspectRatio(aspectRatio: 16 / 10, child: AddonSkeleton(radius: 26)),
      SizedBox(height: 18),
      AddonSkeleton(height: 26, width: 240, radius: 10),
      SizedBox(height: 10),
      AddonSkeleton(height: 14, width: 180, radius: 8),
      SizedBox(height: 18),
      AddonSkeleton(height: 64, radius: 18),
      SizedBox(height: 12),
      AddonSkeleton(height: 54, radius: 18),
    ],
  );

  Widget _notFound(AddonUi ui) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: ui.surface2, shape: BoxShape.circle),
            child: Icon(Icons.extension_off_rounded, size: 36, color: ui.sub),
          ),
          const SizedBox(height: 14),
          Text(
            'Addon tidak ditemukan',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: ui.text),
          ),
          const SizedBox(height: 14),
          AddonSoftButton(text: 'Tutup', icon: Icons.close_rounded, color: AddonUi.indigo, onTap: _close),
        ],
      ),
    ),
  );
}
