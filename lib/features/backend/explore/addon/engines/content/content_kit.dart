// ============================================================================
// PERANGKAT MATERI (E-Course, Tutorial, Kuis, Flashcard)
// Markdown ringan, blok media (gambar, video, audio, file), kotak info,
// kuis sisipan, dan tombol "buka lab".
// ============================================================================

import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_notify.dart';
import 'package:url_launcher/url_launcher.dart';

import '../engine_api.dart';
import '../games/game_kit.dart';

// ----------------------------------------------------------------------------
// MARKDOWN RINGAN: # judul, **tebal**, _miring_, `kode`, - poin, 1. nomor
// ----------------------------------------------------------------------------
class MdText extends StatelessWidget {
  final String md;
  final double size;
  final Color? color;
  const MdText(this.md, {super.key, this.size = 15, this.color});

  static List<InlineSpan> inline(String s, TextStyle base) {
    final List<InlineSpan> out = <InlineSpan>[];
    final RegExp re = RegExp(r'(\*\*[^*]+\*\*|__[^_]+__|\*[^*\s][^*]*\*|_[^_\s][^_]*_|`[^`]+`)');
    int last = 0;
    for (final RegExpMatch m in re.allMatches(s)) {
      if (m.start > last) out.add(TextSpan(text: s.substring(last, m.start), style: base));
      final String t = m.group(0)!;
      if (t.startsWith('**') || t.startsWith('__')) {
        out.add(
          TextSpan(
            text: t.substring(2, t.length - 2),
            style: base.copyWith(fontWeight: FontWeight.w600),
          ),
        );
      } else if (t.startsWith('`')) {
        out.add(
          TextSpan(
            text: t.substring(1, t.length - 1),
            style: base.copyWith(fontFamily: 'monospace', backgroundColor: Colors.grey.withOpacity(0.18)),
          ),
        );
      } else {
        out.add(
          TextSpan(
            text: t.substring(1, t.length - 1),
            style: base.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      }
      last = m.end;
    }
    if (last < s.length) out.add(TextSpan(text: s.substring(last), style: base));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle base = TextStyle(fontSize: size, height: 1.5, color: color ?? Theme.of(context).textTheme.bodyMedium?.color);
    final List<Widget> rows = <Widget>[];
    for (final String raw in md.replaceAll('\r', '').split('\n')) {
      final String line = raw.trimRight();
      if (line.trim().isEmpty) {
        rows.add(const SizedBox(height: 8));
        continue;
      }
      final RegExpMatch? h = RegExp(r'^(#{1,3})\s+(.*)$').firstMatch(line);
      final RegExpMatch? b = RegExp(r'^\s*[-*•]\s+(.*)$').firstMatch(line);
      final RegExpMatch? n = RegExp(r'^\s*(\d+)[.)]\s+(.*)$').firstMatch(line);
      if (h != null) {
        final double fs = size + (4 - h.group(1)!.length) * 3;
        rows.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text.rich(
              TextSpan(
                children: inline(h.group(2)!, base.copyWith(fontSize: fs, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        );
      } else if (b != null || n != null) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 22,
                  child: Text(n != null ? '${n.group(1)}.' : '•', style: base.copyWith(fontWeight: FontWeight.w600)),
                ),
                Expanded(child: Text.rich(TextSpan(children: inline(n != null ? n.group(2)! : b!.group(1)!, base)))),
              ],
            ),
          ),
        );
      } else {
        rows.add(Text.rich(TextSpan(children: inline(line, base))));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

// ----------------------------------------------------------------------------
// UTIL
// ----------------------------------------------------------------------------
String? resolveUrl(String src, AddonPack pack) {
  if (src.isEmpty) return null;
  if (src.startsWith('http')) return src;
  return pack.assetUrl(src);
}

Future<void> openLink(BuildContext context, String? url) async {
  if (url == null || url.isEmpty) {
    AddonNotify.warning(context, 'File belum tersedia di paket materi.');
    return;
  }
  final bool ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) AddonNotify.error(context, 'Tidak bisa membuka tautan.');
}

String? youtubeId(String url) {
  final RegExpMatch? m = RegExp(r'(?:youtu\.be/|v=|embed/|shorts/)([A-Za-z0-9_-]{11})').firstMatch(url);
  return m?.group(1);
}

class Callout extends StatelessWidget {
  final String style, md;
  const Callout({super.key, required this.style, required this.md});
  @override
  Widget build(BuildContext context) {
    final (Color c, IconData ic, String t) = switch (style) {
      'warning' || 'peringatan' => (GameColors.orange, Icons.warning_amber_rounded, 'Perhatian'),
      'danger' || 'bahaya' => (GameColors.bad, Icons.dangerous_outlined, 'Bahaya'),
      'important' || 'penting' => (GameColors.purple, Icons.priority_high_rounded, 'Penting'),
      'info' || 'note' => (GameColors.blue, Icons.info_outline_rounded, 'Info'),
      _ => (GameColors.good, Icons.lightbulb_outline_rounded, 'Tips'),
    };
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.withOpacity(0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: c, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ic, color: c),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t,
                  style: TextStyle(fontWeight: FontWeight.w700, color: c),
                ),
                const SizedBox(height: 2),
                MdText(md, size: 14),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu media yang dibuka di aplikasi lain (video YouTube/mp4, audio, file).
class MediaCard extends StatelessWidget {
  final String kind; // video | audio | file
  final String url;
  final String title;
  final AddonPack pack;
  const MediaCard({super.key, required this.kind, required this.url, required this.title, required this.pack});
  @override
  Widget build(BuildContext context) {
    final String? u = resolveUrl(url, pack);
    final String? yt = kind == 'video' ? youtubeId(url) : null;
    final (IconData ic, Color c, String label) = switch (kind) {
      'video' => (Icons.play_circle_fill_rounded, GameColors.bad, 'Tonton video'),
      'audio' => (Icons.headphones_rounded, GameColors.purple, 'Dengarkan audio'),
      _ => (Icons.description_outlined, GameColors.blue, 'Buka file'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        elevation: 0.5,
        child: InkWell(
          onTap: () => openLink(context, u),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (yt != null)
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        'https://img.youtube.com/vi/$yt/hqdefault.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(color: Colors.black12),
                      ),
                      const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 64)),
                    ],
                  ),
                ),
              ListTile(
                leading: Icon(ic, color: c, size: 30),
                title: Text(title.isEmpty ? label : title, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(label),
                trailing: const Icon(Icons.open_in_new_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Soal sisipan (langsung dijawab di dalam pelajaran).
class InlineQuiz extends StatefulWidget {
  final GameQuestion q;
  final AddonPack pack;
  final Color color;
  final void Function(bool correct)? onAnswered;
  const InlineQuiz({super.key, required this.q, required this.pack, required this.color, this.onAnswered});
  @override
  State<InlineQuiz> createState() => _InlineQuizState();
}

class _InlineQuizState extends State<InlineQuiz> {
  int? _pick;
  @override
  Widget build(BuildContext context) {
    final GameQuestion q = widget.q;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: gameBox(widget.color, alpha: 0.06),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.quiz_outlined, color: widget.color, size: 18),
              const SizedBox(width: 6),
              Text(
                'Cek pemahaman',
                style: TextStyle(fontWeight: FontWeight.w700, color: widget.color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (q.image != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GameMedia(q.image, widget.pack, height: 120, radius: BorderRadius.circular(10)),
            ),
          MdText(q.q, size: 15.5),
          const SizedBox(height: 8),
          for (int i = 0; i < q.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.all(12),
                  backgroundColor: _pick == null ? null : (i == q.answer ? GameColors.good.withOpacity(0.15) : (i == _pick ? GameColors.bad.withOpacity(0.15) : null)),
                  side: _pick != null && (i == q.answer || i == _pick) ? BorderSide(color: i == q.answer ? GameColors.good : GameColors.bad, width: 1.5) : BorderSide.none,
                ),
                onPressed: _pick != null
                    ? null
                    : () {
                        setState(() => _pick = i);
                        i == q.answer ? GameFx.good() : GameFx.bad();
                        widget.onAnswered?.call(i == q.answer);
                      },
                child: Text('${String.fromCharCode(65 + i)}.  ${q.options[i]}', style: const TextStyle(fontSize: 14.5)),
              ),
            ),
          if (_pick != null) ...[
            Text(
              _pick == q.answer ? 'Benar! 🎉' : 'Kurang tepat. Jawaban: ${q.correctText}',
              style: TextStyle(fontWeight: FontWeight.w700, color: _pick == q.answer ? GameColors.good : GameColors.bad),
            ),
            if (q.explanation.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: MdText(q.explanation, size: 13.5)),
          ],
        ],
      ),
    );
  }
}

/// Tombol yang membuka lab bawaan lain (blok "lab").
class LabLinkCard extends StatelessWidget {
  final Map<String, dynamic> block;
  final AddonEngineContext ctx;
  const LabLinkCard({super.key, required this.block, required this.ctx});
  @override
  Widget build(BuildContext context) {
    final String addon = gStr(block['addon']);
    final String exp = gStr(block['experiment']);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: GameColors.teal.withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: const CircleAvatar(
            backgroundColor: GameColors.teal,
            child: Icon(Icons.science_rounded, color: Colors.white),
          ),
          title: Text(gStr(block['label'], 'Buka lab'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(exp.isEmpty ? addon : '$addon · $exp'),
          trailing: const Icon(Icons.arrow_forward_rounded),
          onTap: () => ctx.openAddon?.call(context, addon, item: exp.isEmpty ? null : exp),
        ),
      ),
    );
  }
}

