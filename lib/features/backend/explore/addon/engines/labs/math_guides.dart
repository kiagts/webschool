// ============================================================================
// PENJELASAN LAB MATEMATIKA — tujuan, cara pakai, konsep inti, rumus, dan
// tantangan "Coba amati" untuk setiap topik. Ditampilkan sebagai kartu di
// halaman dan lewat tombol "Penjelasan" di header. Tanpa setState.
// ============================================================================

import 'package:material_ui/material_ui.dart';

import 'lab_home.dart';

class MathGuide {
  final String goal;
  final String formula;
  final List<String> howTo;
  final List<String> concepts;
  final List<String> tryThis;
  const MathGuide({required this.goal, this.formula = '', this.howTo = const [], this.concepts = const [], this.tryThis = const []});
}

class MathGuides {
  static const String _pinch = 'Geser dengan satu jari untuk menggeser grafik, cubit dengan dua jari untuk memperbesar.';

  static const Map<String, MathGuide> all = {
    'fungsi_linear': MathGuide(
      goal: 'Memahami pengaruh gradien **m** dan konstanta **c** terhadap garis lurus.',
      formula: 'y = mx + c',
      howTo: ['Geser slider **m** dan **c**, lalu amati perubahan garis.', _pinch],
      concepts: [
        '**m** = gradien = Δy / Δx, yaitu perubahan y setiap x naik 1.',
        'm > 0 garis naik, m < 0 garis turun, m = 0 garis mendatar.',
        '**c** = titik potong dengan sumbu-y, yaitu (0, c).',
        'Dua garis **sejajar** jika gradiennya sama; **tegak lurus** jika m₁ · m₂ = −1.',
      ],
      tryThis: ['Buat garis yang turun dan melalui titik (0, 3).', 'Nilai m berapa yang membuat garis sejajar sumbu-x?', 'Jika m = 2, berapa kenaikan y ketika x naik 3?'],
    ),
    'fungsi_kuadrat': MathGuide(
      goal: 'Melihat hubungan nilai a, b, c dengan bentuk parabola, titik puncak, dan akar-akarnya.',
      formula: 'y = ax² + bx + c   ·   D = b² − 4ac',
      howTo: ['Geser slider **a**, **b**, **c** satu per satu.', 'Perhatikan titik puncak dan titik potong sumbu-x yang ditandai.'],
      concepts: [
        '**a** menentukan arah: a > 0 terbuka ke atas, a < 0 ke bawah. |a| besar → parabola makin sempit.',
        'Sumbu simetri: **x = −b / 2a**. Puncak: (−b/2a, −D/4a).',
        'D > 0 → dua akar (memotong sumbu-x di 2 titik); D = 0 → menyinggung; D < 0 → tidak memotong.',
        '**c** = titik potong dengan sumbu-y.',
      ],
      tryThis: ['Buat parabola yang tepat menyinggung sumbu-x (D = 0).', 'Buat parabola yang tidak memotong sumbu-x sama sekali.', 'Ubah b saja — ke mana titik puncak bergerak?'],
    ),
    'trigonometri': MathGuide(
      goal: 'Memahami amplitudo, periode, dan pergeseran grafik sinus.',
      formula: 'y = a · sin(bx + c) + d',
      howTo: ['Geser slider a, b, c, d dan bandingkan dengan grafik cos(x) (garis kedua).'],
      concepts: [
        '**Amplitudo** = |a| (tinggi gelombang dari garis tengah).',
        '**Periode** = 2π / b (panjang satu gelombang penuh).',
        '**c** menggeser grafik ke kiri/kanan sejauh c/b; **d** menggeser naik/turun.',
        'Nilai sin dan cos selalu di antara −1 dan 1; cos(x) = sin(x + π/2).',
      ],
      tryThis: ['Buat periode grafik menjadi π.', 'Atur c agar grafik sinus tepat menimpa grafik cos(x).', 'Buat gelombang yang seluruhnya berada di atas sumbu-x.'],
    ),
    'eksponen_log': MathGuide(
      goal: 'Melihat bahwa fungsi eksponen dan logaritma saling invers.',
      formula: 'y = aˣ   ⇔   x = ᵃlog y',
      howTo: ['Geser slider **a** dan perhatikan kedua grafik terhadap garis y = x.'],
      concepts: [
        'Grafik aˣ dan ᵃlog x **simetris terhadap garis y = x** (saling invers).',
        'a > 1 → keduanya naik; 0 < a < 1 → keduanya turun; a = 1 tidak diperbolehkan.',
        'aˣ selalu positif dan melewati (0, 1); ᵃlog x hanya untuk x > 0 dan melewati (1, 0).',
      ],
      tryThis: ['Bandingkan bentuk grafik saat a = 2 dan a = 0,5.', 'Cari nilai a ketika kedua grafik hampir bersentuhan (sekitar 1,44).', 'Mengapa grafik logaritma tidak pernah muncul di kiri sumbu-y?'],
    ),
    'turunan': MathGuide(
      goal: 'Memahami turunan sebagai gradien garis singgung.',
      formula: "f′(x₀) = lim(h→0) [f(x₀+h) − f(x₀)] / h",
      howTo: ['Geser slider **x0** untuk memindahkan titik singgung.', "Aktifkan \"Tampilkan grafik f′(x)\" untuk melihat grafik turunannya.", 'Rumus fungsi bisa diubah sendiri.'],
      concepts: [
        'f′(x₀) > 0 → kurva naik; f′(x₀) < 0 → turun; f′(x₀) = 0 → titik stasioner.',
        "Untuk f(x) = x³ − 3x: f′(x) = 3x² − 3, stasioner di x = −1 (maksimum lokal) dan x = 1 (minimum lokal).",
        'Persamaan garis singgung: y = f(x₀) + f′(x₀)(x − x₀).',
      ],
      tryThis: ['Geser x0 sampai garis singgungnya mendatar.', 'Tentukan interval x saat kurva turun.', "Bandingkan tanda f′(x) dengan naik/turunnya kurva."],
    ),
    'integral': MathGuide(
      goal: 'Memahami integral tentu sebagai luas di bawah kurva.',
      formula: '∫ₐᵇ f(x) dx = F(b) − F(a)',
      howTo: ['Atur batas **a** dan **b**, lalu ubah **n** (banyak persegi panjang).', 'Bandingkan jumlah Riemann dengan nilai integral sebenarnya.'],
      concepts: [
        'Jumlah Riemann: Σ f(xᵢ)·Δx — makin besar n, makin mendekati nilai integral.',
        'Luas di bawah sumbu-x dihitung **negatif** (luas bertanda).',
        'Menukar a dan b membalik tanda: ∫ₐᵇ = −∫ᵇₐ.',
      ],
      tryThis: ['Bandingkan hasil saat n = 1, 6, dan 60.', 'Tukar nilai a dan b — apa yang terjadi pada tanda hasilnya?', 'Hitung manual ∫ dari −1 sampai 3 untuk x²/2 + 1 (hasilnya ≈ 8,67).'],
    ),
    'bangun_datar': MathGuide(
      goal: 'Mengenal rumus keliling dan luas bangun datar serta pengaruh ukuran.',
      howTo: ['Pilih bangun di bagian atas, lalu geser slider ukurannya.', 'Rumus dan hasil perhitungan diperbarui otomatis.'],
      concepts: [
        'Persegi: L = s², K = 4s · Persegi panjang: L = p × l, K = 2(p + l).',
        'Segitiga: L = ½ × a × t · Jajargenjang: L = a × t · Trapesium: L = ½(a + b) × t.',
        'Lingkaran: L = πr², K = 2πr (π ≈ 3,14 atau 22/7).',
        'Jika semua ukuran dikalikan k, luas menjadi **k²** kali semula.',
      ],
      tryThis: ['Gandakan sisi persegi — luasnya menjadi berapa kali?', 'Ubah kemiringan jajargenjang — apakah luasnya berubah?', 'Lingkaran dengan r = 7: berapa luasnya? (≈ 154)'],
    ),
    'bangun_ruang': MathGuide(
      goal: 'Memahami volume, luas permukaan, dan jaring-jaring bangun ruang.',
      howTo: ['Pilih bangun, putar dengan menggeser, atur ukuran dengan slider.', 'Aktifkan **Jaring-jaring** untuk melihat bangun saat dibuka.'],
      concepts: [
        'Kubus: V = s³, Lp = 6s² · Balok: V = p·l·t, Lp = 2(pl + pt + lt).',
        'Prisma: V = luas alas × t · Limas: V = ⅓ × luas alas × t.',
        'Tabung: V = πr²t, Lp = 2πr(r + t) · Kerucut: V = ⅓πr²t.',
        'Bola: V = ⁴⁄₃πr³, Lp = 4πr².',
      ],
      tryThis: ['Buka jaring-jaring kubus — terdiri dari berapa persegi?', 'Limas dan prisma dengan alas & tinggi sama: berapa perbandingan volumenya?', 'Gandakan jari-jari tabung — volumenya menjadi berapa kali?'],
    ),
    'transformasi': MathGuide(
      goal: 'Melihat bagaimana translasi, refleksi, rotasi, dan dilatasi memindahkan bangun.',
      howTo: ['Pilih jenis transformasi, lalu atur nilainya.', 'Bangun biru = asli, bangun merah = bayangan (titik bertanda ′).'],
      concepts: [
        'Translasi (a, b): (x, y) → (x + a, y + b).',
        'Refleksi sumbu-x: (x, −y) · sumbu-y: (−x, y) · garis y = x: (y, x).',
        'Rotasi 90° terhadap O: (−y, x) · 180°: (−x, −y).',
        'Dilatasi faktor k: (kx, ky). Hanya dilatasi yang mengubah ukuran; k < 0 membalik bangun.',
      ],
      tryThis: ['Apakah rotasi 90° dua kali sama dengan rotasi 180°?', 'Dilatasi k = −1 sama dengan transformasi apa?', 'Refleksikan dua kali terhadap sumbu yang sama — apa hasilnya?'],
    ),
    'vektor': MathGuide(
      goal: 'Memahami penjumlahan, pengurangan, dan panjang vektor.',
      formula: '|u| = √(x² + y²)',
      howTo: ['Seret ujung vektor **u** (biru) dan **v** (hijau).', 'Pilih mode u + v atau u − v; vektor merah adalah hasilnya.'],
      concepts: [
        'Vektor punya **besar** (panjang) dan **arah**.',
        'u + v dengan aturan segitiga/jajargenjang; u − v = u + (−v).',
        'Jika u dan v searah: |u + v| = |u| + |v|. Jika tegak lurus: |u + v|² = |u|² + |v|².',
      ],
      tryThis: ['Buat u + v = (0, 0).', 'Buat |u + v| = |u| + |v|.', 'Buat u tegak lurus v, lalu periksa teorema Pythagoras.'],
    ),
    'statistik': MathGuide(
      goal: 'Mengolah data: ukuran pemusatan, penyebaran, dan diagram.',
      howTo: ['Ketik atau ubah data, lalu lihat tabel hasil dan diagramnya.'],
      concepts: [
        '**Mean** = jumlah data ÷ banyak data. **Median** = nilai tengah setelah diurutkan. **Modus** = nilai yang paling sering muncul.',
        '**Jangkauan** = data terbesar − data terkecil. Kuartil membagi data menjadi 4 bagian sama banyak.',
        'Pencilan (nilai ekstrem) menggeser mean, tetapi median relatif tetap.',
      ],
      tryThis: ['Tambahkan satu nilai yang sangat besar — bandingkan perubahan mean dan median.', 'Buat data yang memiliki dua modus.', 'Kapan mean = median?'],
    ),
    'peluang': MathGuide(
      goal: 'Membandingkan peluang teoretis dengan hasil percobaan acak.',
      formula: 'P(A) = n(A) / n(S)',
      howTo: ['Pilih percobaan (koin/dadu), lalu jalankan 1, 10, atau 1000 kali.', 'Bandingkan batang frekuensi relatif dengan garis peluang teoretis.'],
      concepts: [
        '0 ≤ P(A) ≤ 1. Peluang komplemen: P(bukan A) = 1 − P(A).',
        'Frekuensi relatif = banyak kejadian ÷ banyak percobaan.',
        '**Hukum bilangan besar**: makin banyak percobaan, frekuensi relatif makin mendekati peluang teoretis.',
      ],
      tryThis: ['Bandingkan hasil 10 kali dan 1000 kali lemparan.', 'Berapa peluang muncul mata dadu genap?', 'Mengapa hasil 10 lemparan bisa jauh dari ½?'],
    ),
  };

