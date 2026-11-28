// ============================================================================
// MATH ENGINE — mesin matematika lengkap untuk Whiteboard
// ----------------------------------------------------------------------------
// Pure Dart (tanpa Flutter) sehingga mudah diuji dengan `dart test`.
//
// Fitur:
//  • Parser rumus dengan AST (presedensi benar, ^ asosiatif kanan, -x² = -(x²),
//    perkalian implisit 2x, 3(x+1), xsin(x), sin²x, |x|, x!, 30°, √x, log_2(x))
//  • Evaluasi cepat, perbandingan (<, >, ≤, ≥, =) untuk fungsi sepotong-sepotong
//  • Turunan simbolik + penyederhanaan, keluaran teks & LaTeX
//  • Ekstraksi polinom, penyelesaian persamaan (linear/kuadrat eksak + langkah),
//    akar numerik, titik ekstrem, titik belok, perpotongan, integral (Simpson adaptif)
//  • Sampling grafik adaptif (memutus garis di asimtot), kurva implisit (marching squares),
//    parametrik dan polar
//  • Statistika (ukuran pemusatan/penyebaran, kuartil, regresi linear/kuadrat/eksponen)
//  • Matriks (determinan, invers, perkalian, SPL Gauss-Jordan) dan pecahan rasional
//  • Format angka cerdas (pecahan, π, akar)
// ============================================================================

import 'dart:math' as m;

// ----------------------------------------------------------------------------
// LINGKUNGAN EVALUASI
// ----------------------------------------------------------------------------
class MathEnv {
  double x;
  double y;
  double t;
  double theta;
  double a;
  double b;
  double c;
  double d;
  final Map<String, double> vars;

  /// Jika true, fungsi trigonometri memakai derajat (mode kalkulator "DEG").
  bool degreeMode;

  /// Nilai untuk variabel yang belum didefinisikan (NaN = tidak digambar).
  double unknownValue;

  MathEnv({this.x = 0, this.y = 0, this.t = 0, this.theta = 0, this.a = 1, this.b = 1, this.c = 0, this.d = 0, Map<String, double>? vars, this.degreeMode = false, this.unknownValue = double.nan}) : vars = vars ?? <String, double>{};

  double lookup(String name) {
    switch (name) {
      case 'x':
        return x;
      case 'y':
        return y;
      case 't':
        return t;
      case 'theta':
        return theta;
      case 'a':
        return vars['a'] ?? a;
      case 'b':
        return vars['b'] ?? b;
      case 'c':
        return vars['c'] ?? c;
      case 'd':
        return vars['d'] ?? d;
    }
    final double? v = vars[name];
    if (v != null) return v;
    return unknownValue;
  }

  /// Menetapkan nilai variabel (x, y, t, theta disimpan di field khusus).
  void set(String name, double value) => _setVar(this, name, value);

  MathEnv copy() => MathEnv(x: x, y: y, t: t, theta: theta, a: a, b: b, c: c, d: d, vars: Map<String, double>.from(vars), degreeMode: degreeMode, unknownValue: unknownValue);
}

class MathParseException implements Exception {
  final String message;
  final int position;
  MathParseException(this.message, [this.position = -1]);
  @override
  String toString() => position >= 0 ? '$message (posisi $position)' : message;
}

// ----------------------------------------------------------------------------
// AST
// ----------------------------------------------------------------------------
const int _kPrecAdd = 1;
const int _kPrecMul = 2;
const int _kPrecNeg = 3;
const int _kPrecPow = 4;
const int _kPrecAtom = 5;
const int _kPrecCmp = 0;

abstract class MNode {
  const MNode();
  double eval(MathEnv e);
  MNode diff(String v);
  bool dependsOn(String v);
  void collectVars(Set<String> out);
  int get prec;
  String toText();
  String toLatex();

  bool get isConst => this is MNum;
  double get constValue => (this as MNum).value;

  @override
  String toString() => toText();
}

class MNum extends MNode {
  final double value;
  const MNum(this.value);
  @override
  double eval(MathEnv e) => value;
  @override
  MNode diff(String v) => const MNum(0);
  @override
  bool dependsOn(String v) => false;
  @override
  void collectVars(Set<String> out) {}
  @override
  int get prec => value < 0 ? _kPrecNeg : _kPrecAtom;
  @override
  String toText() => MathFormat.num(value);
  @override
  String toLatex() {
    if (value == m.pi) return r'\pi';
    if (value == m.e) return 'e';
    if (value.isInfinite) return value > 0 ? r'\infty' : r'-\infty';
    return MathFormat.num(value);
  }
}

class MConst extends MNode {
  final String name; // 'pi', 'e', 'tau', 'inf'
  const MConst(this.name);
  double get value {
    switch (name) {
      case 'pi':
        return m.pi;
      case 'e':
        return m.e;
      case 'tau':
        return 2 * m.pi;
      case 'inf':
        return double.infinity;
    }
    return double.nan;
  }

  @override
  double eval(MathEnv e) => value;
  @override
  MNode diff(String v) => const MNum(0);
  @override
  bool dependsOn(String v) => false;
  @override
  void collectVars(Set<String> out) {}
  @override
  int get prec => _kPrecAtom;
  @override
  String toText() => name == 'pi' ? 'π' : (name == 'tau' ? 'τ' : (name == 'inf' ? '∞' : name));
  @override
  String toLatex() => name == 'pi' ? r'\pi' : (name == 'tau' ? r'\tau' : (name == 'inf' ? r'\infty' : name));
}

class MVar extends MNode {
  final String name;
  const MVar(this.name);
  @override
  double eval(MathEnv e) => e.lookup(name);
  @override
  MNode diff(String v) => MNum(name == v ? 1 : 0);
  @override
  bool dependsOn(String v) => name == v;
  @override
  void collectVars(Set<String> out) => out.add(name);
  @override
  int get prec => _kPrecAtom;
  @override
  String toText() => _greekText[name] ?? name;
  @override
  String toLatex() => _greekLatex[name] ?? (name.length > 1 && RegExp(r'^[a-zA-Z]\d+$').hasMatch(name) ? '${name[0]}_{${name.substring(1)}}' : name);
}

const Map<String, String> _greekText = {'theta': 'θ', 'alpha': 'α', 'beta': 'β', 'gamma': 'γ', 'lambda': 'λ', 'mu': 'μ', 'omega': 'ω', 'phi': 'φ', 'rho': 'ρ', 'sigma': 'σ', 'delta': 'δ'};
const Map<String, String> _greekLatex = {'theta': r'\theta', 'alpha': r'\alpha', 'beta': r'\beta', 'gamma': r'\gamma', 'lambda': r'\lambda', 'mu': r'\mu', 'omega': r'\omega', 'phi': r'\phi', 'rho': r'\rho', 'sigma': r'\sigma', 'delta': r'\delta'};

class MNeg extends MNode {
  final MNode a;
  const MNeg(this.a);
  @override
  double eval(MathEnv e) => -a.eval(e);
  @override
  MNode diff(String v) => MB.neg(a.diff(v));
  @override
  bool dependsOn(String v) => a.dependsOn(v);
  @override
  void collectVars(Set<String> out) => a.collectVars(out);
  @override
  int get prec => _kPrecNeg;
  @override
  String toText() => '-${_wrapText(a, _kPrecNeg, right: true)}';
  @override
  String toLatex() => '-${_wrapLatex(a, _kPrecNeg, right: true)}';
}

class MBin extends MNode {
  final String op; // + - * / ^
  final MNode l;
  final MNode r;
  const MBin(this.op, this.l, this.r);

  @override
  double eval(MathEnv e) {
    switch (op) {
      case '+':
        return l.eval(e) + r.eval(e);
      case '-':
        return l.eval(e) - r.eval(e);
      case '*':
        return l.eval(e) * r.eval(e);
      case '/':
        final double den = r.eval(e);
        if (den == 0) return double.nan;
        return l.eval(e) / den;
      case '%':
        final double modDen = r.eval(e);
        if (modDen == 0) return double.nan;
        final double nv = l.eval(e);
        return nv - modDen * (nv / modDen).floorToDouble();
      case '^':
        return MathFn.pow(l.eval(e), r.eval(e));
    }
    return double.nan;
  }

  @override
  MNode diff(String v) {
    switch (op) {
      case '+':
        return MB.add(l.diff(v), r.diff(v));
      case '-':
        return MB.sub(l.diff(v), r.diff(v));
      case '*':
        return MB.add(MB.mul(l.diff(v), r), MB.mul(l, r.diff(v)));
      case '/':
        // (l'r - l r') / r²
        return MB.div(MB.sub(MB.mul(l.diff(v), r), MB.mul(l, r.diff(v))), MB.pow(r, const MNum(2)));
      case '%':
        return l.diff(v);
      case '^':
        final bool lDep = l.dependsOn(v);
        final bool rDep = r.dependsOn(v);
        if (!lDep && !rDep) return const MNum(0);
        if (lDep && !rDep) {
          // n·u^(n-1)·u'
          return MB.mul(MB.mul(r, MB.pow(l, MB.sub(r, const MNum(1)))), l.diff(v));
        }
        if (!lDep && rDep) {
          // a^u · ln(a) · u'
          return MB.mul(MB.mul(this, MB.call('ln', [l])), r.diff(v));
        }
        // u^w · (w' ln u + w u'/u)
        return MB.mul(this, MB.add(MB.mul(r.diff(v), MB.call('ln', [l])), MB.div(MB.mul(r, l.diff(v)), l)));
    }
    return const MNum(double.nan);
  }

  @override
  bool dependsOn(String v) => l.dependsOn(v) || r.dependsOn(v);
  @override
  void collectVars(Set<String> out) {
    l.collectVars(out);
    r.collectVars(out);
  }

  @override
  int get prec => (op == '+' || op == '-') ? _kPrecAdd : (op == '^' ? _kPrecPow : _kPrecMul);

  @override
  String toText() {
    final int p = prec;
    if (op == '^') {
      return '${_wrapText(l, _kPrecPow + 1)}^${_wrapText(r, _kPrecPow, right: true)}';
    }
    if (op == '*') {
      final String ls = _wrapText(l, p);
      final String rs = _wrapText(r, p, right: true);
      // Perkalian implisit yang rapi: 2x, 3sin(x), 2(x+1)
      final bool implicitOk = l is MNum && (r is MVar || r is MConst || r is MCall || (r is MBin && (r as MBin).op == '^' && (r as MBin).l is MVar)) && (l as MNum).value >= 0;
      return implicitOk ? '$ls$rs' : '$ls·$rs';
    }
    if (op == '+' && r is MNeg) {
      return '${_wrapText(l, p)} - ${_wrapText((r as MNeg).a, p, right: true)}';
    }
    if (op == '+' && r is MNum && (r as MNum).value < 0) {
      return '${_wrapText(l, p)} - ${MathFormat.num(-(r as MNum).value)}';
    }
    final String sym = op == '/' ? '/' : (op == '%' ? ' mod ' : ' $op ');
    return '${_wrapText(l, p)}$sym${_wrapText(r, p, right: true)}';
  }

  @override
  String toLatex() {
    switch (op) {
      case '/':
        return '\\frac{${l.toLatex()}}{${r.toLatex()}}';
      case '^':
        if (r is MNum && (r as MNum).value == 0.5) return '\\sqrt{${l.toLatex()}}';
        return '${_wrapLatex(l, _kPrecPow + 1)}^{${r.toLatex()}}';
      case '*':
        final String ls = _wrapLatex(l, _kPrecMul);
        final String rs = _wrapLatex(r, _kPrecMul, right: true);
        final bool implicitOk = l is MNum && (r is MVar || r is MConst || r is MCall || (r is MBin && ((r as MBin).op == '^' || (r as MBin).op == '/')));
        return implicitOk ? '$ls $rs' : '$ls \\cdot $rs';
      case '%':
        return '${_wrapLatex(l, _kPrecMul)} \\bmod ${_wrapLatex(r, _kPrecMul, right: true)}';
      case '+':
        if (r is MNeg) return '${l.toLatex()} - ${_wrapLatex((r as MNeg).a, _kPrecAdd, right: true)}';
        if (r is MNum && (r as MNum).value < 0) return '${l.toLatex()} - ${MathFormat.num(-(r as MNum).value)}';
        return '${l.toLatex()} + ${r.toLatex()}';
      case '-':
        return '${l.toLatex()} - ${_wrapLatex(r, _kPrecAdd, right: true)}';
    }
    return '${l.toLatex()} $op ${r.toLatex()}';
  }
}

class MCmp extends MNode {
  final String op; // < > <= >= = !=
  final MNode l;
  final MNode r;
  const MCmp(this.op, this.l, this.r);
  @override
  double eval(MathEnv e) {
    final double a = l.eval(e);
    final double b = r.eval(e);
    if (a.isNaN || b.isNaN) return double.nan;
    bool res;
    switch (op) {
      case '<':
        res = a < b;
        break;
      case '>':
        res = a > b;
        break;
      case '<=':
        res = a <= b;
        break;
      case '>=':
        res = a >= b;
        break;
      case '!=':
        res = (a - b).abs() > 1e-9;
        break;
      default:
        res = (a - b).abs() <= 1e-9 * m.max(1.0, a.abs());
    }
    return res ? 1.0 : 0.0;
  }

  @override
  MNode diff(String v) => const MNum(0);
  @override
  bool dependsOn(String v) => l.dependsOn(v) || r.dependsOn(v);
  @override
  void collectVars(Set<String> out) {
    l.collectVars(out);
    r.collectVars(out);
  }

  @override
  int get prec => _kPrecCmp;
  static const Map<String, String> _txt = {'<': '<', '>': '>', '<=': '≤', '>=': '≥', '=': '=', '!=': '≠'};
  static const Map<String, String> _tex = {'<': '<', '>': '>', '<=': r'\le', '>=': r'\ge', '=': '=', '!=': r'\ne'};
  @override
  String toText() => '${l.toText()} ${_txt[op]} ${r.toText()}';
  @override
  String toLatex() => '${l.toLatex()} ${_tex[op]} ${r.toLatex()}';
}

class MCall extends MNode {
  final String name;
  final List<MNode> args;
  const MCall(this.name, this.args);

  @override
  double eval(MathEnv e) {
    if (name == 'if' || name == 'jika') {
      if (args.length < 2) return double.nan;
      final double cond = args[0].eval(e);
      if (cond.isNaN) return double.nan;
      if (cond != 0) return args[1].eval(e);
      return args.length > 2 ? args[2].eval(e) : double.nan;
    }
    final List<double> vals = List<double>.generate(args.length, (i) => args[i].eval(e), growable: false);
    return MathFn.call(name, vals, degree: e.degreeMode);
  }

  @override
  bool dependsOn(String v) => args.any((a) => a.dependsOn(v));
  @override
  void collectVars(Set<String> out) {
    for (final a in args) {
      a.collectVars(out);
    }
  }

  @override
  int get prec => _kPrecAtom;

