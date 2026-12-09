// ============================================================================
// GAME KONSEP: Pasangkan · Urutkan · Kelompokkan · Benar–Salah Kilat ·
//              Kartu Memori · Cari yang Beda · Labeli Gambar
// Isi setiap item boleh teks, emoji, atau gambar ("assets/..." / URL).
// ============================================================================

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game_kit.dart';

/// Item tampilan: teks/emoji atau gambar.
class _Face extends StatelessWidget {
  final String v;
  final GameArgs a;
  final double size;
  final TextStyle? style;
  const _Face(this.v, this.a, {this.size = 56, this.style});
  @override
  Widget build(BuildContext context) => GameMedia.isPicture(v)
      ? GameMedia(v, a.pack, height: size, width: size * 1.4, radius: BorderRadius.circular(8))
      : Text(
          v,
          textAlign: TextAlign.center,
          style: style ?? const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.25),
        );
}

String _itemText(dynamic x) => x is Map
    ? gStr(x['image']).isNotEmpty && gStr(x['text']).isEmpty
          ? gStr(x['image'])
          : gStr(x['text'] ?? x['name'])
    : gStr(x);

// ============================================================================
// 6. PASANGKAN
// ============================================================================
class MatchingGame extends StatefulWidget {
  final GameArgs args;
  const MatchingGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => gMaps(d['pairs']).length < 2 ? 'Butuh minimal 2 pasangan.' : null;
  @override
  State<MatchingGame> createState() => _MatchingGameState();
}

class _MatchingGameState extends State<MatchingGame> {
  late final List<(String, String)> pairs = shuffled(
    gMaps(widget.args.data['pairs']).map((p) => (gStr(p['left'] ?? p['a']), gStr(p['right'] ?? p['b']))).where((p) => p.$1.isNotEmpty && p.$2.isNotEmpty),
    widget.args.rnd,
  );
  static const int perPage = 6;
  int _page = 0, _score = 0;
  late List<int> _left, _right; // indeks pasangan
  final Map<int, int> _matched = <int, int>{}; // pasangan → warna
  final Set<int> _missed = <int>{};
  int? _selL, _selR, _wrongL, _wrongR;
  late final GameClock _clock = GameClock(widget.args.timeLimit, _end);

  int get _pages => (pairs.length / perPage).ceil();

