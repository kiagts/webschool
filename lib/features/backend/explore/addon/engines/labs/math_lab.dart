// ============================================================================
// LAB MATEMATIKA (engine "math_graph") — 12 materi bawaan
// Fungsi (linear, kuadrat, trigonometri, eksponen & log) · Kalkulus (turunan,
// integral) · Geometri (bangun datar, bangun ruang 3D + jaring-jaring,
// transformasi, vektor) · Statistika (statistik & diagram, peluang).
// Mesin rumus & penggambar grafik = kode papan tulis (math_engine, graph_painter).
// Materi tambahan guru: graph_preset (fungsi + slider + rentang + teori).
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine_api.dart';
import '../games/game_kit.dart';
import 'lab_home.dart';
import 'math_guides.dart';
import 'wb/theme/board_theme.dart';
import 'wb/utils/math/graph_painter.dart';
import 'wb/utils/math/math_engine.dart';

const Color _kMath = Color(0xFF6366F1);
String _f(double v, [int d = 2]) {
  if (v.isNaN || v.isInfinite) return '—';
  final String s = v.toStringAsFixed(d);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',') : s;
}

class MathLabEngine extends StatelessWidget {
  final AddonEngineContext ctx;
  const MathLabEngine({super.key, required this.ctx});

  static const LabSpec spec = LabSpec(
    engine: 'math_graph',
    title: 'Lab Matematika',
    subtitle: 'Grafik interaktif dengan slider, kalkulus, geometri 2D/3D, statistik & peluang',
    icon: Icons.functions_rounded,
    color: _kMath,
    categoryColors: {'Fungsi': Color(0xFF3B82F6), 'Kalkulus': Color(0xFF8B5CF6), 'Geometri': Color(0xFF10B981), 'Statistika': Color(0xFFF97316)},
    categoryIcons: {'Fungsi': Icons.show_chart_rounded, 'Kalkulus': Icons.area_chart_rounded, 'Geometri': Icons.category_rounded, 'Statistika': Icons.bar_chart_rounded},
  );

  static GraphSetup? setupFor(String id) => switch (id) {
    'fungsi_linear' => const GraphSetup(
      title: 'Fungsi Linear & Gradien',
      exprs: ['m*x + c'],
      sliders: [GSlider('m', -5, 5, 1, 0.5), GSlider('c', -6, 6, 2, 0.5)],
      theory: 'Bentuk umum **y = mx + c**.\n- **m** = gradien (kemiringan): perubahan y setiap x naik 1.\n- **c** = titik potong dengan sumbu-y (0, c).\n- Titik potong sumbu-x: x = −c/m.',
      mode: GraphMode.linear,
    ),
    'fungsi_kuadrat' => const GraphSetup(
      title: 'Fungsi Kuadrat & Parabola',
      exprs: ['a*x^2 + b*x + c'],
      sliders: [GSlider('a', -3, 3, 1, 0.1), GSlider('b', -6, 6, -2, 0.5), GSlider('c', -6, 6, -3, 0.5)],
      theory: 'Bentuk umum **y = ax² + bx + c**.\n- a > 0 parabola terbuka ke atas, a < 0 ke bawah.\n- Diskriminan **D = b² − 4ac** menentukan banyak akar.\n- Puncak: x = −b/2a.',
      mode: GraphMode.quadratic,
    ),
    'trigonometri' => const GraphSetup(
      title: 'Grafik Trigonometri',
      exprs: ['a*sin(b*x + c) + d', 'cos(x)'],
      sliders: [GSlider('a', -3, 3, 1, 0.1), GSlider('b', 0.2, 4, 1, 0.1), GSlider('c', -3.14, 3.14, 0, 0.05), GSlider('d', -3, 3, 0, 0.1)],
      view: [-7, 7, -4, 4],
      theory: 'Bentuk **y = a·sin(bx + c) + d**.\n- |a| = amplitudo\n- periode = 2π / b\n- c = pergeseran fase, d = pergeseran vertikal.',
      mode: GraphMode.trig,
    ),
    'eksponen_log' => const GraphSetup(
      title: 'Eksponen & Logaritma',
      exprs: ['a^x', 'ln(x)/ln(a)', 'x'],
      sliders: [GSlider('a', 0.2, 5, 2, 0.1)],
      view: [-5, 8, -4, 8],
      theory: '**y = aˣ** (eksponen) dan **y = ᵃlog x** (logaritma) saling invers: grafiknya simetris terhadap garis **y = x**.\n- a > 1: naik, 0 < a < 1: turun.\n- aˣ selalu melewati (0, 1); ᵃlog x melewati (1, 0).',
    ),
    'turunan' => const GraphSetup(
      title: 'Turunan & Garis Singgung',
      exprs: ['x^3 - 3*x'],
      sliders: [GSlider('x0', -3, 3, 1.5, 0.05)],
      view: [-4, 4, -5, 5],
      theory: 'Turunan **f′(x₀)** = gradien garis singgung kurva di titik x₀.\n- f′ > 0 naik, f′ < 0 turun, f′ = 0 titik stasioner.\n- Garis singgung: y = f(x₀) + f′(x₀)(x − x₀).',
      mode: GraphMode.tangent,
      editable: true,
    ),
    'integral' => const GraphSetup(
      title: 'Integral & Luas Daerah',
      exprs: ['x^2/2 + 1'],
      sliders: [GSlider('a', -4, 4, -1, 0.1), GSlider('b', -4, 6, 3, 0.1), GSlider('n', 1, 60, 6, 1)],
      view: [-5, 7, -2, 10],
      theory: 'Integral tentu **∫ₐᵇ f(x) dx** = luas bertanda di bawah kurva antara x = a dan x = b.\nPersegi panjang (jumlah Riemann) makin banyak → hasilnya makin mendekati integral.',
      mode: GraphMode.integral,
      editable: true,
    ),
    _ => null,
  };

