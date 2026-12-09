// ============================================================================
// RUMUS LAB DINAMIS
// Pengurai & penyusun rumus untuk resep lab (lab_scene). Rumus disusun SEKALI
// menjadi fungsi Dart (closure) yang membaca nilai dari satu larik angka,
// jadi cepat dihitung ratusan kali per detik di HP lambat.
//
//   operator : + - * / % ^   < <= > >= == !=   && || !   a ? b : c
//   perkalian tersirat: 2pi, 3x, 2(a+b)
//   konstanta: pi, π, e, true, false  ("e" boleh ditimpa parameter resep)
//   fungsi   : sin cos tan asin acos atan atan2 sinh cosh tanh sqrt cbrt sq
//              abs sign floor ceil round trunc fract exp ln log log10 log2
//              pow min max clamp lerp mix step smoothstep mod hypot deg rad
//              if rand noise wave pulse
// Tanpa Flutter → dipakai aplikasi, validator teraschool, dan unit test.
// ============================================================================

import 'dart:math' as math;
import 'dart:typed_data';

/// Rumus yang sudah disusun: membaca larik nilai variabel → angka.
typedef LabFn = double Function(Float64List s);

class LabExprError implements Exception {
  final String message;
  final int pos;
  const LabExprError(this.message, [this.pos = -1]);
  @override
  String toString() => pos >= 0 ? '$message (posisi ${pos + 1})' : message;
}

/// Daftar nama variabel → nomor slot di larik nilai.
class LabScope {
  final Map<String, int> _slots = <String, int>{};

  int add(String name) => _slots.putIfAbsent(name, () => _slots.length);
  int? operator [](String name) => _slots[name];
  bool has(String name) => _slots.containsKey(name);
  int get size => _slots.length;
  Iterable<String> get names => _slots.keys;
}

class _Fn {
  final int min, max; // max < 0 = tak terbatas
  final double Function(List<double> a) f;
  const _Fn(this.min, this.max, this.f);
}

/// Hasil penyusunan sementara: fungsi + nilai tetap bila bisa dihitung di awal.
class _C {
  final LabFn f;
  final double? k;
  _C(this.f, [this.k]);
  factory _C.k(double v) => _C((_) => v, v);
}

class LabExpr {
  LabExpr._();

  static const Set<String> constants = {'pi', 'π', 'e', 'true', 'false', 'inf'};

