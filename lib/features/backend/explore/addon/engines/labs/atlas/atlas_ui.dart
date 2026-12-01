// ============================================================================
// ATLAS SEJARAH — linimasa berwarna per zaman, pil zaman, kartu kerajaan.
// Tanpa setState: posisi geser memakai ValueNotifier.
// ============================================================================

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'atlas_data.dart';

String atlasYear(num y) {
  final int v = y.round();
  if (v < 0) return '${-v} SM';
  if (v < 1000) return '$v M';
  return '$v';
}

String atlasNum(double v) {
  final String s = v.round().toString();
  final StringBuffer b = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

// ---------------------------------------------------------------------------
// Linimasa zaman: lima segmen berwarna, ibu jari menunjukkan tahun.
// ---------------------------------------------------------------------------
class AtlasTimeline extends StatelessWidget {
  final ValueListenable<double> year;
  final ValueChanged<double> onYear;
  final bool dark;
  final bool showLabels;
  final List<AtlasEra> segs;
  const AtlasTimeline({super.key, required this.year, required this.onYear, required this.dark, this.showLabels = true, this.segs = AtlasEra.human});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        void at(Offset p) => onYear(AtlasEra.yearAt(p.dx / c.maxWidth, segs));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => at(d.localPosition),
          onHorizontalDragStart: (d) => at(d.localPosition),
          onHorizontalDragUpdate: (d) => at(d.localPosition),
          child: SizedBox(
            height: showLabels ? 36 : 24,
            width: c.maxWidth,
            child: CustomPaint(painter: _TimelinePainter(year, dark, showLabels, segs)),
          ),
        );
      },
    );
  }
}

class _TimelinePainter extends CustomPainter {
  final ValueListenable<double> year;
  final bool dark, labels;
  final List<AtlasEra> segs;
  _TimelinePainter(this.year, this.dark, this.labels, this.segs) : super(repaint: year);

  @override
  void paint(Canvas canvas, Size size) {
    const double barH = 6;
    final double cy = labels ? 11 : size.height / 2;
    final int n = segs.length;
    final bool onlyCurrent = n > 5; // banyak segmen → tulis nama zaman aktif saja
    final double w = size.width;
    const double gap = 2;
    final double y = year.value;
    final AtlasEra cur = AtlasEra.of(y, segs);
    for (int i = 0; i < n; i++) {
      final AtlasEra e = segs[i];
      final Rect r = Rect.fromLTWH(w * i / n + (i == 0 ? 0 : gap / 2), cy - barH / 2, w / n - gap, barH);
      final bool on = identical(e, cur);
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), Paint()..color = Color(e.color).withOpacity(on ? 1 : 0.45));
      if (labels && (!onlyCurrent || on)) {
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: e.short,
            style: TextStyle(fontSize: 8.5, letterSpacing: 0.4, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? Color(e.color) : (dark ? Colors.white54 : Colors.black45)),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          ellipsis: '…',
        )..layout(maxWidth: onlyCurrent ? w : w / n - 2);
        final double lx = onlyCurrent ? (w * (i + 0.5) / n - tp.width / 2).clamp(0.0, w - tp.width) : w * i / n + (w / n - tp.width) / 2;
        tp.paint(canvas, Offset(lx, cy + 7));
      }
    }
    // ibu jari
    final double x = (AtlasEra.xOf(y, segs) * w).clamp(7.0, w - 7);
    final Color c = Color(cur.color);
    canvas.drawCircle(Offset(x, cy), 9, Paint()..color = c.withOpacity(0.22));
    canvas.drawCircle(Offset(x, cy), 6.5, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(x, cy), 4, Paint()..color = c);
  }

  @override
  bool shouldRepaint(covariant _TimelinePainter o) => o.dark != dark || o.labels != labels || o.year != year || o.segs != segs;
}

// ---------------------------------------------------------------------------
// Pil kaca mengambang: titik warna zaman · nama zaman · tahun
// ---------------------------------------------------------------------------
class AtlasEraPill extends StatelessWidget {
  final double year;
  final String? deepTitle; // judul bebas (tanpa tahun)
  final List<AtlasEra>? segs; // linimasa waktu dalam
  final String? yearText;
  const AtlasEraPill({super.key, required this.year, this.deepTitle, this.segs, this.yearText});