  static Future<void> open(BuildContext c, String id) {
    final GraphSetup? g = setupFor(id);
    final Widget page = g != null
        ? GraphStudioPage(setup: g)
        : switch (id) {
            'bangun_datar' => const ShapesPage(),
            'bangun_ruang' => const SolidsPage(),
            'transformasi' => const TransformPage(),
            'vektor' => const VectorPage(),
            'statistik' => const StatsPage(),
            'peluang' => const ProbabilityPage(),
            _ => const GraphStudioPage(
              setup: GraphSetup(title: 'Grafik Fungsi', exprs: ['x^2'], editable: true),
            ),
          };
    return Navigator.of(c).push(
      MaterialPageRoute<void>(
        builder: (_) => LabSoftTheme(
          color: _kMath,
          child: MathGuideScope(id: id, theory: g?.theory ?? '', child: page),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LabHome(
    ctx: ctx,
    spec: spec,
    open: (c, wb, i) => open(c, i.id),
    openCustom: (c, wb, m) async {
      if (gStr(m['type']) != 'graph_preset') return false;
      await Navigator.of(c).push(
        MaterialPageRoute<void>(
          builder: (_) => LabSoftTheme(
            color: _kMath,
            child: MathGuideScope(
              id: 'preset',
              theory: gStr(m['theory_md'] ?? m['theory']),
              child: GraphStudioPage(setup: GraphSetup.fromPreset(m)),
            ),
          ),
        ),
      );
      return true;
    },
  );
}

// ============================================================================
// STUDIO GRAFIK (fungsi, turunan, integral, preset guru)
// ============================================================================
enum GraphMode { plain, linear, quadratic, trig, tangent, integral }

class GSlider {
  final String name;
  final double min, max, value, step;
  const GSlider(this.name, this.min, this.max, this.value, this.step);
}

class GraphSetup {
  final String title, theory;
  final List<String> exprs;
  final List<GSlider> sliders;
  final List<double> view; // xMin, xMax, yMin, yMax
  final GraphMode mode;
  final bool editable;
  const GraphSetup({required this.title, required this.exprs, this.sliders = const [], this.view = const [-10, 10, -7, 7], this.theory = '', this.mode = GraphMode.plain, this.editable = true});

  factory GraphSetup.fromPreset(Map<String, dynamic> m) {
    final Map<String, dynamic> r = (m['range'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    return GraphSetup(
      title: gStr(m['title'], 'Grafik'),
      exprs: gStrs(m['expressions']).isEmpty ? ['x'] : gStrs(m['expressions']),
      sliders: [for (final Map<String, dynamic> s in gMaps(m['sliders'])) GSlider(gStr(s['name'], 'a'), gDouble(s['min'], -5), gDouble(s['max'], 5), gDouble(s['value'], 1), gDouble(s['step'], 0.1))],
      view: [gDouble(r['x_min'], -10), gDouble(r['x_max'], 10), gDouble(r['y_min'], -7), gDouble(r['y_max'], 7)],
      theory: gStr(m['theory_md'] ?? m['theory']),
    );
  }
}

class GraphStudioPage extends StatefulWidget {
  final GraphSetup setup;
  const GraphStudioPage({super.key, required this.setup});
  @override
  State<GraphStudioPage> createState() => _GraphStudioPageState();
}

class _GraphStudioPageState extends State<GraphStudioPage> with ReactiveState<GraphStudioPage> {
  late final List<TextEditingController> _ctrl = [for (final String e in widget.setup.exprs) TextEditingController(text: e)];
  late final Map<String, double> _vals = {for (final GSlider s in widget.setup.sliders) s.name: s.value};
  late GraphView _view = GraphView(xMin: widget.setup.view[0], xMax: widget.setup.view[1], yMin: widget.setup.view[2], yMax: widget.setup.view[3]);
  GraphView? _startView;
  Offset _startFocal = Offset.zero;
  Size _size = const Size(1, 1);
  bool _showDeriv = false;

  GraphMode get mode => widget.setup.mode;
  Set<String> get _varNames => {..._vals.keys};

  @override
  void dispose() {
    for (final TextEditingController c in _ctrl) {
      c.dispose();
    }
    super.dispose();
  }

  MathEnv get env => MathEnv(vars: Map<String, double>.from(_vals));

  MathExpr? get _main => MathExpr.tryParse(_ctrl.first.text.replaceFirst(RegExp(r'^\s*(y|f\(x\))\s*='), ''), variables: _varNames);

  List<GraphLayer> _layers() {
    final List<GraphLayer> out = <GraphLayer>[];
    for (int i = 0; i < _ctrl.length; i++) {
      final GraphDefinition d = GraphDefinition.classify(_ctrl[i].text, variables: _varNames);
      if (d.isValid) out.add(GraphLayer(d, ProGraphRenderer.palette[i % ProGraphRenderer.palette.length]));
    }
    final MathExpr? f = _main;
    if (f != null && (mode == GraphMode.tangent && _showDeriv)) {
      final GraphDefinition dd = GraphDefinition.classify(f.derivative().toText(), variables: _varNames);
      if (dd.isValid) out.add(GraphLayer(dd, const Color(0xFF94A3B8)));
    }
    return out;
  }

  double _fx(MathExpr f, double x) {
    final MathEnv e = env..x = x;
    return f.eval(e);
  }

  List<String> _facts() {
    final MathExpr? f = _main;
    final Map<String, double> v = _vals;
    switch (mode) {
      case GraphMode.linear:
        final double m = v['m'] ?? 1, c = v['c'] ?? 0;
        return ['Gradien m = ${_f(m)}', 'Potong sumbu-y: (0, ${_f(c)})', m == 0 ? 'Garis mendatar (tidak memotong sumbu-x kecuali c = 0)' : 'Potong sumbu-x: (${_f(-c / m)}, 0)', 'Sudut kemiringan: ${_f(math.atan(m) * 180 / math.pi, 1)}°'];
      case GraphMode.quadratic:
        final double a = v['a'] ?? 1, b = v['b'] ?? 0, c = v['c'] ?? 0;
        if (a == 0) return ['a = 0 → bukan fungsi kuadrat (garis lurus)'];
        final double d = b * b - 4 * a * c, xp = -b / (2 * a), yp = a * xp * xp + b * xp + c;
        return [
          'D = b² − 4ac = ${_f(d)} → ${d > 0 ? 'dua akar real berbeda' : (d == 0 ? 'satu akar (kembar)' : 'tidak ada akar real')}',
          if (d >= 0) 'Akar: x₁ = ${_f((-b + math.sqrt(d)) / (2 * a))}, x₂ = ${_f((-b - math.sqrt(d)) / (2 * a))}',
          'Titik puncak: (${_f(xp)}, ${_f(yp)}) — ${a > 0 ? 'minimum' : 'maksimum'}',
          'Sumbu simetri: x = ${_f(xp)}',
          'Potong sumbu-y: (0, ${_f(c)})',
        ];
      case GraphMode.trig:
        final double a = v['a'] ?? 1, b = v['b'] ?? 1;
        return ['Amplitudo |a| = ${_f(a.abs())}', 'Periode 2π/b = ${_f(2 * math.pi / b)}', 'Nilai maks = ${_f((v['d'] ?? 0) + a.abs())}, min = ${_f((v['d'] ?? 0) - a.abs())}'];
      case GraphMode.tangent:
        if (f == null) return ['Rumus belum valid'];
        final double x0 = v['x0'] ?? 0, y0 = _fx(f, x0);
        final MathExpr df = f.derivative();
        final double g = _fx(df, x0);
        return ["f′(x) = ${df.toText()}", 'f(${_f(x0)}) = ${_f(y0)}', "f′(${_f(x0)}) = ${_f(g, 3)} → ${g.abs() < 1e-6 ? 'stasioner' : (g > 0 ? 'naik' : 'turun')}", 'Garis singgung: y = ${_f(g, 3)}(x − ${_f(x0)}) + ${_f(y0)}'];
      case GraphMode.integral:
        if (f == null) return ['Rumus belum valid'];
        final double a = v['a'] ?? 0, b = v['b'] ?? 1;
        final int n = (v['n'] ?? 6).round();
        final double exact = MathNumeric.integrate((x) => _fx(f, x), a, b);
        final double w = (b - a) / n;
        double riem = 0;
        for (int i = 0; i < n; i++) {
          riem += _fx(f, a + (i + 0.5) * w) * w;
        }
        return ['∫ dari ${_f(a)} sampai ${_f(b)} = ${_f(exact, 4)}', 'Jumlah Riemann ($n persegi, titik tengah) = ${_f(riem, 4)}', 'Selisih = ${_f((exact - riem).abs(), 4)}'];
      case GraphMode.plain:
        if (f == null) return const [];
        final List<double> roots = MathNumeric.roots((x) => _fx(f, x), _view.xMin, _view.xMax).take(6).toList();
        return [if (roots.isNotEmpty) 'Akar di layar: ${roots.map((r) => _f(r, 3)).join('; ')}', 'f(0) = ${_f(_fx(f, 0), 3)}'];
    }
  }

  @override
  Widget build(BuildContext context) => reactive(_build);

  Widget _build(BuildContext context) {
    final List<GraphLayer> layers = _layers();
    final Widget graph = LayoutBuilder(
      builder: (context, c) {
        _size = Size(c.maxWidth, c.maxHeight);
        return GestureDetector(
          onScaleStart: (d) {
            _startView = _view.copy();
            _startFocal = d.localFocalPoint;
          },
          onScaleUpdate: (d) {
            final GraphView s = _startView!;
            final double sx = (s.xMax - s.xMin) / _size.width, sy = (s.yMax - s.yMin) / _size.height;
            final double k = 1 / d.scale.clamp(0.2, 5.0);
            final double fx = s.xMin + _startFocal.dx * sx, fy = s.yMax - _startFocal.dy * sy;
            final double dx = (d.localFocalPoint.dx - _startFocal.dx) * sx, dy = (d.localFocalPoint.dy - _startFocal.dy) * sy;
            mutate(
              () => _view = GraphView(
                xMin: fx - (fx - s.xMin) * k - dx,
                xMax: fx + (s.xMax - fx) * k - dx,
                yMin: fy - (fy - s.yMin) * k + dy,
                yMax: fy + (s.yMax - fy) * k + dy,
              ),
            );
          },
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: LabSoft.card(_kMath, radius: 16),
            child: CustomPaint(size: _size, painter: _StudioPainter(layers, _view, env, this)),
          ),
        );
      },
    );
    // dipecah: rumus · slider (menempel di HP) · fakta & penjelasan
    final List<Widget> exprs = [
      for (int i = 0; i < _ctrl.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextField(
            controller: _ctrl[i],
            enabled: widget.setup.editable,
            onChanged: (_) => mutate(() {}),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13.5, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: Padding(
                padding: const EdgeInsets.all(12),
                child: CircleAvatar(radius: 6, backgroundColor: ProGraphRenderer.palette[i % ProGraphRenderer.palette.length]),
              ),
              prefixText: 'y = ',
              errorText: GraphDefinition.classify(_ctrl[i].text, variables: _varNames).isValid || _ctrl[i].text.trim().isEmpty ? null : 'rumus belum valid',
            ),
          ),
        ),
      if (widget.setup.editable)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => mutate(() => _ctrl.add(TextEditingController(text: 'x'))),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Tambah fungsi'),
          ),
        ),
    ];
    final List<Widget> sliders = [
      for (final GSlider s in widget.setup.sliders)
        Row(
          children: [
            SizedBox(
              width: 34,
              child: Text(
                s.name,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, fontStyle: FontStyle.italic),
              ),
            ),
            Expanded(
              child: Slider(
                value: (_vals[s.name] ?? s.value).clamp(s.min, s.max).toDouble(),
                min: s.min,
                max: s.max,
                divisions: s.step > 0 ? ((s.max - s.min) / s.step).round().clamp(1, 1000) : null,
                onChanged: (v) => mutate(() => _vals[s.name] = v),
              ),
            ),
            SizedBox(
              width: 46,
              child: Text(
                _f(_vals[s.name] ?? s.value),
                textAlign: TextAlign.right,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      if (mode == GraphMode.tangent)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          visualDensity: VisualDensity.compact,
          value: _showDeriv,
          onChanged: (v) => mutate(() => _showDeriv = v),
          title: const Text("Tampilkan grafik f′(x)", style: TextStyle(fontSize: 13)),
        ),
    ];
    final List<Widget> rest = [
      if (_facts().isNotEmpty)
        LabSoftCard(
          color: _kMath,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final String f in _facts())
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '▸ ',
                        style: TextStyle(color: _kMath, fontWeight: FontWeight.w700),
                      ),
                      Expanded(
                        child: Text(f, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      const SizedBox(height: 12),
      const MathGuideCard(),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: () => mutate(() => _view = GraphView(xMin: widget.setup.view[0], xMax: widget.setup.view[1], yMin: widget.setup.view[2], yMax: widget.setup.view[3])),
        icon: const Icon(Icons.center_focus_strong_rounded),
        label: const Text('Atur ulang tampilan'),
      ),
    ];
    final Widget side = ListView(padding: const EdgeInsets.all(14), children: [...exprs, ...sliders, const SizedBox(height: 6), ...rest]);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.setup.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        actions: const [MathGuideButton()],
      ),
      body: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 860)
            return Row(
              children: [
                Expanded(
                  child: Padding(padding: const EdgeInsets.all(10), child: graph),
                ),
                SizedBox(width: 360, child: side),
              ],
            );
          // HP: grafik mengecil saat penjelasan digulir; slider selalu menempel di bawahnya
          // HP: grafik menyusut halus saat penjelasan digulir; slider selalu menempel di bawahnya
          const double rowH = 44;
          return LabScrollLayout(
            visual: graph,
            visualMax: c.maxHeight * 0.50,
            visualMin: c.maxHeight * 0.28,
            visualPadding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            sticky: sliders.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                    child: Column(
                      children: [for (final Widget w in sliders) SizedBox(height: rowH, child: w)],
                    ),
                  ),
            stickyHeight: sliders.isEmpty ? 0 : sliders.length * rowH + 8,
            padding: const EdgeInsets.all(14),
            children: [...exprs, const SizedBox(height: 6), ...rest],
          );
        },
      ),
    );
  }
}