  @override
  MNode diff(String v) {
    if (!dependsOn(v)) return const MNum(0);
    if (args.isEmpty) return const MNum(0);
    final MNode u = args[0];
    final MNode du = u.diff(v);
    MNode outer;
    switch (name) {
      case 'sin':
        outer = MB.call('cos', [u]);
        break;
      case 'cos':
        outer = MB.neg(MB.call('sin', [u]));
        break;
      case 'tan':
        outer = MB.pow(MB.call('sec', [u]), const MNum(2));
        break;
      case 'cot':
        outer = MB.neg(MB.pow(MB.call('csc', [u]), const MNum(2)));
        break;
      case 'sec':
        outer = MB.mul(MB.call('sec', [u]), MB.call('tan', [u]));
        break;
      case 'csc':
        outer = MB.neg(MB.mul(MB.call('csc', [u]), MB.call('cot', [u])));
        break;
      case 'asin':
        outer = MB.div(const MNum(1), MB.call('sqrt', [MB.sub(const MNum(1), MB.pow(u, const MNum(2)))]));
        break;
      case 'acos':
        outer = MB.neg(MB.div(const MNum(1), MB.call('sqrt', [MB.sub(const MNum(1), MB.pow(u, const MNum(2)))])));
        break;
      case 'atan':
        if (args.length > 1) return _numericDiffNode(v);
        outer = MB.div(const MNum(1), MB.add(const MNum(1), MB.pow(u, const MNum(2))));
        break;
      case 'sinh':
        outer = MB.call('cosh', [u]);
        break;
      case 'cosh':
        outer = MB.call('sinh', [u]);
        break;
      case 'tanh':
        outer = MB.sub(const MNum(1), MB.pow(MB.call('tanh', [u]), const MNum(2)));
        break;
      case 'exp':
        outer = MB.call('exp', [u]);
        break;
      case 'ln':
        outer = MB.div(const MNum(1), u);
        break;
      case 'log':
        if (args.length > 1) {
          // log(basis, x) = ln x / ln basis
          return MB.div(MB.call('ln', [args[1]]), MB.call('ln', [args[0]])).diff(v);
        }
        outer = MB.div(const MNum(1), MB.mul(u, MB.call('ln', [const MNum(10)])));
        break;
      case 'log2':
        outer = MB.div(const MNum(1), MB.mul(u, MB.call('ln', [const MNum(2)])));
        break;
      case 'sqrt':
        outer = MB.div(const MNum(1), MB.mul(const MNum(2), MB.call('sqrt', [u])));
        break;
      case 'cbrt':
        outer = MB.div(const MNum(1), MB.mul(const MNum(3), MB.pow(MB.call('cbrt', [u]), const MNum(2))));
        break;
      case 'root':
        if (args.length > 1) return MB.pow(u, MB.div(const MNum(1), args[1])).diff(v);
        outer = MB.div(const MNum(1), MB.mul(const MNum(2), MB.call('sqrt', [u])));
        break;
      case 'abs':
        outer = MB.call('sign', [u]);
        break;
      default:
        return _numericDiffNode(v);
    }
    return MB.mul(outer, du);
  }

  /// Turunan numerik sebagai node (untuk fungsi yang tidak punya aturan simbolik).
  MNode _numericDiffNode(String v) => MNumericDiff(this, v);

  @override
  String toText() {
    if (name == 'abs' && args.length == 1) return '|${args[0].toText()}|';
    if (name == 'fact' && args.length == 1) return '${_wrapText(args[0], _kPrecAtom)}!';
    if (name == 'sqrt' && args.length == 1) return '√(${args[0].toText()})';
    return '$name(${args.map((a) => a.toText()).join(', ')})';
  }

  @override
  String toLatex() {
    final List<String> a = args.map((x) => x.toLatex()).toList();
    switch (name) {
      case 'sqrt':
        return '\\sqrt{${a[0]}}';
      case 'cbrt':
        return '\\sqrt[3]{${a[0]}}';
      case 'root':
        return a.length > 1 ? '\\sqrt[${a[1]}]{${a[0]}}' : '\\sqrt{${a[0]}}';
      case 'abs':
        return '\\left|${a[0]}\\right|';
      case 'fact':
        return '${_wrapLatex(args[0], _kPrecAtom)}!';
      case 'floor':
        return '\\lfloor ${a[0]} \\rfloor';
      case 'ceil':
        return '\\lceil ${a[0]} \\rceil';
      case 'exp':
        return 'e^{${a[0]}}';
      case 'log':
        return a.length > 1 ? '\\log_{${a[0]}}\\left(${a[1]}\\right)' : '\\log\\left(${a[0]}\\right)';
      case 'log2':
        return '\\log_{2}\\left(${a[0]}\\right)';
      case 'ncr':
        return '\\binom{${a[0]}}{${a[1]}}';
      case 'sin':
      case 'cos':
      case 'tan':
      case 'cot':
      case 'sec':
      case 'csc':
      case 'sinh':
      case 'cosh':
      case 'tanh':
      case 'ln':
        return '\\$name\\left(${a.join(', ')}\\right)';
      case 'asin':
        return '\\arcsin\\left(${a[0]}\\right)';
      case 'acos':
        return '\\arccos\\left(${a[0]}\\right)';
      case 'atan':
        return '\\arctan\\left(${a.join(', ')}\\right)';
      case 'if':
        if (args.length >= 3) return '\\begin{cases} ${a[1]} & ${a[0]} \\\\ ${a[2]} & \\text{lainnya} \\end{cases}';
        break;
    }
    return '\\operatorname{$name}\\left(${a.join(', ')}\\right)';
  }
}

/// Node turunan numerik (selisih pusat) — dipakai untuk fungsi tanpa aturan simbolik.
class MNumericDiff extends MNode {
  final MNode f;
  final String v;
  const MNumericDiff(this.f, this.v);
  @override
  double eval(MathEnv e) {
    final double x0 = e.lookup(v);
    final double h = 1e-5 * m.max(1.0, x0.abs());
    final MathEnv e1 = e.copy();
    final MathEnv e2 = e.copy();
    _setVar(e1, v, x0 + h);
    _setVar(e2, v, x0 - h);
    return (f.eval(e1) - f.eval(e2)) / (2 * h);
  }

  @override
  MNode diff(String w) => MNumericDiff(this, w);
  @override
  bool dependsOn(String w) => f.dependsOn(w);
  @override
  void collectVars(Set<String> out) => f.collectVars(out);
  @override
  int get prec => _kPrecAtom;
  @override
  String toText() => 'd/d$v[${f.toText()}]';
  @override
  String toLatex() => '\\frac{d}{d$v}\\left[${f.toLatex()}\\right]';
}

void _setVar(MathEnv e, String name, double value) {
  switch (name) {
    case 'x':
      e.x = value;
      return;
    case 'y':
      e.y = value;
      return;
    case 't':
      e.t = value;
      return;
    case 'theta':
      e.theta = value;
      return;
  }
  e.vars[name] = value;
}

String _wrapText(MNode n, int parentPrec, {bool right = false}) {
  final bool need = n.prec < parentPrec || (right && n.prec == parentPrec && parentPrec != _kPrecPow && n is MBin);
  return need ? '(${n.toText()})' : n.toText();
}

String _wrapLatex(MNode n, int parentPrec, {bool right = false}) {
  final bool need = n.prec < parentPrec || (right && n.prec == parentPrec && parentPrec != _kPrecPow && n is MBin);
  return need ? '\\left(${n.toLatex()}\\right)' : n.toLatex();
}

// ----------------------------------------------------------------------------
// PEMBANGUN NODE DENGAN PENYEDERHANAAN OTOMATIS
// ----------------------------------------------------------------------------
class MB {
  static bool _isNum(MNode n, double v) => n is MNum && n.value == v;

  static MNode add(MNode a, MNode b) {
    if (a is MNum && b is MNum) return MNum(a.value + b.value);
    if (_isNum(a, 0)) return b;
    if (_isNum(b, 0)) return a;
    if (b is MNeg) return sub(a, b.a);
    if (b is MNum && b.value < 0) return sub(a, MNum(-b.value));
    if (_same(a, b)) return mul(const MNum(2), a);
    return MBin('+', a, b);
  }

  static MNode sub(MNode a, MNode b) {
    if (a is MNum && b is MNum) return MNum(a.value - b.value);
    if (_isNum(b, 0)) return a;
    if (_isNum(a, 0)) return neg(b);
    if (_same(a, b)) return const MNum(0);
    if (b is MNeg) return add(a, b.a);
    return MBin('-', a, b);
  }

  static MNode mul(MNode a, MNode b) {
    if (a is MNum && b is MNum) return MNum(a.value * b.value);
    if (_isNum(a, 0) || _isNum(b, 0)) return const MNum(0);
    if (_isNum(a, 1)) return b;
    if (_isNum(b, 1)) return a;
    if (_isNum(a, -1)) return neg(b);
    if (_isNum(b, -1)) return neg(a);
    if (b is MNum) return mul(b, a); // konstanta di depan
    if (a is MNeg) return neg(mul(a.a, b));
    if (b is MNeg) return neg(mul(a, b.a));
    // 2·(3·x) -> 6x
    if (a is MNum && b is MBin && b.op == '*' && b.l is MNum) return mul(MNum(a.value * (b.l as MNum).value), b.r);
    // x·x -> x²
    if (_same(a, b)) return pow(a, const MNum(2));
    // x^n · x -> x^(n+1)
    if (a is MBin && a.op == '^' && _same(a.l, b)) return pow(b, add(a.r, const MNum(1)));
    if (b is MBin && b.op == '^' && _same(b.l, a)) return pow(a, add(b.r, const MNum(1)));
    if (a is MBin && a.op == '^' && b is MBin && b.op == '^' && _same(a.l, b.l)) return pow(a.l, add(a.r, b.r));
    // (1/u)·v -> v/u
    if (a is MBin && a.op == '/' && _isNum(a.l, 1)) return div(b, a.r);
    if (b is MBin && b.op == '/' && _isNum(b.l, 1)) return div(a, b.r);
    return MBin('*', a, b);
  }

  static MNode div(MNode a, MNode b) {
    if (a is MNum && b is MNum && b.value != 0) {
      final double q = a.value / b.value;
      // pertahankan pecahan bila tidak bulat (lebih rapi untuk ditampilkan)
      if ((q - q.roundToDouble()).abs() < 1e-12) return MNum(q.roundToDouble());
      if (a.value == a.value.roundToDouble() && b.value == b.value.roundToDouble()) {
        final int g = MathFn.gcdInt(a.value.round().abs(), b.value.round().abs());
        if (g > 1) return MBin('/', MNum(a.value / g), MNum(b.value / g));
        return MBin('/', a, b);
      }
      return MNum(q);
    }
    if (_isNum(a, 0)) return const MNum(0);
    if (_isNum(b, 1)) return a;
    if (_same(a, b)) return const MNum(1);
    if (a is MNeg) return neg(div(a.a, b));
    return MBin('/', a, b);
  }

  static MNode pow(MNode a, MNode b) {
    if (a is MNum && b is MNum) {
      final double r = MathFn.pow(a.value, b.value);
      if (r.isFinite && (r - r.roundToDouble()).abs() < 1e-12) return MNum(r.roundToDouble());
      if (b.value >= 0) return MNum(r);
    }
    if (_isNum(b, 0)) return const MNum(1);
    if (_isNum(b, 1)) return a;
    if (_isNum(a, 1)) return const MNum(1);
    if (a is MBin && a.op == '^' && b is MNum && a.r is MNum) return pow(a.l, MNum((a.r as MNum).value * b.value));
    return MBin('^', a, b);
  }

  static MNode neg(MNode a) {
    if (a is MNum) return MNum(-a.value);
    if (a is MNeg) return a.a;
    if (a is MBin && a.op == '-') return sub(a.r, a.l);
    if (a is MBin && a.op == '*' && a.l is MNum) return mul(MNum(-(a.l as MNum).value), a.r);
    return MNeg(a);
  }

  static MNode call(String name, List<MNode> args) {
    if (args.every((a) => a is MNum) && name != 'rand') {
      final double v = MathFn.call(name, args.map((a) => (a as MNum).value).toList());
      // jangan lipat konstanta irasional (sin(1), ln(2)) agar tampilan tetap eksak
      if (v.isFinite && (v - v.roundToDouble()).abs() < 1e-12) return MNum(v.roundToDouble());
    }
    return MCall(name, args);
  }

  static bool _same(MNode a, MNode b) {
    if (identical(a, b)) return true;
    if (a is MNum && b is MNum) return a.value == b.value;
    if (a is MVar && b is MVar) return a.name == b.name;
    if (a is MConst && b is MConst) return a.name == b.name;
    if (a.runtimeType != b.runtimeType) return false;
    return a.toText() == b.toText();
  }

  /// Penyederhanaan ulang menyeluruh (bottom-up).
  static MNode simplify(MNode n) {
    if (n is MBin) {
      final MNode l = simplify(n.l);
      final MNode r = simplify(n.r);
      switch (n.op) {
        case '+':
          return add(l, r);
        case '-':
          return sub(l, r);
        case '*':
          return mul(l, r);
        case '/':
          return div(l, r);
        case '^':
          return pow(l, r);
      }
      return MBin(n.op, l, r);
    }
    if (n is MNeg) return neg(simplify(n.a));
    if (n is MCall) return call(n.name, n.args.map(simplify).toList());
    if (n is MCmp) return MCmp(n.op, simplify(n.l), simplify(n.r));
    return n;
  }
}

// ----------------------------------------------------------------------------
// FUNGSI BAWAAN
// ----------------------------------------------------------------------------
class MathFn {
  static const Set<String> names = {
    'sin', 'cos', 'tan', 'cot', 'sec', 'csc', //
    'asin', 'acos', 'atan', 'acot', 'arcsin', 'arccos', 'arctan', //
    'sinh', 'cosh', 'tanh', 'asinh', 'acosh', 'atanh', //
    'exp', 'ln', 'log', 'log2', 'log10', 'sqrt', 'cbrt', 'root', 'nthroot', //
    'abs', 'sign', 'sgn', 'floor', 'ceil', 'round', 'frac', 'trunc', //
    'min', 'max', 'mod', 'gcd', 'lcm', 'fpb', 'kpk', 'pow', //
    'fact', 'gamma', 'ncr', 'npr', 'comb', 'perm', //
    'if', 'jika', 'rad', 'deg', 'hypot', 'clamp', 'sum', 'mean', 'avg', 'rand',
  };

  static const Map<String, String> aliases = {'arcsin': 'asin', 'arccos': 'acos', 'arctan': 'atan', 'sgn': 'sign', 'log10': 'log', 'nthroot': 'root', 'comb': 'ncr', 'perm': 'npr', 'fpb': 'gcd', 'kpk': 'lcm', 'avg': 'mean', 'jika': 'if'};

  static final m.Random _rng = m.Random();

  static double pow(double a, double b) {
    if (a < 0 && b != b.roundToDouble()) {
      // akar ganjil dari bilangan negatif: (-8)^(1/3) = -2
      final double inv = 1.0 / b;
      final double invR = inv.roundToDouble();
      if ((inv - invR).abs() < 1e-9 && invR.toInt().isOdd) {
        return -m.pow(-a, b).toDouble();
      }
      return double.nan;
    }
    return m.pow(a, b).toDouble();
  }

  static int gcdInt(int a, int b) {
    a = a.abs();
    b = b.abs();
    while (b != 0) {
      final int t = a % b;
      a = b;
      b = t;
    }
    return a;
  }

  static double factorial(double n) {
    if (n < 0) return double.nan;
    if (n == n.roundToDouble() && n <= 170) {
      double r = 1;
      for (int i = 2; i <= n.toInt(); i++) {
        r *= i;
      }
      return r;
    }
    return gamma(n + 1);
  }