  @override
  Widget build(BuildContext context) {
    final AtlasEra e = AtlasEra.of(year, segs ?? AtlasEra.human);
    final Color c = deepTitle != null ? const Color(0xFFFCD34D) : Color(e.color);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.38),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.14)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: c.withOpacity(0.7), blurRadius: 6)],
                ),
              ),
              const SizedBox(width: 7),
              Text(
                deepTitle ?? e.name,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
              ),
              if (deepTitle == null) ...[
                Container(margin: const EdgeInsets.symmetric(horizontal: 7), width: 1, height: 10, color: Colors.white24),
                Text(
                  yearText ?? atlasYear(year),
                  style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Kartu kerajaan (muncul saat wilayah diketuk)
// ---------------------------------------------------------------------------
class AtlasInfoCard extends StatelessWidget {
  final AtlasPolity polity;
  final String? desc;
  final bool dark;
  final VoidCallback onClose, onFocus;
  const AtlasInfoCard({super.key, required this.polity, required this.dark, required this.onClose, required this.onFocus, this.desc});

  @override
  Widget build(BuildContext context) {
    final Color col = Color(polity.color);
    final Color ink = dark ? Colors.white : const Color(0xFF0F172A);
    final Color sub = dark ? Colors.white60 : const Color(0xFF64748B);
    final Color line = (dark ? Colors.white : Colors.black).withOpacity(0.08);
    final int span = polity.to - polity.from;
    Widget stat(IconData ic, String k, String v) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 7, 9, 7),
        decoration: BoxDecoration(
          color: (dark ? Colors.white : Colors.black).withOpacity(0.035),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(ic, size: 11, color: sub),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    k,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9.5, color: sub),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              v,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: ink),
            ),
          ],
        ),
      ),
    );
    return Material(
      color: dark ? const Color(0xF2161A26) : const Color(0xF7FFFFFF),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: line),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(3)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        polity.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink, height: 1.2),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        '${atlasYear(polity.from)} – ${atlasYear(polity.to)} · ${span > 0 ? '$span tahun' : 'singkat'}${polity.nameEn != polity.name ? ' · ${polity.nameEn}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10.5, color: sub),
                      ),
                    ],
                  ),
                ),
                _icon(Icons.my_location_rounded, 'Pusatkan', sub, onFocus),
                _icon(Icons.close_rounded, 'Tutup', sub, onClose),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6, top: 8),
              child: Row(
                children: [
                  stat(Icons.square_foot_rounded, 'Wilayah terluas', polity.maxArea > 0 ? '±${atlasNum(polity.maxArea)} km²' : '—'),
                  const SizedBox(width: 6),
                  stat(Icons.event_rounded, 'Puncak', polity.maxArea > 0 ? 'sekitar ${atlasYear(polity.maxAreaYear)}' : '—'),
                ],
              ),
            ),
            if (desc != null && desc!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 6, top: 8),
                child: Text(
                  desc!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: ink.withOpacity(0.85), height: 1.4),
                ),
              ),
            if (polity.wiki.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: TextButton.icon(
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(0, 28), tapTargetSize: MaterialTapTargetSize.shrinkWrap, foregroundColor: col),
                  onPressed: () => launchUrl(Uri.parse(_wikiUrl(polity.wiki)), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.menu_book_rounded, size: 14),
                  label: const Text('Baca selengkapnya', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _wikiUrl(String w) {
    final String t = w.trim();
    if (t.startsWith('http')) return t;
    final String page = t.startsWith('wiki/') ? t.substring(5) : t;
    return 'https://en.wikipedia.org/wiki/${Uri.encodeComponent(page.replaceAll(' ', '_')).replaceAll('%23', '#')}';
  }

  Widget _icon(IconData ic, String tip, Color c, VoidCallback onTap) => Tooltip(
    message: tip,
    child: InkResponse(
      onTap: onTap,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(ic, size: 17, color: c),
      ),
    ),
  );
}

/// Atribusi data (wajib CC BY).
class AtlasCredit extends StatelessWidget {
  const AtlasCredit({super.key});
  @override
  Widget build(BuildContext context) => Text(AtlasData.credit, style: TextStyle(fontSize: 8.5, color: Colors.white.withOpacity(0.45)));
}

// ---------------------------------------------------------------------------
// Kartu peristiwa zaman purba (pin di globe)
// ---------------------------------------------------------------------------
class DeepEventCard extends StatelessWidget {
  final String title, when, desc;
  final int color;
  final IconData icon;
  final bool dark;
  final String? action;
  final VoidCallback? onAction;
  final VoidCallback onClose;
  const DeepEventCard({super.key, required this.title, required this.when, required this.desc, required this.color, required this.icon, required this.dark, required this.onClose, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    final Color col = Color(color);
    final Color ink = dark ? Colors.white : const Color(0xFF0F172A);
    final Color sub = dark ? Colors.white60 : const Color(0xFF64748B);
    final Color line = (dark ? Colors.white : Colors.black).withOpacity(0.08);
    return Material(
      color: dark ? const Color(0xF2161A26) : const Color(0xF7FFFFFF),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: line),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: col.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, size: 16, color: col),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ink, height: 1.2),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        when,
                        style: TextStyle(fontSize: 10.5, color: col, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: 'Tutup',
                  child: InkResponse(
                    onTap: onClose,
                    radius: 18,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(Icons.close_rounded, size: 17, color: sub),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6, top: 8),
              child: Text(desc, style: TextStyle(fontSize: 11.5, color: ink.withOpacity(0.85), height: 1.45)),
            ),
            if (action != null && onAction != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, right: 6),
                child: SizedBox(
                  height: 32,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: col,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    onPressed: onAction,
                    icon: const Icon(Icons.play_arrow_rounded, size: 17),
                    label: Text(action!),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