class _StudioPainter extends CustomPainter {
  final List<GraphLayer> layers;
  final GraphView view;
  final MathEnv env;
  final _GraphStudioPageState s;
  _StudioPainter(this.layers, this.view, this.env, this.s);

  @override
  void paint(Canvas canvas, Size size) {
    ProGraphRenderer.paint(canvas, size, layers, view, env: env, style: LabSoft.dark ? GraphStyle.dark : GraphStyle.light, keyPoints: s.mode == GraphMode.plain || s.mode == GraphMode.quadratic || s.mode == GraphMode.linear);
    final MathExpr? f = s._main;
    if (f == null) return;
    final double sx = size.width / (view.xMax - view.xMin), sy = size.height / (view.yMax - view.yMin);
    Offset px(double x, double y) => Offset((x - view.xMin) * sx, (view.yMax - y) * sy);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (s.mode == GraphMode.integral) {
      final double a = s._vals['a'] ?? 0, b = s._vals['b'] ?? 1;
      final int n = (s._vals['n'] ?? 6).round().clamp(1, 200);
      final double w = (b - a) / n;
      for (int i = 0; i < n; i++) {
        final double x0 = a + i * w, y = s._fx(f, a + (i + 0.5) * w);
        if (!y.isFinite) continue;
        final Rect r = Rect.fromPoints(px(x0, 0), px(x0 + w, y));
        canvas.drawRect(r, Paint()..color = (y >= 0 ? const Color(0xFF22C55E) : const Color(0xFFEF4444)).withOpacity(0.22));
        canvas.drawRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = (y >= 0 ? const Color(0xFF22C55E) : const Color(0xFFEF4444)).withOpacity(0.7),
        );
      }
      final Path area = Path()..moveTo(px(a, 0).dx, px(a, 0).dy);
      for (int i = 0; i <= 160; i++) {
        final double x = a + (b - a) * i / 160, y = s._fx(f, x);
        if (y.isFinite) area.lineTo(px(x, y).dx, px(x, y).dy);
      }
      area.lineTo(px(b, 0).dx, px(b, 0).dy);
      area.close();
      canvas.drawPath(area, Paint()..color = const Color(0xFF38BDF8).withOpacity(0.18));
      for (final double x in [a, b]) {
        canvas.drawLine(
          px(x, view.yMin),
          px(x, view.yMax),
          Paint()
            ..color = Colors.black26
            ..strokeWidth = 1,
        );
      }
    }
    if (s.mode == GraphMode.tangent) {
      final double x0 = s._vals['x0'] ?? 0, y0 = s._fx(f, x0), g = s._fx(f.derivative(), x0);
      if (y0.isFinite && g.isFinite) {
        canvas.drawLine(
          px(view.xMin, y0 + g * (view.xMin - x0)),
          px(view.xMax, y0 + g * (view.xMax - x0)),
          Paint()
            ..color = const Color(0xFFFBBF24)
            ..strokeWidth = 2.2,
        );
        canvas.drawCircle(px(x0, y0), 7, Paint()..color = const Color(0xFFFBBF24));
        canvas.drawCircle(
          px(x0, y0),
          7,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Colors.white,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StudioPainter o) => true;
}

// ============================================================================
// BANGUN DATAR
// ============================================================================
class ShapesPage extends StatefulWidget {
  const ShapesPage({super.key});
  @override
  State<ShapesPage> createState() => _ShapesPageState();
}

class _ShapesPageState extends State<ShapesPage> with ReactiveState<ShapesPage> {
  static const List<List<Object>> shapes = [
    [
      'Persegi',
      ['s'],
    ],
    [
      'Persegi panjang',
      ['p', 'l'],
    ],
    [
      'Segitiga',
      ['a', 't'],
    ],
    [
      'Jajargenjang',
      ['a', 't', 'miring'],
    ],
    [
      'Trapesium',
      ['a', 'b', 't'],
    ],
    [
      'Belah ketupat',
      ['d1', 'd2'],
    ],
    [
      'Layang-layang',
      ['d1', 'd2'],
    ],
    [
      'Lingkaran',
      ['r'],
    ],
  ];
  int _i = 0;
  final Map<String, double> v = {'s': 5, 'p': 8, 'l': 4, 'a': 8, 't': 5, 'miring': 2, 'b': 4, 'd1': 8, 'd2': 5, 'r': 4};

  List<String> get formulas {
    switch (_i) {
      case 0:
        return ['L = s × s = ${_f(v['s']! * v['s']!)}', 'K = 4 × s = ${_f(4 * v['s']!)}'];
      case 1:
        return ['L = p × l = ${_f(v['p']! * v['l']!)}', 'K = 2(p + l) = ${_f(2 * (v['p']! + v['l']!))}', 'Diagonal = √(p² + l²) = ${_f(math.sqrt(v['p']! * v['p']! + v['l']! * v['l']!))}'];
      case 2:
        final double sm = math.sqrt(math.pow(v['a']! / 2, 2) + v['t']! * v['t']!);
        return ['L = ½ × a × t = ${_f(0.5 * v['a']! * v['t']!)}', 'Segitiga sama kaki: sisi miring = ${_f(sm)}', 'K = a + 2 × sisi miring = ${_f(v['a']! + 2 * sm)}'];
      case 3:
        final double sm = math.sqrt(v['miring']! * v['miring']! + v['t']! * v['t']!);
        return ['L = a × t = ${_f(v['a']! * v['t']!)}', 'Sisi miring = ${_f(sm)}', 'K = 2(a + sisi miring) = ${_f(2 * (v['a']! + sm))}'];
      case 4:
        return ['L = ½ × (a + b) × t = ${_f(0.5 * (v['a']! + v['b']!) * v['t']!)}'];
      case 5:
        final double s = math.sqrt(math.pow(v['d1']! / 2, 2) + math.pow(v['d2']! / 2, 2));
        return ['L = ½ × d₁ × d₂ = ${_f(0.5 * v['d1']! * v['d2']!)}', 'Sisi = ${_f(s)}', 'K = 4 × sisi = ${_f(4 * s)}'];
      case 6:
        return ['L = ½ × d₁ × d₂ = ${_f(0.5 * v['d1']! * v['d2']!)}'];
      default:
        return ['L = π × r² = ${_f(math.pi * v['r']! * v['r']!)}', 'K = 2 × π × r = ${_f(2 * math.pi * v['r']!)}', 'Diameter = 2r = ${_f(2 * v['r']!)}'];
    }
  }

  @override
  Widget build(BuildContext context) => reactive(_build);

  Widget _build(BuildContext context) {
    final List<String> params = shapes[_i][1] as List<String>;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bangun Datar', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        actions: const [MathGuideButton()],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              children: [
                for (int k = 0; k < shapes.length; k++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(label: Text(shapes[k][0] as String), selected: k == _i, onSelected: (_) => mutate(() => _i = k)),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: CustomPaint(size: Size.infinite, painter: _ShapePainter(_i, v)),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Column(
              children: [
                for (final String p in params)
                  Row(
                    children: [
                      SizedBox(
                        width: 60,
                        child: Text(
                          p,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontStyle: FontStyle.italic),
                        ),
                      ),
                      Expanded(
                        child: Slider(value: v[p]!, min: p == 'miring' ? -4 : 1, max: 12, divisions: p == 'miring' ? 16 : 22, onChanged: (x) => mutate(() => v[p] = x)),
                      ),
                      SizedBox(width: 40, child: Text(_f(v[p]!), textAlign: TextAlign.right)),
                    ],
                  ),
                for (final String f in formulas)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(f, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShapePainter extends CustomPainter {
  final int i;
  final Map<String, double> v;
  _ShapePainter(this.i, this.v);

  @override
  void paint(Canvas canvas, Size size) {
    const double units = 16;
    final double u = math.min(size.width, size.height) / units;
    final Offset c = size.center(Offset.zero);
    final Paint grid = Paint()..color = Colors.grey.withOpacity(0.15);
    for (double x = c.dx % u; x < size.width; x += u) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = c.dy % u; y < size.height; y += u) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    Offset p(double x, double y) => c + Offset(x * u, -y * u);
    List<Offset> pts;
    switch (i) {
      case 0:
        final double s = v['s']!;
        pts = [p(-s / 2, -s / 2), p(s / 2, -s / 2), p(s / 2, s / 2), p(-s / 2, s / 2)];
        break;
      case 1:
        pts = [p(-v['p']! / 2, -v['l']! / 2), p(v['p']! / 2, -v['l']! / 2), p(v['p']! / 2, v['l']! / 2), p(-v['p']! / 2, v['l']! / 2)];
        break;
      case 2:
        pts = [p(-v['a']! / 2, -v['t']! / 2), p(v['a']! / 2, -v['t']! / 2), p(0, v['t']! / 2)];
        break;
      case 3:
        final double a = v['a']!, t = v['t']!, m = v['miring']!;
        pts = [p(-a / 2 - m / 2, -t / 2), p(a / 2 - m / 2, -t / 2), p(a / 2 + m / 2, t / 2), p(-a / 2 + m / 2, t / 2)];
        break;
      case 4:
        pts = [p(-v['a']! / 2, -v['t']! / 2), p(v['a']! / 2, -v['t']! / 2), p(v['b']! / 2, v['t']! / 2), p(-v['b']! / 2, v['t']! / 2)];
        break;
      case 5:
        pts = [p(-v['d1']! / 2, 0), p(0, -v['d2']! / 2), p(v['d1']! / 2, 0), p(0, v['d2']! / 2)];
        break;
      case 6:
        pts = [p(-v['d1']! / 2, v['d2']! * 0.15), p(0, -v['d2']! * 0.65), p(v['d1']! / 2, v['d2']! * 0.15), p(0, v['d2']! * 0.35)];
        break;
      default:
        final double r = v['r']! * u;
        canvas.drawCircle(c, r, Paint()..color = _kMath.withOpacity(0.25));
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = _kMath,
        );
        canvas.drawLine(
          c,
          c + Offset(r, 0),
          Paint()
            ..strokeWidth = 2
            ..color = Colors.redAccent,
        );
        _label(canvas, 'r = ${_f(v['r']!)}', c + Offset(r / 2, -14));
        return;
    }
    final Path path = Path()..addPolygon(pts, true);
    canvas.drawPath(path, Paint()..color = _kMath.withOpacity(0.25));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = _kMath,
    );
    if (i == 5 || i == 6) {
      canvas.drawLine(
        pts[0],
        pts[2],
        Paint()
          ..strokeWidth = 1.5
          ..color = Colors.redAccent,
      );
      canvas.drawLine(
        pts[1],
        pts[3],
        Paint()
          ..strokeWidth = 1.5
          ..color = Colors.blueAccent,
      );
      _label(canvas, 'd₁', (pts[0] + pts[2]) / 2 + const Offset(8, -18));
      _label(canvas, 'd₂', (pts[1] + pts[3]) / 2 + const Offset(8, 8));
    } else if (i >= 2 && i <= 4) {
      final Offset top = i == 2 ? pts[2] : (pts[2] + pts[3]) / 2;
      final Offset foot = Offset(top.dx, pts[0].dy);
      canvas.drawLine(
        top,
        foot,
        Paint()
          ..strokeWidth = 1.5
          ..color = Colors.redAccent,
      );
      _label(canvas, 't', (top + foot) / 2 + const Offset(6, 0));
    }
  }

  void _label(Canvas c, String t, Offset at) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: t,
        style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700, fontSize: 14),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at);
  }

  @override
  bool shouldRepaint(covariant _ShapePainter o) => true;
}

// ============================================================================
// BANGUN RUANG 3D + JARING-JARING
// ============================================================================
class SolidsPage extends StatefulWidget {
  const SolidsPage({super.key});
  @override
  State<SolidsPage> createState() => _SolidsPageState();
}

class _V3 {
  final double x, y, z;
  const _V3(this.x, this.y, this.z);
}

class _SolidsPageState extends State<SolidsPage> with SingleTickerProviderStateMixin, ReactiveState<SolidsPage> {
  static const List<String> names = ['Kubus', 'Balok', 'Prisma segitiga', 'Limas segiempat', 'Tabung', 'Kerucut', 'Bola'];
  int _i = 0;
  double p = 4, l = 3, t = 3, r = 2;
  double _yaw = 0.7, _pitch = -0.45;
  bool _net = false, _auto = true;
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  List<List<_V3>> faces() {
    switch (_i) {
      case 0:
      case 1:
        final double a = _i == 0 ? p : p, b = _i == 0 ? p : l, h = _i == 0 ? p : t;
        final List<_V3> c = [
          for (final double z in [-b / 2, b / 2])
            for (final double y in [-h / 2, h / 2])
              for (final double x in [-a / 2, a / 2]) _V3(x, y, z),
        ];
        return [
          [c[0], c[1], c[3], c[2]],
          [c[4], c[6], c[7], c[5]],
          [c[0], c[4], c[5], c[1]],
          [c[2], c[3], c[7], c[6]],
          [c[0], c[2], c[6], c[4]],
          [c[1], c[5], c[7], c[3]],
        ];
      case 2:
        final List<_V3> tri0 = [_V3(-p / 2, -t / 2, -l / 2), _V3(p / 2, -t / 2, -l / 2), _V3(0, t / 2, -l / 2)];
        final List<_V3> tri1 = [for (final _V3 q in tri0) _V3(q.x, q.y, l / 2)];
        return [
          tri0,
          tri1.reversed.toList(),
          for (int k = 0; k < 3; k++) [tri0[k], tri0[(k + 1) % 3], tri1[(k + 1) % 3], tri1[k]],
        ];
      case 3:
        final List<_V3> b = [_V3(-p / 2, -t / 2, -l / 2), _V3(p / 2, -t / 2, -l / 2), _V3(p / 2, -t / 2, l / 2), _V3(-p / 2, -t / 2, l / 2)];
        final _V3 apex = _V3(0, t / 2, 0);
        return [
          b.reversed.toList(),
          for (int k = 0; k < 4; k++) [b[k], b[(k + 1) % 4], apex],
        ];
      case 4:
      case 5:
        const int n = 36;
        final List<_V3> bot = [for (int k = 0; k < n; k++) _V3(r * math.cos(k * 2 * math.pi / n), -t / 2, r * math.sin(k * 2 * math.pi / n))];
        if (_i == 5) {
          final _V3 apex = _V3(0, t / 2, 0);
          return [
            bot.reversed.toList(),
            for (int k = 0; k < n; k++) [bot[k], bot[(k + 1) % n], apex],
          ];
        }
        final List<_V3> top = [for (final _V3 q in bot) _V3(q.x, t / 2, q.z)];
        return [
          bot.reversed.toList(),
          top,
          for (int k = 0; k < n; k++) [bot[k], bot[(k + 1) % n], top[(k + 1) % n], top[k]],
        ];
      default:
        const int la = 16, lo = 28;
        _V3 sp(int i, int j) {
          final double th = math.pi * i / la, ph = 2 * math.pi * j / lo;
          return _V3(r * math.sin(th) * math.cos(ph), r * math.cos(th), r * math.sin(th) * math.sin(ph));
        }
        return [
          for (int i = 0; i < la; i++)
            for (int j = 0; j < lo; j++) [sp(i, j), sp(i, j + 1), sp(i + 1, j + 1), sp(i + 1, j)],
        ];
    }
  }