  /// Aproksimasi Lanczos untuk fungsi Gamma.
  static double gamma(double z) {
    if (z < 0.5) return m.pi / (m.sin(m.pi * z) * gamma(1 - z));
    const List<double> g = [0.99999999999980993, 676.5203681218851, -1259.1392167224028, 771.32342877765313, -176.61503916999185, 12.507343278686905, -0.13857109526572012, 9.9843695780195716e-6, 1.5056327351493116e-7];
    z -= 1;
    double x = g[0];
    for (int i = 1; i < 9; i++) {
      x += g[i] / (z + i);
    }
    final double t = z + 7.5;
    return m.sqrt(2 * m.pi) * m.pow(t, z + 0.5) * m.exp(-t) * x;
  }

  static double call(String rawName, List<double> a, {bool degree = false}) {
    final String name = aliases[rawName] ?? rawName;
    if (a.isEmpty && name != 'rand') return double.nan;
    final double u = a.isNotEmpty ? a[0] : 0.0;
    final double ang = degree ? u * m.pi / 180.0 : u;
    double outAng(double r) => degree ? r * 180.0 / m.pi : r;
    switch (name) {
      case 'sin':
        return _clean(m.sin(ang));
      case 'cos':
        return _clean(m.cos(ang));
      case 'tan':
        final double cs = m.cos(ang);
        return cs.abs() < 1e-12 ? double.nan : _clean(m.sin(ang) / cs);
      case 'cot':
        final double sn = m.sin(ang);
        return sn.abs() < 1e-12 ? double.nan : _clean(m.cos(ang) / sn);
      case 'sec':
        final double cosSec = m.cos(ang);
        return cosSec.abs() < 1e-12 ? double.nan : 1 / cosSec;
      case 'csc':
        final double sinCsc = m.sin(ang);
        return sinCsc.abs() < 1e-12 ? double.nan : 1 / sinCsc;
      case 'asin':
        return (u < -1 || u > 1) ? double.nan : outAng(m.asin(u));
      case 'acos':
        return (u < -1 || u > 1) ? double.nan : outAng(m.acos(u));
      case 'atan':
        return a.length > 1 ? outAng(m.atan2(u, a[1])) : outAng(m.atan(u));
      case 'acot':
        return outAng(m.pi / 2 - m.atan(u));
      case 'sinh':
        return (m.exp(u) - m.exp(-u)) / 2;
      case 'cosh':
        return (m.exp(u) + m.exp(-u)) / 2;
      case 'tanh':
        final double e2 = m.exp(2 * u);
        return e2.isInfinite ? 1.0 : (e2 - 1) / (e2 + 1);
      case 'asinh':
        return m.log(u + m.sqrt(u * u + 1));
      case 'acosh':
        return u < 1 ? double.nan : m.log(u + m.sqrt(u * u - 1));
      case 'atanh':
        return (u <= -1 || u >= 1) ? double.nan : 0.5 * m.log((1 + u) / (1 - u));
      case 'exp':
        return m.exp(u);
      case 'ln':
        return u <= 0 ? double.nan : m.log(u);
      case 'log':
        if (a.length > 1) {
          // log(basis, x)
          final double base = u, x = a[1];
          if (base <= 0 || base == 1 || x <= 0) return double.nan;
          return _clean(m.log(x) / m.log(base));
        }
        return u <= 0 ? double.nan : _clean(m.log(u) / m.ln10);
      case 'log2':
        return u <= 0 ? double.nan : _clean(m.log(u) / m.ln2);
      case 'sqrt':
        return u < 0 ? double.nan : m.sqrt(u);
      case 'cbrt':
        return u < 0 ? -m.pow(-u, 1 / 3).toDouble() : m.pow(u, 1 / 3).toDouble();
      case 'root':
        final double n = a.length > 1 ? a[1] : 2;
        if (n == 0) return double.nan;
        return pow(u, 1 / n);
      case 'abs':
        return u.abs();
      case 'sign':
        return u == 0 ? 0 : (u > 0 ? 1 : -1);
      case 'floor':
        return u.floorToDouble();
      case 'ceil':
        return u.ceilToDouble();
      case 'round':
        if (a.length > 1) {
          final double f = m.pow(10, a[1].round()).toDouble();
          return (u * f).roundToDouble() / f;
        }
        return u.roundToDouble();
      case 'trunc':
        return u.truncateToDouble();
      case 'frac':
        return u - u.floorToDouble();
      case 'min':
        return a.reduce((p, q) => m.min(p, q));
      case 'max':
        return a.reduce((p, q) => m.max(p, q));
      case 'sum':
        return a.fold(0.0, (s, v) => s + v);
      case 'mean':
        return a.fold(0.0, (s, v) => s + v) / a.length;
      case 'hypot':
        return m.sqrt(a.fold(0.0, (s, v) => s + v * v));
      case 'clamp':
        if (a.length < 3) return u;
        return u.clamp(a[1], a[2]).toDouble();
      case 'mod':
        if (a.length < 2 || a[1] == 0) return double.nan;
        return u - a[1] * (u / a[1]).floorToDouble();
      case 'gcd':
        if (a.any((v) => v != v.roundToDouble())) return double.nan;
        return a.map((v) => v.round()).reduce(gcdInt).toDouble();
      case 'lcm':
        if (a.any((v) => v != v.roundToDouble())) return double.nan;
        return a.map((v) => v.round().abs()).reduce((x, y) => (x == 0 || y == 0) ? 0 : (x ~/ gcdInt(x, y)) * y).toDouble();
      case 'pow':
        return pow(u, a.length > 1 ? a[1] : 1);
      case 'fact':
        return factorial(u);
      case 'gamma':
        return gamma(u);
      case 'ncr':
        if (a.length < 2) return double.nan;
        final double n = u, r = a[1];
        if (r < 0 || r > n) return 0;
        double res = 1;
        for (int i = 1; i <= r.round(); i++) {
          res = res * (n - r + i) / i;
        }
        return res.roundToDouble();
      case 'npr':
        if (a.length < 2) return double.nan;
        final double nP = u, rP = a[1];
        if (rP < 0 || rP > nP) return 0;
        double resP = 1;
        for (int i = 0; i < rP.round(); i++) {
          resP *= (nP - i);
        }
        return resP;
      case 'rad':
        return u * m.pi / 180;
      case 'deg':
        return u * 180 / m.pi;
      case 'rand':
        return a.length >= 2 ? a[0] + _rng.nextDouble() * (a[1] - a[0]) : _rng.nextDouble();
    }
    return double.nan;
  }

  /// Hilangkan galat pembulatan kecil (sin(π) = 0, bukan 1.2e-16).
  static double _clean(double v) => v.abs() < 1e-13 ? 0.0 : v;
}

// ----------------------------------------------------------------------------
// TOKENIZER & PARSER
// ----------------------------------------------------------------------------
enum _TK { num, ident, op, lp, rp, comma, bar, bang, cmp, degree, underscore, end }

class _Tok {
  final _TK k;
  final String s;
  final double v;
  final int pos;
  final bool spaceBefore;
  const _Tok(this.k, this.s, this.pos, {this.v = 0, this.spaceBefore = false});
  @override
  String toString() => '$k:$s';
}

class MathParser {
  static const Set<String> constants = {'pi', 'e', 'tau', 'inf'};
  static const Set<String> _greekWords = {'theta', 'alpha', 'beta', 'lambda', 'mu', 'omega', 'phi', 'rho', 'sigma', 'delta'};
  static const Map<String, String> _unicodeMap = {
    'π': 'pi', 'θ': 'theta', 'τ': 'tau', 'α': 'alpha', 'β': 'beta', 'λ': 'lambda', 'μ': 'mu', //
    'ω': 'omega', 'φ': 'phi', 'ρ': 'rho', 'σ': 'sigma', 'δ': 'delta', '∞': 'inf',
  };

  final String src;
  final Set<String> knownVariables;
  late final List<_Tok> _toks;
  int _i = 0;
  int _absDepth = 0;
  late final List<String> _identDictionary;

  MathParser(String source, {Set<String>? variables}) : src = _normalize(source), knownVariables = variables ?? const <String>{} {
    final Set<String> dict = <String>{...MathFn.names, ...constants, ..._greekWords, ...knownVariables};
    _identDictionary = dict.toList()..sort((a, b) => b.length.compareTo(a.length));
    _toks = _tokenize();
  }

  static String _normalize(String raw) {
    String s = raw.trim();
    s = s.replaceAll('\u0024', '');
    const Map<String, String> rep = {
      '×': '*', '·': '*', '⋅': '*', '∙': '*', '÷': '/', '−': '-', '–': '-', '—': '-', //
      '≤': '<=', '≥': '>=', '≠': '!=', '⩽': '<=', '⩾': '>=', '**': '^', '\u00a0': ' ',
      '½': '(1/2)', '⅓': '(1/3)', '¼': '(1/4)', '¾': '(3/4)', '∛': 'cbrt', '√': 'sqrt',
    };
    rep.forEach((k, v) => s = s.replaceAll(k, v));
    // runtun pangkat Unicode: x² , x⁻¹ , 2ˣ , x¹⁰
    const Map<String, String> sup = {'⁰': '0', '¹': '1', '²': '2', '³': '3', '⁴': '4', '⁵': '5', '⁶': '6', '⁷': '7', '⁸': '8', '⁹': '9', '⁻': '-', '⁺': '+', 'ˣ': 'x', 'ⁿ': 'n'};
    s = s.replaceAllMapped(RegExp('[⁰¹²³⁴⁵⁶⁷⁸⁹⁻⁺ˣⁿ]+'), (mm) {
      final String run = mm.group(0)!.split('').map((ch) => sup[ch] ?? ch).join();
      return run.length == 1 ? '^$run' : '^($run)';
    });
    // LaTeX dasar
    s = s.replaceAll(r'\left', '').replaceAll(r'\right', '');
    s = s.replaceAll(r'\cdot', '*').replaceAll(r'\times', '*').replaceAll(r'\div', '/');
    s = s.replaceAll(r'\leq', '<=').replaceAll(r'\geq', '>=').replaceAll(r'\neq', '!=');
    s = s.replaceAll(r'\le', '<=').replaceAll(r'\ge', '>=').replaceAll(r'\ne', '!=');
    for (int pass = 0; pass < 4; pass++) {
      s = s.replaceAllMapped(RegExp(r'\\frac\{([^{}]*)\}\{([^{}]*)\}'), (mm) => '((${mm.group(1)})/(${mm.group(2)}))');
      s = s.replaceAllMapped(RegExp(r'\\sqrt\[([^\[\]]*)\]\{([^{}]*)\}'), (mm) => 'root(${mm.group(2)},${mm.group(1)})');
      s = s.replaceAllMapped(RegExp(r'\\sqrt\{([^{}]*)\}'), (mm) => 'sqrt(${mm.group(1)})');
    }
    s = s.replaceAll(r'\pi', 'pi').replaceAll(r'\theta', 'theta').replaceAll(r'\infty', 'inf');
    s = s.replaceAllMapped(RegExp(r'\\([a-zA-Z]+)'), (mm) => mm.group(1)!);
    s = s.replaceAll('{', '(').replaceAll('}', ')');
    _unicodeMap.forEach((k, v) => s = s.replaceAll(k, v));
    return s;
  }

  bool _isLetter(int c) => (c >= 65 && c <= 90) || (c >= 97 && c <= 122);
  bool _isDigit(int c) => c >= 48 && c <= 57;

  List<_Tok> _tokenize() {
    final List<_Tok> out = <_Tok>[];
    int i = 0;
    bool space = false;
    while (i < src.length) {
      final String ch = src[i];
      final int c = src.codeUnitAt(i);
      if (ch == ' ' || ch == '\t' || ch == '\n') {
        space = true;
        i++;
        continue;
      }
      if (_isDigit(c) || (ch == '.' && i + 1 < src.length && _isDigit(src.codeUnitAt(i + 1)))) {
        final int st = i;
        while (i < src.length && (_isDigit(src.codeUnitAt(i)) || src[i] == '.')) {
          i++;
        }
        // notasi ilmiah: 1e5, 2.5e-3 (hanya bila diikuti digit)
        if (i < src.length && (src[i] == 'e' || src[i] == 'E')) {
          int j = i + 1;
          if (j < src.length && (src[j] == '+' || src[j] == '-')) j++;
          if (j < src.length && _isDigit(src.codeUnitAt(j))) {
            i = j;
            while (i < src.length && _isDigit(src.codeUnitAt(i))) {
              i++;
            }
          }
        }
        final String txt = src.substring(st, i);
        final double? v = double.tryParse(txt);
        if (v == null) throw MathParseException('Angka tidak valid "$txt"', st);
        out.add(_Tok(_TK.num, txt, st, v: v, spaceBefore: space));
        space = false;
        continue;
      }
      if (_isLetter(c)) {
        final int st = i;
        while (i < src.length && (_isLetter(src.codeUnitAt(i)) || _isDigit(src.codeUnitAt(i)))) {
          i++;
        }
        _splitIdentifierRun(src.substring(st, i), st, out, space);
        space = false;
        continue;
      }
      // operator dua karakter
      if (i + 1 < src.length) {
        final String two = src.substring(i, i + 2);
        if (two == '<=' || two == '>=' || two == '!=' || two == '==') {
          out.add(_Tok(_TK.cmp, two == '==' ? '=' : two, i, spaceBefore: space));
          i += 2;
          space = false;
          continue;
        }
        if (two == '->' || two == '=>') {
          throw MathParseException('Tanda panah tidak didukung di rumus', i);
        }
      }
      _TK? k;
      switch (ch) {
        case '+':
        case '-':
        case '*':
        case '/':
        case '^':
        case '%':
          k = _TK.op;
          break;
        case '(':
        case '[':
          k = _TK.lp;
          break;
        case ')':
        case ']':
          k = _TK.rp;
          break;
        case ',':
        case ';':
          k = _TK.comma;
          break;
        case '|':
          k = _TK.bar;
          break;
        case '!':
          k = _TK.bang;
          break;
        case '<':
        case '>':
        case '=':
          k = _TK.cmp;
          break;
        case '°':
          k = _TK.degree;
          break;
        case '_':
          k = _TK.underscore;
          break;
        case "'":
          k = null;
          break;
      }
      if (k == null) {
        throw MathParseException('Simbol "$ch" tidak dikenal', i);
      }
      out.add(_Tok(k, ch == '[' ? '(' : (ch == ']' ? ')' : (ch == ';' ? ',' : ch)), i, spaceBefore: space));
      space = false;
      i++;
    }
    out.add(_Tok(_TK.end, '', src.length));
    return out;
  }

