// ============================================================================
// 20. PETUALANGAN PER LEVEL
// Peta level yang terbuka bertahap. Setiap level: cerita (dialog tokoh) →
// tantangan (salah satu game lain, via "ref" atau langsung) → hadiah.
// Opsional: cabang cerita ("choices"), nyawa, cerita penutup ("outro").
// Progres disimpan sebagai skor "<idPetualangan>:<idLevel>".
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_notify.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';

import 'game_kit.dart';

class AdvLevel {
  final String id, title, icon;
  final Offset? pos;
  final List<Map<String, dynamic>> story, outro, choices;
  final Map<String, dynamic>? challenge, reward;
  final List<String> next;
  final int pass;
  const AdvLevel({required this.id, required this.title, this.icon = '', this.pos, this.story = const [], this.outro = const [], this.choices = const [], this.challenge, this.reward, this.next = const [], this.pass = 1});

  bool get storyOnly => challenge == null && choices.isEmpty;
}

List<AdvLevel> parseAdventure(Map<String, dynamic> d) {
  final List<Map<String, dynamic>> raw = gMaps(d['levels']);
  final List<AdvLevel> out = <AdvLevel>[];
  for (int i = 0; i < raw.length; i++) {
    final Map<String, dynamic> l = raw[i];
    final List<dynamic>? p = l['pos'] as List?;
    final List<Map<String, dynamic>> choices = gMaps(l['choices']);
    final List<String> next = l['next'] is List ? gStrs(l['next']) : (choices.isEmpty && i + 1 < raw.length ? [gStr(raw[i + 1]['id'], 'l${i + 2}')] : const <String>[]);
    out.add(
      AdvLevel(
        id: gStr(l['id'], 'l${i + 1}'),
        title: gStr(l['title'], 'Level ${i + 1}'),
        icon: gStr(l['icon']),
        pos: p != null && p.length == 2 ? Offset(gDouble(p[0], 0.5), gDouble(p[1], 0.5)) : null,
        story: gMaps(l['story']),
        outro: gMaps(l['outro']),
        choices: choices,
        challenge: (l['challenge'] as Map?)?.cast<String, dynamic>(),
        reward: (l['reward'] as Map?)?.cast<String, dynamic>(),
        next: next,
        pass: gInt(l['pass_stars'], 1).clamp(0, 3),
      ),
    );
  }
  return out;
}

class AdventurePage extends StatefulWidget {
  final String advId; // id modul (kunci skor)
  final Map<String, dynamic> data;
  final AddonPack pack;
  final Color color;
  final Map<String, dynamic> scores; // dibagi dengan engine (diperbarui langsung)
  final void Function(String key, int score, int total) onScore;
  final Map<String, Map<String, dynamic>> modules; // untuk "ref"
  final GameDef? Function(String type) defOf;
  const AdventurePage({super.key, required this.advId, required this.data, required this.pack, required this.color, required this.scores, required this.onScore, required this.modules, required this.defOf});

  @override
  State<AdventurePage> createState() => _AdventurePageState();
}

class _AdventurePageState extends State<AdventurePage> with SingleTickerProviderStateMixin {
  late final List<AdvLevel> levels = parseAdventure(widget.data);
  late final Map<String, AdvLevel> byId = {for (final AdvLevel l in levels) l.id: l};
  late final int maxLives = gInt(widget.data['lives'], 3);
  late int _lives = maxLives;
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  final ScrollController _scroll = ScrollController();
  bool _scrolled = false;

