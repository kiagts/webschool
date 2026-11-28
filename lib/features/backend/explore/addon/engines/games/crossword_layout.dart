// ============================================================================
// PENYUSUN TTS (TEKA-TEKI SILANG) OTOMATIS — Dart murni, tanpa Flutter.
// File ini SAMA PERSIS di Skulhub (pemain) dan teraschool (validator), agar
// pola yang dicek admin = pola yang dimainkan siswa.
//
// • Otomatis : kata terpanjang diletakkan dulu, kata berikutnya dicari
//              persilangan terbanyak & kotak paling ringkas. Dicoba beberapa
//              urutan (deterministik), dipilih hasil terbaik.
// • Manual   : bila SEMUA kata punya row, col, dir → dipakai apa adanya
//              (bentrok huruf dilaporkan di [CwLayout.conflicts]).
// ============================================================================

import 'dart:math' as math;

class CwPlacement {
  final int word; // indeks kata di daftar asli
  final String answer; // huruf besar tanpa spasi
  final int row, col;
  final bool across;
  int number = 0;
  CwPlacement(this.word, this.answer, this.row, this.col, this.across);

  int get length => answer.length;
  int rowAt(int i) => across ? row : row + i;
  int colAt(int i) => across ? col + i : col;
  bool covers(int r, int c) => across ? (r == row && c >= col && c < col + length) : (c == col && r >= row && r < row + length);
  int indexOf(int r, int c) => across ? c - col : r - row;
}

class CwLayout {
  final int rows, cols;
  final List<CwPlacement> placed;
  final List<int> unplaced; // indeks kata yang tidak bisa disilangkan
  final List<String> conflicts; // hanya mode manual
  final Map<int, String> _cells; // key = r * 1000 + c
  CwLayout(this.rows, this.cols, this.placed, this.unplaced, this.conflicts, this._cells);

  String? letterAt(int r, int c) => _cells[r * 1000 + c];
  bool isCell(int r, int c) => _cells.containsKey(r * 1000 + c);
  int get cellCount => _cells.length;
  int get intersections => placed.fold<int>(0, (s, p) => s + p.length) - _cells.length;

  /// Nomor kotak (0 = tanpa nomor).
  int numberAt(int r, int c) {
    for (final CwPlacement p in placed) {
      if (p.row == r && p.col == c) return p.number;
    }
    return 0;
  }

  List<CwPlacement> wordsAt(int r, int c) => placed.where((p) => p.covers(r, c)).toList();
  List<CwPlacement> get across => placed.where((p) => p.across).toList()..sort((a, b) => a.number.compareTo(b.number));
  List<CwPlacement> get down => placed.where((p) => !p.across).toList()..sort((a, b) => a.number.compareTo(b.number));
}

class CrosswordLayout {
  static const int maxSide = 25;

  /// Huruf besar, hanya A–Z dan 0–9 (spasi & tanda baca dibuang).
  static String clean(String s) => s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  /// [manual] (opsional) posisi per kata: (row, col, across). Dipakai bila semua terisi.
  static CwLayout build(List<String> answers, {List<({int row, int col, bool across})?>? manual, int tries = 10}) {
    final List<String> words = answers.map(clean).toList();
    if (manual != null && manual.length == words.length && manual.every((m) => m != null)) {
      return _manual(words, manual.cast<({int row, int col, bool across})>());
    }
    final List<int> idx = [for (int i = 0; i < words.length; i++) if (words[i].length >= 2) i];
    final List<int> tooShort = [for (int i = 0; i < words.length; i++) if (words[i].length < 2) i];
    _Grid? best;
    for (int t = 0; t < math.max(1, tries); t++) {
      final List<int> order = List<int>.from(idx);
      if (t == 0) {
        order.sort((a, b) => words[b].length.compareTo(words[a].length));
      } else {
        final math.Random rnd = math.Random(t * 7919);
        order.shuffle(rnd);
        // kata terpanjang tetap di depan agar kerangka kuat
        int li = 0;
        for (int k = 1; k < order.length; k++) {
          if (words[order[k]].length > words[order[li]].length) li = k;
        }
        if (li > 0) order.insert(0, order.removeAt(li));
      }
      final _Grid g = _Grid();
      final List<int> left = <int>[];
      for (final int w in order) {
        if (!g.place(w, words[w], first: g.placed.isEmpty)) left.add(w);
      }
      // kesempatan kedua setelah kotak lebih ramai
      for (int pass = 0; pass < 2 && left.isNotEmpty; pass++) {
        left.removeWhere((w) => g.place(w, words[w], first: false));
      }
      g.unplaced
        ..addAll(left)
        ..addAll(tooShort);
      if (best == null || g.better(best)) best = g;
    }
    return (best ?? _Grid()).toLayout(words);
  }

