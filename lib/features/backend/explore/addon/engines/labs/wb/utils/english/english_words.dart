// ============================================================================
// LAB BAHASA INGGRIS — MESIN "PENGUBAH KATA" (tanpa Flutter)
// • Kenali jenis kata (kerja / benda / sifat) dari teks yang diketik
// • Cari terbalik: "ate" → V2 dari "eat", "children" → jamak dari "child"
// • Penjelasan aturan tiap bentuk + contoh kalimat dinamis
// ============================================================================

import 'dart:math' as math;

import 'english_morph.dart';
import 'english_plural.dart';

enum EnWordKind { verb, noun, adj }

/// Satu kecocokan kata kerja: [form] 0=V1 1=V2 2=V3 3=V-ing 4=V-s.
class EnVerbHit {
  final EnVerbForms f;
  final int form;
  const EnVerbHit(this.f, this.form);
}

class EnWords {
  static const List<String> formNames = ['V1', 'V2', 'V3', 'V-ing', 'V-s'];
  static const List<String> formLong = ['bentuk dasar (V1)', 'bentuk lampau (V2)', 'past participle (V3)', 'bentuk -ing', 'bentuk -s/-es'];

  static String formOf(EnVerbForms f, int i) => switch (i) { 0 => f.base, 1 => f.past, 2 => f.pp, 3 => f.ing, _ => f.s };

  // ------------------------------------------------------------------ indeks
  static Map<String, List<EnVerbHit>>? _index;
  static Map<String, List<EnVerbHit>> get index {
    final Map<String, List<EnVerbHit>>? hit = _index;
    if (hit != null) return hit;
    final Map<String, List<EnVerbHit>> m = <String, List<EnVerbHit>>{};
    void add(String w, EnVerbForms f, int form) {
      for (final String part in w.split('/')) {
        final List<EnVerbHit> l = m.putIfAbsent(part, () => <EnVerbHit>[]);
        if (!l.any((EnVerbHit h) => h.f.base == f.base && h.form == form)) l.add(EnVerbHit(f, form));
      }
    }

    for (final List<String> v in [...EnglishMorph.irregularVerbs, ...EnglishMorph.regularVerbs]) {
      final EnVerbForms f = EnglishMorph.forms(v[0]);
      for (int i = 0; i < 5; i++) {
        add(formOf(f, i), f, i);
      }
    }
    m['am'] = [EnVerbHit(EnglishMorph.forms('be'), 0)];
    m['are'] = [EnVerbHit(EnglishMorph.forms('be'), 0)];
    return _index = m;
  }

  static List<String>? _allVerbs;
  static List<String> get allVerbs => _allVerbs ??= [for (final List<String> v in [...EnglishMorph.irregularVerbs, ...EnglishMorph.regularVerbs]) v[0]]..sort();

  static bool isKnownVerb(String w) => index.containsKey(w.trim().toLowerCase());

  /// Semua kecocokan kata kerja (bisa lebih dari satu: "saw" = V2 see & V1 saw).
  static List<EnVerbHit> lookupVerb(String w) {
    final List<EnVerbHit> l = [...(index[w.trim().toLowerCase()] ?? const <EnVerbHit>[])];
    l.sort((EnVerbHit a, EnVerbHit b) {
      final int pa = a.form == 0 ? 1 : 0, pb = b.form == 0 ? 1 : 0;
      return pa != pb ? pa - pb : a.form - b.form;
    });
    return l;
  }

  /// Tebakan bentuk dasar untuk kata yang tidak ada di daftar (hanya beraturan).
  static String? guessBase(String raw) {
    final String w = raw.trim().toLowerCase();
    if (w.length < 5 || w.contains(' ')) return null;
    String? b;
    if (w.endsWith('ied')) {
      b = '${w.substring(0, w.length - 3)}y';
    } else if (w.endsWith('ing')) {
      final String s = w.substring(0, w.length - 3);
      if (s.length > 2 && s[s.length - 1] == s[s.length - 2] && !'ls'.contains(s[s.length - 1])) {
        b = s.substring(0, s.length - 1);
      } else {
        b = s;
      }
    } else if (w.endsWith('ed') && !w.endsWith('eed')) {
      final String s = w.substring(0, w.length - 2);
      if (s.length > 2 && s[s.length - 1] == s[s.length - 2] && !'ls'.contains(s[s.length - 1])) {
        b = s.substring(0, s.length - 1);
      } else {
        b = s;
      }
    }
    if (b == null || b.length < 3) return null;
    return b;
  }

