import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';

import '../services/addon_manager.dart';
import '../views/addon_detail_screen.dart';
import 'addon_ui.dart';

export 'addon_notify.dart';
export 'addon_ui.dart';

/// Warna & ikon per mata pelajaran (dipakai kartu, chip, dan detail).
class AddonSubjectStyle {
  static Color color(String? s) =>
      const {
        AddonSubject.physics: Color(0xFF3B82F6),
        AddonSubject.chemistry: Color(0xFF8B5CF6),
        AddonSubject.math: Color(0xFFF59E0B),
        AddonSubject.history: Color(0xFFB45309),
        AddonSubject.english: Color(0xFF6366F1),
        AddonSubject.biology: Color(0xFF10B981),
        AddonSubject.geography: Color(0xFF0D9488),
        AddonSubject.indonesian: Color(0xFFDC2626),
        AddonSubject.informatics: Color(0xFF0EA5E9),
        AddonSubject.general: Color(0xFF64748B),
      }[s] ??
      const Color(0xFF64748B);

  static IconData icon(String? s) =>
      const {
        AddonSubject.physics: Icons.bolt_rounded,
        AddonSubject.chemistry: Icons.science_rounded,
        AddonSubject.math: Icons.functions_rounded,
        AddonSubject.history: Icons.public_rounded,
        AddonSubject.english: Icons.translate_rounded,
        AddonSubject.biology: Icons.biotech_rounded,
        AddonSubject.geography: Icons.map_rounded,
        AddonSubject.indonesian: Icons.menu_book_rounded,
        AddonSubject.informatics: Icons.computer_rounded,
        AddonSubject.general: Icons.lightbulb_outline_rounded,
      }[s] ??
      Icons.extension_rounded;

  /// Ikon per jenis addon (Lab memakai ikon mapel).
  static IconData typeIcon(AddonModel a) => switch (a.type) {
    AddonKind.game => Icons.sports_esports_rounded,
    AddonKind.ecourse => Icons.school_rounded,
    AddonKind.tutorial => Icons.handyman_rounded,
    AddonKind.quiz => Icons.quiz_rounded,
    AddonKind.flashcard => Icons.style_rounded,
    _ => icon(a.subject),
  };

  static Color typeColor(String? t) =>
      const {
        AddonKind.lab: Color(0xFF3B82F6),
        AddonKind.game: Color(0xFFEC4899),
        AddonKind.ecourse: Color(0xFF0EA5E9),
        AddonKind.tutorial: Color(0xFFF97316),
        AddonKind.quiz: Color(0xFF8B5CF6),
        AddonKind.flashcard: Color(0xFF14B8A6),
      }[t] ??
      const Color(0xFF64748B);
}

/// Buka detail addon: lembar hampir layar penuh di HP, panel besar di tablet/desktop.
Future<void> openAddonDetail(AddonModel item, BuildContext context) async {
  if (item.id == null) return;
  return openAddonDetailById(item.id!, context);
}

/// Sama seperti [openAddonDetail], cukup dengan id (mis. dari daftar addon terpasang).
Future<void> openAddonDetailById(String id, BuildContext context) async {
  if (id.isEmpty || !context.mounted) return;
  final BuildContext ctx = context;
  final Size size = MediaQuery.of(ctx).size;
  if (size.width < 760) {
    await showModalBottomSheet<void>(
      context: ctx,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.55),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.96,
        child: AddonDetailScreen(addonId: id, presentation: AddonDetailPresentation.sheet),
      ),
    );
    return;
  }
  await showGeneralDialog<void>(
    context: ctx,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Tutup',
    barrierColor: Colors.black.withOpacity(0.55),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (c, __, ___) => SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 1180, maxHeight: math.max(560.0, MediaQuery.of(c).size.height - 48)),
            child: AddonDetailScreen(addonId: id, presentation: AddonDetailPresentation.dialog),
          ),
        ),
      ),
    ),
    transitionBuilder: (_, a, __, child) {
      final double t = Curves.easeOutCubic.transform(a.value);
      return Opacity(
        opacity: a.value,
        child: Transform.scale(scale: 0.96 + 0.04 * t, child: child),
      );
    },
  );
}

/// Sampul addon: gambar, atau gradasi warna mapel + ikon jenis + hiasan lingkaran.
class AddonCover extends StatelessWidget {
  final AddonModel item;
  final double radius;
  final double iconSize;
  const AddonCover({super.key, required this.item, this.radius = 18, this.iconSize = 44});