  Map<String, dynamic> get hero => (widget.data['hero'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};

  @override
  void dispose() {
    _pulse.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- progres
  String _key(AdvLevel l) => '${widget.advId}:${l.id}';
  int stars(AdvLevel l) {
    final Map? s = widget.scores[_key(l)] as Map?;
    return s == null ? -1 : GameOutcome.starsFor(gInt(s['best'], 0), gInt(s['total'], 1));
  }

  bool done(AdvLevel l) => stars(l) >= math.max(1, l.pass) || (l.pass == 0 && stars(l) >= 0);
  String? chosen(AdvLevel l) {
    for (final Map<String, dynamic> c in l.choices) {
      if (widget.scores.containsKey('${_key(l)}>${gStr(c['goto'])}')) return gStr(c['goto']);
    }
    return null;
  }

  List<String> nextOf(AdvLevel l) => l.choices.isNotEmpty ? [if (chosen(l) != null) chosen(l)!] : l.next;
  List<String> allNext(AdvLevel l) => l.choices.isNotEmpty ? l.choices.map((c) => gStr(c['goto'])).toList() : l.next;

  bool unlocked(AdvLevel l) {
    if (levels.isNotEmpty && l.id == levels.first.id) return true;
    return levels.any((p) => done(p) && nextOf(p).contains(l.id));
  }

  int get totalStars => levels.fold<int>(0, (s, l) => s + math.max(0, l.storyOnly || l.choices.isNotEmpty ? 0 : stars(l)));
  int get maxStars => levels.where((l) => !l.storyOnly && l.choices.isEmpty).length * 3;

  List<Map<String, dynamic>> get rewards => [
    for (final AdvLevel l in levels)
      if (l.reward != null && done(l)) l.reward!,
  ];

  void _save(String key, int score, int total) {
    final Map<String, dynamic> prev = Map<String, dynamic>.from(widget.scores[key] as Map? ?? const {});
    final int best = gInt(prev['best'], -1);
    widget.scores[key] = {'best': math.max(best, score), 'total': total, 'last': score, 'played': gInt(prev['played'], 0) + 1};
    widget.onScore(key, score, total);
  }

  // ---------------------------------------------------------------- alur level
  Future<void> _open(AdvLevel l) async {
    if (!unlocked(l)) {
      _toast('Selesaikan level sebelumnya dulu 🔒');
      return;
    }
    if (_lives <= 0 && l.challenge != null) {
      _noLives();
      return;
    }
    if (l.story.isNotEmpty) {
      final bool ok = await _story(l.story, l.title);
      if (!ok || !mounted) return;
    }
    if (l.choices.isNotEmpty) return _choose(l);
    if (l.challenge == null) {
      _save(_key(l), 3, 3);
      setState(() {});
      return _afterPass(l, 3);
    }
    final Map<String, dynamic> ch = l.challenge!;
    final String ref = gStr(ch['ref']);
    Map<String, dynamic>? data;
    if (ref.isNotEmpty) {
      data = widget.modules[ref];
    } else {
      data = Map<String, dynamic>.from(ch)..remove('game');
    }
    final String type = gStr(ch['game'], gStr(data?['type']));
    final GameDef? def = widget.defOf(type);
    if (data == null || def == null) {
      _toast(data == null ? 'Materi tantangan "$ref" tidak ditemukan di addon ini.' : 'Jenis game "$type" belum didukung.');
      return;
    }
    data = {...data, 'type': type, 'title': gStr(data['title'], l.title)};
    GameOutcome? best;
    await GamePlayPage.open(
      context,
      def: def,
      data: data,
      pack: widget.pack,
      title: '${l.title} · ${def.label}',
      onOutcome: (o) {
        if (best == null || o.ratio > best!.ratio) best = o;
        _save(_key(l), o.score, o.total);
      },
    );
    if (!mounted) return;
    setState(() {});
    final GameOutcome? b = best;
    if (b == null) return;
    if (b.stars >= math.max(1, l.pass)) {
      await _afterPass(l, b.stars);
    } else {
      setState(() => _lives = math.max(0, _lives - 1));
      _toast(_lives > 0 ? 'Belum lolos (butuh ${math.max(1, l.pass)} ⭐). Nyawa tersisa $_lives.' : 'Nyawa habis!');
      if (_lives <= 0) _noLives();
    }
  }

  Future<void> _afterPass(AdvLevel l, int s) async {
    if (l.outro.isNotEmpty) await _story(l.outro, l.title);
    if (!mounted) return;
    final List<String> opened = nextOf(l).where((id) => byId[id] != null).toList();
    final bool ending = allNext(l).isEmpty;
    await AddonDialog.show<void>(
      context,
      title: ending ? 'Petualangan tamat! 🏆' : 'Level selesai!',
      icon: ending ? Icons.emoji_events_rounded : Icons.flag_rounded,
      color: ending ? GameColors.gold : widget.color,
      dismissible: false,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!l.storyOnly)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [for (int i = 0; i < 3; i++) Icon(i < s ? Icons.star_rounded : Icons.star_outline_rounded, color: i < s ? GameColors.gold : Colors.grey, size: 40)],
            ),
          if (l.reward != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: gameBox(GameColors.gold),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GameMedia(gStr(l.reward!['icon'], '🎁'), widget.pack, width: 44, height: 44, emojiSize: 34),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text('Kamu mendapat: ${gStr(l.reward!['item'], 'Hadiah')}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ],
          if (ending)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Total $totalStars dari $maxStars bintang',
                style: TextStyle(color: widget.color, fontWeight: FontWeight.w600),
              ),
            ),
          if (!ending && opened.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('Terbuka: ${opened.map((id) => byId[id]!.title).join(', ')}', textAlign: TextAlign.center),
            ),
        ],
      ),
      actions: [AddonDialogAction<void>('Lanjut', icon: Icons.arrow_forward_rounded, primary: true, color: widget.color)],
    );
  }

  Future<void> _choose(AdvLevel l) async {
    final String? goto = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(gStr(widget.data['choice_prompt'], 'Pilih jalanmu:'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              for (final Map<String, dynamic> c in l.choices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GameButton(gStr(c['text'], 'Pilihan'), icon: Icons.alt_route_rounded, color: widget.color, outline: chosen(l) != gStr(c['goto']), onTap: () => Navigator.of(ctx).pop(gStr(c['goto']))),
                ),
            ],
          ),
        ),
      ),
    );
    if (goto == null || !mounted) return;
    // satu jalur aktif: hapus pilihan lama di peta lokal
    for (final Map<String, dynamic> c in l.choices) {
      widget.scores.remove('${_key(l)}>${gStr(c['goto'])}');
    }
    _save('${_key(l)}>$goto', 1, 1);
    _save(_key(l), 3, 3);
    setState(() {});
    _toast('Jalur menuju "${byId[goto]?.title ?? goto}" terbuka!');
  }

  Future<void> _noLives() async {
    await AddonDialog.show<void>(
      context,
      title: 'Nyawa habis 💔',
      message: 'Istirahat sejenak, baca lagi materinya, lalu coba kembali.',
      icon: Icons.heart_broken_rounded,
      color: AddonUi.rose,
      dismissible: false,
      actions: const [AddonDialogAction<void>('Isi nyawa & coba lagi', icon: Icons.favorite_rounded, primary: true, color: AddonUi.rose)],
    );
    if (mounted) setState(() => _lives = maxLives);
  }

  void _toast(String t) => AddonNotify.success(context, t);

  Future<bool> _story(List<Map<String, dynamic>> lines, String title) async {
    final bool? r = await Navigator.of(context).push<bool>(
      PageRouteBuilder<bool>(
        opaque: false,
        barrierColor: Colors.black54,
        pageBuilder: (_, __, ___) => _StoryView(lines: lines, title: title, hero: hero, pack: widget.pack, color: widget.color),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      ),
    );
    return r ?? false;
  }

  // ---------------------------------------------------------------- tampilan
  @override
  Widget build(BuildContext context) {
    final Color col = widget.color;
    final String map = gStr(widget.data['map']);
    final bool mapMode = map.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(gStr(widget.data['title'], 'Petualangan'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        actions: [
          Padding(padding: const EdgeInsets.only(right: 6), child: HeartsChip(_lives, maxLives)),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Center(
              child: HudChip(icon: Icons.star_rounded, text: '$totalStars/$maxStars', color: GameColors.gold),
            ),
          ),
          IconButton(
            tooltip: 'Tas hadiah',
            icon: Badge(isLabelVisible: rewards.isNotEmpty, label: Text('${rewards.length}'), child: const Icon(Icons.backpack_outlined)),
            onPressed: _bag,
          ),
        ],
      ),
      body: levels.isEmpty
          ? const GameEmpty('Petualangan belum punya level.')
          : LayoutBuilder(
              builder: (context, c) {
                final double w = c.maxWidth;
                final double h = mapMode ? math.max(c.maxHeight, w / gDouble(widget.data['map_aspect'], 0.62)) : math.max(c.maxHeight, levels.length * 132.0 + 180);
                final List<Offset> pts = [
                  for (int i = 0; i < levels.length; i++) levels[i].pos != null ? Offset(levels[i].pos!.dx * w, levels[i].pos!.dy * h) : Offset(w / 2 + math.sin(i * 1.15) * math.min(w * 0.3, 220), h - 110 - i * 132.0),
                ];
                if (!_scrolled) {
                  _scrolled = true;
                  int cur = 0;
                  for (int i = 0; i < levels.length; i++) {
                    if (unlocked(levels[i])) cur = i;
                  }
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!_scroll.hasClients) return;
                    final double target = (h - pts[cur].dy - c.maxHeight / 2).clamp(0.0, _scroll.position.maxScrollExtent);
                    _scroll.jumpTo(target);
                  });
                }
                return SingleChildScrollView(
                  controller: _scroll,
                  reverse: true,
                  child: SizedBox(
                    width: w,
                    height: h,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: mapMode
                              ? GameMedia(map, widget.pack, fit: BoxFit.cover)
                              : DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [col.withOpacity(0.10), GameColors.teal.withOpacity(0.10), GameColors.purple.withOpacity(0.12)]),
                                  ),
                                ),
                        ),
                        if (!mapMode)
                          for (int i = 0; i < (h / 260).floor(); i++)
                            Positioned(
                              left: (i * 97 % 100) / 100 * (w - 60),
                              top: i * 260.0 + 40,
                              child: Opacity(opacity: 0.35, child: Text(const ['☁️', '🌳', '⛰️', '🌸', '🏝️', '🌙'][i % 6], style: const TextStyle(fontSize: 38))),
                            ),
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _PathPainter(
                                levels: levels,
                                pts: pts,
                                byIndex: {for (int i = 0; i < levels.length; i++) levels[i].id: i},
                                allNext: allNext,
                                openStates: [for (final AdvLevel l in levels) unlocked(l)],
                                color: col,
                              ),
                            ),
                          ),
                        ),
                        for (int i = 0; i < levels.length; i++) _node(i, pts[i], col),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _node(int i, Offset p, Color col) {
    final AdvLevel l = levels[i];
    final bool open = unlocked(l), ok = done(l);
    final int s = stars(l);
    final bool current = open && !ok;
    const double d = 66;
    final Widget circle = Container(
      width: d,
      height: d,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: open ? LinearGradient(colors: [ok ? GameColors.good : col, (ok ? GameColors.good : col).withOpacity(0.7)], begin: Alignment.topLeft, end: Alignment.bottomRight) : null,
        color: open ? null : Colors.grey.shade400,
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: [BoxShadow(color: (open ? col : Colors.black).withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: !open
          ? const Icon(Icons.lock_rounded, color: Colors.white)
          : (l.icon.isNotEmpty
                ? GameMedia(l.icon, widget.pack, width: 36, height: 36, emojiSize: 28)
                : Text(
                    '${i + 1}',
                    style: const TextStyle(color: Colors.white, fontSize: 20.5, fontWeight: FontWeight.w700),
                  )),
    );
    return Positioned(
      left: p.dx - 70,
      top: p.dy - d / 2,
      width: 140,
      child: GestureDetector(
        onTap: () => _open(l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            current ? ScaleTransition(scale: Tween<double>(begin: 0.94, end: 1.08).animate(_pulse), child: circle) : circle,
            if (ok && !l.storyOnly && l.choices.isEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [for (int k = 0; k < 3; k++) Icon(k < s ? Icons.star_rounded : Icons.star_outline_rounded, size: 18, color: k < s ? GameColors.gold : Colors.grey)],
              ),
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: Theme.of(context).cardColor.withOpacity(0.92), borderRadius: BorderRadius.circular(10)),
              child: Text(
                l.title,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: open ? null : Colors.grey),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _bag() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tas Hadiah', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            if (rewards.isEmpty) const Text('Belum ada hadiah. Selesaikan level untuk mengumpulkannya!'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final Map<String, dynamic> r in rewards)
                  Container(
                    width: 104,
                    padding: const EdgeInsets.all(10),
                    decoration: gameBox(GameColors.gold),
                    child: Column(
                      children: [
                        GameMedia(gStr(r['icon'], '🎁'), widget.pack, width: 48, height: 48, emojiSize: 36),
                        const SizedBox(height: 6),
                        Text(
                          gStr(r['item'], 'Hadiah'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _PathPainter extends CustomPainter {
  final List<AdvLevel> levels;
  final List<Offset> pts;
  final Map<String, int> byIndex;
  final List<String> Function(AdvLevel) allNext;
  final List<bool> openStates;
  final Color color;
  _PathPainter({required this.levels, required this.pts, required this.byIndex, required this.allNext, required this.openStates, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < levels.length; i++) {
      for (final String n in allNext(levels[i])) {
        final int? j = byIndex[n];
        if (j == null) continue;
        final bool lit = openStates[i] && openStates[j];
        final Offset a = pts[i], b = pts[j];
        final Offset mid = Offset((a.dx + b.dx) / 2 + (b.dy - a.dy) * 0.18, (a.dy + b.dy) / 2);
        final Path path = Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
        canvas.drawPath(
          path,
          Paint()
            ..color = Colors.white.withOpacity(0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 16
            ..strokeCap = StrokeCap.round,
        );
        // garis putus-putus
        for (final ui in path.computeMetrics()) {
          for (double t = 0; t < ui.length; t += 22) {
            canvas.drawPath(
              ui.extractPath(t, math.min(t + 11, ui.length)),
              Paint()
                ..color = lit ? color : Colors.grey.shade400
                ..style = PaintingStyle.stroke
                ..strokeWidth = 6
                ..strokeCap = StrokeCap.round,
            );
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PathPainter o) {
    if (o.color != color || o.levels.length != levels.length || o.pts.length != pts.length || o.openStates.length != openStates.length) return true;
    for (int i = 0; i < openStates.length; i++) {
      if (o.openStates[i] != openStates[i]) return true;
    }
    for (int i = 0; i < pts.length; i++) {
      if (o.pts[i] != pts[i]) return true;
    }
    return false;
  }
}

// ---------------------------------------------------------------- dialog cerita
class _StoryView extends StatefulWidget {
  final List<Map<String, dynamic>> lines;
  final String title;
  final Map<String, dynamic> hero;
  final AddonPack pack;
  final Color color;
  const _StoryView({required this.lines, required this.title, required this.hero, required this.pack, required this.color});
  @override
  State<_StoryView> createState() => _StoryViewState();
}

class _StoryViewState extends State<_StoryView> {
  int _i = 0;

  void _next() {
    if (_i + 1 >= widget.lines.length) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _i++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic> l = widget.lines[_i];
    final String who = gStr(l['who']);
    final bool isHero = who.isNotEmpty && who == gStr(widget.hero['name']);
    final String avatar = gStr(l['avatar'], isHero ? gStr(widget.hero['avatar'], '🧒') : '🧑‍🏫');
    final bool right = gStr(l['side']) == 'right' || (gStr(l['side']).isEmpty && isHero);
    final Widget av = Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        shape: BoxShape.circle,
        border: Border.all(color: widget.color, width: 3),
      ),
      clipBehavior: Clip.antiAlias,
      child: Center(child: GameMedia(avatar, widget.pack, width: 96, height: 96, fit: BoxFit.cover, emojiSize: 56)),
    );
    return Material(
      color: Colors.transparent,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _next,
        child: SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: 8,
                right: 8,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text(
                    'Lewati ⏭',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              Positioned(
                top: 16,
                left: 16,
                right: 100,
                child: Text(
                  widget.title,
                  style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w700),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                      children: [
                        if (gStr(l['image']).isNotEmpty)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: GameMedia(gStr(l['image']), widget.pack, height: 180, radius: BorderRadius.circular(14)),
                            ),
                          ),
                        av,
                        const SizedBox(height: 8),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Container(
                            key: ValueKey<int>(_i),
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: widget.color, width: 2),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (who.isNotEmpty)
                                  Text(
                                    who,
                                    style: TextStyle(fontWeight: FontWeight.w700, color: widget.color),
                                  ),
                                const SizedBox(height: 4),
                                Text(gStr(l['text']), style: const TextStyle(fontSize: 14, height: 1.4)),
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Text('${_i + 1}/${widget.lines.length}  ketuk untuk lanjut ▶', style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
                                ),
                              ],
                            ),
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
      ),
    );
  }
}