  // ------------------------------------------------------------------ kata sifat
  /// [kata sifat, arti]
  static const List<List<String>> adjectives = [
    ['big', 'besar'], ['small', 'kecil'], ['tall', 'tinggi'], ['short', 'pendek'], ['long', 'panjang'], ['fast', 'cepat'],
    ['slow', 'lambat'], ['hot', 'panas'], ['cold', 'dingin'], ['old', 'tua'], ['young', 'muda'], ['new', 'baru'],
    ['nice', 'bagus'], ['large', 'besar'], ['wide', 'lebar'], ['safe', 'aman'], ['strong', 'kuat'], ['weak', 'lemah'],
    ['rich', 'kaya'], ['poor', 'miskin'], ['thin', 'kurus'], ['fat', 'gemuk'], ['wet', 'basah'], ['sad', 'sedih'],
    ['happy', 'senang'], ['easy', 'mudah'], ['busy', 'sibuk'], ['heavy', 'berat'], ['funny', 'lucu'], ['pretty', 'cantik'],
    ['early', 'awal, pagi'], ['dirty', 'kotor'], ['lazy', 'malas'], ['angry', 'marah'], ['clever', 'pandai'], ['quiet', 'tenang'],
    ['simple', 'sederhana'], ['narrow', 'sempit'], ['gentle', 'lembut'], ['beautiful', 'indah'], ['expensive', 'mahal'], ['difficult', 'sulit'],
    ['important', 'penting'], ['interesting', 'menarik'], ['comfortable', 'nyaman'], ['dangerous', 'berbahaya'], ['famous', 'terkenal'], ['careful', 'hati-hati'],
    ['modern', 'modern'], ['popular', 'populer'], ['delicious', 'lezat'], ['intelligent', 'cerdas'], ['good', 'baik'], ['bad', 'buruk'],
    ['far', 'jauh'], ['little', 'sedikit'], ['many', 'banyak (dapat dihitung)'], ['much', 'banyak (tak dapat dihitung)'], ['cheap', 'murah'], ['clean', 'bersih'],
    ['bright', 'terang'], ['dark', 'gelap'], ['high', 'tinggi'], ['low', 'rendah'], ['smart', 'pintar'], ['kind', 'baik hati'],
  ];
  static final Set<String> _adjSet = {for (final List<String> a in adjectives) a[0]};
  static bool isKnownAdj(String w) => _adjSet.contains(w.trim().toLowerCase());
  static String adjMeaning(String w) => adjectives.firstWhere((a) => a[0] == w, orElse: () => const ['', '']).last;

  /// Bentuk perbandingan/superlatif → kata sifat dasarnya.
  static String? adjFromDegree(String raw) {
    final String w = raw.trim().toLowerCase();
    for (final List<String> a in adjectives) {
      final EnComparison c = EnglishMorph.compare(a[0]);
      if (c.comparative == w || c.superlative == w || c.superlative.replaceFirst('the ', '') == w) return a[0];
    }
    return null;
  }

  // ------------------------------------------------------------------ kata benda
  static const List<String> sampleNouns = [
    'child', 'man', 'woman', 'person', 'tooth', 'foot', 'mouse', 'goose', 'ox', 'sheep', 'fish', 'deer',
    'leaf', 'knife', 'wife', 'wolf', 'half', 'shelf', 'box', 'bus', 'watch', 'dish', 'city', 'baby',
    'boy', 'day', 'potato', 'tomato', 'hero', 'photo', 'piano', 'cactus', 'crisis', 'phenomenon', 'book', 'cat',
  ];

  /// Tebak jenis kata yang paling mungkin.
  static EnWordKind guessKind(String raw) {
    final String w = raw.trim().toLowerCase();
    if (w.isEmpty) return EnWordKind.verb;
    if (isKnownAdj(w) || adjFromDegree(w) != null || w.startsWith('more ') || w.startsWith('the most ')) return EnWordKind.adj;
    if (isKnownVerb(w)) return EnWordKind.verb;
    if (sampleNouns.contains(w)) return EnWordKind.noun;
    final EnSingularResult s = EnglishPlural.singularize(w);
    if (s.wasPlural && s.singular != w) return EnWordKind.noun;
    final EnPluralResult p = EnglishPlural.pluralize(w);
    if (p.known) return EnWordKind.noun;
    if (guessBase(w) != null) return EnWordKind.verb;
    return EnWordKind.noun;
  }

  // ------------------------------------------------------------------ penjelasan
  static const Map<String, String> patternInfo = {
    'AAA': 'Ketiga bentuknya sama persis — cut, cut, cut.',
    'ABB': 'V2 dan V3 sama — buy, bought, bought.',
    'ABA': 'V3 kembali sama dengan V1 — come, came, come.',
    'ABC': 'Ketiga bentuknya berbeda — go, went, gone.',
    'Beraturan': 'Beraturan: V2 dan V3 cukup ditambah -ed.',
  };

  static String ingRule(String b) {
    if (b == 'be') return 'Bentuk khusus: be → being.';
    if (b.endsWith('ie')) return 'Berakhiran -ie → ganti dengan -ying: $b → ${EnglishMorph.ingForm(b)}.';
    final String ing = EnglishMorph.ingForm(b);
    if (ing == '${b.substring(0, b.length - 1)}ing' && b.endsWith('e')) return 'Berakhiran -e → buang e lalu tambah -ing: $b → $ing.';
    if (ing == '$b${b[b.length - 1]}ing') return 'Pola konsonan–vokal–konsonan → huruf akhir digandakan: $b → $ing.';
    return 'Cukup tambah -ing: $b → $ing.';
  }