  /// Memecah "xsinx" -> x, sin, x ; "ax2" -> a, x, 2 ; "v0" (bila dikenal) -> v0
  void _splitIdentifierRun(String run, int basePos, List<_Tok> out, bool spaceBefore) {
    int i = 0;
    bool first = true;
    while (i < run.length) {
      final int c = run.codeUnitAt(i);
      if (_isDigit(c)) {
        final int st = i;
        while (i < run.length && _isDigit(run.codeUnitAt(i))) {
          i++;
        }
        final String txt = run.substring(st, i);
        out.add(_Tok(_TK.num, txt, basePos + st, v: double.parse(txt), spaceBefore: first && spaceBefore));
        first = false;
        continue;
      }
      String? match;
      final String rest = run.substring(i);
      final String restLower = rest.toLowerCase();
      // 1) variabel yang didaftarkan (peka huruf besar/kecil) diutamakan
      for (final String w in _identDictionary) {
        if (knownVariables.contains(w) && rest.startsWith(w)) {
          match = w;
          break;
        }
      }
      // 2) nama fungsi/konstanta (tidak peka huruf besar/kecil), hanya bila lebih panjang
      for (final String w in _identDictionary) {
        if (knownVariables.contains(w)) continue;
        if (restLower.startsWith(w)) {
          if (match == null || w.length > match.length) match = w;
          break;
        }
      }
      String name;
      if (match != null) {
        name = knownVariables.contains(match) ? match : match.toLowerCase();
        i += match.length;
      } else {
        name = run[i];
        i++;
      }
      out.add(_Tok(_TK.ident, name, basePos + i - name.length, spaceBefore: first && spaceBefore));
      first = false;
    }
  }

  _Tok get _cur => _toks[_i];
  _Tok _next() => _toks[_i++];
  bool _isOp(String s) => _cur.k == _TK.op && _cur.s == s;

  /// Parse ekspresi atau relasi (mis. "x^2 + y^2 = 9", "y < 2x").
  MNode parse() {
    if (_toks.length == 1) throw MathParseException('Rumus kosong');
    final MNode n = _parseRelation();
    if (_cur.k == _TK.comma) {
      throw MathParseException('Gunakan tanda titik (.) untuk desimal; koma memisahkan argumen fungsi', _cur.pos);
    }
    if (_cur.k != _TK.end) {
      throw MathParseException('Karakter tak terduga "${_cur.s}"', _cur.pos);
    }
    return n;
  }

  /// Parse daftar dipisah koma tingkat atas, mis. "(cos t, sin t)".
  List<MNode> parseTuple() {
    final List<MNode> items = <MNode>[];
    bool wrapped = false;
    if (_cur.k == _TK.lp) {
      // cek apakah kurung paling luar membungkus seluruh tuple
      int depth = 0;
      int closeIdx = -1;
      bool hasTopComma = false;
      for (int j = _i; j < _toks.length; j++) {
        final _Tok t = _toks[j];
        if (t.k == _TK.lp) depth++;
        if (t.k == _TK.rp) {
          depth--;
          if (depth == 0) {
            closeIdx = j;
            break;
          }
        }
        if (t.k == _TK.comma && depth == 1) hasTopComma = true;
      }
      if (hasTopComma && closeIdx == _toks.length - 2) {
        wrapped = true;
        _next();
      }
    }
    items.add(_parseRelation());
    while (_cur.k == _TK.comma) {
      _next();
      items.add(_parseRelation());
    }
    if (wrapped) {
      if (_cur.k != _TK.rp) throw MathParseException('Kurung tutup ")" hilang', _cur.pos);
      _next();
    }
    if (_cur.k != _TK.end) throw MathParseException('Karakter tak terduga "${_cur.s}"', _cur.pos);
    return items;
  }

  MNode _parseRelation() {
    final MNode l = _parseAdd();
    if (_cur.k == _TK.cmp) {
      final String op = _next().s;
      final MNode r = _parseAdd();
      // rantai a < x < b -> (a<x)*(x<b)
      if (_cur.k == _TK.cmp) {
        final String op2 = _next().s;
        final MNode r2 = _parseAdd();
        return MBin('*', MCmp(op, l, r), MCmp(op2, r, r2));
      }
      return MCmp(op, l, r);
    }
    return l;
  }

  MNode _parseAdd() {
    MNode n = _parseMul();
    while (_cur.k == _TK.op && (_cur.s == '+' || _cur.s == '-')) {
      final String op = _next().s;
      final MNode r = _parseMul();
      n = MBin(op, n, r);
    }
    return n;
  }

  bool _startsImplicitFactor() {
    final _Tok t = _cur;
    if (t.k == _TK.num || t.k == _TK.ident || t.k == _TK.lp) return true;
    if (t.k == _TK.bar && _absDepth == 0) return true;
    return false;
  }

  MNode _parseMul() {
    MNode n = _parseUnary();
    while (true) {
      if (_cur.k == _TK.op && (_cur.s == '*' || _cur.s == '/' || _cur.s == '%')) {
        final String op = _next().s;
        final MNode r = _parseUnary();
        n = MBin(op, n, r);
      } else if (_cur.k == _TK.ident && _cur.s == 'mod') {
        _next();
        n = MBin('%', n, _parseUnary());
      } else if (_startsImplicitFactor()) {
        final MNode r = _parsePower();
        n = MBin('*', n, r);
      } else {
        break;
      }
    }
    return n;
  }

  MNode _parseUnary() {
    if (_isOp('-')) {
      _next();
      return MNeg(_parseUnary());
    }
    if (_isOp('+')) {
      _next();
      return _parseUnary();
    }
    return _parsePower();
  }

  MNode _parsePower() {
    final MNode base = _parsePostfix();
    if (_isOp('^')) {
      _next();
      final MNode exp = _parseUnary();
      return MBin('^', base, exp);
    }
    return base;
  }

  MNode _parsePostfix() {
    MNode n = _parsePrimary();
    while (true) {
      if (_cur.k == _TK.bang) {
        _next();
        n = MCall('fact', [n]);
      } else if (_cur.k == _TK.degree) {
        _next();
        n = MBin('*', n, const MBin('/', MConst('pi'), MNum(180)));
      } else {
        break;
      }
    }
    return n;
  }

  MNode _parsePrimary() {
    final _Tok t = _cur;
    switch (t.k) {
      case _TK.num:
        _next();
        return MNum(t.v);
      case _TK.lp:
        _next();
        final MNode inner = _parseRelation();
        if (_cur.k == _TK.comma) {
          throw MathParseException('Koma di dalam kurung: untuk kurva parametrik tulis "(x(t), y(t))" sebagai rumus tersendiri', _cur.pos);
        }
        if (_cur.k == _TK.rp) {
          _next();
        } // kurung tutup yang hilang di akhir ditoleransi
        return inner;
      case _TK.bar:
        _next();
        _absDepth++;
        final MNode inner = _parseAdd();
        _absDepth--;
        if (_cur.k != _TK.bar) throw MathParseException('Tanda mutlak "|" penutup hilang', _cur.pos);
        _next();
        return MCall('abs', [inner]);
      case _TK.ident:
        return _parseIdent();
      case _TK.end:
        throw MathParseException('Rumus terpotong — ada operand yang hilang', t.pos);
      default:
        throw MathParseException('Simbol "${t.s}" tidak diharapkan di sini', t.pos);
    }
  }

  MNode _parseIdent() {
    final _Tok t = _next();
    final String name = t.s;
    final String canonical = MathFn.aliases[name] ?? name;

    if (MathFn.names.contains(name) && !knownVariables.contains(name)) {
      // log_2(x) atau log_{b}(x)
      MNode? base;
      if (canonical == 'log' && _cur.k == _TK.underscore) {
        _next();
        base = _parsePrimary();
      }
      // sin^2(x)  ->  (sin x)^2 ; sin^-1(x) -> asin(x)
      MNode? powExp;
      if (_isOp('^')) {
        _next();
        powExp = _parseUnary();
      }
      List<MNode> args;
      if (_cur.k == _TK.lp) {
        _next();
        args = <MNode>[];
        if (_cur.k != _TK.rp) {
          args.add(_parseRelation());
          while (_cur.k == _TK.comma) {
            _next();
            args.add(_parseRelation());
          }
        }
        if (_cur.k == _TK.rp) _next();
      } else {
        // tanpa kurung: sin x, sin 2x, √x  (argumen = faktor-faktor berikutnya tanpa fungsi lain)
        MNode arg = _parsePower();
        while ((_cur.k == _TK.num || (_cur.k == _TK.ident && !MathFn.names.contains(_cur.s))) && !_cur.spaceBefore) {
          arg = MBin('*', arg, _parsePower());
        }
        args = <MNode>[arg];
      }
      if (base != null) args = <MNode>[base, ...args];
      String fn = canonical;
      if (powExp is MNum && powExp.value == -1 && const {'sin', 'cos', 'tan'}.contains(fn)) {
        fn = 'a$fn';
        powExp = null;
      }
      MNode call = MCall(fn, args);
      if (powExp != null) call = MBin('^', call, powExp);
      return call;
    }
    if (constants.contains(name) && !knownVariables.contains(name)) {
      return MConst(name);
    }
    return MVar(name);
  }
}

// ----------------------------------------------------------------------------
// API TINGKAT TINGGI
// ----------------------------------------------------------------------------
class MathExpr {
  final MNode root;
  final String source;
  MathExpr._(this.root, this.source);

  static MathExpr parse(String source, {Set<String>? variables}) {
    final MathParser p = MathParser(source, variables: variables);
    return MathExpr._(p.parse(), source);
  }

  static MathExpr? tryParse(String source, {Set<String>? variables}) {
    try {
      return parse(source, variables: variables);
    } catch (_) {
      return null;
    }
  }

  factory MathExpr.fromNode(MNode n) => MathExpr._(n, n.toText());

  double eval([MathEnv? env]) => root.eval(env ?? MathEnv());

  double evalAt(double x, {double a = 1, double b = 1, double c = 0, double d = 0, Map<String, double>? vars}) => root.eval(MathEnv(x: x, a: a, b: b, c: c, d: d, vars: vars));

  /// Fungsi f(x) cepat untuk sampling grafik (env dipakai ulang).
  double Function(double) asFunctionOf(String variable, [MathEnv? base]) {
    final MathEnv env = base?.copy() ?? MathEnv();
    switch (variable) {
      case 'x':
        return (double v) {
          env.x = v;
          return root.eval(env);
        };
      case 'y':
        return (double v) {
          env.y = v;
          return root.eval(env);
        };
      case 't':
        return (double v) {
          env.t = v;
          return root.eval(env);
        };
      case 'theta':
        return (double v) {
          env.theta = v;
          return root.eval(env);
        };
    }
    return (double v) {
      env.vars[variable] = v;
      return root.eval(env);
    };
  }

  MathExpr derivative([String v = 'x']) => MathExpr.fromNode(MB.simplify(root.diff(v)));
  MathExpr simplified() => MathExpr.fromNode(MB.simplify(root));

  Set<String> get variables {
    final Set<String> s = <String>{};
    root.collectVars(s);
    return s;
  }

  bool dependsOn(String v) => root.dependsOn(v);
  String toText() => root.toText();
  String toLatex() => root.toLatex();
  @override
  String toString() => toText();
}

// ----------------------------------------------------------------------------
// KLASIFIKASI RUMUS UNTUK GRAFIK
// ----------------------------------------------------------------------------
enum GraphKind { explicitY, explicitX, implicit, inequality, polar, parametric, point, verticalLine, constant }

class GraphDefinition {
  final GraphKind kind;
  final String source;
  final MathExpr? f; // y = f(x), x = f(y), r = f(θ), F(x,y)
  final MathExpr? fx; // parametrik
  final MathExpr? fy;
  final String inequalityOp;
  final double tMin;
  final double tMax;
  final String? error;

  const GraphDefinition({required this.kind, required this.source, this.f, this.fx, this.fy, this.inequalityOp = '', this.tMin = 0, this.tMax = 2 * m.pi, this.error});

  bool get isValid => error == null;

  /// Mengenali bentuk rumus secara otomatis:
  ///  "x^2-3", "y = 2x+1", "f(x) = sin x"  -> explicitY
  ///  "x = y^2"                           -> explicitX
  ///  "x^2 + y^2 = 25", "xy = 4"           -> implicit
  ///  "y > x^2", "x^2+y^2 <= 9"            -> inequality
  ///  "r = 2sin(3θ)"                       -> polar
  ///  "(cos t, sin t)", "x=cos t; y=sin t" -> parametric
  ///  "(2, 3)"                             -> point
  static GraphDefinition classify(String raw, {Set<String>? variables}) {
    String s = raw.trim();
    s = s.replaceFirst(RegExp(r'^(graph|grafik|latex)\s*:\s*', caseSensitive: false), '');
    s = s.replaceFirst(RegExp(r'^[fghpq][0-9₁₂₃₄₅₆₇₈₉]*\s*\(\s*([xtθ]|theta)\s*\)\s*=\s*'), 'y=');
    if (s.isEmpty) return GraphDefinition(kind: GraphKind.constant, source: raw, error: 'Rumus kosong');
    final Set<String> vars = variables ?? const <String>{};

    try {
      // Parametrik "x = cos t ; y = sin t"
      final RegExpMatch? paramMatch = RegExp(r'^x\s*=\s*(.+?)[;,]\s*y\s*=\s*(.+)$').firstMatch(s);
      if (paramMatch != null && (paramMatch.group(1)!.contains('t') || paramMatch.group(2)!.contains('t'))) {
        return GraphDefinition(kind: GraphKind.parametric, source: raw, fx: MathExpr.parse(paramMatch.group(1)!, variables: vars), fy: MathExpr.parse(paramMatch.group(2)!, variables: vars));
      }
      // Tuple "(a, b)"
      if (s.startsWith('(') && s.endsWith(')') && _hasTopLevelComma(s)) {
        final List<MNode> items = MathParser(s, variables: vars).parseTuple();
        if (items.length == 2) {
          final MathExpr ex = MathExpr.fromNode(items[0]);
          final MathExpr ey = MathExpr.fromNode(items[1]);
          if (ex.dependsOn('t') || ey.dependsOn('t')) {
            return GraphDefinition(kind: GraphKind.parametric, source: raw, fx: ex, fy: ey);
          }
          return GraphDefinition(kind: GraphKind.point, source: raw, fx: ex, fy: ey);
        }
      }
      // Polar "r = ..."
      final RegExpMatch? polar = RegExp(r'^r\s*=\s*(.+)$').firstMatch(s);
      if (polar != null) {
        final MathExpr e = MathExpr.parse(polar.group(1)!, variables: vars);
        return GraphDefinition(kind: GraphKind.polar, source: raw, f: e, tMin: 0, tMax: 4 * m.pi);
      }

      final MNode node = MathParser(s, variables: vars).parse();
      if (node is MCmp) {
        final MNode l = node.l;
        final MNode r = node.r;
        if (node.op == '=') {
          if (l is MVar && l.name == 'y' && !r.dependsOn('y')) {
            return GraphDefinition(kind: GraphKind.explicitY, source: raw, f: MathExpr.fromNode(r));
          }
          if (r is MVar && r.name == 'y' && !l.dependsOn('y')) {
            return GraphDefinition(kind: GraphKind.explicitY, source: raw, f: MathExpr.fromNode(l));
          }
          if (l is MVar && l.name == 'x' && !r.dependsOn('x')) {
            if (!r.dependsOn('y')) return GraphDefinition(kind: GraphKind.verticalLine, source: raw, f: MathExpr.fromNode(r));
            return GraphDefinition(kind: GraphKind.explicitX, source: raw, f: MathExpr.fromNode(r));
          }
          return GraphDefinition(kind: GraphKind.implicit, source: raw, f: MathExpr.fromNode(MB.sub(l, r)));
        }
        // pertidaksamaan: simpan F = l - r dan operatornya
        return GraphDefinition(kind: GraphKind.inequality, source: raw, f: MathExpr.fromNode(MB.sub(l, r)), inequalityOp: node.op);
      }
      final MathExpr e = MathExpr.fromNode(node);
      if (e.dependsOn('y') && e.dependsOn('x')) {
        // "x^2 + y^2 - 9" tanpa '=' dianggap F(x,y) = 0
        return GraphDefinition(kind: GraphKind.implicit, source: raw, f: e);
      }
      if (e.dependsOn('theta')) return GraphDefinition(kind: GraphKind.polar, source: raw, f: e, tMin: 0, tMax: 4 * m.pi);
      return GraphDefinition(kind: e.dependsOn('x') ? GraphKind.explicitY : GraphKind.constant, source: raw, f: e);
    } on MathParseException catch (ex) {
      return GraphDefinition(kind: GraphKind.constant, source: raw, error: ex.message);
    } catch (ex) {
      return GraphDefinition(kind: GraphKind.constant, source: raw, error: 'Rumus tidak dapat dibaca: $ex');
    }
  }