  List<String> get facts {
    switch (_i) {
      case 0:
        return ['V = s³ = ${_f(p * p * p)}', 'Lp = 6s² = ${_f(6 * p * p)}', '12 rusuk · 8 titik sudut · 6 sisi'];
      case 1:
        return ['V = p × l × t = ${_f(p * l * t)}', 'Lp = 2(pl + pt + lt) = ${_f(2 * (p * l + p * t + l * t))}', '12 rusuk · 8 titik sudut · 6 sisi'];
      case 2:
        final double s = math.sqrt(math.pow(p / 2, 2) + t * t), la = 0.5 * p * t;
        return ['V = L.alas × tinggi prisma = ${_f(la * l)}', 'Lp = 2·L.alas + K.alas × tinggi = ${_f(2 * la + (p + 2 * s) * l)}', '9 rusuk · 6 titik sudut · 5 sisi'];
      case 3:
        final double ta = math.sqrt(t * t + math.pow(l / 2, 2)), tb = math.sqrt(t * t + math.pow(p / 2, 2));
        return ['V = ⅓ × L.alas × t = ${_f(p * l * t / 3)}', 'Lp = L.alas + 4 segitiga = ${_f(p * l + p * ta + l * tb)}', '8 rusuk · 5 titik sudut · 5 sisi'];
      case 4:
        return ['V = π r² t = ${_f(math.pi * r * r * t)}', 'Lp = 2πr(r + t) = ${_f(2 * math.pi * r * (r + t))}'];
      case 5:
        final double s = math.sqrt(r * r + t * t);
        return ['V = ⅓ π r² t = ${_f(math.pi * r * r * t / 3)}', 'garis pelukis s = √(r² + t²) = ${_f(s)}', 'Lp = πr(r + s) = ${_f(math.pi * r * (r + s))}'];
      default:
        return ['V = ⁴⁄₃ π r³ = ${_f(4 / 3 * math.pi * r * r * r)}', 'Lp = 4πr² = ${_f(4 * math.pi * r * r)}'];
    }
  }