  static MathGuide? of(String id) => all[id];
}

/// Menyimpan id topik untuk halaman di bawahnya (dipasang oleh MathLabEngine.open).
class MathGuideScope extends InheritedWidget {
  final String id;
  final String theory;
  const MathGuideScope({super.key, required this.id, this.theory = '', required super.child});

  static MathGuideScope? of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<MathGuideScope>();

  MathGuide? get guide => MathGuides.of(id) ?? (theory.isEmpty ? null : MathGuide(goal: '', concepts: theory.split('\n').map((e) => e.replaceFirst(RegExp(r'^\s*[-•]\s*'), '')).where((e) => e.trim().isNotEmpty).toList()));

  @override
  bool updateShouldNotify(MathGuideScope old) => old.id != id || old.theory != theory;
}

/// Teks dengan **tebal** sederhana.
Widget mathRich(String t, {double size = 12.5, Color? color, double height = 1.5}) {
  final List<InlineSpan> spans = <InlineSpan>[];
  final List<String> parts = t.split('**');
  for (int i = 0; i < parts.length; i++) {
    if (parts[i].isEmpty) continue;
    spans.add(TextSpan(text: parts[i], style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w600) : null));
  }
  return Text.rich(TextSpan(children: spans), style: TextStyle(fontSize: size, height: height, color: color));
}