  static bool _hasTopLevelComma(String s) {
    int depth = 0;
    for (int i = 0; i < s.length; i++) {
      final String ch = s[i];
      if (ch == '(') depth++;
      if (ch == ')') depth--;
      if (ch == ',' && depth == 1) return true;
    }
    return false;
  }

  static const Map<GraphKind, String> _kindLabels = {
    GraphKind.explicitY: 'Fungsi y = f(x)',
    GraphKind.explicitX: 'Fungsi x = f(y)',
    GraphKind.implicit: 'Kurva implisit F(x, y) = 0',
    GraphKind.inequality: 'Daerah pertidaksamaan',
    GraphKind.polar: 'Kurva polar r = f(θ)',
    GraphKind.parametric: 'Kurva parametrik (x(t), y(t))',
    GraphKind.point: 'Titik',
    GraphKind.verticalLine: 'Garis tegak x = k',
    GraphKind.constant: 'Konstanta',
  };

  String get kindLabel => _kindLabels[kind] ?? kind.name;
}

// ----------------------------------------------------------------------------
// TITIK & SEGMEN
// ----------------------------------------------------------------------------
class MPoint {
  final double x;
  final double y;
  const MPoint(this.x, this.y);
  @override
  String toString() => '(${MathFormat.num(x, digits: 4)}, ${MathFormat.num(y, digits: 4)})';
}

class KeyPoint {
  final MPoint p;
  final String type; // 'akar', 'maks', 'min', 'belok', 'potong-y', 'perpotongan'
  const KeyPoint(this.p, this.type);
  String get label {
    switch (type) {
      case 'akar':
        return 'Titik potong sumbu-x';
      case 'maks':
        return 'Maksimum lokal';
      case 'min':
        return 'Minimum lokal';
      case 'belok':
        return 'Titik belok';
      case 'potong-y':
        return 'Titik potong sumbu-y';
      case 'perpotongan':
        return 'Perpotongan kurva';
    }
    return type;
  }
}

// ----------------------------------------------------------------------------
// ANALISIS NUMERIK
// ----------------------------------------------------------------------------
class MathNumeric {
  /// Akar-akar f(x) = 0 di [a, b] (perubahan tanda + sentuhan tanpa ganti tanda).
  static List<double> roots(double Function(double) f, double a, double b, {int samples = 600, double tol = 1e-10}) {
    final List<double> out = <double>[];
    final double dx = (b - a) / samples;
    double x0 = a;
    double f0 = f(x0);
    double fPrev = double.nan;
    for (int i = 1; i <= samples; i++) {
      final double x1 = a + i * dx;
      final double f1 = f(x1);
      if (f0.isFinite && f1.isFinite) {
        if (f0 == 0) {
          _addUnique(out, x0, dx * 0.5);
        } else if ((f0 < 0) != (f1 < 0)) {
          final double r = brent(f, x0, x1, tol: tol);
          // tolak "akar" palsu di asimtot (contoh: tan x, 1/x)
          final double fr = f(r);
          if (fr.isFinite && fr.abs() < 1e-6 * m.max(1.0, m.max(f0.abs(), f1.abs())) + 1e-7) {
            _addUnique(out, r, dx * 0.5);
          }
        } else if (fPrev.isFinite && f0.abs() < fPrev.abs() && f0.abs() < f1.abs() && f0.abs() < 1e-3 * (1 + dx)) {
          // minimum lokal |f| hampir nol -> akar ganda (menyinggung)
          final double xm = goldenMin((x) => f(x).abs(), x0 - dx, x1);
          if (f(xm).abs() < 1e-7) _addUnique(out, xm, dx);
        }
      }
      fPrev = f0;
      x0 = x1;
      f0 = f1;
    }
    if (f0.isFinite && f0 == 0) _addUnique(out, x0, dx * 0.5);
    return out.map(_snap).toList();
  }

  static void _addUnique(List<double> list, double v, double eps) {
    for (final double e in list) {
      if ((e - v).abs() < eps) return;
    }
    list.add(v);
  }

  /// Bulatkan ke nilai "cantik" bila sangat dekat (1.9999999 -> 2).
  static double _snap(double v) {
    final double r = (v * 1e6).roundToDouble() / 1e6;
    if ((r - v).abs() < 1e-8) return r == 0 ? 0.0 : r;
    return v;
  }

  /// Metode Brent untuk mencari akar di antara [a, b] dengan f(a)·f(b) < 0.
  static double brent(double Function(double) f, double a, double b, {double tol = 1e-12, int maxIter = 100}) {
    double fa = f(a), fb = f(b);
    if (fa.abs() < fb.abs()) {
      final double t = a;
      a = b;
      b = t;
      final double tf = fa;
      fa = fb;
      fb = tf;
    }
    double c = a, fc = fa, s = b, d = 0;
    bool mflag = true;
    for (int i = 0; i < maxIter; i++) {
      if (fb == 0 || (b - a).abs() < tol) return b;
      if (fa != fc && fb != fc) {
        s = a * fb * fc / ((fa - fb) * (fa - fc)) + b * fa * fc / ((fb - fa) * (fb - fc)) + c * fa * fb / ((fc - fa) * (fc - fb));
      } else {
        s = b - fb * (b - a) / (fb - fa);
      }
      final double q = (3 * a + b) / 4;
      final bool cond1 = !((s > q && s < b) || (s < q && s > b));
      final bool cond2 = mflag && (s - b).abs() >= (b - c).abs() / 2;
      final bool cond3 = !mflag && (s - b).abs() >= (c - d).abs() / 2;
      final bool cond4 = mflag && (b - c).abs() < tol;
      final bool cond5 = !mflag && (c - d).abs() < tol;
      if (cond1 || cond2 || cond3 || cond4 || cond5) {
        s = (a + b) / 2;
        mflag = true;
      } else {
        mflag = false;
      }
      final double fs = f(s);
      d = c;
      c = b;
      fc = fb;
      if ((fa < 0) != (fs < 0)) {
        b = s;
        fb = fs;
      } else {
        a = s;
        fa = fs;
      }
      if (fa.abs() < fb.abs()) {
        final double t = a;
        a = b;
        b = t;
        final double tf = fa;
        fa = fb;
        fb = tf;
      }
    }
    return b;
  }

  static double goldenMin(double Function(double) f, double a, double b, {int iter = 80}) {
    const double gr = 0.6180339887498949;
    double c = b - gr * (b - a);
    double d = a + gr * (b - a);
    for (int i = 0; i < iter; i++) {
      if (f(c) < f(d)) {
        b = d;
      } else {
        a = c;
      }
      c = b - gr * (b - a);
      d = a + gr * (b - a);
    }
    return (a + b) / 2;
  }

  static double derivative(double Function(double) f, double x, {int order = 1}) {
    final double h = (order == 1 ? 1e-5 : 1e-3) * m.max(1.0, x.abs());
    if (order == 1) return (-f(x + 2 * h) + 8 * f(x + h) - 8 * f(x - h) + f(x - 2 * h)) / (12 * h);
    return (f(x + h) - 2 * f(x) + f(x - h)) / (h * h);
  }

  /// Integral tentu dengan Simpson adaptif. Hasil NaN bila tidak konvergen/tak hingga.
  static double integrate(double Function(double) f, double a, double b, {double eps = 1e-9, int maxDepth = 40}) {
    if (a == b) return 0;
    if (a > b) return -integrate(f, b, a, eps: eps, maxDepth: maxDepth);
    // pecah menjadi 16 bagian untuk menghindari kehilangan detail (fungsi periodik)
    const int pieces = 16;
    final double w = (b - a) / pieces;
    double total = 0;
    for (int k = 0; k < pieces; k++) {
      final double lo = a + k * w;
      final double hi = lo + w;
      final double fa = f(lo), fm = f((lo + hi) / 2), fb = f(hi);
      final double whole = (hi - lo) / 6 * (fa + 4 * fm + fb);
      total += _asr(f, lo, hi, fa, fm, fb, whole, eps / pieces, maxDepth);
    }
    return total;
  }

  static double _asr(double Function(double) f, double a, double b, double fa, double fm, double fb, double whole, double eps, int depth) {
    final double mid = (a + b) / 2;
    final double lm = (a + mid) / 2, rm = (mid + b) / 2;
    final double flm = f(lm), frm = f(rm);
    final double left = (mid - a) / 6 * (fa + 4 * flm + fm);
    final double right = (b - mid) / 6 * (fm + 4 * frm + fb);
    final double delta = left + right - whole;
    if (depth <= 0 || delta.abs() <= 15 * eps || !delta.isFinite) {
      return left + right + delta / 15;
    }
    return _asr(f, a, mid, fa, flm, fm, left, eps / 2, depth - 1) + _asr(f, mid, b, fm, frm, fb, right, eps / 2, depth - 1);
  }

  /// Titik-titik penting kurva y = f(x) pada [a, b].
  static List<KeyPoint> keyPoints(MathExpr expr, double a, double b, {MathEnv? env}) {
    final double Function(double) f = expr.asFunctionOf('x', env);
    final List<KeyPoint> out = <KeyPoint>[];
    for (final double r in roots(f, a, b)) {
      out.add(KeyPoint(MPoint(r, 0), 'akar'));
    }
    final double y0 = f(0);
    if (a <= 0 && b >= 0 && y0.isFinite) out.add(KeyPoint(MPoint(0, _snap(y0)), 'potong-y'));

    MathExpr? d1;
    MathExpr? d2;
    try {
      d1 = expr.derivative('x');
      d2 = d1.derivative('x');
    } catch (_) {}
    final double Function(double) df = d1 != null ? d1.asFunctionOf('x', env) : (double x) => derivative(f, x);
    final double Function(double) ddf = d2 != null ? d2.asFunctionOf('x', env) : (double x) => derivative(f, x, order: 2);
    for (final double r in roots(df, a, b, samples: 500)) {
      final double y = f(r);
      if (!y.isFinite) continue;
      final double curv = ddf(r);
      if (curv < -1e-9) {
        out.add(KeyPoint(MPoint(r, _snap(y)), 'maks'));
      } else if (curv > 1e-9) {
        out.add(KeyPoint(MPoint(r, _snap(y)), 'min'));
      }
    }
    for (final double r in roots(ddf, a, b, samples: 400)) {
      final double y = f(r);
      if (!y.isFinite) continue;
      // pastikan kelengkungan benar-benar berganti tanda
      final double h = (b - a) * 1e-3;
      if ((ddf(r - h) < 0) != (ddf(r + h) < 0)) out.add(KeyPoint(MPoint(r, _snap(y)), 'belok'));
    }
    return out;
  }

  static List<MPoint> intersections(double Function(double) f, double Function(double) g, double a, double b) {
    final List<double> xs = roots((x) => f(x) - g(x), a, b);
    return xs.map((x) => MPoint(x, _snap(f(x)))).where((p) => p.y.isFinite).toList();
  }
}

// ----------------------------------------------------------------------------
// SAMPLING GRAFIK
// ----------------------------------------------------------------------------
class GraphSampler {
  /// Mengambil sampel y = f(x) dan memutus segmen di diskontinuitas/asimtot.
  /// Hasil: daftar polyline dalam koordinat dunia (satuan matematika).
  static List<List<MPoint>> sampleExplicit(double Function(double) f, double xMin, double xMax, double yMin, double yMax, {int samples = 800}) {
    final List<List<MPoint>> segs = <List<MPoint>>[];
    List<MPoint> cur = <MPoint>[];
    final double yRange = (yMax - yMin).abs();
    final double clipLo = yMin - yRange * 2;
    final double clipHi = yMax + yRange * 2;
    final double dx = (xMax - xMin) / samples;
    double? px, py;
    for (int i = 0; i <= samples; i++) {
      final double x = xMin + i * dx;
      final double y = f(x);
      if (!y.isFinite) {
        if (cur.length > 1) segs.add(cur);
        cur = <MPoint>[];
        px = null;
        py = null;
        continue;
      }
      if (px != null && py != null) {
        final double jump = (y - py).abs();
        if (jump > yRange * 0.9) {
          // cek titik tengah: asimtot bila nilai tengah melonjak jauh atau berlawanan tanda
          final double ym = f((x + px) / 2);
          final bool asym = !ym.isFinite || (ym - (y + py) / 2).abs() > jump * 0.45 || ((y > 0) != (py > 0) && jump > yRange * 2);
          if (asym) {
            if (cur.length > 1) segs.add(cur);
            cur = <MPoint>[];
          } else {
            // sisipkan titik detail pada bagian curam
            for (int k = 1; k < 8; k++) {
              final double xs = px + (x - px) * k / 8;
              final double ys = f(xs);
              if (ys.isFinite) cur.add(MPoint(xs, ys.clamp(clipLo, clipHi).toDouble()));
            }
          }
        }
      }
      cur.add(MPoint(x, y.clamp(clipLo, clipHi).toDouble()));
      px = x;
      py = y;
    }
    if (cur.length > 1) segs.add(cur);
    return segs;
  }

  static List<List<MPoint>> sampleParametric(double Function(double) fx, double Function(double) fy, double tMin, double tMax, {int samples = 900}) {
    final List<List<MPoint>> segs = <List<MPoint>>[];
    List<MPoint> cur = <MPoint>[];
    for (int i = 0; i <= samples; i++) {
      final double t = tMin + (tMax - tMin) * i / samples;
      final double x = fx(t), y = fy(t);
      if (!x.isFinite || !y.isFinite) {
        if (cur.length > 1) segs.add(cur);
        cur = <MPoint>[];
        continue;
      }
      cur.add(MPoint(x, y));
    }
    if (cur.length > 1) segs.add(cur);
    return segs;
  }

  static List<List<MPoint>> samplePolar(double Function(double) r, double thMin, double thMax, {int samples = 1200}) {
    return sampleParametric((t) {
      final double rr = r(t);
      return rr * m.cos(t);
    }, (t) {
      final double rr = r(t);
      return rr * m.sin(t);
    }, thMin, thMax, samples: samples);
  }

