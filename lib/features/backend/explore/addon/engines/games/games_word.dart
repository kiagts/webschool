// ============================================================================
// GAME KATA: TTS Interaktif · Cari Kata · Susun Huruf · Tebak Kata · Isi Rumpang
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'crossword_layout.dart';
import 'game_kit.dart';

// ----------------------------------------------------------------------------
// PAPAN HURUF (dipakai TTS & Tebak Kata; bekerja di HP, web, dan papan interaktif)
// ----------------------------------------------------------------------------
class LetterPad extends StatelessWidget {
  final void Function(String ch) onKey;
  final VoidCallback? onBack;
  final Map<String, Color> marks;
  final Set<String> disabled;
  final Color color;
  final double keyHeight;
  const LetterPad({super.key, required this.onKey, this.onBack, this.marks = const {}, this.disabled = const {}, required this.color, this.keyHeight = 44});

  static const List<String> _rows = ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'];

  @override
  Widget build(BuildContext context) {
    final ThemeData th = Theme.of(context);
    Widget key(String ch) {
      final bool off = disabled.contains(ch);
      final Color? mk = marks[ch];
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(2.5),
          child: Material(
            color: mk != null ? mk.withOpacity(0.85) : (off ? th.disabledColor.withOpacity(0.12) : th.cardColor),
            borderRadius: BorderRadius.circular(8),
            elevation: off ? 0 : 1,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: off
                  ? null
                  : () {
                      GameFx.tap();
                      onKey(ch);
                    },
              child: SizedBox(
                height: keyHeight,
                child: Center(
                  child: Text(
                    ch,
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: mk != null ? Colors.white : (off ? th.disabledColor : null)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int r = 0; r < _rows.length; r++)
            Row(
              children: [
                if (r == 1) const Spacer(flex: 1),
                for (final String ch in _rows[r].split('')) key(ch),
                if (r == 1) const Spacer(flex: 1),
                if (r == 2 && onBack != null)
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(2.5),
                      child: Material(
                        color: color.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: onBack,
                          child: SizedBox(
                            height: keyHeight,
                            child: Icon(Icons.backspace_outlined, color: color, size: 20),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

// ============================================================================
// 1. TTS INTERAKTIF
// ============================================================================
class CrosswordGame extends StatefulWidget {
  final GameArgs args;
  const CrosswordGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => GameWord.list(d['words']).length < 2 ? 'TTS butuh minimal 2 kata.' : null;
  @override
  State<CrosswordGame> createState() => _CrosswordGameState();
}

class _CrosswordGameState extends State<CrosswordGame> {
  late final List<GameWord> words = GameWord.list(widget.args.data['words']);
  late final CwLayout lay = CrosswordLayout.build(
    words.map((w) => w.answer).toList(),
    manual: words.every((w) => w.row != null && w.col != null && w.across != null) ? [for (final GameWord w in words) (row: w.row!, col: w.col!, across: w.across!)] : null,
  );
  final Map<int, String> _in = <int, String>{};
  final Set<int> _revealed = <int>{};
  late int _hints = gInt(widget.args.data['hints'], 3);
  int _r = 0, _c = 0;
  bool _across = true;
  bool _showWrong = false;
  bool _done = false;
  final FocusNode _focus = FocusNode();
  late final GameClock _clock = GameClock(widget.args.timeLimit, () => _end(timeUp: true));

  static int _k(int r, int c) => r * 1000 + c;

  @override
  void initState() {
    super.initState();
    if (lay.placed.isNotEmpty) {
      final CwPlacement f = (lay.across.isNotEmpty ? lay.across : lay.down).first;
      _r = f.row;
      _c = f.col;
      _across = f.across;
    }
    _clock.start();
  }

  @override
  void dispose() {
    _clock.dispose();
    _focus.dispose();
    super.dispose();
  }

  CwPlacement? get _word {
    final List<CwPlacement> l = lay.wordsAt(_r, _c);
    if (l.isEmpty) return null;
    return l.firstWhere((p) => p.across == _across, orElse: () => l.first);
  }

  bool _wordCorrect(CwPlacement p) {
    for (int i = 0; i < p.length; i++) {
      if (_in[_k(p.rowAt(i), p.colAt(i))] != p.answer[i]) return false;
    }
    return true;
  }

  int get _correctWords => lay.placed.where(_wordCorrect).length;

  void _select(int r, int c) {
    if (!lay.isCell(r, c) || _done) return;
    setState(() {
      if (r == _r && c == _c) {
        if (lay.wordsAt(r, c).any((p) => p.across != _across)) _across = !_across;
      } else {
        _r = r;
        _c = c;
        if (!lay.wordsAt(r, c).any((p) => p.across == _across)) _across = !_across;
      }
      _showWrong = false;
    });
    _focus.requestFocus();
  }

  void _selectWord(CwPlacement p) {
    setState(() {
      _across = p.across;
      int i = 0;
      while (i < p.length - 1 && (_in[_k(p.rowAt(i), p.colAt(i))] ?? '').isNotEmpty) {
        i++;
      }
      _r = p.rowAt(i);
      _c = p.colAt(i);
    });
  }

  void _type(String ch) {
    if (_done) return;
    final CwPlacement? w = _word;
    if (w == null) return;
    setState(() {
      _in[_k(_r, _c)] = ch;
      _showWrong = false;
      final int i = w.indexOf(_r, _c);
      if (i < w.length - 1) {
        _r = w.rowAt(i + 1);
        _c = w.colAt(i + 1);
      }
    });
    _afterInput();
  }

  void _back() {
    if (_done) return;
    final CwPlacement? w = _word;
    setState(() {
      final int k = _k(_r, _c);
      if ((_in[k] ?? '').isNotEmpty && !_revealed.contains(k)) {
        _in.remove(k);
      } else if (w != null) {
        final int i = w.indexOf(_r, _c);
        if (i > 0) {
          _r = w.rowAt(i - 1);
          _c = w.colAt(i - 1);
          if (!_revealed.contains(_k(_r, _c))) _in.remove(_k(_r, _c));
        }
      }
    });
  }

  void _move(int dr, int dc) {
    int r = _r + dr, c = _c + dc;
    while (r >= 0 && c >= 0 && r < lay.rows && c < lay.cols) {
      if (lay.isCell(r, c)) {
        setState(() {
          _r = r;
          _c = c;
          _across = dc != 0;
          if (!lay.wordsAt(r, c).any((p) => p.across == _across)) _across = !_across;
        });
        return;
      }
      r += dr;
      c += dc;
    }
  }

  void _hint() {
    if (_hints <= 0 || _done) return;
    final String? l = lay.letterAt(_r, _c);
    if (l == null) return;
    setState(() {
      _in[_k(_r, _c)] = l;
      _revealed.add(_k(_r, _c));
      _hints--;
    });
    _afterInput();
  }

  void _afterInput() {
    if (_in.length >= lay.cellCount && lay.placed.every(_wordCorrect)) {
      _clock.stop();
      Future<void>.delayed(const Duration(milliseconds: 500), () {
        if (mounted) _end();
      });
    } else if (_in.length >= lay.cellCount) {
      setState(() => _showWrong = true);
    }
  }

  void _end({bool timeUp = false}) {
    if (_done) return;
    _clock.stop();
    setState(() {
      _done = true;
      _showWrong = true;
    });
    final int used = gInt(widget.args.data['hints'], 3) - _hints;
    widget.args.finish(GameOutcome(_correctWords, lay.placed.length, note: [if (timeUp) 'Waktu habis', if (used > 0) '$used petunjuk dipakai'].join(' · ')));
  }

  KeyEventResult _onKey(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final LogicalKeyboardKey k = e.logicalKey;
    if (k == LogicalKeyboardKey.backspace || k == LogicalKeyboardKey.delete) {
      _back();
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _move(0, -1);
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _move(0, 1);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      _move(-1, 0);
    } else if (k == LogicalKeyboardKey.arrowDown) {
      _move(1, 0);
    } else if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.enter) {
      _select(_r, _c);
    } else {
      final String ch = (e.character ?? '').toUpperCase();
      if (!RegExp(r'^[A-Z0-9]$').hasMatch(ch)) return KeyEventResult.ignored;
      _type(ch);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    if (lay.placed.isEmpty) return const GameEmpty('Kata-kata TTS tidak bisa disusun.');
    final Color col = widget.args.color;
    final CwPlacement? w = _word;
    final GameWord? gw = w == null ? null : words[w.word];
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: LayoutBuilder(
        builder: (context, cons) {
          final bool wide = cons.maxWidth >= 860;
          final Widget board = Column(
            children: [
              GameHud([
                if (widget.args.timeLimit > 0) ClockChip(_clock),
                HudChip(icon: Icons.check_circle_outline_rounded, text: '$_correctWords/${lay.placed.length} kata', color: GameColors.good),
                ActionChip(avatar: const Icon(Icons.lightbulb_outline_rounded, size: 16), label: Text('Petunjuk ($_hints)'), onPressed: _hints > 0 && !_done ? _hint : null),
                ActionChip(avatar: const Icon(Icons.fact_check_outlined, size: 16), label: const Text('Periksa'), onPressed: _done ? null : () => setState(() => _showWrong = true)),
                if (!wide) ActionChip(avatar: const Icon(Icons.list_alt_rounded, size: 16), label: const Text('Daftar soal'), onPressed: () => _clueSheet(context)),
                ActionChip(avatar: const Icon(Icons.flag_outlined, size: 16), label: const Text('Selesai'), onPressed: _done ? null : () => _end()),
              ]),
              Expanded(
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: _grid(col)),
              ),
              if (w != null && gw != null) _clueBar(w, gw, col),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                child: LetterPad(onKey: _type, onBack: _back, color: col, keyHeight: wide ? 46 : 42),
              ),
            ],
          );
          if (!wide) return board;
          return Row(
            children: [
              Expanded(child: board),
              SizedBox(width: 320, child: _clueList(col)),
            ],
          );
        },
      ),
    );
  }

  Widget _grid(Color col) => LayoutBuilder(
    builder: (context, c) {
      final double cell = math.min(c.maxWidth / lay.cols, c.maxHeight / lay.rows).floorToDouble().clamp(14.0, 52.0);
      final CwPlacement? w = _word;
      final ThemeData th = Theme.of(context);
      return Center(
        child: InteractiveViewer(
          maxScale: 3,
          child: SizedBox(
            width: cell * lay.cols,
            height: cell * lay.rows,
            child: Column(
              children: [
                for (int r = 0; r < lay.rows; r++)
                  Row(
                    children: [
                      for (int cc = 0; cc < lay.cols; cc++) _cell(r, cc, cell, col, w, th),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _cell(int r, int c, double size, Color col, CwPlacement? w, ThemeData th) {
    if (!lay.isCell(r, c)) return SizedBox(width: size, height: size);
    final int k = _k(r, c);
    final String v = _in[k] ?? '';
    final bool sel = r == _r && c == _c;
    final bool inWord = w != null && w.covers(r, c);
    final bool wrong = _showWrong && v.isNotEmpty && v != lay.letterAt(r, c);
    final bool solved = lay.wordsAt(r, c).any(_wordCorrect);
    final int n = lay.numberAt(r, c);
    Color bg = th.cardColor;
    if (solved) bg = GameColors.good.withOpacity(0.16);
    if (inWord) bg = col.withOpacity(0.16);
    if (sel) bg = col.withOpacity(0.38);
    if (wrong) bg = GameColors.bad.withOpacity(0.25);
    final String shown = _done && v.isEmpty ? (lay.letterAt(r, c) ?? '') : v;
    return GestureDetector(
      onTap: () => _select(r, c),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: sel ? col : th.dividerColor.withOpacity(0.22), width: sel ? 2 : 0.6),
        ),
        child: Stack(
          children: [
            if (n > 0)
              Positioned(
                left: 2,
                top: 1,
                child: Text(
                  '$n',
                  style: TextStyle(fontSize: size * 0.26, fontWeight: FontWeight.w700, color: th.disabledColor),
                ),
              ),
            Center(
              child: Text(
                shown,
                style: TextStyle(
                  fontSize: size * 0.55,
                  fontWeight: FontWeight.w700,
                  color: _revealed.contains(k) ? GameColors.purple : (wrong ? GameColors.bad : (_done && v.isEmpty ? th.disabledColor : null)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _clueBar(CwPlacement w, GameWord gw, Color col) {
    final List<CwPlacement> all = [...lay.across, ...lay.down];
    final int i = all.indexOf(w);
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 2),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: gameBox(col),
      child: Row(
        children: [
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.chevron_left_rounded), onPressed: () => _selectWord(all[(i - 1 + all.length) % all.length])),
          if (gw.image != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GameMedia(gw.image, widget.args.pack, width: 40, height: 40, emojiSize: 28, radius: BorderRadius.circular(8)),
            ),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${w.number} ${w.across ? 'Mendatar' : 'Menurun'} · ',
                    style: TextStyle(fontWeight: FontWeight.w700, color: col),
                  ),
                  TextSpan(text: gw.clue.isEmpty ? '${w.length} huruf' : gw.clue),
                  TextSpan(
                    text: '  (${w.length})',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.chevron_right_rounded), onPressed: () => _selectWord(all[(i + 1) % all.length])),
        ],
      ),
    );
  }

  Widget _clueList(Color col) {
    Widget group(String t, List<CwPlacement> l) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Text(
            t,
            style: TextStyle(fontWeight: FontWeight.w700, color: col),
          ),
        ),
        for (final CwPlacement p in l)
          ListTile(
            dense: true,
            selected: _word == p,
            selectedTileColor: col.withOpacity(0.1),
            leading: Text('${p.number}', style: const TextStyle(fontWeight: FontWeight.w700)),
            title: Text(words[p.word].clue.isEmpty ? '${p.length} huruf' : words[p.word].clue, style: TextStyle(decoration: _wordCorrect(p) ? TextDecoration.lineThrough : null)),
            trailing: _wordCorrect(p) ? const Icon(Icons.check_rounded, color: GameColors.good, size: 18) : null,
            onTap: () => _selectWord(p),
          ),
      ],
    );
    return ListView(children: [group('Mendatar', lay.across), group('Menurun', lay.down)]);
  }

  void _clueSheet(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.6,
      child: StatefulBuilder(
        builder: (ctx, set) {
          Widget group(String t, List<CwPlacement> l) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  t,
                  style: TextStyle(fontWeight: FontWeight.w700, color: widget.args.color),
                ),
              ),
              for (final CwPlacement p in l)
                ListTile(
                  dense: true,
                  leading: Text('${p.number}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  title: Text(words[p.word].clue.isEmpty ? '${p.length} huruf' : words[p.word].clue),
                  trailing: _wordCorrect(p) ? const Icon(Icons.check_rounded, color: GameColors.good, size: 18) : Text('${p.length}'),
                  onTap: () {
                    _selectWord(p);
                    Navigator.of(ctx).pop();
                  },
                ),
            ],
          );
          return ListView(children: [group('Mendatar', lay.across), group('Menurun', lay.down)]);
        },
      ),
    ),
  );
}

// ============================================================================
// 2. CARI KATA
// ============================================================================
class WordSearchGame extends StatefulWidget {
  final GameArgs args;
  const WordSearchGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => GameWord.list(d['words']).isEmpty ? 'Daftar kata masih kosong.' : null;
  @override
  State<WordSearchGame> createState() => _WordSearchGameState();
}

class _WsWord {
  final GameWord w;
  final String letters;
  final List<int> cells; // r*100+c
  int found = -1; // indeks warna, -1 = belum
  _WsWord(this.w, this.letters, this.cells);
}

class _WordSearchGameState extends State<WordSearchGame> {
  late int n;
  late List<String> grid;
  final List<_WsWord> list = <_WsWord>[];
  int? _a, _b; // sel awal & akhir pilihan (r*100+c)
  double _cell = 30;
  bool _done = false;
  late final bool cluesOnly = gBool(widget.args.data['clues_only'], false);
  late final GameClock _clock = GameClock(widget.args.timeLimit, () => _end(timeUp: true));

  @override
  void initState() {
    super.initState();
    _generate();
    _clock.start();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _generate() {
    final math.Random rnd = widget.args.rnd;
    final List<GameWord> ws = GameWord.list(widget.args.data['words']).where((w) => w.letters.length >= 2).toList()..sort((a, b) => b.letters.length.compareTo(a.letters.length));
    final int longest = ws.isEmpty ? 6 : ws.first.letters.length;
    final int letters = ws.fold<int>(0, (s, w) => s + w.letters.length);
    final int hi = math.max(16, longest);
    n = gInt(widget.args.data['size'], math.max(longest + 1, math.sqrt(letters * 2.2).ceil() + 1)).clamp(math.max(6, longest), hi);
    final List<String> dirsIn = gStrs(widget.args.data['directions']);
    final Set<String> dirs = (dirsIn.isEmpty ? <String>['across', 'down', 'diagonal'] : dirsIn).toSet();
    final List<List<int>> vec = [
      if (dirs.contains('across')) [0, 1],
      if (dirs.contains('down')) [1, 0],
      if (dirs.contains('diagonal')) ...[
        [1, 1],
        [-1, 1],
      ],
    ];
    if (dirs.contains('reverse'))
      vec.addAll([
        for (final List<int> v in List<List<int>>.from(vec)) [-v[0], -v[1]],
      ]);
    if (vec.isEmpty) vec.add([0, 1]);
    final List<String?> g = List<String?>.filled(n * n, null);
    for (final GameWord w in ws) {
      final String s = w.letters;
      bool ok = false;
      for (int t = 0; t < 300 && !ok; t++) {
        final List<int> v = vec[rnd.nextInt(vec.length)];
        final int r0 = rnd.nextInt(n), c0 = rnd.nextInt(n);
        final int r1 = r0 + v[0] * (s.length - 1), c1 = c0 + v[1] * (s.length - 1);
        if (r1 < 0 || r1 >= n || c1 < 0 || c1 >= n) continue;
        bool fits = true;
        for (int i = 0; i < s.length && fits; i++) {
          final String? x = g[(r0 + v[0] * i) * n + c0 + v[1] * i];
          if (x != null && x != s[i]) fits = false;
        }
        if (!fits) continue;
        final List<int> cells = <int>[];
        for (int i = 0; i < s.length; i++) {
          final int r = r0 + v[0] * i, c = c0 + v[1] * i;
          g[r * n + c] = s[i];
          cells.add(r * 100 + c);
        }
        list.add(_WsWord(w, s, cells));
        ok = true;
      }
    }
    const String abc = 'ABCDEFGHIJKLMNOPRSTUWAEIOUNKMLG';
    grid = [for (final String? x in g) x ?? abc[rnd.nextInt(abc.length)]];
  }

  int? _cellAt(Offset p) {
    final int r = (p.dy / _cell).floor(), c = (p.dx / _cell).floor();
    if (r < 0 || c < 0 || r >= n || c >= n) return null;
    return r * 100 + c;
  }

  List<int> _line(int a, int b) {
    final int r0 = a ~/ 100, c0 = a % 100, r1 = b ~/ 100, c1 = b % 100;
    final int dr = r1 - r0, dc = c1 - c0;
    if (!(dr == 0 || dc == 0 || dr.abs() == dc.abs())) return [a];
    final int len = math.max(dr.abs(), dc.abs());
    final int sr = dr.sign, sc = dc.sign;
    return [for (int i = 0; i <= len; i++) (r0 + sr * i) * 100 + c0 + sc * i];
  }

  void _commit() {
    if (_a == null || _b == null) return;
    final List<int> sel = _line(_a!, _b!);
    for (final _WsWord w in list) {
      if (w.found >= 0 || w.cells.length != sel.length) continue;
      final bool fwd = List<int>.generate(sel.length, (i) => i).every((i) => w.cells[i] == sel[i]);
      final bool rev = List<int>.generate(sel.length, (i) => i).every((i) => w.cells[i] == sel[sel.length - 1 - i]);
      if (fwd || rev) {
        GameFx.good();
        setState(() => w.found = list.where((x) => x.found >= 0).length % GameColors.palette.length);
        if (list.every((x) => x.found >= 0)) {
          _clock.stop();
          Future<void>.delayed(const Duration(milliseconds: 500), () {
            if (mounted) _end();
          });
        }
        break;
      }
    }
    setState(() {
      _a = null;
      _b = null;
    });
  }

  void _end({bool timeUp = false}) {
    if (_done) return;
    _done = true;
    _clock.stop();
    setState(() {});
    widget.args.finish(GameOutcome(list.where((w) => w.found >= 0).length, list.length, note: timeUp ? 'Waktu habis' : ''));
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    final ThemeData th = Theme.of(context);
    final Set<int> sel = (_a != null && _b != null) ? _line(_a!, _b!).toSet() : (_a != null ? {_a!} : <int>{});
    final Map<int, Color> foundCol = <int, Color>{};
    for (final _WsWord w in list) {
      if (w.found >= 0) {
        for (final int c in w.cells) {
          foundCol[c] = GameColors.palette[w.found];
        }
      } else if (_done) {
        for (final int c in w.cells) {
          foundCol[c] ??= Colors.grey;
        }
      }
    }
    final Widget words = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final _WsWord w in list)
          Chip(
            visualDensity: VisualDensity.compact,
            backgroundColor: w.found >= 0 ? GameColors.palette[w.found].withOpacity(0.18) : null,
            avatar: w.w.image != null ? GameMedia(w.w.image, widget.args.pack, width: 20, height: 20, emojiSize: 14) : null,
            label: Text(
              cluesOnly && w.found < 0 ? (w.w.clue.isEmpty ? '${w.letters.length} huruf' : w.w.clue) : w.w.answer,
              style: TextStyle(decoration: w.found >= 0 ? TextDecoration.lineThrough : null, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, cons) {
        final bool wide = cons.maxWidth > cons.maxHeight * 1.15;
        final Widget board = LayoutBuilder(
          builder: (context, c) {
            _cell = math.min(c.maxWidth, c.maxHeight).clamp(120.0, 760.0) / n;
            return Center(
              child: GestureDetector(
                onPanStart: _done ? null : (d) => setState(() => _a = _b = _cellAt(d.localPosition)),
                onPanUpdate: _done
                    ? null
                    : (d) {
                        final int? x = _cellAt(d.localPosition);
                        if (x != null && x != _b) setState(() => _b = x);
                      },
                onPanEnd: _done ? null : (_) => _commit(),
                onTapUp: _done
                    ? null
                    : (d) {
                        final int? x = _cellAt(d.localPosition);
                        if (x == null) return;
                        if (_a == null) {
                          setState(() => _a = x);
                        } else {
                          setState(() => _b = x);
                          _commit();
                        }
                      },
                child: Container(
                  width: _cell * n,
                  height: _cell * n,
                  decoration: BoxDecoration(
                    color: th.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 3))],
                  ),
                  child: Column(
                    children: [
                      for (int r = 0; r < n; r++)
                        Row(
                          children: [
                            for (int cc = 0; cc < n; cc++)
                              Container(
                                width: _cell,
                                height: _cell,
                                margin: EdgeInsets.zero,
                                decoration: BoxDecoration(
                                  color: sel.contains(r * 100 + cc) ? col.withOpacity(0.45) : (foundCol[r * 100 + cc]?.withOpacity(0.32)),
                                  borderRadius: BorderRadius.circular(_cell * 0.3),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  grid[r * n + cc],
                                  style: TextStyle(fontSize: _cell * 0.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
        final Widget hud = GameHud([
          if (widget.args.timeLimit > 0) ClockChip(_clock),
          HudChip(icon: Icons.search_rounded, text: '${list.where((w) => w.found >= 0).length}/${list.length} ditemukan', color: GameColors.good),
          if (!_done) ActionChip(avatar: const Icon(Icons.flag_outlined, size: 16), label: const Text('Selesai'), onPressed: () => _end()),
        ]);
        if (wide) {
          return Row(
            children: [
              Expanded(
                child: Padding(padding: const EdgeInsets.all(10), child: board),
              ),
              SizedBox(
                width: 300,
                child: ListView(
                  padding: const EdgeInsets.all(8),
                  children: [
                    hud,
                    Padding(padding: const EdgeInsets.all(12), child: words),
                  ],
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            hud,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: cons.maxHeight * 0.28),
                child: SingleChildScrollView(child: words),
              ),
            ),
            Expanded(
              child: Padding(padding: const EdgeInsets.all(10), child: board),
            ),
          ],
        );
      },
    );
  }
}

// ============================================================================
// 3. SUSUN HURUF
// ============================================================================
class ScrambleGame extends StatefulWidget {
  final GameArgs args;
  const ScrambleGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => GameWord.list(d['words']).isEmpty ? 'Daftar kata masih kosong.' : null;
  @override
  State<ScrambleGame> createState() => _ScrambleGameState();
}

class _ScrambleGameState extends State<ScrambleGame> {
  late final List<GameWord> words = shuffled(GameWord.list(widget.args.data['words']).where((w) => w.letters.length >= 2), widget.args.rnd);
  int _i = 0, _score = 0;
  late List<String> _pool; // huruf tersedia ('' = sudah dipakai)
  late List<int?> _slots; // indeks pool per slot
  final Set<int> _locked = <int>{}; // slot dari petunjuk
  bool? _ok;
  bool _hinted = false;
  late final GameClock _clock = GameClock(widget.args.timeLimit, _end);

  String get _ans => words[_i].letters;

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
    final List<String> l = _ans.split('');
    List<String> s = shuffled(l, widget.args.rnd);
    for (int t = 0; t < 5 && s.join() == _ans && l.toSet().length > 1; t++) {
      s = shuffled(l, widget.args.rnd);
    }
    _pool = s;
    _slots = List<int?>.filled(l.length, null);
    _locked.clear();
    _ok = null;
    _hinted = false;
  }

  void _tapPool(int pi) {
    if (_ok == true) return;
    final int si = _slots.indexOf(null);
    if (si < 0) return;
    GameFx.tap();
    setState(() {
      _slots[si] = pi;
      _ok = null;
    });
    if (!_slots.contains(null)) _check();
  }

  void _tapSlot(int si) {
    if (_ok == true || _locked.contains(si) || _slots[si] == null) return;
    setState(() {
      _slots[si] = null;
      _ok = null;
    });
  }

  void _check() {
    final String got = _slots.map((p) => _pool[p!]).join();
    final bool ok = got == _ans;
    ok ? GameFx.good() : GameFx.bad();
    setState(() => _ok = ok);
    if (ok) {
      _score += _hinted ? 1 : 2;
      Future<void>.delayed(const Duration(milliseconds: 750), _next);
    }
  }

  void _hint() {
    // pasang satu huruf benar di slot pertama yang belum terkunci
    for (int si = 0; si < _ans.length; si++) {
      if (_locked.contains(si)) continue;
      final String need = _ans[si];
      if (_slots[si] != null && _pool[_slots[si]!] == need) {
        _locked.add(si);
        continue;
      }
      setState(() {
        _slots[si] = null;
        int pi = -1;
        for (int k = 0; k < _pool.length; k++) {
          if (_pool[k] == need && !_slots.contains(k)) {
            pi = k;
            break;
          }
        }
        if (pi < 0) {
          for (int s2 = 0; s2 < _slots.length; s2++) {
            if (!_locked.contains(s2) && _slots[s2] != null && _pool[_slots[s2]!] == need) {
              pi = _slots[s2]!;
              _slots[s2] = null;
              break;
            }
          }
        }
        if (pi >= 0) {
          _slots[si] = pi;
          _locked.add(si);
          _hinted = true;
          _ok = null;
        }
      });
      if (!_slots.contains(null)) _check();
      return;
    }
  }

  void _next() {
    if (!mounted) return;
    if (_i + 1 >= words.length) return _end();
    setState(() {
      _i++;
      _setup();
    });
  }

  void _end() {
    _clock.stop();
    widget.args.finish(GameOutcome(_score, words.length * 2, note: 'Tanpa petunjuk = 2 poin, dengan petunjuk = 1 poin'));
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    final GameWord w = words[_i];
    final double tile = (MediaQuery.of(context).size.width - 40) / math.max(_ans.length, 6);
    final double ts = tile.clamp(34.0, 58.0);
    Widget tileBox(String ch, {Color? c, VoidCallback? onTap, bool ghost = false}) => GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: ts,
        height: ts,
        margin: const EdgeInsets.all(3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ghost ? Colors.transparent : (c ?? col).withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: (c ?? col).withOpacity(ghost ? 0.25 : 0.7), width: 2),
        ),
        child: Text(
          ch,
          style: TextStyle(fontSize: ts * 0.48, fontWeight: FontWeight.w700, color: c),
        ),
      ),
    );
    final Color? state = _ok == null ? null : (_ok! ? GameColors.good : GameColors.bad);
    return Column(
      children: [
        GameHud([
          if (widget.args.timeLimit > 0) ClockChip(_clock),
          HudChip(icon: Icons.format_list_numbered_rounded, text: '${_i + 1}/${words.length}', color: col),
          HudChip(icon: Icons.star_rounded, text: '$_score poin', color: GameColors.gold),
        ]),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (w.image != null) GameMedia(w.image, widget.args.pack, height: 120, emojiSize: 72, radius: BorderRadius.circular(14)),
                if (w.clue.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      w.clue,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.35),
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (int si = 0; si < _slots.length; si++) tileBox(_slots[si] == null ? '' : _pool[_slots[si]!], c: _locked.contains(si) ? GameColors.purple : state, onTap: () => _tapSlot(si), ghost: _slots[si] == null),
                  ],
                ),
                if (_ok == false)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Belum tepat — ketuk huruf untuk mengembalikan.',
                      style: TextStyle(color: GameColors.bad, fontWeight: FontWeight.w700),
                    ),
                  ),
                const SizedBox(height: 22),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (int pi = 0; pi < _pool.length; pi++) _slots.contains(pi) ? SizedBox(width: ts + 6, height: ts + 6) : tileBox(_pool[pi], onTap: () => _tapPool(pi)),
                  ],
                ),
                const SizedBox(height: 22),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    GameButton('Petunjuk', icon: Icons.lightbulb_outline_rounded, color: GameColors.purple, outline: true, onTap: _ok == true ? null : _hint),
                    GameButton(
                      'Kosongkan',
                      icon: Icons.clear_all_rounded,
                      color: col,
                      outline: true,
                      onTap: () => setState(() {
                        for (int si = 0; si < _slots.length; si++) {
                          if (!_locked.contains(si)) _slots[si] = null;
                        }
                        _ok = null;
                      }),
                    ),
                    GameButton('Lewati', icon: Icons.skip_next_rounded, color: Colors.grey, outline: true, onTap: _ok == true ? null : _next),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 4. TEBAK KATA (balon)
// ============================================================================
class GuessWordGame extends StatefulWidget {
  final GameArgs args;
  const GuessWordGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => GameWord.list(d['words']).isEmpty ? 'Daftar kata masih kosong.' : null;
  @override
  State<GuessWordGame> createState() => _GuessWordGameState();
}

class _GuessWordGameState extends State<GuessWordGame> {
  late final List<GameWord> words = shuffled(GameWord.list(widget.args.data['words']), widget.args.rnd);
  late final int maxWrong = gInt(widget.args.data['max_wrong'], 6).clamp(3, 10);
  int _i = 0, _score = 0;
  final Set<String> _used = <String>{};
  bool? _won;
  late final GameClock _clock = GameClock(widget.args.timeLimit, _end);

  String get _ans => words[_i].answer.toUpperCase();
  Set<String> get _need => words[_i].letters.split('').toSet();
  int get _wrong => _used.where((c) => !_need.contains(c)).length;

  @override
  void initState() {
    super.initState();
    _clock.start();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _guess(String ch) {
    if (_won != null || _used.contains(ch)) return;
    setState(() => _used.add(ch));
    if (!_need.contains(ch)) {
      GameFx.bad();
      if (_wrong >= maxWrong) setState(() => _won = false);
    } else {
      GameFx.good();
      if (_need.every(_used.contains)) {
        setState(() {
          _won = true;
          _score++;
        });
      }
    }
  }

  void _next() {
    if (_i + 1 >= words.length) return _end();
    setState(() {
      _i++;
      _used.clear();
      _won = null;
    });
  }

  void _end() {
    _clock.stop();
    widget.args.finish(GameOutcome(_score, words.length));
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    final GameWord w = words[_i];
    final int left = maxWrong - _wrong;
    return Column(
      children: [
        GameHud([
          if (widget.args.timeLimit > 0) ClockChip(_clock),
          HudChip(icon: Icons.format_list_numbered_rounded, text: '${_i + 1}/${words.length}', color: col),
          HudChip(icon: Icons.emoji_events_outlined, text: '$_score benar', color: GameColors.good),
        ]),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                // balon: satu pecah setiap tebakan salah
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4,
                  children: [
                    for (int b = 0; b < maxWrong; b++)
                      AnimatedScale(
                        scale: b < left ? 1 : 0.0,
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeInBack,
                        child: Column(
                          children: [
                            Icon(Icons.circle, size: 34, color: GameColors.palette[b % GameColors.palette.length]),
                            Container(width: 1.2, height: 18, color: Colors.grey),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (w.image != null) GameMedia(w.image, widget.args.pack, height: 100, emojiSize: 64, radius: BorderRadius.circular(12)),
                if (w.clue.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      w.clue,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.35),
                    ),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 8,
                  children: [
                    for (final String ch in _ans.split(''))
                      if (ch == ' ')
                        const SizedBox(width: 18)
                      else if (!RegExp(r'[A-Z0-9]').hasMatch(ch))
                        Text(ch, style: const TextStyle(fontSize: 22.5, fontWeight: FontWeight.w700))
                      else
                        Container(
                          width: 30,
                          padding: const EdgeInsets.only(bottom: 2),
                          decoration: BoxDecoration(
                            border: Border(bottom: BorderSide(color: col, width: 3)),
                          ),
                          child: Text(
                            _used.contains(ch) || _won != null ? ch : '',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 22.5, fontWeight: FontWeight.w700, color: _won == false && !_used.contains(ch) ? GameColors.bad : null),
                          ),
                        ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_won != null) ...[
                  Text(
                    _won! ? 'Hebat, tebakanmu benar! 🎉' : 'Balon habis! Jawabannya: ${w.answer}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w700, color: _won! ? GameColors.good : GameColors.bad),
                  ),
                  const SizedBox(height: 10),
                  GameButton(_i + 1 >= words.length ? 'Lihat hasil' : 'Kata berikutnya', icon: Icons.arrow_forward_rounded, color: col, onTap: _next),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
          child: LetterPad(
            onKey: _guess,
            color: col,
            disabled: _won != null ? {for (int i = 0; i < 26; i++) String.fromCharCode(65 + i)} : _used,
            marks: {for (final String c in _used) c: _need.contains(c) ? GameColors.good : GameColors.bad},
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 5. ISI RUMPANG  —  "Ibu kota Indonesia adalah [Jakarta]."  alternatif: [Jakarta|DKI Jakarta]
// ============================================================================
class FillBlankGame extends StatefulWidget {
  final GameArgs args;
  const FillBlankGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => gMaps(d['sentences']).any((s) => gStr(s['text']).contains('[')) ? null : 'Tulis kalimat dengan bagian kosong di dalam [ ].';
  @override
  State<FillBlankGame> createState() => _FillBlankGameState();
}

class _Blank {
  final List<String> accept;
  String value = '';
  _Blank(this.accept);
  String get main => accept.first;
  bool get ok => accept.any((a) => a.toLowerCase().trim() == value.toLowerCase().trim());
}

class _FillBlankGameState extends State<FillBlankGame> {
  late final List<Map<String, dynamic>> items = gMaps(widget.args.data['sentences']).where((s) => gStr(s['text']).contains('[')).toList();
  late final String mode = gStr(widget.args.data['mode'], 'choose'); // choose | type
  int _i = 0, _score = 0, _total = 0;
  late List<Object> _parts; // String atau _Blank
  late List<String> _bank;
  final List<TextEditingController> _ctrls = <TextEditingController>[];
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
    for (final TextEditingController c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  List<_Blank> get _blanks => _parts.whereType<_Blank>().toList();

  void _setup() {
    final Map<String, dynamic> it = items[_i];
    final String text = gStr(it['text']);
    _parts = <Object>[];
    int last = 0;
    for (final RegExpMatch m in RegExp(r'\[([^\]]+)\]').allMatches(text)) {
      if (m.start > last) _parts.add(text.substring(last, m.start));
      _parts.add(_Blank(m.group(1)!.split('|').map((e) => e.trim()).where((e) => e.isNotEmpty).toList()));
      last = m.end;
    }
    if (last < text.length) _parts.add(text.substring(last));
    _bank = shuffled(<String>{..._blanks.map((b) => b.main), ...gStrs(it['options']), ...gStrs(widget.args.data['distractors']).take(3)}, widget.args.rnd);
    for (final TextEditingController c in _ctrls) {
      c.dispose();
    }
    _ctrls
      ..clear()
      ..addAll(_blanks.map((_) => TextEditingController()));
    _checked = false;
  }

  void _fill(String w) {
    if (_checked) return;
    final _Blank? b = _blanks.cast<_Blank?>().firstWhere((b) => b!.value.isEmpty, orElse: () => null);
    if (b == null) return;
    GameFx.tap();
    setState(() => b.value = w);
  }

  void _check() {
    if (mode == 'type') {
      final List<_Blank> bl = _blanks;
      for (int k = 0; k < bl.length; k++) {
        bl[k].value = _ctrls[k].text;
      }
    }
    final List<_Blank> bl = _blanks;
    final int ok = bl.where((b) => b.ok).length;
    ok == bl.length ? GameFx.good() : GameFx.bad();
    setState(() {
      _checked = true;
      _score += ok;
      _total += bl.length;
    });
  }

  void _next() {
    if (_i + 1 >= items.length) return _end();
    setState(() {
      _i++;
      _setup();
    });
  }

  void _end() {
    _clock.stop();
    if (!_checked) _total += _blanks.length;
    widget.args.finish(GameOutcome(_score, math.max(_total, 1)));
  }

  List<Widget> _partWidgets(Color col) {
    final List<Widget> out = <Widget>[];
    int idx = 0;
    for (final Object p in _parts) {
      if (p is String) {
        out.add(Text(p, style: const TextStyle(fontSize: 15.5, height: 1.5)));
        continue;
      }
      final _Blank b = p as _Blank;
      final Color bc = !_checked ? col : (b.ok ? GameColors.good : GameColors.bad);
      if (mode == 'type') {
        final TextEditingController ctrl = _ctrls[idx];
        out.add(
          Container(
            width: math.max(90.0, b.main.length * 13.0 + 30),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            child: TextField(
              controller: ctrl,
              enabled: !_checked,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: _checked ? bc : null),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: bc, width: 2)),
              ),
              onSubmitted: (_) {
                if (!_checked) _check();
              },
            ),
          ),
        );
      } else {
        out.add(
          GestureDetector(
            onTap: _checked ? null : () => setState(() => b.value = ''),
            child: Container(
              constraints: const BoxConstraints(minWidth: 80),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: bc.withOpacity(b.value.isEmpty ? 0.05 : 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: bc, width: 2),
              ),
              child: Text(
                b.value.isEmpty ? ' ' : b.value,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: _checked ? bc : null),
              ),
            ),
          ),
        );
      }
      idx++;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    final ThemeData th = Theme.of(context);
    final Map<String, dynamic> it = items[_i];
    final Set<String> usedWords = _blanks.map((b) => b.value).toSet();
    return Column(
      children: [
        GameHud([
          if (widget.args.timeLimit > 0) ClockChip(_clock),
          HudChip(icon: Icons.format_list_numbered_rounded, text: '${_i + 1}/${items.length}', color: col),
          HudChip(icon: Icons.check_rounded, text: '$_score benar', color: GameColors.good),
        ]),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (gStr(it['image']).isNotEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: GameMedia(gStr(it['image']), widget.args.pack, height: 140, emojiSize: 72, radius: BorderRadius.circular(12)),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: gameBox(col, alpha: 0.06),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 10,
                    children: [
                      ..._partWidgets(col),
                    ],
                  ),
                ),
                if (_checked && _blanks.any((b) => !b.ok))
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'Jawaban benar: ${_blanks.map((b) => b.main).join(', ')}',
                      style: const TextStyle(color: GameColors.good, fontWeight: FontWeight.w600),
                    ),
                  ),
                if (_checked && gStr(it['explanation']).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(gStr(it['explanation']), style: TextStyle(color: th.disabledColor)),
                  ),
                const SizedBox(height: 20),
                if (mode != 'type' && !_checked)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final String w in _bank)
                        ActionChip(
                          label: Text(w, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                          onPressed: usedWords.contains(w) ? null : () => _fill(w),
                        ),
                    ],
                  ),
                const SizedBox(height: 20),
                Center(
                  child: _checked
                      ? GameButton(_i + 1 >= items.length ? 'Lihat hasil' : 'Berikutnya', icon: Icons.arrow_forward_rounded, color: col, onTap: _next)
                      : GameButton('Periksa', icon: Icons.fact_check_outlined, color: col, onTap: mode == 'type' || _blanks.every((b) => b.value.isNotEmpty) ? _check : null),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
