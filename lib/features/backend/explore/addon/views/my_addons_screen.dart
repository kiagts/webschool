// ============================================================================
// ADDON SAYA — halaman tersendiri: addon yang terpasang di perangkat ini.
// Ketuk kartu → detail addon · tombol ▶ → langsung buka · ikon hapus → hapus.
// ============================================================================

import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';

import '../controllers/addon_store_controller.dart';
import '../services/addon_manager.dart';
import '../widgets/addon_card.dart';
import 'addon_host_screen.dart';

class MyAddonsScreen extends StatefulWidget {
  const MyAddonsScreen({super.key});
  @override
  State<MyAddonsScreen> createState() => _MyAddonsScreenState();
}

class _MyAddonsScreenState extends State<MyAddonsScreen> {
  // memakai katalog untuk sampul, mapel & info pembaruan
  late final AddonStoreController store = Get.put(AddonStoreController(), tag: 'addon_mine');

  @override
  void dispose() {
    Get.delete<AddonStoreController>(tag: 'addon_mine');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    final AddonManager mgr = AddonManager.to;
    return Scaffold(
      backgroundColor: ui.bg,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: LayoutBuilder(
              builder: (context, box) {
                final double pad = box.maxWidth < 600 ? 14 : 28;
                final int cols = box.maxWidth < 700 ? 1 : (box.maxWidth < 1050 ? 2 : 3);
                return Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(pad - 4, 8, pad, 8),
                      child: Row(
                        children: [
                          AddonCircleButton(icon: Remix.arrow_left_s_line, onTap: () => Navigator.of(context).maybePop(), tooltip: 'Kembali'),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Addon Saya',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ui.text),
                                ),
                                Text(
                                  'Tersimpan di perangkat · bisa dipakai offline',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: ui.sub),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Obx(() {
                        final List<InstalledAddon> items = mgr.installed.values.toList()..sort((a, b) => b.installedAtMs.compareTo(a.installedAtMs));
                        store.addons.length; // dengarkan katalog (sampul & info update)
                        if (items.isEmpty) return _empty(ui);
                        final int updates = items.where((i) {
                          final AddonModel? a = store.byId(i.id);
                          return a != null && mgr.hasUpdate(a);
                        }).length;
                        return ListView(
                          padding: EdgeInsets.fromLTRB(pad, 4, pad, 32),
                          children: [
                            _summary(ui, mgr, items.length, updates),
                            const SizedBox(height: 14),
                            StaggeredGrid.count(
                              crossAxisCount: cols,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              children: [
                                for (final InstalledAddon i in items) _tile(context, ui, mgr, i),
                              ],
                            ),
                          ],
                        );
                      }),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _summary(AddonUi ui, AddonManager mgr, int n, int updates) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: LinearGradient(colors: [AddonUi.indigo, Color.lerp(AddonUi.indigo, AddonUi.sky, 0.6)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
      boxShadow: [BoxShadow(color: AddonUi.indigo.withOpacity(0.25), blurRadius: 18, offset: const Offset(0, 8))],
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.sd_storage_rounded, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AddonModel.formatSize(mgr.totalSize),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
              ),
              Text('$n addon tersimpan${updates > 0 ? ' · $updates perlu pembaruan' : ''}', style: TextStyle(fontSize: 11.5, color: Colors.white.withOpacity(0.85))),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _tile(BuildContext context, AddonUi ui, AddonManager mgr, InstalledAddon i) {
    final AddonModel? a = store.byId(i.id);
    final bool upd = a != null && mgr.hasUpdate(a);
    final Color sc = AddonSubjectStyle.color(a?.subject);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => openAddonDetailById(i.id, context),
        child: Ink(
          decoration: ui.card(radius: 18, shadowStrength: 0.6),
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox(
                width: 54,
                height: 54,
                child: a != null
                    ? AddonCover(item: a, radius: 14, iconSize: 20)
                    : Container(
                        decoration: BoxDecoration(color: ui.soft(sc, 0.16), borderRadius: BorderRadius.circular(14)),
                        child: Icon(Icons.extension_rounded, color: ui.onSoft(sc), size: 22),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      i.title ?? a?.title ?? i.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ui.text),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${a != null ? '${AddonKind.short(a.type)} · ' : ''}v${i.version} · ${AddonModel.formatSize(i.size)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: ui.sub),
                    ),
                    if (upd) ...[const SizedBox(height: 5), const AddonPill('Pembaruan tersedia', color: AddonUi.sky, icon: Icons.sync_rounded)],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (a != null) _round(ui, Icons.play_arrow_rounded, sc, 'Buka', () => AppRoutes.pushGlobalScreen(child: AddonHostScreen(addon: a))),
              const SizedBox(width: 6),
              _round(ui, Icons.delete_outline_rounded, AddonUi.rose, 'Hapus', () async {
                final bool ok = await AddonDialog.confirm(
                  context,
                  title: 'Hapus addon?',
                  message: '${i.title ?? a?.title ?? 'Addon'} dihapus dari perangkat. Progres belajarmu tetap tersimpan.',
                  confirmText: 'Hapus',
                  destructive: true,
                );
                if (!ok) return;
                await mgr.uninstall(i.id);
                if (context.mounted) AddonNotify.info(context, 'Addon dihapus dari perangkat.');
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _round(AddonUi ui, IconData icon, Color c, String tip, VoidCallback onTap) => Tooltip(
    message: tip,
    child: Material(
      color: ui.soft(c, 0.14),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 18, color: ui.onSoft(c)),
        ),
      ),
    ),
  );

  Widget _empty(AddonUi ui) => ListView(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 70, horizontal: 28),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: ui.soft(AddonUi.indigo, 0.12), shape: BoxShape.circle),
              child: Icon(Icons.extension_rounded, size: 28, color: ui.onSoft(AddonUi.indigo)),
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada addon terpasang',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ui.text),
            ),
            const SizedBox(height: 4),
            Text(
              'Pasang addon dari katalog agar bisa dipakai tanpa internet.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: ui.sub),
            ),
          ],
        ),
      ),
    ],
  );
}