  /// Marching squares untuk F(x, y) = 0. Mengembalikan segmen-segmen garis (pasangan titik).
  static List<MPoint> sampleImplicit(double Function(double x, double y) F, double xMin, double xMax, double yMin, double yMax, {int res = 160}) {
    final List<MPoint> lines = <MPoint>[];
    final int nx = res, ny = res;
    final double dx = (xMax - xMin) / nx, dy = (yMax - yMin) / ny;
    final List<double> grid = List<double>.filled((nx + 1) * (ny + 1), 0);
    for (int j = 0; j <= ny; j++) {
      for (int i = 0; i <= nx; i++) {
        grid[j * (nx + 1) + i] = F(xMin + i * dx, yMin + j * dy);
      }
    }
    MPoint lerp(double x0, double y0, double v0, double x1, double y1, double v1) {
      final double t = (v0 == v1) ? 0.5 : (v0 / (v0 - v1)).clamp(0.0, 1.0).toDouble();
      return MPoint(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t);
    }

    for (int j = 0; j < ny; j++) {
      for (int i = 0; i < nx; i++) {
        final double v0 = grid[j * (nx + 1) + i];
        final double v1 = grid[j * (nx + 1) + i + 1];
        final double v2 = grid[(j + 1) * (nx + 1) + i + 1];
        final double v3 = grid[(j + 1) * (nx + 1) + i];
        if (!v0.isFinite || !v1.isFinite || !v2.isFinite || !v3.isFinite) continue;
        int idx = 0;
        if (v0 > 0) idx |= 1;
        if (v1 > 0) idx |= 2;
        if (v2 > 0) idx |= 4;
        if (v3 > 0) idx |= 8;
        if (idx == 0 || idx == 15) continue;
        // tolak "garis" palsu di diskontinuitas (mis. tan): selisih terlalu besar
        final double maxAbs = m.max(m.max(v0.abs(), v1.abs()), m.max(v2.abs(), v3.abs()));
        final double minAbs = m.min(m.min(v0.abs(), v1.abs()), m.min(v2.abs(), v3.abs()));
        if (maxAbs > 1e6 && minAbs > 1e3) continue;
        final double x0 = xMin + i * dx, y0 = yMin + j * dy, x1 = x0 + dx, y1 = y0 + dy;
        final MPoint b = lerp(x0, y0, v0, x1, y0, v1); // bawah
        final MPoint r = lerp(x1, y0, v1, x1, y1, v2); // kanan
        final MPoint t = lerp(x0, y1, v3, x1, y1, v2); // atas
        final MPoint l = lerp(x0, y0, v0, x0, y1, v3); // kiri
        switch (idx) {
          case 1:
          case 14:
            lines..add(l)..add(b);
            break;
          case 2:
          case 13:
            lines..add(b)..add(r);
            break;
          case 3:
          case 12:
            lines..add(l)..add(r);
            break;
          case 4:
          case 11:
            lines..add(t)..add(r);
            break;
          case 5:
            lines..add(l)..add(t)..add(b)..add(r);
            break;
          case 6:
          case 9:
            lines..add(b)..add(t);
            break;
          case 7:
          case 8:
            lines..add(l)..add(t);
            break;
          case 10:
            lines..add(l)..add(b)..add(t)..add(r);
            break;
        }
      }
    }
    return lines;
  }

  /// Jarak garis bantu (grid) yang "cantik": 1, 2, 5 × 10^n.
  static double niceStep(double range, {int targetTicks = 10}) {
    if (range <= 0 || !range.isFinite) return 1;
    final double raw = range / targetTicks;
    final double mag = m.pow(10, (m.log(raw) / m.ln10).floorToDouble()).toDouble();
    final double n = raw / mag;
    double step;
    if (n < 1.5) {
      step = 1;
    } else if (n < 3.5) {
      step = 2;
    } else if (n < 7.5) {
      step = 5;
    } else {
      step = 10;
    }
    return step * mag;
  }
}

// ----------------------------------------------------------------------------
// POLINOM & PENYELESAIAN PERSAMAAN
// ----------------------------------------------------------------------------
class Polynomial {
  /// coeffs[i] = koefisien x^i
  final List<double> coeffs;
  Polynomial(List<double> c) : coeffs = _trim(c);

  static List<double> _trim(List<double> c) {
    final List<double> out = List<double>.from(c);
    while (out.length > 1 && out.last.abs() < 1e-14) {
      out.removeLast();
    }
    return out;
  }

  int get degree => coeffs.length - 1;
  double coef(int i) => i < coeffs.length ? coeffs[i] : 0.0;

  Polynomial operator +(Polynomial o) {
    final int n = m.max(coeffs.length, o.coeffs.length);
    return Polynomial(List<double>.generate(n, (i) => coef(i) + o.coef(i)));
  }

  Polynomial operator -(Polynomial o) {
    final int n = m.max(coeffs.length, o.coeffs.length);
    return Polynomial(List<double>.generate(n, (i) => coef(i) - o.coef(i)));
  }

  Polynomial operator *(Polynomial o) {
    final List<double> r = List<double>.filled(coeffs.length + o.coeffs.length - 1, 0);
    for (int i = 0; i < coeffs.length; i++) {
      for (int j = 0; j < o.coeffs.length; j++) {
        r[i + j] += coeffs[i] * o.coeffs[j];
      }
    }
    return Polynomial(r);
  }

  Polynomial scale(double k) => Polynomial(coeffs.map((c) => c * k).toList());

  double eval(double x) {
    double r = 0;
    for (int i = coeffs.length - 1; i >= 0; i--) {
      r = r * x + coeffs[i];
    }
    return r;
  }

  /// Ekstrak polinom dari AST terhadap variabel [v]; null bila bukan polinom.
  static Polynomial? fromNode(MNode n, String v, MathEnv env, {int maxDegree = 12}) {
    if (!n.dependsOn(v)) {
      final double c = n.eval(env);
      return c.isFinite ? Polynomial([c]) : null;
    }
    if (n is MVar) return Polynomial([0, 1]);
    if (n is MNeg) {
      final Polynomial? a = fromNode(n.a, v, env, maxDegree: maxDegree);
      return a?.scale(-1);
    }
    if (n is MBin) {
      switch (n.op) {
        case '+':
        case '-':
          final Polynomial? a = fromNode(n.l, v, env, maxDegree: maxDegree);
          final Polynomial? b = fromNode(n.r, v, env, maxDegree: maxDegree);
          if (a == null || b == null) return null;
          return n.op == '+' ? a + b : a - b;
        case '*':
          final Polynomial? a = fromNode(n.l, v, env, maxDegree: maxDegree);
          final Polynomial? b = fromNode(n.r, v, env, maxDegree: maxDegree);
          if (a == null || b == null) return null;
          final Polynomial p = a * b;
          return p.degree > maxDegree ? null : p;
        case '/':
          if (n.r.dependsOn(v)) return null;
          final double den = n.r.eval(env);
          if (den == 0 || !den.isFinite) return null;
          return fromNode(n.l, v, env, maxDegree: maxDegree)?.scale(1 / den);
        case '^':
          if (n.r.dependsOn(v)) return null;
          final double e = n.r.eval(env);
          if (e < 0 || e != e.roundToDouble() || e > maxDegree) return null;
          final Polynomial? base = fromNode(n.l, v, env, maxDegree: maxDegree);
          if (base == null) return null;
          Polynomial r = Polynomial([1]);
          for (int i = 0; i < e.toInt(); i++) {
            r = r * base;
            if (r.degree > maxDegree) return null;
          }
          return r;
      }
    }
    return null;
  }

  String toText([String v = 'x']) {
    final StringBuffer sb = StringBuffer();
    for (int i = degree; i >= 0; i--) {
      final double c = coeffs[i];
      if (c.abs() < 1e-14) continue;
      final bool neg = c < 0;
      final double ac = c.abs();
      if (sb.isNotEmpty) {
        sb.write(neg ? ' - ' : ' + ');
      } else if (neg) {
        sb.write('-');
      }
      final String cs = (ac == 1 && i > 0) ? '' : MathFormat.smart(ac);
      sb.write(cs);
      if (i >= 1) sb.write(v);
      if (i >= 2) sb.write('^$i');
    }
    return sb.isEmpty ? '0' : sb.toString();
  }
}

class SolveResult {
  final String variable;
  final List<double> realRoots;
  final List<String> exactForms; // bentuk eksak (mis. "(3 ± √5)/2")
  final List<String> complexRoots; // akar kompleks dalam teks
  final List<String> steps; // langkah penyelesaian (Bahasa Indonesia)
  final String kind; // 'linear', 'kuadrat', 'kubik', 'polinom', 'numerik', 'identitas', 'kontradiksi'
  final String? error;
  const SolveResult({required this.variable, this.realRoots = const [], this.exactForms = const [], this.complexRoots = const [], this.steps = const [], this.kind = 'numerik', this.error});
}

class MathSolver {
  /// Menyelesaikan persamaan satu variabel. Contoh: "2x + 3 = 11", "x^2 - 5x + 6 = 0", "sin x = 0.5", "2^x = 8".
  static SolveResult solve(String equation, {String variable = 'x', double searchMin = -100, double searchMax = 100, MathEnv? env, Set<String>? variables}) {
    final MathEnv e = env ?? MathEnv();
    MNode node;
    try {
      node = MathParser(equation, variables: variables).parse();
    } on MathParseException catch (ex) {
      return SolveResult(variable: variable, error: ex.message);
    }
    MNode lhs, rhs;
    if (node is MCmp && node.op == '=') {
      lhs = node.l;
      rhs = node.r;
    } else if (node is MCmp) {
      return SolveResult(variable: variable, error: 'Pertidaksamaan: gunakan menu Grafik untuk melihat daerah penyelesaiannya');
    } else {
      lhs = node;
      rhs = const MNum(0);
    }
    final MNode F = MB.simplify(MB.sub(lhs, rhs));
    final List<String> steps = <String>['Bentuk umum: ${MathExpr.fromNode(F).toText()} = 0'];
    if (!F.dependsOn(variable)) {
      final double v = F.eval(e);
      if (v.abs() < 1e-12) return SolveResult(variable: variable, kind: 'identitas', steps: [...steps, 'Persamaan berlaku untuk semua $variable (identitas).']);
      return SolveResult(variable: variable, kind: 'kontradiksi', steps: [...steps, 'Tidak ada penyelesaian ($v ≠ 0).']);
    }

    final Polynomial? poly = Polynomial.fromNode(F, variable, e);
    if (poly != null && poly.degree >= 1) {
      if (poly.degree == 1) return _solveLinear(poly, variable, steps);
      if (poly.degree == 2) return _solveQuadratic(poly, variable, steps);
      return _solvePolynomial(poly, variable, steps, searchMin, searchMax);
    }

    // numerik umum
    final MathExpr fe = MathExpr.fromNode(F);
    final double Function(double) f = fe.asFunctionOf(variable, e);
    final List<double> roots = <double>[];
    // pindai beberapa skala agar akar besar & kecil sama-sama tertangkap
    for (final double range in <double>[2 * m.pi, 20, searchMax]) {
      for (final double r in MathNumeric.roots(f, -range.abs(), range.abs(), samples: 1600)) {
        if (!roots.any((x) => (x - r).abs() < 1e-6 * m.max(1.0, r.abs()))) roots.add(r);
      }
    }
    roots.sort();
    steps.add('Diselesaikan secara numerik (metode Brent) pada selang [${MathFormat.num(searchMin)}, ${MathFormat.num(searchMax)}].');
    if (roots.isEmpty) steps.add('Tidak ditemukan akar real pada selang tersebut.');
    final bool periodic = F.toText().contains(RegExp(r'sin|cos|tan'));
    if (periodic && roots.length > 6) steps.add('Fungsi periodik: akar berulang tak hingga banyaknya. Ditampilkan sebagian.');
    return SolveResult(variable: variable, realRoots: roots.take(24).toList(), exactForms: roots.take(24).map(MathFormat.smart).toList(), steps: steps, kind: 'numerik');
  }

  static SolveResult _solveLinear(Polynomial p, String v, List<String> steps) {
    final double a = p.coef(1), b = p.coef(0);
    final double x = -b / a;
    steps.add('Persamaan linear: ${MathFormat.smart(a)}$v ${b < 0 ? '-' : '+'} ${MathFormat.smart(b.abs())} = 0');
    steps.add('$v = ${MathFormat.smart(-b)} / ${MathFormat.smart(a)}');
    steps.add('$v = ${MathFormat.smart(x)}');
    return SolveResult(variable: v, realRoots: [x], exactForms: [MathFormat.smart(x)], steps: steps, kind: 'linear');
  }

  static SolveResult _solveQuadratic(Polynomial p, String v, List<String> steps) {
    final double a = p.coef(2), b = p.coef(1), c = p.coef(0);
    final double D = b * b - 4 * a * c;
    steps.add('Persamaan kuadrat ${p.toText(v)} = 0');
    steps.add('a = ${MathFormat.smart(a)},  b = ${MathFormat.smart(b)},  c = ${MathFormat.smart(c)}');
    steps.add('Diskriminan D = b² − 4ac = (${MathFormat.smart(b)})² − 4·(${MathFormat.smart(a)})·(${MathFormat.smart(c)}) = ${MathFormat.smart(D)}');
    steps.add('Rumus ABC: $v₁,₂ = (−b ± √D) / 2a');
    final String exactPm = _exactQuadraticForm(a, b, D);
    if (D > 1e-12) {
      final double sq = m.sqrt(D);
      final double x1 = (-b + sq) / (2 * a), x2 = (-b - sq) / (2 * a);
      final List<double> roots = [x1, x2]..sort();
      steps.add('D > 0 → dua akar real berbeda');
      if (exactPm.isNotEmpty) steps.add('$v = $exactPm');
      steps.add('$v₁ = ${MathFormat.smart(roots[0])},  $v₂ = ${MathFormat.smart(roots[1])}');
      final double xv = -b / (2 * a), yv = -D / (4 * a);
      steps.add('Titik puncak parabola: (${MathFormat.smart(xv)}, ${MathFormat.smart(yv)})');
      return SolveResult(variable: v, realRoots: roots, exactForms: roots.map(MathFormat.smart).toList(), steps: steps, kind: 'kuadrat');
    }
    if (D.abs() <= 1e-12) {
      final double x = -b / (2 * a);
      steps.add('D = 0 → akar kembar');
      steps.add('$v = −b / 2a = ${MathFormat.smart(x)}');
      return SolveResult(variable: v, realRoots: [x], exactForms: [MathFormat.smart(x)], steps: steps, kind: 'kuadrat');
    }
    final double re = -b / (2 * a), im = m.sqrt(-D) / (2 * a).abs();
    steps.add('D < 0 → tidak ada akar real; akar kompleks:');
    final String c1 = '${MathFormat.smart(re)} + ${MathFormat.smart(im)}i';
    final String c2 = '${MathFormat.smart(re)} − ${MathFormat.smart(im)}i';
    steps.add('$v = $c1  atau  $v = $c2');
    return SolveResult(variable: v, complexRoots: [c1, c2], steps: steps, kind: 'kuadrat');
  }

  /// Bentuk eksak (−b ± k√r)/(2a) bila koefisien bulat.
  static String _exactQuadraticForm(double a, double b, double D) {
    if (a != a.roundToDouble() || b != b.roundToDouble() || D != D.roundToDouble() || D <= 0) return '';
    int dInt = D.round();
    int k = 1;
    for (int f = 2; f * f <= dInt; f++) {
      while (dInt % (f * f) == 0) {
        dInt ~/= f * f;
        k *= f;
      }
    }
    if (dInt == 1) return ''; // akar rasional, sudah ditampilkan sebagai angka
    int num1 = -b.round();
    int den = (2 * a).round();
    int g = MathFn.gcdInt(MathFn.gcdInt(num1, k), den);
    if (g == 0) g = 1;
    num1 ~/= g;
    final int kk = k ~/ g;
    den ~/= g;
    if (den < 0) {
      den = -den;
      num1 = -num1;
    }
    final String rad = kk == 1 ? '√$dInt' : '$kk√$dInt';
    final String top = num1 == 0 ? '±$rad' : '$num1 ± $rad';
    return den == 1 ? top : '($top) / $den';
  }