  static final Map<String, _Fn> functions = <String, _Fn>{
    'sin': _Fn(1, 1, (a) => math.sin(a[0])),
    'cos': _Fn(1, 1, (a) => math.cos(a[0])),
    'tan': _Fn(1, 1, (a) => math.tan(a[0])),
    'asin': _Fn(1, 1, (a) => math.asin(a[0].clamp(-1.0, 1.0))),
    'acos': _Fn(1, 1, (a) => math.acos(a[0].clamp(-1.0, 1.0))),
    'atan': _Fn(1, 1, (a) => math.atan(a[0])),
    'atan2': _Fn(2, 2, (a) => math.atan2(a[0], a[1])),
    'sinh': _Fn(1, 1, (a) => (math.exp(a[0]) - math.exp(-a[0])) / 2),
    'cosh': _Fn(1, 1, (a) => (math.exp(a[0]) + math.exp(-a[0])) / 2),
    'tanh': _Fn(1, 1, (a) {
      final double x = a[0].clamp(-20.0, 20.0);
      final double p = math.exp(x), n = math.exp(-x);
      return (p - n) / (p + n);
    }),
    'sqrt': _Fn(1, 1, (a) => a[0] <= 0 ? 0 : math.sqrt(a[0])),
    'cbrt': _Fn(1, 1, (a) => a[0] < 0 ? -math.pow(-a[0], 1 / 3).toDouble() : math.pow(a[0], 1 / 3).toDouble()),
    'sq': _Fn(1, 1, (a) => a[0] * a[0]),
    'abs': _Fn(1, 1, (a) => a[0].abs()),
    'sign': _Fn(1, 1, (a) => a[0] > 0 ? 1 : (a[0] < 0 ? -1 : 0)),
    'floor': _Fn(1, 1, (a) => a[0].floorToDouble()),
    'ceil': _Fn(1, 1, (a) => a[0].ceilToDouble()),
    'round': _Fn(1, 2, (a) {
      if (a.length == 1) return a[0].roundToDouble();
      final double m = math.pow(10, a[1].round()).toDouble();
      return (a[0] * m).roundToDouble() / m;
    }),
    'trunc': _Fn(1, 1, (a) => a[0].truncateToDouble()),
    'fract': _Fn(1, 1, (a) => a[0] - a[0].floorToDouble()),
    'exp': _Fn(1, 1, (a) => math.exp(a[0].clamp(-700.0, 700.0))),
    'ln': _Fn(1, 1, (a) => a[0] <= 0 ? double.negativeInfinity : math.log(a[0])),
    'log': _Fn(1, 2, (a) {
      if (a[0] <= 0) return double.negativeInfinity;
      if (a.length == 2) return math.log(a[0]) / math.log(a[1]);
      return math.log(a[0]) / math.ln10;
    }),
    'log10': _Fn(1, 1, (a) => a[0] <= 0 ? double.negativeInfinity : math.log(a[0]) / math.ln10),
    'log2': _Fn(1, 1, (a) => a[0] <= 0 ? double.negativeInfinity : math.log(a[0]) / math.ln2),
    'pow': _Fn(2, 2, (a) => math.pow(a[0], a[1]).toDouble()),
    'min': _Fn(1, -1, (a) => a.reduce(math.min)),
    'max': _Fn(1, -1, (a) => a.reduce(math.max)),
    'clamp': _Fn(3, 3, (a) => a[0] < a[1] ? a[1] : (a[0] > a[2] ? a[2] : a[0])),
    'lerp': _Fn(3, 3, (a) => a[0] + (a[1] - a[0]) * a[2]),
    'mix': _Fn(3, 3, (a) => a[0] + (a[1] - a[0]) * a[2]),
    'step': _Fn(2, 2, (a) => a[1] >= a[0] ? 1 : 0),
    'smoothstep': _Fn(3, 3, (a) {
      final double d = a[1] - a[0];
      final double t = d == 0 ? (a[2] >= a[1] ? 1 : 0) : ((a[2] - a[0]) / d).clamp(0.0, 1.0);
      return t * t * (3 - 2 * t);
    }),
    'mod': _Fn(2, 2, (a) => a[1] == 0 ? 0 : a[0] - a[1] * (a[0] / a[1]).floorToDouble()),
    'hypot': _Fn(1, -1, (a) => math.sqrt(a.fold<double>(0, (p, x) => p + x * x))),
    'deg': _Fn(1, 1, (a) => a[0] * 180 / math.pi),
    'rad': _Fn(1, 1, (a) => a[0] * math.pi / 180),
    'if': _Fn(3, 3, (a) => a[0] != 0 ? a[1] : a[2]),
    // acak tetap (sama untuk masukan yang sama) 0..1 — aman dipakai tiap frame
    'rand': _Fn(1, 1, (a) => _hash(a[0])),
    // derau halus 0..1
    'noise': _Fn(1, 1, (a) {
      final double i = a[0].floorToDouble(), f = a[0] - i;
      final double u = f * f * (3 - 2 * f);
      return _hash(i) + (_hash(i + 1) - _hash(i)) * u;
    }),
    // gelombang segitiga & pulsa 0..1 dengan periode 1
    'wave': _Fn(1, 1, (a) {
      final double f = a[0] - a[0].floorToDouble();
      return f < 0.5 ? f * 2 : 2 - f * 2;
    }),
    'pulse': _Fn(2, 2, (a) => (a[0] - a[0].floorToDouble()) < a[1] ? 1 : 0),
  };