  @override
  void initState() {
    super.initState();
    _setup();
    _clock.start();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _setup() {
    final List<int> ids = [for (int i = _page * perPage; i < math.min(pairs.length, (_page + 1) * perPage); i++) i];
    _left = shuffled(ids, widget.args.rnd);
    _right = shuffled(ids, widget.args.rnd);
  }

  void _tap({int? l, int? r}) {
    if (l != null && _matched.containsKey(l)) return;
    if (r != null && _matched.containsKey(r)) return;
    setState(() {
      if (l != null) _selL = l;
      if (r != null) _selR = r;
      _wrongL = _wrongR = null;
    });
    if (_selL == null || _selR == null) return;
    if (_selL == _selR) {
      GameFx.good();
      setState(() {
        _matched[_selL!] = _matched.length % GameColors.palette.length;
        if (!_missed.contains(_selL)) _score++;
        _selL = _selR = null;
      });
      if (_left.every(_matched.containsKey)) {
        Future<void>.delayed(const Duration(milliseconds: 600), () {
          if (!mounted) return;
          if (_page + 1 < _pages) {
            setState(() {
              _page++;
              _setup();
            });
          } else {
            _end();
          }
        });
      }
    } else {
      GameFx.bad();
      setState(() {
        _missed.add(_selL!);
        _wrongL = _selL;
        _wrongR = _selR;
        _selL = _selR = null;
      });
    }
  }

  void _end() {
    _clock.stop();
    widget.args.finish(GameOutcome(_score, pairs.length, note: 'Poin dihitung dari pasangan yang benar pada percobaan pertama'));
  }

  Widget _tile(int id, bool left) {
    final String v = left ? pairs[id].$1 : pairs[id].$2;
    final int? m = _matched[id];
    final bool sel = left ? _selL == id : _selR == id;
    final bool wrong = left ? _wrongL == id : _wrongR == id;
    final Color c = m != null ? GameColors.palette[m] : (wrong ? GameColors.bad : (sel ? widget.args.color : Theme.of(context).dividerColor));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: m != null || sel || wrong ? c.withOpacity(0.16) : Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: sel || m != null ? BorderSide(color: c, width: 2) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => left ? _tap(l: id) : _tap(r: id),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Center(child: _Face(v, widget.args, size: 48)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      GameHud([
        if (widget.args.timeLimit > 0) ClockChip(_clock),
        HudChip(icon: Icons.link_rounded, text: '${_matched.length}/${pairs.length} pasangan', color: GameColors.good),
        if (_pages > 1) HudChip(icon: Icons.layers_outlined, text: 'Bagian ${_page + 1}/$_pages', color: widget.args.color),
      ]),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Column(children: [for (final int i in _left) _tile(i, true)])),
                  const SizedBox(width: 14),
                  Expanded(child: Column(children: [for (final int i in _right) _tile(i, false)])),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

// ============================================================================
// 7. URUTKAN
// ============================================================================
class SequenceGame extends StatefulWidget {
  final GameArgs args;
  const SequenceGame({super.key, required this.args});
  static List<Map<String, dynamic>> rounds(Map<String, dynamic> d) {
    final List<Map<String, dynamic>> r = gMaps(d['rounds']);
    return r.isNotEmpty ? r : [d];
  }

  static String? problem(Map<String, dynamic> d) => rounds(d).every((r) => (r['items'] as List?)?.length != null && (r['items'] as List).length >= 2) ? null : 'Setiap urutan butuh minimal 2 item.';
  @override
  State<SequenceGame> createState() => _SequenceGameState();
}

class _SequenceGameState extends State<SequenceGame> {
  late final List<Map<String, dynamic>> rounds = SequenceGame.rounds(widget.args.data);
  int _i = 0, _score = 0, _total = 0;
  late List<int> _order; // indeks item asli dalam urutan tampil
  late List<String> _items;
  bool _checked = false;
  late final GameClock _clock = GameClock(widget.args.timeLimit, _end);

  @override
  void initState() {
    super.initState();
    _setup();
    _clock.start();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _setup() {
    _items = [for (final dynamic x in (rounds[_i]['items'] as List? ?? const [])) _itemText(x)];
    final List<int> ids = List<int>.generate(_items.length, (i) => i);
    _order = shuffled(ids, widget.args.rnd);
    for (int t = 0; t < 5 && _items.length > 1 && List<int>.generate(_order.length, (i) => i).every((i) => _order[i] == i); t++) {
      _order = shuffled(ids, widget.args.rnd);
    }
    _checked = false;
  }

  void _check() {
    final int ok = List<int>.generate(_order.length, (i) => i).where((i) => _order[i] == i).length;
    ok == _order.length ? GameFx.good() : GameFx.bad();
    setState(() {
      _checked = true;
      _score += ok;
      _total += _order.length;
    });
  }

  void _next() {
    if (_i + 1 >= rounds.length) return _end();
    setState(() {
      _i++;
      _setup();
    });
  }

  void _end() {
    _clock.stop();
    if (!_checked) _total += _order.length;
    widget.args.finish(GameOutcome(_score, math.max(1, _total), note: 'Poin = item yang berada di posisi benar'));
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    final Map<String, dynamic> r = rounds[_i];
    final String prompt = gStr(r['prompt'] ?? r['question'], 'Urutkan dari atas ke bawah');
    return Column(
      children: [
        GameHud([
          if (widget.args.timeLimit > 0) ClockChip(_clock),
          if (rounds.length > 1) HudChip(icon: Icons.format_list_numbered_rounded, text: '${_i + 1}/${rounds.length}', color: col),
          HudChip(icon: Icons.check_rounded, text: '$_score poin', color: GameColors.good),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Icon(Icons.swap_vert_rounded, color: col),
              const SizedBox(width: 8),
              Expanded(
                child: Text(prompt, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
        if (gStr(r['top_label']).isNotEmpty)
          Text(
            '▲ ${gStr(r['top_label'])}',
            style: TextStyle(color: col, fontWeight: FontWeight.w700, fontSize: 12),
          ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ReorderableListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                buildDefaultDragHandles: false,
                itemCount: _order.length,
                onReorder: (a, b) {
                  if (_checked) return;
                  setState(() {
                    if (b > a) b--;
                    _order.insert(b, _order.removeAt(a));
                  });
                },
                itemBuilder: (_, i) {
                  final int id = _order[i];
                  final bool ok = _checked && id == i;
                  final Color c = !_checked ? col : (ok ? GameColors.good : GameColors.bad);
                  return Padding(
                    key: ValueKey<int>(id),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: ReorderableDragStartListener(
                      index: i,
                      enabled: !_checked,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: gameBox(c, alpha: _checked ? 0.14 : 0.06),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 14,
                              backgroundColor: c.withOpacity(0.18),
                              child: Text(
                                '${i + 1}',
                                style: TextStyle(fontWeight: FontWeight.w700, color: c, fontSize: 13),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Align(alignment: Alignment.centerLeft, child: _Face(_items[id], widget.args, size: 44)),
                            ),
                            if (_checked && !ok)
                              Text(
                                '→ ${id + 1}',
                                style: const TextStyle(color: GameColors.bad, fontWeight: FontWeight.w700),
                              ),
                            if (!_checked) Icon(Icons.drag_indicator_rounded, color: Theme.of(context).disabledColor),
                            if (ok) const Icon(Icons.check_circle_rounded, color: GameColors.good),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        if (gStr(r['bottom_label']).isNotEmpty)
          Text(
            '▼ ${gStr(r['bottom_label'])}',
            style: TextStyle(color: col, fontWeight: FontWeight.w700, fontSize: 12),
          ),
        if (_checked && gStr(r['explanation']).isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(gStr(r['explanation']), textAlign: TextAlign.center),
          ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: _checked ? GameButton(_i + 1 >= rounds.length ? 'Lihat hasil' : 'Berikutnya', icon: Icons.arrow_forward_rounded, color: col, onTap: _next) : GameButton('Periksa urutan', icon: Icons.fact_check_outlined, color: col, onTap: _check),
        ),
      ],
    );
  }
}

// ============================================================================
// 8. KELOMPOKKAN
// ============================================================================
class CategorizeGame extends StatefulWidget {
  final GameArgs args;
  const CategorizeGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => gMaps(d['categories']).length < 2 ? 'Butuh minimal 2 kategori.' : null;
  @override
  State<CategorizeGame> createState() => _CategorizeGameState();
}

class _CategorizeGameState extends State<CategorizeGame> {
  late final List<Map<String, dynamic>> cats = gMaps(widget.args.data['categories']);
  late final List<(String, int)> items = shuffled(
    [
      for (int c = 0; c < cats.length; c++)
        for (final dynamic x in (cats[c]['items'] as List? ?? const [])) (_itemText(x), c),
    ].where((e) => e.$1.isNotEmpty),
    widget.args.rnd,
  );
  int _i = 0, _score = 0;
  int? _flash; // kategori yang baru dipilih
  bool? _ok;
  final List<int> _counts = <int>[];
  late final GameClock _clock = GameClock(widget.args.timeLimit, _end);

  Color _c(int i) {
    final String hex = gStr(cats[i]['color']).replaceFirst('#', '');
    final int? v = int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
    return v != null ? Color(v) : GameColors.palette[i % GameColors.palette.length];
  }

  @override
  void initState() {
    super.initState();
    _counts.addAll(List<int>.filled(cats.length, 0));
    _clock.start();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _drop(int c) {
    if (_ok != null || _i >= items.length) return;
    final bool ok = items[_i].$2 == c;
    ok ? GameFx.good() : GameFx.bad();
    setState(() {
      _flash = c;
      _ok = ok;
      if (ok) {
        _score++;
        _counts[c]++;
      }
    });
    Future<void>.delayed(Duration(milliseconds: ok ? 450 : 1200), () {
      if (!mounted) return;
      if (_i + 1 >= items.length) return _end();
      setState(() {
        _i++;
        _ok = null;
        _flash = null;
      });
    });
  }

  void _end() {
    _clock.stop();
    widget.args.finish(GameOutcome(_score, items.length));
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const GameEmpty('Kategori belum berisi item.');
    final Color col = widget.args.color;
    final (String, int) it = items[math.min(_i, items.length - 1)];
    final Color border = _ok == null ? col : (_ok! ? GameColors.good : GameColors.bad);
    // Kartu berukuran tetap (Container + alignment tanpa ukuran akan melebar
    // memenuhi layar — itu yang membuat kartu tampak tinggi sekali).
    final Widget card = Container(
      width: 240,
      height: 150,
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border, width: 2.5),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.10), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Column(
        children: [
          Icon(Icons.drag_indicator_rounded, size: 18, color: col.withOpacity(0.4)),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _Face(it.$1, widget.args, size: 76, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.15)),
              ),
            ),
          ),
        ],
      ),
    );
    Widget ghost(double o, double angle, double dy) => Transform.translate(
      offset: Offset(0, dy),
      child: Transform.rotate(
        angle: angle,
        child: Container(
          width: 240,
          height: 150,
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor.withOpacity(o),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: col.withOpacity(0.22), width: 1.5),
          ),
        ),
      ),
    );
    final int remaining = items.length - _i;
    final Widget top = _ok == null
        ? Draggable<int>(
            data: 0,
            feedback: Material(
              color: Colors.transparent,
              child: Transform.rotate(angle: 0.05, child: card),
            ),
            childWhenDragging: Opacity(opacity: 0.25, child: card),
            child: card,
          )
        : card;
    // tumpukan kartu: sisa kartu tampak di belakang, kartu baru muncul dengan animasi
    final Widget deck = SizedBox(
      width: 268,
      height: 178,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (remaining > 2) ghost(0.55, -0.05, 14),
          if (remaining > 1) ghost(0.8, 0.035, 7),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(scale: Tween<double>(begin: 0.92, end: 1).animate(a), child: child),
            ),
            child: KeyedSubtree(key: ValueKey<int>(_i), child: top),
          ),
        ],
      ),
    );
    return Column(
      children: [
        GameHud([
          if (widget.args.timeLimit > 0) ClockChip(_clock),
          HudChip(icon: Icons.style_outlined, text: '${math.min(_i + 1, items.length)}/${items.length}', color: col),
          HudChip(icon: Icons.check_rounded, text: '$_score benar', color: GameColors.good),
        ]),
        Text(
          gStr(widget.args.data['prompt'], 'Seret kartu ke kelompok yang tepat (atau ketuk kelompoknya)'),
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).disabledColor),
        ),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                deck,
                const SizedBox(height: 10),
                // tinggi tetap agar kartu tidak melompat saat umpan balik muncul
                SizedBox(
                  height: 22,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 150),
                    opacity: _ok == null ? 0 : 1,
                    child: Text(
                      _ok == null ? '' : (_ok! ? 'Tepat!' : 'Seharusnya: ${gStr(cats[it.$2]['name'])}'),
                      style: TextStyle(fontWeight: FontWeight.w700, color: _ok == true ? GameColors.good : GameColors.bad),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
          child: Row(
            children: [
              for (int c = 0; c < cats.length; c++)
                Expanded(
                  child: DragTarget<int>(
                    onAcceptWithDetails: (_) => _drop(c),
                    builder: (_, cand, __) {
                      final Color cc = _c(c);
                      final bool hi = cand.isNotEmpty || _flash == c;
                      return GestureDetector(
                        onTap: () => _drop(c),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
                          decoration: BoxDecoration(
                            color: cc.withOpacity(hi ? 0.32 : 0.12),
                            borderRadius: BorderRadius.circular(18),
                            border: hi ? Border.all(color: cc, width: 2.5) : null,
                          ),
                          child: Column(
                            children: [
                              if (gStr(cats[c]['icon']).isNotEmpty) Text(gStr(cats[c]['icon']), style: const TextStyle(fontSize: 22.5)),
                              Text(
                                gStr(cats[c]['name']),
                                textAlign: TextAlign.center,
                                style: TextStyle(fontWeight: FontWeight.w700, color: cc),
                              ),
                              const SizedBox(height: 4),
                              Text('${_counts[c]}', style: TextStyle(fontSize: 12, color: cc)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 9. BENAR–SALAH KILAT
// ============================================================================
class TrueFalseGame extends StatefulWidget {
  final GameArgs args;
  const TrueFalseGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => gMaps(d['statements']).isEmpty ? 'Daftar pernyataan masih kosong.' : null;
  @override
  State<TrueFalseGame> createState() => _TrueFalseGameState();
}

class _TrueFalseGameState extends State<TrueFalseGame> {
  late final List<Map<String, dynamic>> st = shuffled(gMaps(widget.args.data['statements']), widget.args.rnd);
  late final int per = gInt(widget.args.data['seconds_per_item'], 8);
  int _i = 0, _score = 0, _combo = 0, _best = 0, _points = 0;
  double _dx = 0;
  bool? _ok;
  late final GameClock _clock = GameClock(per, () => _answer(null));

  @override
  void initState() {
    super.initState();
    if (per > 0) _clock.start();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _answer(bool? v) {
    if (_ok != null) return;
    _clock.stop();
    final bool ok = v != null && v == gBool(st[_i]['answer'], true);
    ok ? GameFx.good() : GameFx.bad();
    setState(() {
      _ok = ok;
      if (ok) {
        _score++;
        _combo++;
        _best = math.max(_best, _combo);
        _points += 10 * math.min(_combo, 5);
      } else {
        _combo = 0;
      }
    });
    Future<void>.delayed(Duration(milliseconds: gStr(st[_i]['explanation']).isNotEmpty && !ok ? 1800 : 800), () {
      if (!mounted) return;
      if (_i + 1 >= st.length) {
        widget.args.finish(GameOutcome(_score, st.length, note: '$_points poin · combo terbaik ×$_best'));
        return;
      }
      setState(() {
        _i++;
        _ok = null;
        _dx = 0;
      });
      if (per > 0) {
        _clock.reset(per);
        _clock.start();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic> s = st[_i];
    final bool truth = gBool(s['answer'], true);
    final Color edge = _ok == null ? (_dx > 30 ? GameColors.good : (_dx < -30 ? GameColors.bad : widget.args.color)) : (_ok! ? GameColors.good : GameColors.bad);
    return Column(
      children: [
        GameHud([
          if (per > 0) ClockChip(_clock),
          HudChip(icon: Icons.format_list_numbered_rounded, text: '${_i + 1}/${st.length}', color: widget.args.color),
          HudChip(icon: Icons.bolt_rounded, text: 'Combo ×${math.min(math.max(_combo, 1), 5)}', color: GameColors.orange),
          HudChip(icon: Icons.star_rounded, text: '$_points', color: GameColors.gold),
        ]),
        const Text('Geser kanan = BENAR · kiri = SALAH', style: TextStyle(fontSize: 12, color: Colors.grey)),
        Expanded(
          child: Center(
            child: GestureDetector(
              onHorizontalDragUpdate: _ok != null ? null : (d) => setState(() => _dx += d.delta.dx),
              onHorizontalDragEnd: _ok != null
                  ? null
                  : (_) {
                      if (_dx > 90) {
                        _answer(true);
                      } else if (_dx < -90) {
                        _answer(false);
                      } else {
                        setState(() => _dx = 0);
                      }
                    },
              child: Transform.translate(
                offset: Offset(_dx, 0),
                child: Transform.rotate(
                  angle: _dx / 900,
                  child: Container(
                    width: 340,
                    constraints: const BoxConstraints(minHeight: 220),
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: edge, width: 3),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 8))],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (gStr(s['image']).isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: GameMedia(gStr(s['image']), widget.args.pack, height: 110, emojiSize: 64, radius: BorderRadius.circular(12)),
                          ),
                        Text(
                          gStr(s['text']),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, height: 1.35),
                        ),
                        if (_ok != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            _ok! ? 'Tepat!' : 'Kurang tepat — pernyataan ini ${truth ? 'BENAR' : 'SALAH'}',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.w700, color: _ok! ? GameColors.good : GameColors.bad),
                          ),
                          if (gStr(s['explanation']).isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(gStr(s['explanation']), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: GameButton('SALAH', icon: Icons.close_rounded, color: GameColors.bad, onTap: _ok == null ? () => _answer(false) : null),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GameButton('BENAR', icon: Icons.check_rounded, color: GameColors.good, onTap: _ok == null ? () => _answer(true) : null),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 10. KARTU MEMORI
// ============================================================================
class MemoryGame extends StatefulWidget {
  final GameArgs args;
  const MemoryGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => gMaps(d['pairs']).length < 2 ? 'Butuh minimal 2 pasangan kartu.' : null;
  @override
  State<MemoryGame> createState() => _MemoryGameState();
}

class _MemoryGameState extends State<MemoryGame> {
  late final List<(String, String)> pairs = shuffled(gMaps(widget.args.data['pairs']).map((p) => (gStr(p['a'] ?? p['left']), gStr(p['b'] ?? p['right']))).where((p) => p.$1.isNotEmpty), widget.args.rnd).take(12).toList();
  late final List<(int, String)> cards = shuffled([
    for (int i = 0; i < pairs.length; i++) ...[(i, pairs[i].$1), (i, pairs[i].$2.isEmpty ? pairs[i].$1 : pairs[i].$2)],
  ], widget.args.rnd);
  final Set<int> _open = <int>{};
  final Set<int> _done = <int>{};
  int _moves = 0;
  bool _busy = false;
  Timer? _hideTimer;
  late final GameClock _clock = GameClock(widget.args.timeLimit, _end);

  @override
  void initState() {
    super.initState();
    _clock.start();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _clock.dispose();
    super.dispose();
  }

  void _flip(int i) {
    if (_busy || _open.contains(i) || _done.contains(cards[i].$1)) return;
    GameFx.tap();
    setState(() => _open.add(i));
    if (_open.length < 2) return;
    _moves++;
    final List<int> o = _open.toList();
    if (cards[o[0]].$1 == cards[o[1]].$1) {
      GameFx.good();
      setState(() {
        _done.add(cards[o[0]].$1);
        _open.clear();
      });
      if (_done.length == pairs.length) {
        _clock.stop();
        Future<void>.delayed(const Duration(milliseconds: 500), () {
          if (mounted) _end();
        });
      }
    } else {
      _busy = true;
      _hideTimer?.cancel();
      _hideTimer = Timer(const Duration(milliseconds: 850), () {
        if (!mounted) return;
        setState(() {
          _open.clear();
          _busy = false;
        });
      });
    }
  }

  void _end() {
    _clock.stop();
    final int n = pairs.length;
    final int extra = math.max(0, _moves - n);
    final int score = _done.length < n ? _done.length : math.max((n / 3).ceil(), n - extra ~/ 2);
    widget.args.finish(GameOutcome(score, n, note: '$_moves langkah'));
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    return Column(
      children: [
        GameHud([
          if (widget.args.timeLimit > 0) ClockChip(_clock),
          HudChip(icon: Icons.touch_app_outlined, text: '$_moves langkah', color: col),
          HudChip(icon: Icons.done_all_rounded, text: '${_done.length}/${pairs.length}', color: GameColors.good),
        ]),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              final int n = cards.length;
              int cols = math.max(2, math.sqrt(n * c.maxWidth / math.max(1, c.maxHeight)).round());
              cols = cols.clamp(2, 8);
              final int rows = (n / cols).ceil();
              final double size = math.min((c.maxWidth - 24) / cols, (c.maxHeight - 24) / rows) - 8;
              return Center(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (int i = 0; i < n; i++)
                      GestureDetector(
                        onTap: () => _flip(i),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: _open.contains(i) || _done.contains(cards[i].$1) ? 1 : 0),
                          duration: const Duration(milliseconds: 280),
                          builder: (_, v, __) {
                            final bool front = v > 0.5;
                            final bool solved = _done.contains(cards[i].$1);
                            return Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()
                                ..setEntry(3, 2, 0.001)
                                ..rotateY(math.pi * v),
                              child: Container(
                                width: size,
                                height: size,
                                decoration: BoxDecoration(
                                  gradient: front ? null : LinearGradient(colors: [col, col.withOpacity(0.65)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                                  color: front ? (solved ? GameColors.good.withOpacity(0.15) : Theme.of(context).cardColor) : null,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: front ? (solved ? GameColors.good : col) : Colors.transparent, width: 2),
                                ),
                                alignment: Alignment.center,
                                padding: const EdgeInsets.all(6),
                                child: front
                                    ? Transform(
                                        alignment: Alignment.center,
                                        transform: Matrix4.rotationY(math.pi),
                                        child: _Face(
                                          cards[i].$2,
                                          widget.args,
                                          size: size * 0.6,
                                          style: TextStyle(fontSize: (size * 0.16).clamp(11, 22).toDouble(), fontWeight: FontWeight.w600),
                                        ),
                                      )
                                    : Icon(Icons.question_mark_rounded, color: Colors.white.withOpacity(0.9), size: size * 0.4),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 11. CARI YANG BEDA
// ============================================================================
class OddOneOutGame extends StatefulWidget {
  final GameArgs args;
  const OddOneOutGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => gMaps(d['rounds']).isEmpty ? 'Daftar ronde masih kosong.' : null;
  @override
  State<OddOneOutGame> createState() => _OddOneOutGameState();
}

class _OddOneOutGameState extends State<OddOneOutGame> {
  late final List<Map<String, dynamic>> rounds = shuffled(gMaps(widget.args.data['rounds']).where((r) => gStrs(r['items']).length >= 3), widget.args.rnd);
  int _i = 0, _score = 0;
  int? _pick;
  late List<int> _order;
  late final GameClock _clock = GameClock(widget.args.timeLimit, _end);

  @override
  void initState() {
    super.initState();
    _shuffle();
    _clock.start();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _shuffle() => _order = shuffled(List<int>.generate(gStrs(rounds[_i]['items']).length, (i) => i), widget.args.rnd);

  void _tap(int id) {
    if (_pick != null) return;
    final bool ok = id == gInt(rounds[_i]['answer'], 0);
    ok ? GameFx.good() : GameFx.bad();
    setState(() {
      _pick = id;
      if (ok) _score++;
    });
  }

  void _next() {
    if (_i + 1 >= rounds.length) return _end();
    setState(() {
      _i++;
      _pick = null;
      _shuffle();
    });
  }

  void _end() {
    _clock.stop();
    widget.args.finish(GameOutcome(_score, rounds.length));
  }

  @override
  Widget build(BuildContext context) {
    if (rounds.isEmpty) return const GameEmpty('Setiap ronde butuh minimal 3 item.');
    final Color col = widget.args.color;
    final Map<String, dynamic> r = rounds[_i];
    final List<String> items = gStrs(r['items']);
    final int ans = gInt(r['answer'], 0);
    return Column(
      children: [
        GameHud([
          if (widget.args.timeLimit > 0) ClockChip(_clock),
          HudChip(icon: Icons.format_list_numbered_rounded, text: '${_i + 1}/${rounds.length}', color: col),
          HudChip(icon: Icons.check_rounded, text: '$_score benar', color: GameColors.good),
        ]),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            gStr(r['prompt'], 'Mana yang BERBEDA dari yang lain?'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  for (final int id in _order)
                    Builder(
                      builder: (context) {
                        final bool show = _pick != null && (id == ans || id == _pick);
                        final Color c = !show ? col : (id == ans ? GameColors.good : GameColors.bad);
                        return InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => _tap(id),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 150,
                            height: 130,
                            padding: const EdgeInsets.all(10),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: c.withOpacity(show ? 0.18 : 0.06),
                              borderRadius: BorderRadius.circular(18),
                              border: show ? Border.all(color: c, width: 2.5) : null,
                            ),
                            child: _Face(items[id], widget.args, size: 70, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
        if (_pick != null) ...[
          if (gStr(r['explanation']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(gStr(r['explanation']), textAlign: TextAlign.center),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: GameButton(_i + 1 >= rounds.length ? 'Lihat hasil' : 'Berikutnya', icon: Icons.arrow_forward_rounded, color: col, onTap: _next),
          ),
        ],
      ],
    );
  }
}

// ============================================================================
// 12. LABELI GAMBAR — label {text, x, y} dengan x,y = posisi relatif 0–1
// ============================================================================
class LabelImageGame extends StatefulWidget {
  final GameArgs args;
  const LabelImageGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) {
    if (gStr(d['image']).isEmpty) return 'Gambar belum diisi.';
    return gMaps(d['labels']).length < 2 ? 'Butuh minimal 2 label.' : null;
  }

  @override
  State<LabelImageGame> createState() => _LabelImageGameState();
}

class _LabelImageGameState extends State<LabelImageGame> {
  late final List<Map<String, dynamic>> labels = gMaps(widget.args.data['labels']);
  late final List<int> _chips = shuffled(List<int>.generate(labels.length, (i) => i), widget.args.rnd);
  final Set<int> _placed = <int>{};
  final Set<int> _missed = <int>{};
  int? _sel, _wrongDot;
  double _aspect = gDouble(null, 4 / 3);
  ImageStream? _stream;
  ImageStreamListener? _listener;
  late final GameClock _clock = GameClock(widget.args.timeLimit, _end);

  @override
  void initState() {
    super.initState();
    _aspect = gDouble(widget.args.data['aspect'], 0);
    if (_aspect <= 0) {
      _aspect = 4 / 3;
      _resolveAspect();
    }
    _clock.start();
  }

  void _resolveAspect() {
    final String src = gStr(widget.args.data['image']);
    ImageProvider? p;
    if (src.startsWith('http')) {
      p = NetworkImage(src);
    } else {
      final b = widget.args.pack.asset(src);
      final String? url = widget.args.pack.assetUrl(src);
      if (b != null) {
        p = MemoryImage(b);
      } else if (url != null) {
        p = NetworkImage(url);
      }
    }
    if (p == null) return;
    _stream = p.resolve(ImageConfiguration.empty);
    _listener = ImageStreamListener((info, _) {
      if (!mounted) return;
      setState(() => _aspect = info.image.width / math.max(1, info.image.height));
    });
    _stream!.addListener(_listener!);
  }

  @override
  void dispose() {
    if (_listener != null) _stream?.removeListener(_listener!);
    _clock.dispose();
    super.dispose();
  }

  void _dot(int i) {
    if (_sel == null || _placed.contains(i)) return;
    if (_sel == i) {
      GameFx.good();
      setState(() {
        _placed.add(i);
        _sel = null;
        _wrongDot = null;
      });
      if (_placed.length == labels.length) {
        _clock.stop();
        Future<void>.delayed(const Duration(milliseconds: 600), () {
          if (mounted) _end();
        });
      }
    } else {
      GameFx.bad();
      setState(() {
        _missed.add(_sel!);
        _wrongDot = i;
      });
    }
  }

  void _end() {
    _clock.stop();
    widget.args.finish(GameOutcome(_placed.where((i) => !_missed.contains(i)).length, labels.length, note: 'Poin = label yang tepat pada percobaan pertama'));
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    return Column(
      children: [
        GameHud([
          if (widget.args.timeLimit > 0) ClockChip(_clock),
          HudChip(icon: Icons.label_outline_rounded, text: '${_placed.length}/${labels.length} label', color: GameColors.good),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            gStr(widget.args.data['prompt'], 'Pilih label, lalu ketuk titik yang sesuai pada gambar'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).disabledColor),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: AspectRatio(
                aspectRatio: _aspect,
                child: LayoutBuilder(
                  builder: (context, c) {
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: GameMedia(gStr(widget.args.data['image']), widget.args.pack, fit: BoxFit.fill, radius: BorderRadius.circular(14)),
                        ),
                        for (int i = 0; i < labels.length; i++)
                          Positioned(
                            left: gDouble(labels[i]['x'], 0.5) * c.maxWidth - 16,
                            top: gDouble(labels[i]['y'], 0.5) * c.maxHeight - 16,
                            child: GestureDetector(
                              onTap: () => _dot(i),
                              child: _placed.contains(i)
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: GameColors.good,
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                                      ),
                                      child: Text(
                                        gStr(labels[i]['text']),
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5),
                                      ),
                                    )
                                  : AnimatedContainer(
                                      duration: const Duration(milliseconds: 180),
                                      width: 32,
                                      height: 32,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: _wrongDot == i ? GameColors.bad : (_sel != null ? col : Colors.white),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: col, width: 3),
                                        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                                      ),
                                      child: Text(
                                        '${i + 1}',
                                        style: TextStyle(fontWeight: FontWeight.w700, color: _sel != null || _wrongDot == i ? Colors.white : col),
                                      ),
                                    ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final int i in _chips)
                if (!_placed.contains(i))
                  ChoiceChip(
                    label: Text(gStr(labels[i]['text']), style: const TextStyle(fontWeight: FontWeight.w700)),
                    selected: _sel == i,
                    selectedColor: col.withOpacity(0.25),
                    onSelected: (_) => setState(() {
                      _sel = i;
                      _wrongDot = null;
                    }),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}