  static CwLayout _manual(List<String> words, List<({int row, int col, bool across})> pos) {
    final Map<int, String> cells = <int, String>{};
    final List<String> conflicts = <String>[];
    final List<CwPlacement> placed = <CwPlacement>[];
    int maxR = 0, maxC = 0;
    for (int i = 0; i < words.length; i++) {
      final ({int row, int col, bool across}) m = pos[i];
      final CwPlacement p = CwPlacement(i, words[i], m.row, m.col, m.across);
      for (int k = 0; k < p.length; k++) {
        final int key = p.rowAt(k) * 1000 + p.colAt(k);
        final String? ex = cells[key];
        if (ex != null && ex != p.answer[k]) conflicts.add('kata ${i + 1} "${p.answer}" bentrok di baris ${p.rowAt(k)}, kolom ${p.colAt(k)} (${p.answer[k]} ≠ $ex)');
        cells[key] = p.answer[k];
        maxR = math.max(maxR, p.rowAt(k));
        maxC = math.max(maxC, p.colAt(k));
      }
      placed.add(p);
    }
    _number(placed);
    return CwLayout(maxR + 1, maxC + 1, placed, const [], conflicts, cells);
  }

  static void _number(List<CwPlacement> placed) {
    final List<CwPlacement> s = List<CwPlacement>.from(placed)..sort((a, b) => a.row != b.row ? a.row.compareTo(b.row) : a.col.compareTo(b.col));
    int n = 0;
    int lr = -1, lc = -1;
    for (final CwPlacement p in s) {
      if (p.row != lr || p.col != lc) {
        n++;
        lr = p.row;
        lc = p.col;
      }
      p.number = n;
    }
  }
}

class _Grid {
  final Map<int, String> cells = <int, String>{};
  final Map<int, int> dirs = <int, int>{}; // bit 1 = mendatar, 2 = menurun
  final List<CwPlacement> placed = <CwPlacement>[];
  final List<int> unplaced = <int>[];
  int minR = 0, maxR = 0, minC = 0, maxC = 0;

  static int _k(int r, int c) => (r + 500) * 2000 + (c + 500);
  String? _at(int r, int c) => cells[_k(r, c)];

  int get area => placed.isEmpty ? 0 : (maxR - minR + 1) * (maxC - minC + 1);
  int get crossings => placed.fold<int>(0, (s, p) => s + p.length) - cells.length;

  bool better(_Grid o) {
    if (placed.length != o.placed.length) return placed.length > o.placed.length;
    if (crossings != o.crossings) return crossings > o.crossings;
    return area < o.area;
  }