  static SolveResult _solvePolynomial(Polynomial p, String v, List<String> steps, double lo, double hi) {
    steps.add('Polinom derajat ${p.degree}: ${p.toText(v)} = 0');
    // batas Cauchy agar semua akar real pasti tercakup
    final double lead = p.coeffs.last;
    double bound = 1;
    for (int i = 0; i < p.degree; i++) {
      bound = m.max(bound, 1 + (p.coeffs[i] / lead).abs());
    }
    steps.add('Semua akar real terletak di selang [−${MathFormat.num(bound, digits: 3)}, ${MathFormat.num(bound, digits: 3)}] (batas Cauchy).');
    final List<double> roots = MathNumeric.roots(p.eval, -bound - 0.5, bound + 0.5, samples: 4000);
    roots.sort();
    // uji akar rasional p/q (teorema akar rasional) untuk tampilan eksak
    final List<String> forms = roots.map(MathFormat.smart).toList();
    if (roots.isEmpty) {
      steps.add('Tidak ada akar real.');
    } else {
      steps.add('Akar real: ${forms.join(';  ')}');
      if (p.coeffs.every((c) => c == c.roundToDouble())) {
        final List<double> rational = roots.where((r) => MathFormat.asFraction(r, maxDen: 64) != null).toList();
        if (rational.isNotEmpty) {
          final String factors = rational.map((r) => '($v ${r < 0 ? '+' : '−'} ${MathFormat.smart(r.abs())})').join('');
          steps.add('Faktor linear yang ditemukan: $factors');
        }
      }
    }
    return SolveResult(variable: v, realRoots: roots, exactForms: forms, steps: steps, kind: p.degree == 3 ? 'kubik' : 'polinom');
  }

  /// Sistem persamaan linear dari teks, mis. ["2x + y = 5", "x - y = 1"].
  static Map<String, double>? solveLinearSystem(List<String> equations, {List<String>? unknowns}) {
    final List<MNode> fs = <MNode>[];
    final Set<String> vars = <String>{};
    for (final String eq in equations) {
      if (eq.trim().isEmpty) continue;
      final MNode n = MathParser(eq).parse();
      final MNode F = (n is MCmp) ? MB.sub(n.l, n.r) : n;
      fs.add(F);
      F.collectVars(vars);
    }
    final List<String> unk = unknowns ?? (vars.toList()..sort());
    if (unk.isEmpty || fs.isEmpty) return null;
    final int n = unk.length;
    final List<List<double>> A = <List<double>>[];
    final List<double> bvec = <double>[];
    for (final MNode F in fs) {
      final MathEnv zero = MathEnv(a: 0, b: 0, c: 0, d: 0);
      for (final String u in unk) {
        _setVar(zero, u, 0);
      }
      final double c0 = F.eval(zero);
      final List<double> row = <double>[];
      for (final String u in unk) {
        final MathEnv e1 = zero.copy();
        _setVar(e1, u, 1);
        row.add(F.eval(e1) - c0);
      }
      A.add(row);
      bvec.add(-c0);
    }
    final List<double>? sol = Matrix.solve(A, bvec);
    if (sol == null || sol.length != n) return null;
    return <String, double>{for (int i = 0; i < n; i++) unk[i]: sol[i]};
  }
}

// ----------------------------------------------------------------------------
// MATRIKS
// ----------------------------------------------------------------------------
class Matrix {
  static List<List<double>> identity(int n) => List<List<double>>.generate(n, (i) => List<double>.generate(n, (j) => i == j ? 1.0 : 0.0));

  static List<List<double>> multiply(List<List<double>> a, List<List<double>> b) {
    final int n = a.length, k = b.length, p = b[0].length;
    if (a[0].length != k) throw ArgumentError('Ukuran matriks tidak cocok untuk perkalian');
    return List<List<double>>.generate(n, (i) => List<double>.generate(p, (j) {
          double s = 0;
          for (int t = 0; t < k; t++) {
            s += a[i][t] * b[t][j];
          }
          return s;
        }));
  }

  static List<List<double>> transpose(List<List<double>> a) => List<List<double>>.generate(a[0].length, (j) => List<double>.generate(a.length, (i) => a[i][j]));

  static double determinant(List<List<double>> a) {
    final int n = a.length;
    final List<List<double>> mtx = a.map((r) => List<double>.from(r)).toList();
    double det = 1;
    for (int c = 0; c < n; c++) {
      int piv = c;
      for (int r = c + 1; r < n; r++) {
        if (mtx[r][c].abs() > mtx[piv][c].abs()) piv = r;
      }
      if (mtx[piv][c].abs() < 1e-14) return 0;
      if (piv != c) {
        final List<double> t = mtx[piv];
        mtx[piv] = mtx[c];
        mtx[c] = t;
        det = -det;
      }
      det *= mtx[c][c];
      for (int r = c + 1; r < n; r++) {
        final double f = mtx[r][c] / mtx[c][c];
        for (int k = c; k < n; k++) {
          mtx[r][k] -= f * mtx[c][k];
        }
      }
    }
    return det;
  }

  static List<List<double>>? inverse(List<List<double>> a) {
    final int n = a.length;
    final List<List<double>> aug = List<List<double>>.generate(n, (i) => <double>[...a[i], ...List<double>.generate(n, (j) => i == j ? 1.0 : 0.0)]);
    for (int c = 0; c < n; c++) {
      int piv = c;
      for (int r = c + 1; r < n; r++) {
        if (aug[r][c].abs() > aug[piv][c].abs()) piv = r;
      }
      if (aug[piv][c].abs() < 1e-14) return null;
      final List<double> t = aug[piv];
      aug[piv] = aug[c];
      aug[c] = t;
      final double pv = aug[c][c];
      for (int k = 0; k < 2 * n; k++) {
        aug[c][k] /= pv;
      }
      for (int r = 0; r < n; r++) {
        if (r == c) continue;
        final double f = aug[r][c];
        if (f == 0) continue;
        for (int k = 0; k < 2 * n; k++) {
          aug[r][k] -= f * aug[c][k];
        }
      }
    }
    return aug.map((r) => r.sublist(n)).toList();
  }

  static List<double>? solve(List<List<double>> a, List<double> b) {
    final int n = a.length;
    if (n == 0 || a[0].length != n) {
      return _leastSquares(a, b);
    }
    final List<List<double>> aug = List<List<double>>.generate(n, (i) => <double>[...a[i], b[i]]);
    for (int c = 0; c < n; c++) {
      int piv = c;
      for (int r = c + 1; r < n; r++) {
        if (aug[r][c].abs() > aug[piv][c].abs()) piv = r;
      }
      if (aug[piv][c].abs() < 1e-14) return null;
      final List<double> t = aug[piv];
      aug[piv] = aug[c];
      aug[c] = t;
      for (int r = c + 1; r < n; r++) {
        final double f = aug[r][c] / aug[c][c];
        for (int k = c; k <= n; k++) {
          aug[r][k] -= f * aug[c][k];
        }
      }
    }
    final List<double> x = List<double>.filled(n, 0);
    for (int i = n - 1; i >= 0; i--) {
      double s = aug[i][n];
      for (int j = i + 1; j < n; j++) {
        s -= aug[i][j] * x[j];
      }
      x[i] = s / aug[i][i];
    }
    return x;
  }

  static List<double>? _leastSquares(List<List<double>> a, List<double> b) {
    if (a.isEmpty) return null;
    final List<List<double>> at = transpose(a);
    final List<List<double>> ata = multiply(at, a);
    final List<double> atb = List<double>.generate(at.length, (i) {
      double s = 0;
      for (int j = 0; j < b.length; j++) {
        s += at[i][j] * b[j];
      }
      return s;
    });
    return solve(ata, atb);
  }

  static int rank(List<List<double>> a) {
    final List<List<double>> mtx = a.map((r) => List<double>.from(r)).toList();
    final int rows = mtx.length, cols = rows == 0 ? 0 : mtx[0].length;
    int rank = 0;
    for (int c = 0; c < cols && rank < rows; c++) {
      int piv = rank;
      for (int r = rank + 1; r < rows; r++) {
        if (mtx[r][c].abs() > mtx[piv][c].abs()) piv = r;
      }
      if (mtx[piv][c].abs() < 1e-12) continue;
      final List<double> t = mtx[piv];
      mtx[piv] = mtx[rank];
      mtx[rank] = t;
      for (int r = rank + 1; r < rows; r++) {
        final double f = mtx[r][c] / mtx[rank][c];
        for (int k = c; k < cols; k++) {
          mtx[r][k] -= f * mtx[rank][k];
        }
      }
      rank++;
    }
    return rank;
  }

  static String format(List<List<double>> a) => a.map((r) => '[ ${r.map((v) => MathFormat.smart(v).padLeft(7)).join('  ')} ]').join('\n');
}

// ----------------------------------------------------------------------------
// PECAHAN RASIONAL (untuk penyetaraan reaksi & tampilan eksak)
// ----------------------------------------------------------------------------
class Fraction implements Comparable<Fraction> {
  final BigInt numer;
  final BigInt denom;

  Fraction._(this.numer, this.denom);
  factory Fraction(BigInt n, [BigInt? d]) {
    BigInt dd = d ?? BigInt.one;
    if (dd == BigInt.zero) throw ArgumentError('Penyebut nol');
    BigInt nn = n;
    if (dd.isNegative) {
      dd = -dd;
      nn = -nn;
    }
    final BigInt g = nn.gcd(dd);
    if (g > BigInt.one) {
      nn = nn ~/ g;
      dd = dd ~/ g;
    }
    return Fraction._(nn, dd);
  }
  factory Fraction.fromInt(int n) => Fraction(BigInt.from(n));
  static final Fraction zero = Fraction.fromInt(0);
  static final Fraction one = Fraction.fromInt(1);

  bool get isZero => numer == BigInt.zero;
  Fraction operator +(Fraction o) => Fraction(numer * o.denom + o.numer * denom, denom * o.denom);
  Fraction operator -(Fraction o) => Fraction(numer * o.denom - o.numer * denom, denom * o.denom);
  Fraction operator *(Fraction o) => Fraction(numer * o.numer, denom * o.denom);
  Fraction operator /(Fraction o) => Fraction(numer * o.denom, denom * o.numer);
  Fraction operator -() => Fraction(-numer, denom);
  double toDouble() => numer / denom;
  @override
  int compareTo(Fraction o) => (numer * o.denom).compareTo(o.numer * denom);
  @override
  bool operator ==(Object o) => o is Fraction && o.numer == numer && o.denom == denom;
  @override
  int get hashCode => Object.hash(numer, denom);
  @override
  String toString() => denom == BigInt.one ? '$numer' : '$numer/$denom';
}

/// Ruang nol (null space) matriks rasional — dipakai penyetara reaksi kimia.
class RationalLinearAlgebra {
  static List<List<Fraction>> nullSpace(List<List<Fraction>> a) {
    final int rows = a.length;
    if (rows == 0) return [];
    final int cols = a[0].length;
    final List<List<Fraction>> mtx = a.map((r) => List<Fraction>.from(r)).toList();
    final List<int> pivotCols = <int>[];
    int r = 0;
    for (int c = 0; c < cols && r < rows; c++) {
      int piv = -1;
      for (int i = r; i < rows; i++) {
        if (!mtx[i][c].isZero) {
          piv = i;
          break;
        }
      }
      if (piv < 0) continue;
      final List<Fraction> t = mtx[piv];
      mtx[piv] = mtx[r];
      mtx[r] = t;
      final Fraction pv = mtx[r][c];
      for (int k = 0; k < cols; k++) {
        mtx[r][k] = mtx[r][k] / pv;
      }
      for (int i = 0; i < rows; i++) {
        if (i == r || mtx[i][c].isZero) continue;
        final Fraction f = mtx[i][c];
        for (int k = 0; k < cols; k++) {
          mtx[i][k] = mtx[i][k] - f * mtx[r][k];
        }
      }
      pivotCols.add(c);
      r++;
    }
    final List<int> free = <int>[for (int c = 0; c < cols; c++) if (!pivotCols.contains(c)) c];
    final List<List<Fraction>> basis = <List<Fraction>>[];
    for (final int f in free) {
      final List<Fraction> v = List<Fraction>.filled(cols, Fraction.zero);
      v[f] = Fraction.one;
      for (int i = 0; i < pivotCols.length; i++) {
        v[pivotCols[i]] = -mtx[i][f];
      }
      basis.add(v);
    }
    return basis;
  }

  /// Skala vektor rasional menjadi bilangan bulat terkecil positif.
  static List<int>? toSmallestIntegers(List<Fraction> v) {
    BigInt lcm = BigInt.one;
    for (final Fraction f in v) {
      lcm = (lcm * f.denom) ~/ lcm.gcd(f.denom);
    }
    final List<BigInt> ints = v.map((f) => f.numer * (lcm ~/ f.denom)).toList();
    BigInt g = BigInt.zero;
    for (final BigInt i in ints) {
      g = g.gcd(i);
    }
    if (g == BigInt.zero) return null;
    List<BigInt> scaled = ints.map((i) => i ~/ g).toList();
    if (scaled.every((i) => i <= BigInt.zero)) scaled = scaled.map((i) => -i).toList();
    if (scaled.any((i) => i <= BigInt.zero)) return null;
    return scaled.map((i) => i.toInt()).toList();
  }
}

// ----------------------------------------------------------------------------
// STATISTIKA
// ----------------------------------------------------------------------------
class RegressionResult {
  final String model; // 'linear', 'kuadrat', 'eksponen'
  final List<double> coeffs; // linear: [a, b] -> y = a + bx ; kuadrat: [c0, c1, c2] ; eksponen: [A, k] -> y = A e^{kx}
  final double r2;
  final double? r;
  const RegressionResult(this.model, this.coeffs, this.r2, [this.r]);

  double predict(double x) {
    switch (model) {
      case 'linear':
        return coeffs[0] + coeffs[1] * x;
      case 'kuadrat':
        return coeffs[0] + coeffs[1] * x + coeffs[2] * x * x;
      case 'eksponen':
        return coeffs[0] * m.exp(coeffs[1] * x);
    }
    return double.nan;
  }

  String get formula {
    switch (model) {
      case 'linear':
        return 'y = ${MathFormat.num(coeffs[1], digits: 4)}x ${coeffs[0] < 0 ? '-' : '+'} ${MathFormat.num(coeffs[0].abs(), digits: 4)}';
      case 'kuadrat':
        return 'y = ${MathFormat.num(coeffs[2], digits: 4)}x^2 ${coeffs[1] < 0 ? '-' : '+'} ${MathFormat.num(coeffs[1].abs(), digits: 4)}x ${coeffs[0] < 0 ? '-' : '+'} ${MathFormat.num(coeffs[0].abs(), digits: 4)}';
      case 'eksponen':
        return 'y = ${MathFormat.num(coeffs[0], digits: 4)}·e^(${MathFormat.num(coeffs[1], digits: 4)}x)';
    }
    return '';
  }
}