/// Render satu blok materi.
Widget buildBlock(BuildContext context, Map<String, dynamic> b, AddonEngineContext ctx, Color color, {void Function(bool correct)? onQuiz}) {
  final AddonPack pack = ctx.pack;
  switch (gStr(b['type'])) {
    case 'text':
      return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: MdText(gStr(b['md'] ?? b['text'])));
    case 'image':
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            GameMedia(gStr(b['src'] ?? b['url']), pack, fit: BoxFit.contain, emojiSize: 80, radius: BorderRadius.circular(12)),
            if (gStr(b['caption']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  gStr(b['caption']),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, color: Colors.grey),
                ),
              ),
          ],
        ),
      );
    case 'video':
      return MediaCard(kind: 'video', url: gStr(b['url'] ?? b['src']), title: gStr(b['title'] ?? b['caption']), pack: pack);
    case 'audio':
      return MediaCard(kind: 'audio', url: gStr(b['src'] ?? b['url']), title: gStr(b['title'] ?? b['caption']), pack: pack);
    case 'file':
      return MediaCard(kind: 'file', url: gStr(b['src'] ?? b['url']), title: gStr(b['name'] ?? b['title']), pack: pack);
    case 'callout':
      return Callout(style: gStr(b['style'], 'tip'), md: gStr(b['md'] ?? b['text']));
    case 'quiz':
      final GameQuestion? q = GameQuestion.fromJson(b);
      return q == null ? const SizedBox.shrink() : InlineQuiz(q: q, pack: pack, color: color, onAnswered: onQuiz);
    case 'lab':
      return LabLinkCard(block: b, ctx: ctx);
    case 'divider':
      return const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider());
    default:
      return const SizedBox.shrink();
  }
}

/// Bintang/centang progres dari skor tersimpan.
bool scoreDone(Map<String, dynamic> scores, String key) => scores.containsKey(key);
int scoreStars(Map<String, dynamic> scores, String key) {
  final Map? s = scores[key] as Map?;
  return s == null ? -1 : GameOutcome.starsFor(gInt(s['best'], 0), gInt(s['total'], 1));
}

void recordScore(Map<String, dynamic> scores, AddonEngineContext ctx, String key, int score, int total) {
  final Map<String, dynamic> prev = Map<String, dynamic>.from(scores[key] as Map? ?? const {});
  final int best = gInt(prev['best'], -1);
  scores[key] = {'best': score > best ? score : best, 'total': total, 'last': score, 'played': gInt(prev['played'], 0) + 1};
  ctx.onScore(key, score, total);
}