  @override
  Widget build(BuildContext context) => reactive(_build);

  Widget _build(BuildContext context) {
    final List<List<Object>> sliders = switch (_i) {
      0 => [
        ['s', p, (double x) => p = x],
      ],
      1 || 2 || 3 => [
        ['p', p, (double x) => p = x],
        ['l', l, (double x) => l = x],
        ['t', t, (double x) => t = x],
      ],
      _ => [
        ['r', r, (double x) => r = x],
        if (_i != 6) ['t', t, (double x) => t = x],
      ],
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bangun Ruang 3D', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        actions: const [MathGuideButton()],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              children: [
                for (int k = 0; k < names.length; k++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(label: Text(names[k]), selected: k == _i, onSelected: (_) => mutate(() => _i = k)),
                  ),
              ],
            ),
          ),
          Expanded(
            child: GestureDetector(
              onPanStart: (_) => mutate(() => _auto = false),
              onPanUpdate: (d) => mutate(() {
                _yaw += d.delta.dx * 0.01;
                _pitch = (_pitch + d.delta.dy * 0.01).clamp(-1.5, 1.5);
              }),
              child: AnimatedBuilder(
                animation: _spin,
                builder: (_, __) => CustomPaint(
                  size: Size.infinite,
                  painter: _net ? _NetPainter(_i, p, l, t, r) : _SolidPainter(faces(), _yaw + (_auto ? _spin.value * 2 * math.pi : 0), _pitch),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    FilterChip(label: const Text('Jaring-jaring'), selected: _net, onSelected: (v) => mutate(() => _net = v)),
                    const SizedBox(width: 8),
                    FilterChip(label: const Text('Putar otomatis'), selected: _auto, onSelected: (v) => mutate(() => _auto = v)),
                  ],
                ),
                for (final List<Object> s in sliders)
                  Row(
                    children: [
                      SizedBox(
                        width: 30,
                        child: Text(
                          s[0] as String,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontStyle: FontStyle.italic),
                        ),
                      ),
                      Expanded(
                        child: Slider(value: (s[1] as double).clamp(1.0, 8.0).toDouble(), min: 1, max: 8, divisions: 14, onChanged: (x) => mutate(() => (s[2] as void Function(double))(x))),
                      ),
                      SizedBox(width: 32, child: Text(_f(s[1] as double))),
                    ],
                  ),
                for (final String f in facts)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(f, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SolidPainter extends CustomPainter {
  final List<List<_V3>> faces;
  final double yaw, pitch;
  _SolidPainter(this.faces, this.yaw, this.pitch);

  @override
  void paint(Canvas canvas, Size size) {
    double maxR = 1;
    for (final List<_V3> f in faces) {
      for (final _V3 v in f) {
        maxR = math.max(maxR, math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z));
      }
    }
    final double s = math.min(size.width, size.height) * 0.38 / maxR;
    final Offset c = size.center(Offset.zero);
    final double cy = math.cos(yaw), sy = math.sin(yaw), cp = math.cos(pitch), sp = math.sin(pitch);
    List<double> rot(_V3 v) {
      final double x1 = v.x * cy - v.z * sy, z1 = v.x * sy + v.z * cy;
      final double y2 = v.y * cp - z1 * sp, z2 = v.y * sp + z1 * cp;
      return [x1, y2, z2];
    }

    final List<(double, Path, double, List<Offset>)> draw = <(double, Path, double, List<Offset>)>[];
    for (final List<_V3> f in faces) {
      final List<List<double>> r = f.map(rot).toList();
      final List<Offset> pts = [for (final List<double> q in r) c + Offset(q[0] * s, -q[1] * s)];
      double depth = 0;
      for (final List<double> q in r) {
        depth += q[2];
      }
      // normal (untuk bayangan)
      final List<double> a = r[0], b = r[1], d = r[r.length - 1];
      final double ux = b[0] - a[0], uy = b[1] - a[1], uz = b[2] - a[2], vx = d[0] - a[0], vy = d[1] - a[1], vz = d[2] - a[2];
      double nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      final double nl = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (nl > 1e-9) {
        nx /= nl;
        ny /= nl;
        nz /= nl;
      }
      final double light = (0.35 + 0.65 * (nx * -0.3 + ny * 0.6 + nz * -0.75).abs()).clamp(0.0, 1.0);
      draw.add((depth / r.length, Path()..addPolygon(pts, true), light, pts));
    }
    draw.sort((a, b) => a.$1.compareTo(b.$1)); // terjauh (z kecil) digambar dulu
    final bool many = faces.length > 40;
    for (final (double, Path, double, List<Offset>) f in draw) {
      canvas.drawPath(f.$2, Paint()..color = Color.lerp(const Color(0xFF312E81), const Color(0xFFC7D2FE), f.$3)!.withOpacity(0.94));
      if (!many) {
        canvas.drawPath(
          f.$2,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = LabSoft.dark ? const Color(0xFFA5B4FC) : const Color(0xFF3730A3),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SolidPainter o) => true;
}

class _NetPainter extends CustomPainter {
  final int i;
  final double p, l, t, r;
  _NetPainter(this.i, this.p, this.l, this.t, this.r);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint fill = Paint()..color = _kMath.withOpacity(0.25);
    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF4F46E5);
    final List<Path> parts = <Path>[];
    Rect rc(double x, double y, double w, double h) => Rect.fromLTWH(x, y, w, h);
    switch (i) {
      case 0:
      case 1:
        final double a = p, b = i == 0 ? p : l, h = i == 0 ? p : t;
        // salib: alas di tengah, 4 sisi tegak di sekelilingnya, tutup di bawah
        for (final Rect q in [rc(b, 0, a, b), rc(0, b, b, h), rc(b, b, a, h), rc(b + a, b, b, h), rc(2 * b + a, b, a, h), rc(b, b + h, a, b)]) {
          parts.add(Path()..addRect(q));
        }
        break;
      case 2:
        final double s = math.sqrt(math.pow(p / 2, 2) + t * t);
        double x = 0;
        for (final double w in [s, p, s]) {
          parts.add(Path()..addRect(rc(x, t, w, l)));
          x += w;
        }
        parts.add(Path()..addPolygon([Offset(s, t), Offset(s + p, t), Offset(s + p / 2, 0)], true));
        parts.add(Path()..addPolygon([Offset(s, t + l), Offset(s + p, t + l), Offset(s + p / 2, 2 * t + l)], true));
        break;
      case 3:
        final double ta = math.sqrt(t * t + math.pow(l / 2, 2)), tb = math.sqrt(t * t + math.pow(p / 2, 2));
        final double ox = tb, oy = ta;
        parts.add(Path()..addRect(rc(ox, oy, p, l)));
        parts.add(Path()..addPolygon([Offset(ox, oy), Offset(ox + p, oy), Offset(ox + p / 2, 0)], true));
        parts.add(Path()..addPolygon([Offset(ox, oy + l), Offset(ox + p, oy + l), Offset(ox + p / 2, oy + l + ta)], true));
        parts.add(Path()..addPolygon([Offset(ox, oy), Offset(ox, oy + l), Offset(0, oy + l / 2)], true));
        parts.add(Path()..addPolygon([Offset(ox + p, oy), Offset(ox + p, oy + l), Offset(ox + p + tb, oy + l / 2)], true));
        break;
      case 4:
        final double w = 2 * math.pi * r;
        parts.add(Path()..addRect(rc(0, 2 * r, w, t)));
        parts.add(Path()..addOval(Rect.fromCircle(center: Offset(w / 2, r), radius: r)));
        parts.add(Path()..addOval(Rect.fromCircle(center: Offset(w / 2, 3 * r + t), radius: r)));
        break;
      case 5:
        final double s = math.sqrt(r * r + t * t), ang = 2 * math.pi * r / s;
        final Offset o = Offset(s, 0);
        parts.add(
          Path()
            ..moveTo(o.dx, o.dy)
            ..arcTo(Rect.fromCircle(center: o, radius: s), math.pi / 2 - ang / 2, ang, false)
            ..close(),
        );
        parts.add(Path()..addOval(Rect.fromCircle(center: Offset(s, s + r), radius: r)));
        break;
      default:
        final TextPainter tp = TextPainter(
          text: const TextSpan(
            text: 'Bola tidak memiliki jaring-jaring\n(permukaannya melengkung ke segala arah).',
            style: TextStyle(color: Colors.grey, fontSize: 15),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: size.width - 40);
        tp.paint(canvas, size.center(Offset.zero) - Offset(tp.width / 2, tp.height / 2));
        return;
    }
    Rect b = parts.first.getBounds();
    for (final Path q in parts) {
      b = b.expandToInclude(q.getBounds());
    }
    final double k = math.min((size.width - 40) / b.width, (size.height - 40) / b.height);
    canvas.save();
    canvas.translate(size.width / 2 - b.center.dx * k, size.height / 2 - b.center.dy * k);
    canvas.scale(k);
    line.strokeWidth = 2 / k;
    for (final Path q in parts) {
      canvas.drawPath(q, fill);
      canvas.drawPath(q, line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NetPainter o) => true;
}

// ============================================================================
// TRANSFORMASI GEOMETRI
// ============================================================================
class TransformPage extends StatefulWidget {
  const TransformPage({super.key});
  @override
  State<TransformPage> createState() => _TransformPageState();
}

class _TransformPageState extends State<TransformPage> with ReactiveState<TransformPage> {
  static const List<String> kinds = ['Translasi', 'Refleksi', 'Rotasi', 'Dilatasi'];
  static const List<String> mirrors = ['sumbu x', 'sumbu y', 'y = x', 'y = −x', 'titik O'];
  int _k = 0, _mirror = 0;
  double a = 3, b = 2, ang = 90, kf = 2, prog = 1;
  final List<Offset> tri = const [Offset(1, 1), Offset(4, 1), Offset(2, 3)];

  Offset _map(Offset p) {
    switch (_k) {
      case 0:
        return p + Offset(a, b);
      case 1:
        return switch (_mirror) {
          0 => Offset(p.dx, -p.dy),
          1 => Offset(-p.dx, p.dy),
          2 => Offset(p.dy, p.dx),
          3 => Offset(-p.dy, -p.dx),
          _ => -p,
        };
      case 2:
        final double t = ang * math.pi / 180;
        return Offset(p.dx * math.cos(t) - p.dy * math.sin(t), p.dx * math.sin(t) + p.dy * math.cos(t));
      default:
        return p * kf;
    }
  }

  Offset _at(Offset p) {
    if (_k == 2) {
      final double t = ang * prog * math.pi / 180;
      return Offset(p.dx * math.cos(t) - p.dy * math.sin(t), p.dx * math.sin(t) + p.dy * math.cos(t));
    }
    return Offset.lerp(p, _map(p), prog)!;
  }

  String get rule => switch (_k) {
    0 => 'T(${_f(a)}, ${_f(b)}): (x, y) → (x + ${_f(a)}, y + ${_f(b)})',
    1 => switch (_mirror) {
      0 => '(x, y) → (x, −y)   matriks [1 0; 0 −1]',
      1 => '(x, y) → (−x, y)   matriks [−1 0; 0 1]',
      2 => '(x, y) → (y, x)   matriks [0 1; 1 0]',
      3 => '(x, y) → (−y, −x)   matriks [0 −1; −1 0]',
      _ => '(x, y) → (−x, −y)',
    },
    2 => 'R(O, ${_f(ang, 0)}°): x′ = x cos θ − y sin θ, y′ = x sin θ + y cos θ',
    _ => 'D(O, ${_f(kf)}): (x, y) → (${_f(kf)}x, ${_f(kf)}y)',
  };

  @override
  Widget build(BuildContext context) => reactive(_build);

  Widget _build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transformasi Geometri', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        actions: const [MathGuideButton()],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              children: [
                for (int k = 0; k < kinds.length; k++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(label: Text(kinds[k]), selected: k == _k, onSelected: (_) => mutate(() => _k = k)),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: CustomPaint(
                size: Size.infinite,
                painter: _GridPolyPainter(tri, [for (final Offset q in tri) _at(q)], mirror: _k == 1 ? _mirror : -1),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_k == 0) ...[_sl('a', a, -6, 6, (v) => a = v), _sl('b', b, -6, 6, (v) => b = v)],
                if (_k == 1)
                  Wrap(
                    spacing: 6,
                    children: [for (int m = 0; m < mirrors.length; m++) ChoiceChip(label: Text(mirrors[m]), selected: m == _mirror, onSelected: (_) => mutate(() => _mirror = m))],
                  ),
                if (_k == 2) _sl('θ', ang, -180, 180, (v) => ang = v),
                if (_k == 3) _sl('k', kf, -3, 3, (v) => kf = v),
                _sl('animasi', prog, 0, 1, (v) => prog = v),
                Text(rule, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                const SizedBox(height: 4),
                Text(['A', 'B', 'C'].asMap().entries.map((e) => "${e.value}(${_f(tri[e.key].dx)}, ${_f(tri[e.key].dy)}) → ${e.value}′(${_f(_map(tri[e.key]).dx)}, ${_f(_map(tri[e.key]).dy)})").join('   ')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sl(String n, double v, double min, double max, void Function(double) on) => Row(
    children: [
      SizedBox(
        width: 64,
        child: Text(n, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      Expanded(
        child: Slider(value: v.clamp(min, max).toDouble(), min: min, max: max, onChanged: (x) => mutate(() => on(x))),
      ),
      SizedBox(width: 44, child: Text(_f(v, 1), textAlign: TextAlign.right)),
    ],
  );
}

class _GridPolyPainter extends CustomPainter {
  final List<Offset> a, b;
  final int mirror;
  final List<List<Offset>> vectors; // [ekor, ujung] untuk halaman vektor
  _GridPolyPainter(this.a, this.b, {this.mirror = -1, this.vectors = const []});

  static double unitFor(Size s) => math.min(s.width, s.height) / 20;

  @override
  void paint(Canvas canvas, Size size) {
    final double u = unitFor(size);
    final Offset c = size.center(Offset.zero);
    Offset p(Offset q) => c + Offset(q.dx * u, -q.dy * u);
    final Paint g = Paint()..color = Colors.grey.withOpacity(0.18);
    for (int k = -30; k <= 30; k++) {
      canvas.drawLine(p(Offset(k.toDouble(), -30)), p(Offset(k.toDouble(), 30)), g);
      canvas.drawLine(p(Offset(-30, k.toDouble())), p(Offset(30, k.toDouble())), g);
    }
    final Paint ax = Paint()
      ..color = Colors.grey
      ..strokeWidth = 1.6;
    canvas.drawLine(Offset(0, c.dy), Offset(size.width, c.dy), ax);
    canvas.drawLine(Offset(c.dx, 0), Offset(c.dx, size.height), ax);
    if (mirror >= 0 && mirror <= 3) {
      final Paint mp = Paint()
        ..color = Colors.purple
        ..strokeWidth = 2;
      final List<Offset> l = switch (mirror) {
        0 => [const Offset(-30, 0), const Offset(30, 0)],
        1 => [const Offset(0, -30), const Offset(0, 30)],
        2 => [const Offset(-30, -30), const Offset(30, 30)],
        _ => [const Offset(-30, 30), const Offset(30, -30)],
      };
      canvas.drawLine(p(l[0]), p(l[1]), mp);
    }
    void poly(List<Offset> q, Color col, String suffix) {
      if (q.isEmpty) return;
      final Path path = Path()..addPolygon(q.map(p).toList(), true);
      canvas.drawPath(path, Paint()..color = col.withOpacity(0.25));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = col,
      );
      for (int k = 0; k < q.length; k++) {
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: '${String.fromCharCode(65 + k)}$suffix',
            style: TextStyle(color: col, fontWeight: FontWeight.w700),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, p(q[k]) + const Offset(4, -18));
      }
    }

    poly(a, const Color(0xFF3B82F6), '');
    poly(b, const Color(0xFFEF4444), '′');
    for (final List<Offset> v in vectors) {
      final Offset s = p(v[0]), e = p(v[1]);
      final Color col = v.length > 2 ? Color(v[2].dx.toInt()) : _kMath;
      canvas.drawLine(
        s,
        e,
        Paint()
          ..color = col
          ..strokeWidth = 3,
      );
      final Offset d = e - s;
      if (d.distance > 1) {
        final Offset n = d / d.distance;
        final Offset perp = Offset(-n.dy, n.dx);
        canvas.drawPath(Path()..addPolygon([e, e - n * 14 + perp * 6, e - n * 14 - perp * 6], true), Paint()..color = col);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GridPolyPainter o) => true;
}

// ============================================================================
// VEKTOR & RESULTAN
// ============================================================================
class VectorPage extends StatefulWidget {
  const VectorPage({super.key});
  @override
  State<VectorPage> createState() => _VectorPageState();
}

class _VectorPageState extends State<VectorPage> with ReactiveState<VectorPage> {
  Offset u = const Offset(4, 2), v = const Offset(1, 5);
  int _mode = 0; // 0 = u+v, 1 = u−v
  int? _drag;
  Size _size = Size.zero;

  Offset _toUnits(Offset local) {
    final double un = _GridPolyPainter.unitFor(_size);
    final Offset c = _size.center(Offset.zero);
    return Offset(((local.dx - c.dx) / un).roundToDouble(), (-(local.dy - c.dy) / un).roundToDouble());
  }

  @override
  Widget build(BuildContext context) => reactive(_build);

  Widget _build(BuildContext context) {
    final Offset r = _mode == 0 ? u + v : u - v;
    final double dot = u.dx * v.dx + u.dy * v.dy;
    final double ang = (u.distance == 0 || v.distance == 0) ? 0 : math.acos((dot / (u.distance * v.distance)).clamp(-1.0, 1.0)) * 180 / math.pi;
    const Color cu = Color(0xFF3B82F6), cv = Color(0xFF22C55E), cr = Color(0xFFEF4444);
    final List<List<Offset>> vecs = [
      [Offset.zero, u, Offset(cu.value.toDouble(), 0)],
      [_mode == 0 ? u : Offset.zero, _mode == 0 ? u + v : -v, Offset(cv.value.toDouble(), 0)],
      [Offset.zero, r, Offset(cr.value.toDouble(), 0)],
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vektor & Resultan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        actions: const [MathGuideButton()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(
              spacing: 6,
              children: [
                ChoiceChip(label: const Text('u + v'), selected: _mode == 0, onSelected: (_) => mutate(() => _mode = 0)),
                ChoiceChip(label: const Text('u − v'), selected: _mode == 1, onSelected: (_) => mutate(() => _mode = 1)),
              ],
            ),
          ),
          const Text('Seret ujung vektor u (biru) atau v (hijau)', style: TextStyle(color: Colors.grey)),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                _size = Size(c.maxWidth, c.maxHeight);
                return GestureDetector(
                  onPanStart: (d) {
                    final Offset q = _toUnits(d.localPosition);
                    _drag = (q - u).distance <= (q - v).distance ? 0 : 1;
                  },
                  onPanUpdate: (d) => mutate(() {
                    final Offset q = _toUnits(d.localPosition);
                    if (_drag == 0) {
                      u = q;
                    } else {
                      v = q;
                    }
                  }),
                  child: CustomPaint(
                    size: _size,
                    painter: _GridPolyPainter(const [], const [], vectors: vecs),
                  ),
                );
              },
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 18,
              runSpacing: 6,
              children: [
                Text(
                  'u = (${_f(u.dx)}, ${_f(u.dy)})  |u| = ${_f(u.distance)}',
                  style: const TextStyle(color: cu, fontWeight: FontWeight.w600),
                ),
                Text(
                  'v = (${_f(v.dx)}, ${_f(v.dy)})  |v| = ${_f(v.distance)}',
                  style: const TextStyle(color: cv, fontWeight: FontWeight.w600),
                ),
                Text(
                  '${_mode == 0 ? 'u + v' : 'u − v'} = (${_f(r.dx)}, ${_f(r.dy)})  |r| = ${_f(r.distance)}',
                  style: const TextStyle(color: cr, fontWeight: FontWeight.w600),
                ),
                Text('u · v = ${_f(dot)}   sudut = ${_f(ang, 1)}°', style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// STATISTIK & DIAGRAM DATA
// ============================================================================
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> with ReactiveState<StatsPage> {
  final TextEditingController _t = TextEditingController(text: '75, 80, 65, 90, 85, 80, 70, 95, 80, 60, 75, 85');
  int _chart = 0; // 0 batang frekuensi, 1 histogram, 2 lingkaran

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  List<double> get data => _t.text.split(RegExp(r'[,;\s]+')).map((e) => double.tryParse(e.replaceAll(',', '.'))).whereType<double>().toList();

  double _q(List<double> s, double p) {
    final double pos = (s.length - 1) * p;
    final int lo = pos.floor(), hi = pos.ceil();
    return s[lo] + (s[hi] - s[lo]) * (pos - lo);
  }

  @override
  Widget build(BuildContext context) => reactive(_build);

  Widget _build(BuildContext context) {
    final List<double> d = data;
    final List<double> s = List<double>.from(d)..sort();
    final Map<double, int> freq = <double, int>{};
    for (final double x in d) {
      freq[x] = (freq[x] ?? 0) + 1;
    }
    final int maxF = freq.values.fold<int>(0, math.max);
    final List<double> modes = [
      for (final MapEntry<double, int> e in freq.entries)
        if (e.value == maxF && maxF > 1) e.key,
    ];
    final double mean = d.isEmpty ? double.nan : d.reduce((a, b) => a + b) / d.length;
    final double variance = d.isEmpty ? double.nan : d.map((x) => (x - mean) * (x - mean)).reduce((a, b) => a + b) / d.length;
    final List<List<String>> facts = d.isEmpty
        ? []
        : [
            ['Banyak data (n)', '${d.length}'],
            ['Rata-rata (mean)', _f(mean)],
            ['Median', _f(_q(s, 0.5))],
            ['Modus', modes.isEmpty ? 'tidak ada' : modes.map((m) => _f(m)).join(', ')],
            ['Minimum · Maksimum', '${_f(s.first)} · ${_f(s.last)}'],
            ['Jangkauan', _f(s.last - s.first)],
            ['Kuartil Q1 · Q3', '${_f(_q(s, 0.25))} · ${_f(_q(s, 0.75))}'],
            ['Ragam (varians)', _f(variance)],
            ['Simpangan baku', _f(math.sqrt(variance))],
          ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistik & Diagram Data', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        actions: const [MathGuideButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const MathGuideCard(),
          const SizedBox(height: 12),
          TextField(
            controller: _t,
            maxLines: 2,
            onChanged: (_) => mutate(() {}),
            decoration: const InputDecoration(labelText: 'Data (pisahkan dengan koma atau spasi)'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              ActionChip(label: const Text('Nilai ulangan'), onPressed: () => mutate(() => _t.text = '75, 80, 65, 90, 85, 80, 70, 95, 80, 60, 75, 85')),
              ActionChip(label: const Text('Tinggi badan (cm)'), onPressed: () => mutate(() => _t.text = '150 155 158 160 160 162 163 165 165 165 168 170 172 175')),
              ActionChip(label: const Text('Data acak'), onPressed: () => mutate(() => _t.text = List<int>.generate(20, (_) => 50 + math.Random().nextInt(50)).join(', '))),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Batang')),
              ButtonSegment(value: 1, label: Text('Histogram')),
              ButtonSegment(value: 2, label: Text('Lingkaran')),
            ],
            selected: {_chart},
            onSelectionChanged: (v) => mutate(() => _chart = v.first),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 240,
            child: d.isEmpty ? const Center(child: Text('Masukkan data angka')) : CustomPaint(size: Size.infinite, painter: _ChartPainter(_chart, s, freq)),
          ),
          const SizedBox(height: 12),
          for (final List<String> f in facts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(f[0], style: const TextStyle(color: Colors.grey)),
                  ),
                  Text(f[1], style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  final int kind;
  final List<double> sorted;
  final Map<double, int> freq;
  _ChartPainter(this.kind, this.sorted, this.freq);

  @override
  void paint(Canvas canvas, Size size) {
    final List<double> keys = freq.keys.toList()..sort();
    if (kind == 2) {
      final Offset c = size.center(Offset.zero);
      final double r = math.min(size.width, size.height) / 2 - 10;
      double a = -math.pi / 2;
      final int n = sorted.length;
      for (int i = 0; i < keys.length; i++) {
        final double sw = 2 * math.pi * freq[keys[i]]! / n;
        canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, sw, true, Paint()..color = ProGraphRenderer.palette[i % ProGraphRenderer.palette.length]);
        final Offset lp = c + Offset(math.cos(a + sw / 2), math.sin(a + sw / 2)) * r * 0.66;
        _txt(canvas, _f(keys[i]), lp, Colors.white);
        a += sw;
      }
      return;
    }
    List<String> labels;
    List<int> vals;
    if (kind == 0) {
      labels = keys.map((k) => _f(k)).toList();
      vals = keys.map((k) => freq[k]!).toList();
    } else {
      final int k = math.max(1, (1 + 3.3 * math.log(sorted.length) / math.ln10).round());
      final double lo = sorted.first, hi = sorted.last, w = math.max(1e-9, (hi - lo) / k);
      vals = List<int>.filled(k, 0);
      for (final double x in sorted) {
        vals[math.min(k - 1, ((x - lo) / w).floor())]++;
      }
      labels = [for (int i = 0; i < k; i++) '${_f(lo + i * w, 0)}–${_f(lo + (i + 1) * w, 0)}'];
    }
    final int maxV = vals.fold<int>(1, math.max);
    final double bw = (size.width - 30) / vals.length;
    for (int i = 0; i < vals.length; i++) {
      final double h = (size.height - 40) * vals[i] / maxV;
      final Rect r = Rect.fromLTWH(30 + i * bw + (kind == 0 ? bw * 0.15 : 0), size.height - 22 - h, kind == 0 ? bw * 0.7 : bw - 1, h);
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), Paint()..color = ProGraphRenderer.palette[i % ProGraphRenderer.palette.length]);
      _txt(canvas, '${vals[i]}', Offset(r.center.dx, r.top - 10), LabSoft.sub);
      if (vals.length <= 14) _txt(canvas, labels[i], Offset(r.center.dx, size.height - 10), LabSoft.sub, size: 10);
    }
    canvas.drawLine(Offset(28, size.height - 22), Offset(size.width, size.height - 22), Paint()..color = Colors.grey);
  }

  void _txt(Canvas c, String t, Offset at, Color col, {double size = 11.5}) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(color: col, fontSize: size, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _ChartPainter o) => true;
}

// ============================================================================
// PELUANG & SIMULASI ACAK
// ============================================================================
class ProbabilityPage extends StatefulWidget {
  const ProbabilityPage({super.key});
  @override
  State<ProbabilityPage> createState() => _ProbabilityPageState();
}

class _ProbabilityPageState extends State<ProbabilityPage> with ReactiveState<ProbabilityPage> {
  static const List<String> kinds = ['Koin', 'Dadu', 'Jumlah 2 dadu', 'Bola dalam kantong'];
  int _k = 0;
  final math.Random _r = math.Random();
  late List<int> _count = List<int>.filled(_outcomes.length, 0);
  final List<String> _last = <String>[];
  int _red = 3, _blue = 2, _green = 1;

  List<String> get _outcomes => switch (_k) {
    0 => ['Angka', 'Gambar'],
    1 => ['1', '2', '3', '4', '5', '6'],
    2 => [for (int s = 2; s <= 12; s++) '$s'],
    _ => ['Merah', 'Biru', 'Hijau'],
  };

  List<double> get _theory {
    switch (_k) {
      case 0:
        return [0.5, 0.5];
      case 1:
        return List<double>.filled(6, 1 / 6);
      case 2:
        return [for (int s = 2; s <= 12; s++) (6 - (s - 7).abs()) / 36];
      default:
        final int n = _red + _blue + _green;
        return [_red / n, _blue / n, _green / n];
    }
  }

  void _run(int times) {
    mutate(() {
      for (int i = 0; i < times; i++) {
        int o;
        switch (_k) {
          case 0:
            o = _r.nextInt(2);
            break;
          case 1:
            o = _r.nextInt(6);
            break;
          case 2:
            o = _r.nextInt(6) + _r.nextInt(6);
            break;
          default:
            final int n = _red + _blue + _green, x = _r.nextInt(n);
            o = x < _red ? 0 : (x < _red + _blue ? 1 : 2);
        }
        _count[o]++;
        if (times <= 10) _last.insert(0, _outcomes[o]);
      }
      if (_last.length > 20) _last.removeRange(20, _last.length);
    });
  }

  void _reset() => mutate(() {
    _count = List<int>.filled(_outcomes.length, 0);
    _last.clear();
  });

  @override
  Widget build(BuildContext context) => reactive(_build);

  Widget _build(BuildContext context) {
    final int total = _count.fold<int>(0, (a, b) => a + b);
    final List<double> th = _theory;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Peluang & Simulasi Acak', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        actions: const [MathGuideButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const MathGuideCard(),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            children: [
              for (int k = 0; k < kinds.length; k++)
                ChoiceChip(
                  label: Text(kinds[k]),
                  selected: k == _k,
                  onSelected: (_) {
                    _k = k;
                    _reset();
                  },
                ),
            ],
          ),
          if (_k == 3)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 10,
                children: [
                  for (final List<Object> b in [
                    ['Merah', _red, (int v) => _red = v],
                    ['Biru', _blue, (int v) => _blue = v],
                    ['Hijau', _green, (int v) => _green = v],
                  ])
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${b[0]}: '),
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: (b[1] as int) > 0
                              ? () {
                                  (b[2] as void Function(int))((b[1] as int) - 1);
                                  _reset();
                                }
                              : null,
                        ),
                        Text('${b[1]}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () {
                            (b[2] as void Function(int))((b[1] as int) + 1);
                            _reset();
                          },
                        ),
                      ],
                    ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final int n in [1, 10, 100, 1000]) FilledButton(onPressed: () => _run(n), child: Text('${n}×')),
              OutlinedButton.icon(onPressed: _reset, icon: const Icon(Icons.restart_alt_rounded), label: const Text('Ulang')),
            ],
          ),
          if (_last.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Hasil terakhir: ${_last.take(10).join(', ')}', style: const TextStyle(color: Colors.grey)),
            ),
          const SizedBox(height: 12),
          Text('Percobaan: $total', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 8),
          for (int i = 0; i < _outcomes.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(_outcomes[i], style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  Expanded(
                    child: Stack(
                      children: [
                        Container(
                          height: 22,
                          decoration: BoxDecoration(color: Colors.grey.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                        ),
                        FractionallySizedBox(
                          widthFactor: total == 0 ? 0 : (_count[i] / total).clamp(0.0, 1.0),
                          child: Container(
                            height: 22,
                            decoration: BoxDecoration(color: ProGraphRenderer.palette[i % 8], borderRadius: BorderRadius.circular(6)),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          bottom: 0,
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: th[i].clamp(0.0, 1.0),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Container(width: 2, height: 22, color: LabSoft.ink(Colors.blueGrey)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 120, child: Text('  ${total == 0 ? '—' : _f(_count[i] / total, 3)}  (teori ${_f(th[i], 3)})', style: const TextStyle(fontSize: 12))),
                ],
              ),
            ),
          const SizedBox(height: 10),
          const Text('Garis tegak = peluang teoretis. Semakin banyak percobaan, frekuensi relatif semakin mendekati peluang teoretis (hukum bilangan besar).', style: TextStyle(color: Colors.grey, height: 1.4)),
        ],
      ),
    );
  }
}