  /// -1 = tidak boleh; selain itu jumlah persilangan.
  int _fit(String w, int r, int c, bool across) {
    final int dr = across ? 0 : 1, dc = across ? 1 : 0;
    final int bit = across ? 1 : 2;
    if (_at(r - dr, c - dc) != null) return -1;
    if (_at(r + dr * w.length, c + dc * w.length) != null) return -1;
    int nr0 = math.min(minR, r), nr1 = math.max(maxR, r + dr * (w.length - 1));
    int nc0 = math.min(minC, c), nc1 = math.max(maxC, c + dc * (w.length - 1));
    if (placed.isNotEmpty && (nr1 - nr0 + 1 > CrosswordLayout.maxSide || nc1 - nc0 + 1 > CrosswordLayout.maxSide)) return -1;
    int cross = 0;
    for (int i = 0; i < w.length; i++) {
      final int rr = r + dr * i, cc = c + dc * i;
      final String? ch = _at(rr, cc);
      if (ch != null) {
        if (ch != w[i]) return -1;
        if (((dirs[_k(rr, cc)] ?? 0) & bit) != 0) return -1;
        cross++;
      } else {
        // sisi kiri-kanan (atau atas-bawah) harus kosong agar tidak membentuk kata baru
        if (_at(rr + dc, cc + dr) != null || _at(rr - dc, cc - dr) != null) return -1;
      }
    }
    return cross;
  }

  bool place(int idx, String w, {required bool first}) {
    if (first) {
      _put(idx, w, 0, 0, true);
      return true;
    }
    int bestScore = -1 << 30;
    ({int r, int c, bool a})? best;
    for (final CwPlacement p in placed) {
      for (int i = 0; i < p.length; i++) {
        final String ch = p.answer[i];
        for (int j = 0; j < w.length; j++) {
          if (w[j] != ch) continue;
          final bool a = !p.across;
          final int r = a ? p.rowAt(i) : p.rowAt(i) - j;
          final int c = a ? p.colAt(i) - j : p.colAt(i);
          final int x = _fit(w, r, c, a);
          if (x <= 0) continue;
          final int nr0 = math.min(minR, r), nr1 = math.max(maxR, a ? r : r + w.length - 1);
          final int nc0 = math.min(minC, c), nc1 = math.max(maxC, a ? c + w.length - 1 : c);
          final int newArea = (nr1 - nr0 + 1) * (nc1 - nc0 + 1);
          // persilangan diutamakan, lalu kotak yang tetap persegi & ringkas
          final int squareness = ((nr1 - nr0) - (nc1 - nc0)).abs();
          final int score = x * 100 - newArea - squareness * 3;
          if (score > bestScore) {
            bestScore = score;
            best = (r: r, c: c, a: a);
          }
        }
      }
    }
    if (best == null) return false;
    _put(idx, w, best.r, best.c, best.a);
    return true;
  }

  void _put(int idx, String w, int r, int c, bool across) {
    final CwPlacement p = CwPlacement(idx, w, r, c, across);
    for (int i = 0; i < w.length; i++) {
      final int k = _k(p.rowAt(i), p.colAt(i));
      cells[k] = w[i];
      dirs[k] = (dirs[k] ?? 0) | (across ? 1 : 2);
    }
    if (placed.isEmpty) {
      minR = r;
      minC = c;
      maxR = p.rowAt(w.length - 1);
      maxC = p.colAt(w.length - 1);
    } else {
      minR = math.min(minR, r);
      minC = math.min(minC, c);
      maxR = math.max(maxR, p.rowAt(w.length - 1));
      maxC = math.max(maxC, p.colAt(w.length - 1));
    }
    placed.add(p);
  }

  CwLayout toLayout(List<String> words) {
    final List<CwPlacement> out = [for (final CwPlacement p in placed) CwPlacement(p.word, p.answer, p.row - minR, p.col - minC, p.across)];
    final Map<int, String> cl = <int, String>{};
    for (final CwPlacement p in out) {
      for (int i = 0; i < p.length; i++) {
        cl[p.rowAt(i) * 1000 + p.colAt(i)] = p.answer[i];
      }
    }
    CrosswordLayout._number(out);
    out.sort((a, b) => a.word.compareTo(b.word));
    unplaced.sort();
    return CwLayout(placed.isEmpty ? 0 : maxR - minR + 1, placed.isEmpty ? 0 : maxC - minC + 1, out, List<int>.from(unplaced), const [], cl);
  }
}
