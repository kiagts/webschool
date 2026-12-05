// ============================================================================
// LAB KIMIA — ALAT TAMBAHAN (materi bawaan: tabel_periodik, molekul_3d, penyetaraan)
// Memakai data dari aplikasi papan tulis: ChemistryData (118 unsur),
// MoleculeGeometry (bentuk molekul VSEPR), ChemicalBalancer (penyetara reaksi).
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'lab_home.dart';
import 'wb/theme/lab_controls.dart';
import 'wb/utils/chem/molecule_geometry.dart';
import 'wb/utils/math/subject_data.dart';

Color _argb(int v) => Color(v);

// ============================================================================
// TABEL PERIODIK & KONFIGURASI ELEKTRON
// ============================================================================
class PeriodicTablePage extends StatefulWidget {
  const PeriodicTablePage({super.key});
  @override
  State<PeriodicTablePage> createState() => _PeriodicTablePageState();
}

class _PeriodicTablePageState extends State<PeriodicTablePage> with ReactiveState<PeriodicTablePage> {
  ChemElement _sel = ChemistryData.elements[5]; // karbon
  String _query = '';

  Color _cat(ChemElement e) => _argb(ChemistryData.categoryColors[e.category] ?? 0xFF94A3B8);

  @override
  Widget build(BuildContext context) => reactive(_build);