/// Tombol "Penjelasan" di AppBar → lembar penjelasan lengkap.
class MathGuideButton extends StatelessWidget {
  const MathGuideButton({super.key});

  @override
  Widget build(BuildContext context) {
    final MathGuide? g = MathGuideScope.of(context)?.guide;
    if (g == null) return const SizedBox.shrink();
    final Color c = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Center(
        child: Material(
          color: c.withOpacity(0.10),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => showMathGuide(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.lightbulb_outline_rounded, size: 15, color: c),
                const SizedBox(width: 5),
                Text('Penjelasan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showMathGuide(BuildContext context) {
  final MathGuideScope? sc = MathGuideScope.of(context);
  final MathGuide? g = sc?.guide;
  if (g == null) return Future<void>.value();
  final ThemeData th = Theme.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: LabSoft.surface,
    builder: (c) => Theme(
      data: th,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (_, sc2) => ListView(controller: sc2, padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [MathGuideCard(guide: g, expanded: true, flat: true)]),
      ),
    ),
  );
}

/// Kartu penjelasan: tujuan + rumus + cara pakai + konsep + "Coba amati".
/// [expanded] = tampil lengkap; jika tidak, bagian tambahan bisa dibuka.
class MathGuideCard extends StatefulWidget {
  final MathGuide? guide;
  final bool expanded;
  final bool flat;
  const MathGuideCard({super.key, this.guide, this.expanded = false, this.flat = false});

  @override
  State<MathGuideCard> createState() => _MathGuideCardState();
}

class _MathGuideCardState extends State<MathGuideCard> {
  late final ValueNotifier<bool> _open = ValueNotifier<bool>(widget.expanded);

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MathGuide? g = widget.guide ?? MathGuideScope.of(context)?.guide;
    if (g == null) return const SizedBox.shrink();
    final Color c = Theme.of(context).colorScheme.primary;
    final Color sub = LabSoft.sub;

    Widget head(IconData ic, String t, Color col) => Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 6),
          child: Row(children: [
            Icon(ic, size: 15, color: col),
            const SizedBox(width: 6),
            Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: col)),
          ]),
        );
    Widget bullet(String t, {Color? dot, String? num}) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              margin: const EdgeInsets.only(top: 2, right: 8),
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: (dot ?? c).withOpacity(0.12), shape: BoxShape.circle),
              child: num != null ? Text(num, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: dot ?? c)) : Icon(Icons.circle, size: 5, color: dot ?? c),
            ),
            Expanded(child: mathRich(t)),
          ]),
        );

    final Widget body = ValueListenableBuilder<bool>(
      valueListenable: _open,
      builder: (context, open, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: c.withOpacity(0.12), borderRadius: BorderRadius.circular(8)), child: Icon(Icons.lightbulb_outline_rounded, size: 15, color: c)),
          const SizedBox(width: 8),
          const Expanded(child: Text('Penjelasan', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600))),
          if (!widget.expanded)
            TextButton(
              onPressed: () => _open.value = !open,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 8)),
              child: Text(open ? 'Ringkas' : 'Selengkapnya', style: const TextStyle(fontSize: 11.5)),
            ),
        ]),
        if (g.goal.isNotEmpty) ...[const SizedBox(height: 8), mathRich(g.goal, size: 12.5, color: sub)],
        if (g.formula.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: c.withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
            child: Text(g.formula, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c, fontStyle: FontStyle.italic)),
          ),
        if (g.concepts.isNotEmpty) ...[
          head(Icons.menu_book_rounded, 'Konsep inti', c),
          for (final String t in (open ? g.concepts : g.concepts.take(2))) bullet(t),
        ],
        if (open && g.howTo.isNotEmpty) ...[
          head(Icons.touch_app_rounded, 'Cara pakai', const Color(0xFF0EA5E9)),
          for (int i = 0; i < g.howTo.length; i++) bullet(g.howTo[i], dot: const Color(0xFF0EA5E9), num: '${i + 1}'),
        ],
        if (open && g.tryThis.isNotEmpty) ...[
          head(Icons.flag_rounded, 'Coba amati', const Color(0xFF10B981)),
          for (int i = 0; i < g.tryThis.length; i++) bullet(g.tryThis[i], dot: const Color(0xFF10B981), num: '${i + 1}'),
        ],
      ]),
    );
    if (widget.flat) return body;
    return Container(padding: const EdgeInsets.all(14), decoration: LabSoft.card(c), child: body);
  }
}