  static String sRule(String b) {
    final String s = EnglishMorph.sForm(b);
    if (b == 'be' || b == 'have') return 'Bentuk khusus untuk he/she/it: $b → $s.';
    if (s.endsWith('ies') && !b.endsWith('ie')) return 'Konsonan + y → y diganti -ies: $b → $s.';
    if (s.endsWith('es') && !b.endsWith('e')) return 'Berakhiran s, sh, ch, x, z atau o → tambah -es: $b → $s.';
    return 'Tambah -s: $b → $s. Dibaca ${EnglishMorph.sSound(s)}.';
  }

  /// Penjelasan "kenapa bentuknya begini?" untuk bentuk ke-[i].
  static String why(EnVerbForms f, int i) {
    final String w = formOf(f, i);
    switch (i) {
      case 0:
        return 'Bentuk dasar tanpa to. Dipakai di Simple Present (I/you/we/they ${f.base}), setelah to, dan setelah can/will/must.';
      case 1:
        if (f.regular) return '${f.note} Akhiran -ed dibaca ${f.edSound}. Dipakai di Simple Past: Yesterday I $w.';
        return '"$w" adalah bentuk lampau tak beraturan dari "${f.base}" (pola ${f.pattern}). ${patternInfo[f.pattern]} Bentuk ini harus dihafal.';
      case 2:
        if (f.regular) return 'Pada kata kerja beraturan, V3 sama dengan V2 ($w). Dipakai setelah have/has/had dan pada kalimat pasif (be + V3).';
        return '"$w" adalah V3 tak beraturan (pola ${f.pattern}). Dipakai setelah have/has/had (I have $w) dan pada kalimat pasif.';
      case 3:
        return '${ingRule(f.base)} Dipakai di tense continuous (am/is/are + V-ing) dan sebagai kata benda (gerund).';
      default:
        return '${sRule(f.base)} Dipakai untuk he/she/it di Simple Present.';
    }
  }

  /// Contoh kalimat sederhana untuk bentuk ke-[i].
  static String example(EnVerbForms f, int i) {
    if (f.base == 'be') return const ['I want to be a doctor.', 'She was at school yesterday.', 'They have been here before.', 'You are being very kind.', 'He is my friend.'][i];
    if (f.base == 'have') return const ['I have a new bag.', 'We had fun yesterday.', 'She has had breakfast.', 'They are having lunch now.', 'He has a cat.'][i];
    final String p = f.past.split('/').first, pp = f.pp.split('/').first;
    return switch (i) {
      0 => 'We ${f.base} every day.',
      1 => 'They $p yesterday.',
      2 => 'She has already $pp.',
      3 => 'He is ${f.ing} right now.',
      _ => 'She ${f.s} every morning.',
    };
  }

  static Map<String, List<String>>? _byPattern;
  static Map<String, List<String>> get byPattern {
    final Map<String, List<String>>? hit = _byPattern;
    if (hit != null) return hit;
    final Map<String, List<String>> m = {'AAA': [], 'ABB': [], 'ABA': [], 'ABC': []};
    for (final List<String> v in EnglishMorph.irregularVerbs) {
      m[EnglishMorph.forms(v[0]).pattern]?.add(v[0]);
    }
    for (final List<String> l in m.values) {
      l.sort();
    }
    return _byPattern = m;
  }

  // ------------------------------------------------------------------ acak & latihan
  static final math.Random _r = math.Random();

  static String randomWord(EnWordKind k) => switch (k) {
        EnWordKind.verb => _r.nextDouble() < 0.7 ? EnglishMorph.irregularVerbs[_r.nextInt(EnglishMorph.irregularVerbs.length)][0] : EnglishMorph.regularVerbs[_r.nextInt(EnglishMorph.regularVerbs.length)][0],
        EnWordKind.noun => sampleNouns[_r.nextInt(sampleNouns.length)],
        EnWordKind.adj => adjectives[_r.nextInt(adjectives.length)][0],
      };

  /// Pengecoh yang masuk akal untuk bentuk kata kerja.
  static List<String> verbDistractors(EnVerbForms f, int form) {
    final String ans = formOf(f, form).split('/').first;
    final String b = f.base;
    final Set<String> d = <String>{};
    final String reg = b.endsWith('e') ? '${b}d' : '${b}ed';
    if (form == 1 || form == 2) {
      d.add(reg);
      d.add(f.past.split('/').first);
      d.add(f.pp.split('/').first);
      d.add(b);
      if (!f.regular) d.add('${f.past.split('/').first}ed');
    } else if (form == 3) {
      d.addAll(['${b}ing', '$b${b[b.length - 1]}ing', '${b.endsWith('e') ? b.substring(0, b.length - 1) : b}ing']);
    } else if (form == 4) {
      d.addAll(['${b}s', '${b}es', if (b.endsWith('y')) '${b.substring(0, b.length - 1)}ies']);
    }
    d.remove(ans);
    final List<String> l = d.where((String s) => s.isNotEmpty).toList()..shuffle(_r);
    while (l.length < 3) {
      final EnVerbForms o = EnglishMorph.forms(randomWord(EnWordKind.verb));
      final String x = formOf(o, form).split('/').first;
      if (x != ans && !l.contains(x)) l.add(x);
    }
    return l.take(3).toList();
  }
}