  Widget _build(BuildContext context) {
    final String q = _query.trim().toLowerCase();
    return Scaffold(
      appBar: AppBar(title: const Text('Tabel Periodik & Konfigurasi Elektron', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
      body: LayoutBuilder(builder: (context, c) {
        final bool wide = c.maxWidth >= 900;
        final double cell = ((wide ? c.maxWidth - 340 : c.maxWidth) - 24) / 18;
        final Widget table = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: math.max(cell, 34.0) * 18,
            height: math.max(cell, 34.0) * 10 + 14,
            child: Stack(children: [
              for (final ChemElement e in ChemistryData.elements) _tile(e, math.max(cell, 34.0), q),
            ]),
          ),
        );
        final Widget info = _info();
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Cari unsur: nama, simbol, atau nomor atom'),
              onChanged: (v) => mutate(() => _query = v),
            ),
          ),
          Expanded(
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: table), SizedBox(width: 320, child: SingleChildScrollView(padding: const EdgeInsets.all(12), child: info))])
                : ListView(children: [table, Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 20), child: info)]),
          ),
        ]);
      }),
    );
  }

  Widget _tile(ChemElement e, double s, String q) {
    final List<int> pos = e.gridPosition;
    final bool match = q.isEmpty || e.name.toLowerCase().contains(q) || e.symbol.toLowerCase() == q || '${e.z}' == q;
    final bool sel = e.z == _sel.z;
    final Color c = _cat(e);
    return Positioned(
      left: pos[1] * s,
      top: pos[0] * s + (pos[0] >= 8 ? 14 : 0),
      width: s - 2,
      height: s - 2,
      child: Opacity(
        opacity: match ? 1 : 0.18,
        child: Material(
          color: sel ? c : LabSoft.tint(c, 0.35),
          borderRadius: BorderRadius.circular(8),
          elevation: sel ? 4 : 0,
          shadowColor: c.withOpacity(0.5),
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => mutate(() => _sel = e),
            child: Container(
              padding: const EdgeInsets.all(2),
              child: FittedBox(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${e.z}', style: TextStyle(fontSize: 8, color: sel ? Colors.white : LabSoft.sub)),
                  Text(e.symbol, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: sel ? Colors.white : LabSoft.ink(c))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _info() {
    final ChemElement e = _sel;
    final Color c = _cat(e);
    final String conf = e.electronConfiguration;
    final String full = ChemistryData.electronConfiguration(e.z, useNobleCore: false);
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 120, child: Text(k, style: TextStyle(color: LabSoft.sub, fontSize: 12.5))),
            Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: LabSoft.card(c, tint: 0.10, radius: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(14)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${e.z}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
              Text(e.symbol, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              Text(e.category, style: TextStyle(color: c, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        row('Massa atom (Ar)', e.mass.toStringAsFixed(e.mass >= 100 ? 1 : 3)),
        row('Periode', '${e.period}'),
        row('Golongan', e.golonganLabel),
        if (e.valenceElectrons != null) row('Elektron valensi', '${e.valenceElectrons}'),
        row('Konfigurasi', conf),
        if (full != conf) row('Lengkap', full),
        const SizedBox(height: 12),
        const Text('Model kulit atom (Bohr)', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        AspectRatio(aspectRatio: 1, child: CustomPaint(painter: _BohrPainter(e.z, c))),
      ]),
    );
  }
}

class _BohrPainter extends CustomPainter {
  final int z;
  final Color color;
  _BohrPainter(this.z, this.color);

  static List<int> shells(int z) {
    const List<int> cap = [2, 8, 18, 32, 32, 18, 8];
    final List<int> out = <int>[];
    // pengisian sederhana per kulit sesuai urutan Aufbau (cukup untuk visual)
    final String full = ChemistryData.electronConfiguration(z, useNobleCore: false);
    final List<int> n = List<int>.filled(7, 0);
    for (final RegExpMatch m in RegExp(r'(\d)([spdf])([⁰¹²³⁴⁵⁶⁷⁸⁹]+)').allMatches(full)) {
      final int sh = int.parse(m.group(1)!);
      const String sup = '⁰¹²³⁴⁵⁶⁷⁸⁹';
      final int cnt = int.parse(m.group(3)!.split('').map((c) => sup.indexOf(c)).join());
      if (sh >= 1 && sh <= 7) n[sh - 1] += cnt;
    }
    for (int i = 0; i < 7; i++) {
      if (n[i] > 0) out.add(math.min(n[i], cap[i]));
    }
    return out.isEmpty ? [z] : out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double r = size.shortestSide / 2;
    final List<int> sh = shells(z);
    final double step = (r - 18) / math.max(1, sh.length);
    canvas.drawCircle(c, 14, Paint()..color = color);
    final TextPainter tp = TextPainter(text: TextSpan(text: '+$z', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    for (int i = 0; i < sh.length; i++) {
      final double rr = 18 + step * (i + 1) - step * 0.3;
      canvas.drawCircle(c, rr, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.grey.shade400);
      for (int k = 0; k < sh[i]; k++) {
        final double a = -math.pi / 2 + k * 2 * math.pi / sh[i];
        canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * rr, 3.6, Paint()..color = const Color(0xFF2563EB));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BohrPainter o) => o.z != z;
}

// ============================================================================
// BENTUK MOLEKUL 3D (diputar dengan jari)
// ============================================================================
class Molecule3DPage extends StatefulWidget {
  const Molecule3DPage({super.key});
  @override
  State<Molecule3DPage> createState() => _Molecule3DPageState();
}

class _Molecule3DPageState extends State<Molecule3DPage> with SingleTickerProviderStateMixin, ReactiveState<Molecule3DPage> {
  static const List<List<String>> presets = [
    ['H2O', 'Bengkok (V)'],
    ['CO2', 'Linear'],
    ['NH3', 'Piramida trigonal'],
    ['CH4', 'Tetrahedral'],
    ['H2O2', 'Hidrogen peroksida'],
    ['SO2', 'Bengkok'],
    ['HNO3', 'Asam nitrat'],
    ['H2SO4', 'Asam sulfat'],
    ['C2H5OH', 'Etanol'],
    ['CH3COOH', 'Asam asetat'],
    ['C3H8', 'Propana'],
    ['C6H12O6', 'Glukosa'],
    ['NaCl', 'Kristal ionik'],
  ];
  final TextEditingController _txt = TextEditingController(text: 'H2O');
  MolModel? _mol = MoleculeGeometry.build('H2O');
  double _yaw = 0.6, _pitch = -0.3, _zoom = 1;
  bool _auto = true;
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  // sudut putar otomatis, mengikuti kecepatan animasi pilihan siswa
  double _autoYaw = 0, _spinLast = 0;

  @override
  void initState() {
    super.initState();
    _spin.addListener(_onSpin);
  }

  void _onSpin() {
    final double v = _spin.value;
    double d = v - _spinLast;
    if (d < 0) d += 1;
    _spinLast = v;
    if (_auto) _autoYaw = (_autoYaw + d * (2 * math.pi / 12) * LabSpeed.v) % (2 * math.pi);
  }

  @override
  void dispose() {
    _spin.removeListener(_onSpin);
    _spin.dispose();
    _txt.dispose();
    super.dispose();
  }

  void _load(String f) {
    mutate(() {
      _txt.text = f;
      _mol = MoleculeGeometry.build(f.trim());
    });
  }

  @override
  Widget build(BuildContext context) => reactive(_build);

  Widget _build(BuildContext context) {
    final MolModel? m = _mol;
    return Scaffold(
      appBar: AppBar(title: const Text('Bentuk Molekul 3D', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _txt,
                decoration: const InputDecoration(hintText: 'Rumus molekul, mis. H2O, CH4, C6H12O6'),
                onSubmitted: _load,
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: () => _load(_txt.text), child: const Text('Tampilkan')),
          ]),
        ),
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), children: [
            for (final List<String> p in presets)
              Padding(padding: const EdgeInsets.only(right: 6), child: ActionChip(label: Text('${ChemistryData.prettyFormula(p[0])} · ${p[1]}', style: const TextStyle(fontSize: 12)), onPressed: () => _load(p[0]))),
          ]),
        ),
        Expanded(
          child: Container(
          margin: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: const Color(0xFF0B1120), borderRadius: BorderRadius.circular(26), boxShadow: LabSoft.shadow(const Color(0xFF8B5CF6), 0.22)),
          child: m == null || m.atoms.isEmpty
              ? const Center(child: Text('Rumus belum dikenali. Coba H2O, CO2, NH3, CH4, C6H12O6…', style: TextStyle(color: Colors.white70)))
              : GestureDetector(
                  onScaleStart: (_) => mutate(() => _auto = false),
                  onScaleUpdate: (d) => mutate(() {
                    _yaw += d.focalPointDelta.dx * 0.01;
                    _pitch = (_pitch + d.focalPointDelta.dy * 0.01).clamp(-1.5, 1.5);
                    if (d.scale != 1) _zoom = (_zoom * (1 + (d.scale - 1) * 0.08)).clamp(0.4, 3.0);
                  }),
                  child: AnimatedBuilder(
                    animation: _spin,
                    builder: (_, __) => CustomPaint(size: Size.infinite, painter: _MolPainter(m, _yaw + _autoYaw, _pitch, _zoom)),
                  ),
                ),
          ),
        ),
        if (m != null && m.atoms.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            padding: const EdgeInsets.all(14),
            decoration: LabSoft.card(const Color(0xFF8B5CF6), radius: 20),
            child: Wrap(spacing: 14, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(ChemistryData.prettyFormula(m.formula), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              Text('${m.atoms.length} atom · ${m.bonds.length} ikatan${m.ionic ? ' · ionik' : ''}', style: TextStyle(color: LabSoft.sub)),
              Text('Mr ≈ ${ChemistryData.molarMass(m.formula).toStringAsFixed(2)}', style: TextStyle(color: LabSoft.sub)),
              TextButton.icon(onPressed: () => mutate(() => _auto = !_auto), icon: Icon(_auto ? Icons.pause_rounded : Icons.play_arrow_rounded), label: Text(_auto ? 'Henti putar' : 'Putar otomatis')),
              const LabSpeedPill(color: Color(0xFF8B5CF6)),
            ]),
          ),
      ]),
    );
  }
}

class _MolPainter extends CustomPainter {
  final MolModel m;
  final double yaw, pitch, zoom;
  _MolPainter(this.m, this.yaw, this.pitch, this.zoom);

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide / (2.6 * math.max(1.2, m.radius)) * zoom;
    final Offset c = size.center(Offset.zero);
    final double cy = math.cos(yaw), sy = math.sin(yaw), cp = math.cos(pitch), sp = math.sin(pitch);
    final List<List<double>> p = [
      for (final MolAtom a in m.atoms)
        () {
          final double x1 = a.x * cy + a.z * sy, z1 = -a.x * sy + a.z * cy;
          final double y2 = a.y * cp - z1 * sp, z2 = a.y * sp + z1 * cp;
          return [c.dx + x1 * s, c.dy - y2 * s, z2];
        }(),
    ];
    // ikatan
    for (final MolBond b in m.bonds) {
      final Offset a = Offset(p[b.a][0], p[b.a][1]), d = Offset(p[b.b][0], p[b.b][1]);
      final Offset dir = d - a;
      final double len = dir.distance;
      if (len == 0) continue;
      final Offset n = Offset(-dir.dy, dir.dx) / len * 5;
      for (int k = 0; k < b.order; k++) {
        final Offset off = n * (k - (b.order - 1) / 2);
        canvas.drawLine(a + off, d + off, Paint()
          ..color = const Color(0xFFCBD5E1)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round);
      }
    }
    // atom (yang jauh digambar dulu)
    final List<int> order = List<int>.generate(m.atoms.length, (i) => i)..sort((a, b) => p[a][2].compareTo(p[b][2]));
    for (final int i in order) {
      final MolAtom a = m.atoms[i];
      final double r = AtomStyle.radius(a.el) * s * 0.62 * (1 + p[i][2] * 0.04);
      final Offset o = Offset(p[i][0], p[i][1]);
      final Color col = Color(AtomStyle.color(a.el));
      canvas.drawCircle(o, r, Paint()..shader = RadialGradient(colors: [Color.lerp(col, Colors.white, 0.55)!, col, Color.lerp(col, Colors.black, 0.45)!], stops: const [0, 0.55, 1], center: const Alignment(-0.35, -0.4)).createShader(Rect.fromCircle(center: o, radius: r)));
      final TextPainter tp = TextPainter(
        text: TextSpan(text: a.el + a.charge, style: TextStyle(color: col.computeLuminance() > 0.5 ? Colors.black : Colors.white, fontSize: math.max(9.0, r * 0.6), fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _MolPainter o) => true;
}

// ============================================================================
// PENYETARAAN PERSAMAAN REAKSI
// ============================================================================
class BalancerPage extends StatefulWidget {
  const BalancerPage({super.key});
  @override
  State<BalancerPage> createState() => _BalancerPageState();
}

class _BalancerPageState extends State<BalancerPage> with ReactiveState<BalancerPage> {
  static const List<String> examples = ['H2 + O2 -> H2O', 'CH4 + O2 -> CO2 + H2O', 'Fe + O2 -> Fe2O3', 'Al + HCl -> AlCl3 + H2', 'C3H8 + O2 -> CO2 + H2O', 'KMnO4 + HCl -> KCl + MnCl2 + Cl2 + H2O', 'Na + H2O -> NaOH + H2', 'CaCO3 + HCl -> CaCl2 + H2O + CO2'];
  final TextEditingController _txt = TextEditingController(text: examples[1]);
  BalanceResult? _r;
  // mode latihan: siswa mengisi koefisien sendiri
  bool _practice = false;
  List<TextEditingController> _coef = <TextEditingController>[];
  bool? _ok;

  @override
  void initState() {
    super.initState();
    _solve();
  }

  @override
  void dispose() {
    _txt.dispose();
    for (final TextEditingController c in _coef) {
      c.dispose();
    }
    super.dispose();
  }

  void _solve() {
    final BalanceResult r = ChemicalBalancer.balance(_txt.text);
    for (final TextEditingController c in _coef) {
      c.dispose();
    }
    mutate(() {
      _r = r;
      _ok = null;
      _coef = [for (int i = 0; i < r.reactants.length + r.products.length; i++) TextEditingController()];
    });
  }

  void _check() {
    final BalanceResult? r = _r;
    if (r == null || r.coefficients.isEmpty) return;
    bool ok = true;
    for (int i = 0; i < r.coefficients.length; i++) {
      final int v = int.tryParse(_coef[i].text.trim().isEmpty ? '1' : _coef[i].text.trim()) ?? -1;
      if (v != r.coefficients[i]) ok = false;
    }
    mutate(() => _ok = ok);
  }

  @override
  Widget build(BuildContext context) => reactive(_build);

  Widget _build(BuildContext context) {
    final BalanceResult? r = _r;
    final List<String> species = r == null ? const [] : [...r.reactants, ...r.products];
    return Scaffold(
      appBar: AppBar(title: const Text('Penyetaraan Persamaan Reaksi', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
          controller: _txt,
          decoration: InputDecoration(
            labelText: 'Persamaan reaksi (pakai -> atau =)',
            suffixIcon: IconButton(icon: const Icon(Icons.auto_fix_high_rounded), onPressed: _solve),
          ),
          onSubmitted: (_) => _solve(),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final String e in examples) ActionChip(label: Text(e, style: const TextStyle(fontSize: 11.5)), onPressed: () {
                _txt.text = e;
                _solve();
              }),
        ]),
        const SizedBox(height: 14),
        SwitchListTile(value: _practice, onChanged: (v) => mutate(() => _practice = v), title: const Text('Mode latihan'), subtitle: const Text('Isi koefisien sendiri, lalu periksa')),
        const SizedBox(height: 8),
        if (r != null && r.error != null)
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.red.withOpacity(0.08), borderRadius: BorderRadius.circular(12)), child: Text(r.error!, style: const TextStyle(color: Colors.red)))
        else if (r != null && _practice) ...[
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 10, children: [
            for (int i = 0; i < species.length; i++) ...[
              if (i == r.reactants.length) const Text('→', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)) else if (i > 0) const Text('+', style: TextStyle(fontSize: 20)),
              SizedBox(width: 46, child: TextField(controller: _coef[i], keyboardType: TextInputType.number, textAlign: TextAlign.center, decoration: const InputDecoration(hintText: '1', contentPadding: EdgeInsets.symmetric(vertical: 10)))),
              Text(ChemistryData.prettyFormula(species[i]), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            ],
          ]),
          const SizedBox(height: 14),
          Row(children: [
            FilledButton.icon(onPressed: _check, icon: const Icon(Icons.fact_check_outlined), label: const Text('Periksa')),
            const SizedBox(width: 10),
            if (_ok != null) Text(_ok! ? 'Tepat! Persamaan sudah setara 🎉' : 'Belum setara, coba hitung atom tiap unsur.', style: TextStyle(fontWeight: FontWeight.w600, color: _ok! ? Colors.green : Colors.red)),
          ]),
          if (_ok == false) TextButton(onPressed: () => mutate(() => _practice = false), child: const Text('Lihat jawaban')),
        ] else if (r != null) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: LabSoft.card(Colors.green, tint: 0.10, radius: 20),
            child: Text(r.balanced, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 12),
          const Text('Jumlah atom tiap unsur', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          _atomTable(r),
          for (final String n in r.notes) Padding(padding: const EdgeInsets.only(top: 6), child: Text('• $n')),
        ],
      ]),
    );
  }

  Widget _atomTable(BalanceResult r) {
    final Map<String, int> left = <String, int>{}, right = <String, int>{};
    for (int i = 0; i < r.reactants.length + r.products.length; i++) {
      final bool isL = i < r.reactants.length;
      final String f = isL ? r.reactants[i] : r.products[i - r.reactants.length];
      final int k = i < r.coefficients.length ? r.coefficients[i] : 1;
      ChemistryData.parseFormula(f).forEach((el, n) {
        final Map<String, int> side = isL ? left : right;
        side[el] = (side[el] ?? 0) + n * k;
      });
    }
    final List<String> els = {...left.keys, ...right.keys}.toList();
    int row = 0;
    return Table(
      columnWidths: const {0: FlexColumnWidth(1), 1: FlexColumnWidth(1), 2: FlexColumnWidth(1)},
      children: [
        TableRow(decoration: BoxDecoration(color: LabSoft.tint(Colors.green, 0.14), borderRadius: const BorderRadius.vertical(top: Radius.circular(12))), children: const [
          Padding(padding: EdgeInsets.all(8), child: Text('Unsur', style: TextStyle(fontWeight: FontWeight.w600))),
          Padding(padding: EdgeInsets.all(8), child: Text('Kiri', style: TextStyle(fontWeight: FontWeight.w600))),
          Padding(padding: EdgeInsets.all(8), child: Text('Kanan', style: TextStyle(fontWeight: FontWeight.w600))),
        ]),
        for (final String e in els)
          TableRow(decoration: BoxDecoration(color: (row++).isEven ? LabSoft.surface : LabSoft.tint(Colors.blueGrey, 0.05)), children: [
            Padding(padding: const EdgeInsets.all(8), child: Text(e)),
            Padding(padding: const EdgeInsets.all(8), child: Text('${left[e] ?? 0}')),
            Padding(padding: const EdgeInsets.all(8), child: Text('${right[e] ?? 0}', style: TextStyle(color: (left[e] ?? 0) == (right[e] ?? 0) ? Colors.green : Colors.red))),
          ]),
      ],
    );
  }
}