class Stats {
  final List<double> data;
  Stats(Iterable<double> values) : data = values.where((v) => v.isFinite).toList()..sort();

  /// Mengurai daftar angka dari teks: "3, 5, 7 9; 10" atau "3,5 4,2" (desimal koma bila tanpa spasi pemisah lain)
  static List<double> parseList(String text) {
    String s = text.trim();
    // Jika memakai titik koma sebagai pemisah, koma dianggap desimal (gaya Indonesia)
    if (s.contains(';')) {
      s = s.replaceAll(',', '.').replaceAll(';', ' ');
    } else {
      s = s.replaceAll(',', ' ');
    }
    return s.split(RegExp(r'\s+')).map((t) => double.tryParse(t)).whereType<double>().toList();
  }

  int get n => data.length;
  double get sum => data.fold(0.0, (a, b) => a + b);
  double get mean => n == 0 ? double.nan : sum / n;
  double get min => n == 0 ? double.nan : data.first;
  double get max => n == 0 ? double.nan : data.last;
  double get range => max - min;

  double get median => quantile(0.5);

  /// Kuartil metode "Tukey/rerata posisi" yang lazim di buku SMA: posisi (n+1)p.
  double quantile(double p) {
    if (n == 0) return double.nan;
    if (n == 1) return data[0];
    final double pos = (n + 1) * p;
    if (pos <= 1) return data.first;
    if (pos >= n) return data.last;
    final int lo = pos.floor();
    final double frac = pos - lo;
    return data[lo - 1] + frac * (data[lo] - data[lo - 1]);
  }

  double get q1 => quantile(0.25);
  double get q3 => quantile(0.75);
  double get iqr => q3 - q1;

  List<double> get modes {
    if (n == 0) return [];
    final Map<double, int> freq = <double, int>{};
    for (final double v in data) {
      freq[v] = (freq[v] ?? 0) + 1;
    }
    final int best = freq.values.reduce((p, q) => m.max(p, q));
    if (best == 1) return [];
    return freq.entries.where((e) => e.value == best).map((e) => e.key).toList()..sort();
  }

  double get variancePopulation {
    if (n == 0) return double.nan;
    final double mu = mean;
    return data.fold(0.0, (s, v) => s + (v - mu) * (v - mu)) / n;
  }

  double get varianceSample {
    if (n < 2) return double.nan;
    final double mu = mean;
    return data.fold(0.0, (s, v) => s + (v - mu) * (v - mu)) / (n - 1);
  }

  double get stdPopulation => m.sqrt(variancePopulation);
  double get stdSample => m.sqrt(varianceSample);
  double get meanAbsoluteDeviation {
    final double mu = mean;
    return n == 0 ? double.nan : data.fold(0.0, (s, v) => s + (v - mu).abs()) / n;
  }

  /// Tabel frekuensi kelompok (aturan Sturges) -> [batasBawah, batasAtas, frekuensi]
  List<List<double>> groupedFrequency({int? classes}) {
    if (n == 0) return [];
    final int k = classes ?? (1 + 3.322 * (m.log(n) / m.ln10)).round().clamp(3, 15).toInt();
    final bool allInts = data.every((v) => v == v.roundToDouble());
    double width = range / k;
    if (width <= 0) width = 1;
    if (allInts) width = width.ceilToDouble();
    final List<List<double>> out = <List<double>>[];
    double lo = min;
    for (int i = 0; i < k; i++) {
      final double hi = lo + width;
      final int f = data.where((v) => v >= lo && (i == k - 1 ? v <= hi : v < hi)).length;
      out.add([lo, hi, f.toDouble()]);
      lo = hi;
      if (lo > max) break;
    }
    return out;
  }

  static RegressionResult? linearRegression(List<double> xs, List<double> ys) {
    final int n = m.min(xs.length, ys.length);
    if (n < 2) return null;
    double sx = 0, sy = 0, sxx = 0, sxy = 0, syy = 0;
    for (int i = 0; i < n; i++) {
      sx += xs[i];
      sy += ys[i];
      sxx += xs[i] * xs[i];
      sxy += xs[i] * ys[i];
      syy += ys[i] * ys[i];
    }
    final double den = n * sxx - sx * sx;
    if (den.abs() < 1e-14) return null;
    final double b = (n * sxy - sx * sy) / den;
    final double a = (sy - b * sx) / n;
    final double rDen = m.sqrt(den * (n * syy - sy * sy));
    final double r = rDen == 0 ? 1.0 : (n * sxy - sx * sy) / rDen;
    return RegressionResult('linear', [a, b], r * r, r);
  }

  static RegressionResult? quadraticRegression(List<double> xs, List<double> ys) {
    final int n = m.min(xs.length, ys.length);
    if (n < 3) return null;
    final List<List<double>> A = List<List<double>>.generate(n, (i) => [1, xs[i], xs[i] * xs[i]]);
    final List<double>? c = Matrix.solve(A, ys.sublist(0, n));
    if (c == null) return null;
    final RegressionResult tmp = RegressionResult('kuadrat', c, 0);
    return RegressionResult('kuadrat', c, _r2(xs, ys, tmp.predict));
  }

  static RegressionResult? exponentialRegression(List<double> xs, List<double> ys) {
    final List<double> lx = <double>[], ly = <double>[];
    for (int i = 0; i < m.min(xs.length, ys.length); i++) {
      if (ys[i] > 0) {
        lx.add(xs[i]);
        ly.add(m.log(ys[i]));
      }
    }
    final RegressionResult? lin = linearRegression(lx, ly);
    if (lin == null) return null;
    final RegressionResult res = RegressionResult('eksponen', [m.exp(lin.coeffs[0]), lin.coeffs[1]], 0);
    return RegressionResult('eksponen', res.coeffs, _r2(xs, ys, res.predict));
  }

  static double _r2(List<double> xs, List<double> ys, double Function(double) f) {
    final int n = m.min(xs.length, ys.length);
    final double mean = ys.take(n).fold(0.0, (a, b) => a + b) / n;
    double ssTot = 0, ssRes = 0;
    for (int i = 0; i < n; i++) {
      ssTot += (ys[i] - mean) * (ys[i] - mean);
      final double e = ys[i] - f(xs[i]);
      ssRes += e * e;
    }
    return ssTot == 0 ? 1 : 1 - ssRes / ssTot;
  }
}

// ----------------------------------------------------------------------------
// FORMAT ANGKA
// ----------------------------------------------------------------------------
class MathFormat {
  static String num(double v, {int digits = 6}) {
    if (v.isNaN) return 'tak terdefinisi';
    if (v.isInfinite) return v > 0 ? '∞' : '-∞';
    if (v == 0) return '0';
    final double av = v.abs();
    if (av >= 1e12 || av < 1e-6) {
      final String s = v.toStringAsExponential(digits - 1);
      final List<String> parts = s.split('e');
      String mant = parts[0];
      if (mant.contains('.')) mant = mant.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
      final int ex = int.parse(parts[1]);
      return '$mant×10^$ex';
    }
    String s = v.toStringAsFixed(digits);
    if (s.contains('.')) s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    if (s == '-0') s = '0';
    return s;
  }

  /// Pecahan p/q dengan penyebut ≤ maxDen bila v sangat dekat; null bila tidak.
  static List<int>? asFraction(double v, {int maxDen = 1000, double tol = 1e-9}) {
    if (!v.isFinite) return null;
    if ((v - v.roundToDouble()).abs() < tol) return [v.round(), 1];
    // pecahan berlanjut
    int h1 = 1, h0 = 0, k1 = 0, k0 = 1;
    double x = v;
    for (int i = 0; i < 40; i++) {
      final int a = x.floor();
      final int h2 = a * h1 + h0;
      final int k2 = a * k1 + k0;
      if (k2 > maxDen) break;
      if ((v - h2 / k2).abs() < tol * m.max(1.0, v.abs())) return [h2, k2];
      h0 = h1;
      h1 = h2;
      k0 = k1;
      k1 = k2;
      final double frac = x - a;
      if (frac.abs() < 1e-15) break;
      x = 1 / frac;
    }
    return null;
  }

  /// Format "cerdas": bilangan bulat, pecahan, kelipatan π, atau akar; jika tidak, desimal.
  static String smart(double v, {int digits = 6}) {
    if (!v.isFinite) return num(v);
    if ((v - v.roundToDouble()).abs() < 1e-10) return num(v.roundToDouble());
    final List<int>? f = asFraction(v, maxDen: 100);
    if (f != null) return '${f[0]}/${f[1]}';
    final List<int>? fp = asFraction(v / m.pi, maxDen: 24);
    if (fp != null && fp[0].abs() <= 48) {
      final String numer = fp[0] == 1 ? 'π' : (fp[0] == -1 ? '-π' : '${fp[0]}π');
      return fp[1] == 1 ? numer : '$numer/${fp[1]}';
    }
    // a√b / q
    for (int q = 1; q <= 12; q++) {
      final double sq = (v * q) * (v * q);
      final double sqr = sq.roundToDouble();
      if ((sq - sqr).abs() < 1e-8 * m.max(1.0, sq) && sqr > 1 && sqr <= 100000) {
        int nInt = sqr.round();
        int k = 1;
        for (int f2 = 2; f2 * f2 <= nInt; f2++) {
          while (nInt % (f2 * f2) == 0) {
            nInt ~/= f2 * f2;
            k *= f2;
          }
        }
        if (nInt == 1) continue;
        final int g = MathFn.gcdInt(k, q);
        final int kk = k ~/ g, qq = q ~/ g;
        final String sign = v < 0 ? '-' : '';
        final String core = kk == 1 ? '√$nInt' : '$kk√$nInt';
        return qq == 1 ? '$sign$core' : '$sign$core/$qq';
      }
    }
    return num(v, digits: digits);
  }
}

// ----------------------------------------------------------------------------
// KALKULATOR SERBAGUNA (untuk panel kalkulator)
// ----------------------------------------------------------------------------
class CalculatorResult {
  final String input;
  final String output;
  final String? latex;
  final bool isError;
  final List<String> details;
  const CalculatorResult(this.input, this.output, {this.latex, this.isError = false, this.details = const []});
}

class MathCalculator {
  /// Perintah yang didukung:
  ///   ekspresi biasa     : 2^10, sin(30°), 5!, ncr(10,3)
  ///   turunan            : turunan x^3 + 2x        | d/dx sin(x)^2
  ///   integral           : integral x^2 dari 0 ke 3 | int(0, 3) x^2
  ///   persamaan          : 2x + 3 = 11              | selesaikan x^2-5x+6=0
  ///   sederhanakan       : sederhanakan 2x + 3x
  ///   variabel           : a = 5  (disimpan untuk perhitungan berikutnya)
  static CalculatorResult run(String raw, {MathEnv? env}) {
    final String input = raw.trim();
    final MathEnv e = env ?? MathEnv();
    if (input.isEmpty) return const CalculatorResult('', '');
    try {
      final String lower = input.toLowerCase();

      final RegExpMatch? deriv = RegExp(r'^(turunan|derivative|diff|d/dx)\s*(.+)$').firstMatch(lower);
      if (deriv != null) {
        final MathExpr ex = MathExpr.parse(deriv.group(2)!);
        final MathExpr d = ex.derivative('x');
        return CalculatorResult(input, "f'(x) = ${d.toText()}", latex: "f'(x) = ${d.toLatex()}", details: ['f(x) = ${ex.toText()}']);
      }

      final RegExpMatch? integ = RegExp(r'^(integral|int)\s*(.+?)\s+(dari|from)\s+(.+?)\s+(ke|sampai|to)\s+(.+)$').firstMatch(lower);
      if (integ != null) {
        final MathExpr ex = MathExpr.parse(integ.group(2)!);
        final double a = MathExpr.parse(integ.group(4)!).eval(e);
        final double b = MathExpr.parse(integ.group(6)!).eval(e);
        final double v = MathNumeric.integrate(ex.asFunctionOf('x', e), a, b);
        return CalculatorResult(input, '∫ = ${MathFormat.smart(v)}', latex: '\\int_{${MathFormat.num(a)}}^{${MathFormat.num(b)}} ${ex.toLatex()} \\, dx = ${MathFormat.num(v)}', details: ['≈ ${MathFormat.num(v, digits: 10)}', 'Metode: Simpson adaptif']);
      }

      final RegExpMatch? simp = RegExp(r'^(sederhanakan|simplify)\s+(.+)$').firstMatch(lower);
      if (simp != null) {
        final MathExpr ex = MathExpr.parse(simp.group(2)!).simplified();
        final Polynomial? p = Polynomial.fromNode(ex.root, 'x', e);
        final String out = p != null && p.degree >= 1 ? p.toText() : ex.toText();
        return CalculatorResult(input, out, latex: ex.toLatex());
      }

      String eq = input.replaceFirst(RegExp(r'^(selesaikan|solve)\s+', caseSensitive: false), '');
      final RegExpMatch? assign = RegExp(r'^([a-zA-Z][a-zA-Z0-9]*)\s*:?=\s*([^=<>]+)$').firstMatch(eq);
      if (assign != null && !const {'x', 'y'}.contains(assign.group(1)) && MathExpr.parse(assign.group(2)!).variables.every((vn) => e.vars.containsKey(vn) || vn == 'ans')) {
        final double v = MathExpr.parse(assign.group(2)!).eval(e);
        e.vars[assign.group(1)!] = v;
        return CalculatorResult(input, '${assign.group(1)} = ${MathFormat.smart(v)}', details: ['Disimpan sebagai variabel']);
      }
      if (eq.contains('=') && !eq.contains('<') && !eq.contains('>')) {
        final Set<String> vars = MathExpr.tryParse(eq.replaceAll('=', '-(') + ')')?.variables ?? <String>{'x'};
        final String v = vars.contains('x') ? 'x' : (vars.isNotEmpty ? (vars.toList()..sort()).first : 'x');
        final SolveResult r = MathSolver.solve(eq, variable: v, env: e);
        if (r.error != null) return CalculatorResult(input, r.error!, isError: true);
        String out;
        if (r.realRoots.isNotEmpty) {
          out = r.exactForms.asMap().entries.map((en) => '$v${r.exactForms.length > 1 ? _sub(en.key + 1) : ''} = ${en.value}').join(',  ');
        } else if (r.complexRoots.isNotEmpty) {
          out = r.complexRoots.map((c) => '$v = $c').join(',  ');
        } else {
          out = r.steps.last;
        }
        return CalculatorResult(input, out, details: r.steps);
      }

      final MathExpr ex = MathExpr.parse(eq);
      final double v = ex.eval(e);
      if (v.isNaN) return CalculatorResult(input, 'Tak terdefinisi (di luar daerah asal)', isError: true);
      e.vars['ans'] = v;
      final String smart = MathFormat.smart(v);
      final String dec = MathFormat.num(v, digits: 10);
      return CalculatorResult(input, smart, latex: '${ex.toLatex()} = ${MathFormat.num(v)}', details: smart != dec ? ['≈ $dec'] : const []);
    } on MathParseException catch (ex) {
      return CalculatorResult(input, ex.message, isError: true);
    } catch (ex) {
      return CalculatorResult(input, 'Kesalahan: $ex', isError: true);
    }
  }

  static String _sub(int i) => const ['₀', '₁', '₂', '₃', '₄', '₅', '₆', '₇', '₈', '₉'][i.clamp(0, 9)];
}