  static double _hash(double x) {
    final double v = math.sin(x * 127.1 + 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  /// Nama yang tidak boleh dipakai untuk parameter / variabel.
  /// "e" boleh dipakai sebagai nama parameter/variabel (mis. koefisien restitusi, muatan):
  /// bila resep mendefinisikan "e", nama itu yang dipakai; bila tidak, e = 2,718….
  static bool reserved(String name) => (constants.contains(name) && name != 'e') || functions.containsKey(name);

  static final RegExp identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

  /// Susun [v] (angka atau teks rumus). Kosong → [fallback].
  static LabFn of(dynamic v, LabScope scope, {double fallback = 0}) {
    if (v == null) return (_) => fallback;
    if (v is num) {
      final double d = v.toDouble();
      return (_) => d;
    }
    if (v is bool) {
      final double d = v ? 1 : 0;
      return (_) => d;
    }
    final String s = '$v'.trim();
    if (s.isEmpty) return (_) => fallback;
    return compile(s, scope);
  }

  /// Nilai tetap bila rumus tidak memakai variabel (null bila memakai).
  /// [known] = nilai konstanta yang sudah diketahui menurut nomor slotnya.
  static double? constantOf(dynamic v, LabScope scope, {Map<int, double>? known}) {
    if (v is num) return v.toDouble();
    if (v is! String) return null;
    try {
      return _Parser(v, scope, known: known).parse().k;
    } on LabExprError {
      return null;
    }
  }

  /// Susun rumus. Melempar [LabExprError] bila salah tulis / nama tidak dikenal.
  static LabFn compile(String src, LabScope scope) => _Parser(src, scope).parse().f;
}

// ---------------------------------------------------------------------------
// Pengurai (Pratt) — langsung menyusun closure tanpa pohon sintaks
// ---------------------------------------------------------------------------
enum _T { num, id, op, lp, rp, comma, end }

class _Tok {
  final _T t;
  final String s;
  final double v;
  final int pos;
  const _Tok(this.t, this.s, this.pos, [this.v = 0]);
}

class _Parser {
  final String src;
  final LabScope scope;
  final Map<int, double>? known;
  final List<_Tok> toks;
  int i = 0;

  _Parser(this.src, this.scope, {this.known}) : toks = _lex(src);

  static List<_Tok> _lex(String s) {
    final List<_Tok> out = <_Tok>[];
    int p = 0;
    bool isDigit(int c) => c >= 48 && c <= 57;
    bool isIdStart(int c) => (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95;
    while (p < s.length) {
      final int c = s.codeUnitAt(p);
      final String ch = s[p];
      if (ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r') {
        p++;
        continue;
      }
      if (isDigit(c) || (ch == '.' && p + 1 < s.length && isDigit(s.codeUnitAt(p + 1)))) {
        final int st = p;
        while (p < s.length && (isDigit(s.codeUnitAt(p)) || s[p] == '.')) {
          p++;
        }
        if (p < s.length && (s[p] == 'e' || s[p] == 'E')) {
          final int save = p;
          p++;
          if (p < s.length && (s[p] == '+' || s[p] == '-')) p++;
          if (p < s.length && isDigit(s.codeUnitAt(p))) {
            while (p < s.length && isDigit(s.codeUnitAt(p))) {
              p++;
            }
          } else {
            p = save; // "2e" = 2 × e
          }
        }
        final String txt = s.substring(st, p);
        final double? v = double.tryParse(txt);
        if (v == null) throw LabExprError('angka "$txt" tidak sah', st);
        out.add(_Tok(_T.num, txt, st, v));
        continue;
      }
      if (isIdStart(c) || ch == 'π') {
        final int st = p;
        p++;
        while (p < s.length && (isIdStart(s.codeUnitAt(p)) || isDigit(s.codeUnitAt(p)))) {
          p++;
        }
        out.add(_Tok(_T.id, s.substring(st, p), st));
        continue;
      }
      if (ch == '(') {
        out.add(_Tok(_T.lp, ch, p++));
        continue;
      }
      if (ch == ')') {
        out.add(_Tok(_T.rp, ch, p++));
        continue;
      }
      if (ch == ',') {
        out.add(_Tok(_T.comma, ch, p++));
        continue;
      }
      final String two = p + 1 < s.length ? s.substring(p, p + 2) : '';
      if (const {'<=', '>=', '==', '!=', '&&', '||', '**'}.contains(two)) {
        out.add(_Tok(_T.op, two == '**' ? '^' : two, p));
        p += 2;
        continue;
      }
      if ('+-*/%^<>!?:×÷−'.contains(ch)) {
        final String op = ch == '×' ? '*' : (ch == '÷' ? '/' : (ch == '−' ? '-' : ch));
        out.add(_Tok(_T.op, op, p++));
        continue;
      }
      throw LabExprError('tanda "$ch" tidak dikenal', p);
    }
    out.add(_Tok(_T.end, '', s.length));
    return out;
  }

  _Tok get cur => toks[i];
  _Tok next() => toks[i++];
  bool isOp(String o) => cur.t == _T.op && cur.s == o;

  _C parse() {
    if (cur.t == _T.end) throw const LabExprError('rumus kosong');
    final _C e = _ternary();
    if (cur.t != _T.end) throw LabExprError('ada sisa "${cur.s}" yang tidak dimengerti', cur.pos);
    return e;
  }

  _C _ternary() {
    final _C c = _or();
    if (!isOp('?')) return c;
    next();
    final _C a = _ternary();
    if (!isOp(':')) throw LabExprError('setelah "?" harus ada ":"', cur.pos);
    next();
    final _C b = _ternary();
    if (c.k != null) return c.k != 0 ? a : b;
    final LabFn cf = c.f, af = a.f, bf = b.f;
    return _C((s) => cf(s) != 0 ? af(s) : bf(s));
  }

  _C _or() {
    _C l = _and();
    while (isOp('||')) {
      next();
      final _C r = _and();
      l = _bin(l, r, (a, b) => (a != 0 || b != 0) ? 1 : 0);
    }
    return l;
  }

  _C _and() {
    _C l = _eq();
    while (isOp('&&')) {
      next();
      final _C r = _eq();
      l = _bin(l, r, (a, b) => (a != 0 && b != 0) ? 1 : 0);
    }
    return l;
  }

  _C _eq() {
    _C l = _cmp();
    while (isOp('==') || isOp('!=')) {
      final String o = next().s;
      final _C r = _cmp();
      l = o == '==' ? _bin(l, r, (a, b) => (a - b).abs() < 1e-9 ? 1 : 0) : _bin(l, r, (a, b) => (a - b).abs() >= 1e-9 ? 1 : 0);
    }
    return l;
  }

  _C _cmp() {
    _C l = _add();
    while (isOp('<') || isOp('<=') || isOp('>') || isOp('>=')) {
      final String o = next().s;
      final _C r = _add();
      switch (o) {
        case '<':
          l = _bin(l, r, (a, b) => a < b ? 1 : 0);
          break;
        case '<=':
          l = _bin(l, r, (a, b) => a <= b ? 1 : 0);
          break;
        case '>':
          l = _bin(l, r, (a, b) => a > b ? 1 : 0);
          break;
        default:
          l = _bin(l, r, (a, b) => a >= b ? 1 : 0);
      }
    }
    return l;
  }

  _C _add() {
    _C l = _mul();
    while (isOp('+') || isOp('-')) {
      final String o = next().s;
      final _C r = _mul();
      l = o == '+' ? _bin(l, r, (a, b) => a + b) : _bin(l, r, (a, b) => a - b);
    }
    return l;
  }

  bool _startsOperand() => cur.t == _T.id || cur.t == _T.lp || cur.t == _T.num;

  _C _mul() {
    _C l = _unary();
    while (true) {
      if (isOp('*') || isOp('/') || isOp('%')) {
        final String o = next().s;
        final _C r = _unary();
        if (o == '*') {
          l = _bin(l, r, (a, b) => a * b);
        } else if (o == '/') {
          l = _bin(l, r, (a, b) => b == 0 ? (a == 0 ? 0 : (a > 0 ? double.infinity : double.negativeInfinity)) : a / b);
        } else {
          l = _bin(l, r, (a, b) => b == 0 ? 0 : a - b * (a / b).floorToDouble());
        }
      } else if (_startsOperand() && toks[i - 1].t != _T.op) {
        // perkalian tersirat: 2pi, 3x, 2(a+b), (a)(b)
        final _C r = _unary();
        l = _bin(l, r, (a, b) => a * b);
      } else {
        return l;
      }
    }
  }

  _C _unary() {
    if (isOp('-')) {
      next();
      final _C e = _unary();
      if (e.k != null) return _C.k(-e.k!);
      final LabFn f = e.f;
      return _C((s) => -f(s));
    }
    if (isOp('+')) {
      next();
      return _unary();
    }
    if (isOp('!')) {
      next();
      final _C e = _unary();
      if (e.k != null) return _C.k(e.k == 0 ? 1 : 0);
      final LabFn f = e.f;
      return _C((s) => f(s) == 0 ? 1 : 0);
    }
    return _pow();
  }

  _C _pow() {
    final _C b = _primary();
    if (isOp('^')) {
      next();
      final _C e = _unary(); // kanan-asosiatif: 2^3^2 = 2^9
      return _bin(b, e, (x, y) {
        if (y == 2) return x * x;
        if (y == 3) return x * x * x;
        final double r = math.pow(x, y).toDouble();
        return r.isNaN ? 0 : r;
      });
    }
    return b;
  }

  _C _primary() {
    final _Tok t = next();
    switch (t.t) {
      case _T.num:
        return _C.k(t.v);
      case _T.lp:
        final _C e = _ternary();
        if (cur.t != _T.rp) throw LabExprError('kurung "(" belum ditutup', t.pos);
        next();
        return e;
      case _T.id:
        return _ident(t);
      case _T.end:
        throw LabExprError('rumus terpotong', t.pos);
      default:
        throw LabExprError('"${t.s}" tidak boleh di sini', t.pos);
    }
  }

  _C _ident(_Tok t) {
    final String n = t.s;
    if (cur.t == _T.lp) {
      final _Fn? fn = LabExpr.functions[n];
      if (fn == null) throw LabExprError('fungsi "$n" tidak dikenal', t.pos);
      next();
      final List<_C> args = <_C>[];
      if (cur.t != _T.rp) {
        while (true) {
          args.add(_ternary());
          if (cur.t == _T.comma) {
            next();
            continue;
          }
          break;
        }
      }
      if (cur.t != _T.rp) throw LabExprError('kurung fungsi "$n" belum ditutup', t.pos);
      next();
      if (args.length < fn.min || (fn.max >= 0 && args.length > fn.max)) {
        final String need = fn.max < 0 ? 'minimal ${fn.min}' : (fn.min == fn.max ? '${fn.min}' : '${fn.min}–${fn.max}');
        throw LabExprError('fungsi "$n" butuh $need nilai (sekarang ${args.length})', t.pos);
      }
      return _call(n, fn, args);
    }
    // nama milik resep didahulukan (khusus "e", konstanta lain tidak boleh ditimpa)
    if (n == 'e') {
      final int? own = scope[n];
      if (own != null) {
        final double? kv = known?[own];
        return kv != null ? _C.k(kv) : _C((s) => s[own]);
      }
    }
    switch (n) {
      case 'pi':
      case 'π':
        return _C.k(math.pi);
      case 'e':
        return _C.k(math.e);
      case 'true':
        return _C.k(1);
      case 'false':
        return _C.k(0);
      case 'inf':
        return _C.k(double.infinity);
    }
    final int? slot = scope[n];
    if (slot == null) throw LabExprError('nama "$n" belum didefinisikan', t.pos);
    final double? kv = known?[slot];
    return kv != null ? _C.k(kv) : _C((s) => s[slot]);
  }

  _C _call(String name, _Fn fn, List<_C> args) {
    // fungsi "if" hanya menghitung cabang yang dipilih
    if (name == 'if') {
      final _C c = args[0], a = args[1], b = args[2];
      if (c.k != null) return c.k != 0 ? a : b;
      final LabFn cf = c.f, af = a.f, bf = b.f;
      return _C((s) => cf(s) != 0 ? af(s) : bf(s));
    }
    if (args.every((a) => a.k != null) && name != 'rand' && name != 'noise') {
      return _C.k(fn.f([for (final _C a in args) a.k!]));
    }
    // fungsi umum yang sering dipakai disusun langsung (tanpa membuat daftar tiap panggilan)
    if (args.length == 1) {
      final LabFn a = args[0].f;
      switch (name) {
        case 'sin':
          return _C((s) => math.sin(a(s)));
        case 'cos':
          return _C((s) => math.cos(a(s)));
        case 'sqrt':
          return _C((s) {
            final double v = a(s);
            return v <= 0 ? 0 : math.sqrt(v);
          });
        case 'abs':
          return _C((s) => a(s).abs());
      }
      final double Function(List<double>) f1 = fn.f;
      final List<double> one = <double>[0];
      return _C((s) {
        one[0] = a(s);
        return f1(one);
      });
    }
    if (args.length == 2) {
      final LabFn a = args[0].f, b = args[1].f;
      switch (name) {
        case 'atan2':
          return _C((s) => math.atan2(a(s), b(s)));
        case 'min':
          return _C((s) => math.min(a(s), b(s)));
        case 'max':
          return _C((s) => math.max(a(s), b(s)));
      }
    }
    final List<LabFn> fs = [for (final _C a in args) a.f];
    final double Function(List<double>) f = fn.f;
    final List<double> buf = List<double>.filled(fs.length, 0);
    return _C((s) {
      for (int k = 0; k < fs.length; k++) {
        buf[k] = fs[k](s);
      }
      return f(buf);
    });
  }

  static _C _bin(_C l, _C r, double Function(double a, double b) op) {
    if (l.k != null && r.k != null) return _C.k(op(l.k!, r.k!));
    final LabFn a = l.f, b = r.f;
    if (l.k != null) {
      final double ka = l.k!;
      return _C((s) => op(ka, b(s)));
    }
    if (r.k != null) {
      final double kb = r.k!;
      return _C((s) => op(a(s), kb));
    }
    return _C((s) => op(a(s), b(s)));
  }
}