  @override
  Widget build(BuildContext context) {
    final Color sc = AddonSubjectStyle.color(item.subject);
    if ((item.coverImage ?? '').isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ImageWidget(imageUrl: item.coverImage, borderRadius: 0, initial: AddonKind.short(item.type).toUpperCase(), bgColor: sc.withOpacity(0.10)),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [Color.lerp(sc, Colors.white, 0.12)!, Color.lerp(sc, Colors.black, 0.25)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: LayoutBuilder(
          builder: (_, c) {
            final double w = c.maxWidth.isFinite ? c.maxWidth : 200;
            return Stack(
              children: [
                Positioned(
                  right: -w * 0.18,
                  top: -w * 0.22,
                  child: Container(
                    width: w * 0.7,
                    height: w * 0.7,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withOpacity(0.10)),
                  ),
                ),
                Positioned(
                  left: -w * 0.12,
                  bottom: -w * 0.30,
                  child: Container(
                    width: w * 0.55,
                    height: w * 0.55,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withOpacity(0.08)),
                  ),
                ),
                Center(
                  child: Container(
                    padding: EdgeInsets.all(iconSize * 0.32),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(iconSize * 0.5)),
                    child: Icon(AddonSubjectStyle.typeIcon(item), size: iconSize, color: Colors.white),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Kartu addon untuk grid Explore / toko addon. Sengaja TANPA label teknis
/// (terpasang/ukuran/unduh) — siswa cukup melihat isi & mengetuk.
/// Hanya saat materi sedang disiapkan muncul cincin progres kecil.
/// Tanpa setState: efek tekan via [PressScale], progres via Obx.
class AddonCard extends StatelessWidget {
  final AddonModel item;
  const AddonCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    final Color sc = AddonSubjectStyle.color(item.subject);
    final AddonManager mgr = AddonManager.to;
    return PressScale(
      onTap: () => openAddonDetail(item, context),
      hovered: 1.015,
      child: Container(
        decoration: ui.card(radius: 16),
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: AddonCover(item: item, radius: 12, iconSize: 34),
                ),
                Positioned(top: 7, left: 7, child: _glass(AddonKind.short(item.type), AddonSubjectStyle.typeIcon(item))),
                if (!mgr.isFreeForEveryone(item))
                  Positioned(
                    top: 7,
                    right: 7,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFF59E0B)),
                      child: const Icon(Remix.vip_crown_2_fill, size: 11, color: Colors.white),
                    ),
                  ),
                Positioned(
                  bottom: 7,
                  right: 7,
                  child: Obx(() {
                    final double? p = mgr.progress[item.id ?? ''];
                    if (p == null) return const SizedBox.shrink();
                    return Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(color: ui.surface, shape: BoxShape.circle),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2.4, value: p < 0 ? null : p, color: sc),
                      ),
                    );
                  }),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 9, 6, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title ?? 'Addon',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: ui.text, height: 1.3),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: sc, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          item.contentCount > 0 ? '${item.subjectLabel} · ${item.contentCount} materi' : item.subjectLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10.5, color: ui.sub),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _glass(String text, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: Colors.black.withOpacity(0.32), borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 10, color: Colors.white),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(fontSize: 9.5, color: Colors.white, fontWeight: FontWeight.w500),
        ),
      ],
    ),
  );
}

/// Kartu lab unggulan (lebar) untuk bagian ajakan di Explore.
class AddonFeatureCard extends StatelessWidget {
  final AddonModel item;
  final double width;
  const AddonFeatureCard({super.key, required this.item, this.width = 236});

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    final Color sc = AddonSubjectStyle.color(item.subject);
    final String sub = (item.subtitle ?? '').trim().isNotEmpty ? item.subtitle!.trim() : (item.description ?? '').trim();
    return PressScale(
      onTap: () => openAddonDetail(item, context),
      hovered: 1.015,
      child: Container(
        width: width,
        decoration: ui.card(radius: 16),
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: AddonCover(item: item, radius: 12, iconSize: 38),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 9, 4, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title ?? 'Lab',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ui.text),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sub.isEmpty ? item.subjectLabel : sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: ui.sub),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(color: sc, borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const Map<String, IconData> _typeIcons = {
  AddonKind.lab: Icons.science_rounded,
  AddonKind.game: Icons.sports_esports_rounded,
  AddonKind.ecourse: Icons.school_rounded,
  AddonKind.tutorial: Icons.handyman_rounded,
  AddonKind.quiz: Icons.quiz_rounded,
  AddonKind.flashcard: Icons.style_rounded,
};

/// Chip filter jenis (Lab · Game · E-Course · …) dan mata pelajaran (Fisika · Kimia · …).
class AddonSubjectChips extends StatelessWidget {
  final String selected; // 'all' atau AddonSubject.*
  final ValueChanged<String> onSelected;
  final List<String> subjects;
  const AddonSubjectChips({super.key, required this.selected, required this.onSelected, this.subjects = AddonSubject.all});

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    Widget chip(String id, String label, IconData icon, Color c) {
      final bool sel = id == selected;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: () => onSelected(id),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: sel ? c : ui.surface,
              borderRadius: BorderRadius.circular(30),
              border: sel ? null : Border.all(color: ui.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: sel ? Colors.white : c),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: sel ? Colors.white : ui.text),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(vertical: 5),
        children: [
          chip('all', 'Semua', Icons.apps_rounded, AddonUi.indigo),
          for (final String t in AddonKind.all) chip('type:$t', AddonKind.short(t), _typeIcons[t] ?? Icons.extension_rounded, AddonSubjectStyle.typeColor(t)),
          for (final String s in subjects) chip(s, AddonSubject.label(s), AddonSubjectStyle.icon(s), AddonSubjectStyle.color(s)),
        ],
      ),
    );
  }
}

/// Filter sederhana di sisi klien.
List<AddonModel> filterAddons(List<AddonModel> all, String subject, {String query = ''}) {
  final String q = query.trim().toLowerCase();
  return all.where((a) {
    if (subject.startsWith('type:')) {
      if (a.type != subject.substring(5)) return false;
    } else if (subject == 'game') {
      if (!a.isGame) return false; // nilai lama
    } else if (subject != 'all' && a.subject != subject) {
      return false;
    }
    if (q.isNotEmpty && !('${a.title} ${a.subtitle} ${a.tags.join(' ')} ${a.subjectLabel}'.toLowerCase().contains(q))) return false;
    return true;
  }).toList();
}
