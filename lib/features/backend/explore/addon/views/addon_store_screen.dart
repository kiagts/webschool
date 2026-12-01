// ============================================================================
// TOKO ADDON — katalog Lab, Game, E-Course, dsb.
// "Addon Saya" kini halaman tersendiri (MyAddonsScreen), dibuka dari tombol
// di kanan atas. Ringkas & lembut, mendukung tema gelap, grid responsif.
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
import 'my_addons_screen.dart';

class AddonStoreScreen extends StatefulWidget {
  final String initialSubject;
  const AddonStoreScreen({super.key, this.initialSubject = 'all'});

  @override
  State<AddonStoreScreen> createState() => _AddonStoreScreenState();
}

class _AddonStoreScreenState extends State<AddonStoreScreen> {
  late final AddonStoreController c;

  @override
  void initState() {
    super.initState();
    c = Get.put(AddonStoreController(), tag: 'addon_store');
    c.subject.value = widget.initialSubject;
  }

  @override
  void dispose() {
    Get.delete<AddonStoreController>(tag: 'addon_store');
    super.dispose();
  }

  static int _cols(double w) => w < 560 ? 2 : (w < 860 ? 3 : (w < 1120 ? 4 : 5));

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    return Scaffold(
      backgroundColor: ui.bg,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: LayoutBuilder(
              builder: (context, box) {
                final double pad = box.maxWidth < 600 ? 14 : 28;
                return Column(
                  children: [
                    Padding(padding: EdgeInsets.fromLTRB(pad - 4, 8, pad, 6), child: _header(ui)),
                    Expanded(child: _catalog(ui, box.maxWidth, pad)),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- header
  Widget _header(AddonUi ui) {
    return Row(
      children: [
        AddonCircleButton(icon: Remix.arrow_left_s_line, onTap: () => Navigator.of(context).maybePop(), tooltip: 'Kembali'),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Lab & Game Interaktif',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ui.text),
              ),
              Text(
                'Belajar sambil bereksperimen & bermain',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: ui.sub),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Obx(() {
          final int n = AddonManager.to.installed.length;
          return Material(
            color: ui.soft(AddonUi.green, 0.14),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => AppRoutes.pushGlobalScreen(child: const MyAddonsScreen()),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.download_done_rounded, size: 16, color: ui.onSoft(AddonUi.green)),
                    const SizedBox(width: 5),
                    Text(
                      n > 0 ? 'Addon Saya · $n' : 'Addon Saya',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ui.onSoft(AddonUi.green)),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  // ---------------------------------------------------------------- katalog
  Widget _catalog(AddonUi ui, double w, double pad) {
    return RefreshIndicator(
      onRefresh: c.fetch,
      child: ListView(
        padding: EdgeInsets.fromLTRB(pad, 4, pad, 40),
        children: [
          Container(
            height: 44,
            decoration: ui.card(radius: 16, shadowStrength: 0.5),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Icon(Remix.search_line, size: 18, color: ui.faint),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    onChanged: (v) => c.query.value = v,
                    style: TextStyle(fontSize: 13, color: ui.text),
                    cursorColor: AddonUi.indigo,
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      hintText: 'Cari lab atau game… (mis. tenses, parabola)',
                      hintStyle: TextStyle(fontSize: 12.5, color: ui.faint),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Obx(() => AddonSubjectChips(selected: c.subject.value, onSelected: (s) => c.subject.value = s)),
          const SizedBox(height: 12),
          Obx(() {
            final int cols = _cols(w);
            if (c.isLoading.value) {
              return StaggeredGrid.count(
                crossAxisCount: cols,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                children: [
                  for (int i = 0; i < cols * 2; i++)
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: ui.card(radius: 24, shadowStrength: 0.5),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AspectRatio(aspectRatio: 4 / 3, child: AddonSkeleton(radius: 18)),
                          SizedBox(height: 12),
                          AddonSkeleton(height: 10, width: 60, radius: 6),
                          SizedBox(height: 8),
                          AddonSkeleton(height: 14, radius: 7),
                          SizedBox(height: 8),
                          AddonSkeleton(height: 10, width: 90, radius: 6),
                          SizedBox(height: 6),
                        ],
                      ),
                    ),
                ],
              );
            }
            final List<AddonModel> list = filterAddons(c.addons, c.subject.value, query: c.query.value);
            if (list.isEmpty) return _empty(ui, Icons.search_off_rounded, 'Belum ada addon di sini', 'Coba kategori lain atau ubah kata kunci.');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 12),
                  child: Text(
                    '${list.length} addon',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: ui.sub),
                  ),
                ),
                StaggeredGrid.count(
                  crossAxisCount: cols,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  children: [for (final AddonModel a in list) AddonCard(item: a)],
                ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

Widget _empty(AddonUi ui, IconData icon, String title, String sub) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: ui.soft(AddonUi.indigo, 0.12), shape: BoxShape.circle),
        child: Icon(icon, size: 28, color: ui.onSoft(AddonUi.indigo)),
      ),
      const SizedBox(height: 12),
      Text(
        title,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ui.text),
      ),
      const SizedBox(height: 4),
      Text(
        sub,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: ui.sub),
      ),
    ],
  ),
);
