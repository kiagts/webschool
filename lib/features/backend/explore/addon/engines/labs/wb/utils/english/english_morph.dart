// ============================================================================
// LAB BAHASA INGGRIS — MORFOLOGI (tanpa Flutter, mudah diuji)
// • Bentuk jamak (singular → plural) beserta aturannya & cara baca -s/-es
// • a / an
// • Perubahan kata kerja: V1 · V2 · V3 · V-ing · V-s, beraturan & tidak beraturan
//   (±120 kata kerja tak beraturan dikelompokkan pola AAA / ABB / ABA / ABC)
// • Tingkat perbandingan: positive · comparative · superlative
// ============================================================================

import 'english_plural.dart';

export 'english_plural.dart' show EnPluralResult, EnSingularResult, EnCountability, EnglishPlural;

class EnPlural {
  final String singular, plural, ruleId;
  final EnPluralResult? result;
  const EnPlural(this.singular, this.plural, this.ruleId, {this.result});
  String get rule => (result?.explanation.isNotEmpty ?? false) ? result!.explanation : (EnglishMorph.pluralRules[ruleId] ?? '');
  bool get countable => result?.countable ?? ruleId != 'uncountable';
}

class EnVerbForms {
  final String base, past, pp, ing, s, meaning;
  final bool regular;
  final String note; // penjelasan aturan ejaan
  const EnVerbForms({required this.base, required this.past, required this.pp, required this.ing, required this.s, required this.meaning, required this.regular, this.note = ''});

  /// Pola tak beraturan: AAA (cut-cut-cut), ABB (buy-bought-bought), ABA (come-came-come), ABC (go-went-gone).
  String get pattern {
    if (regular) return 'Beraturan';
    final String p = past.split('/').first;
    if (base == p && p == pp) return 'AAA';
    if (p == pp) return 'ABB';
    if (base == pp) return 'ABA';
    return 'ABC';
  }

  String get edSound => EnglishMorph.edSound(base, past);
}

class EnComparison {
  final String positive, comparative, superlative, ruleId;
  const EnComparison(this.positive, this.comparative, this.superlative, this.ruleId);
  String get rule => EnglishMorph.comparisonRules[ruleId] ?? '';
}

class EnglishMorph {
  // --------------------------------------------------------------------------
  // JAMAK
  // --------------------------------------------------------------------------
  static const Map<String, String> pluralRules = EnglishPlural.rules;

  /// Jamak kata/frasa benda APA SAJA (mesin lengkap ada di english_plural.dart).
  static EnPlural plural(String noun, {bool proper = false}) {
    final EnPluralResult r = EnglishPlural.pluralize(noun, proper: proper);
    final String id = r.countability == EnCountability.uncountable ? 'uncountable' : r.ruleId;
    return EnPlural(r.singular, r.plural, id, result: r);
  }

  static bool _isVowel(String c) => 'aeiou'.contains(c);

  /// Cara membaca akhiran -s / -es: /s/, /z/, atau /ɪz/.
  static String sSound(String word) {
    final String w = word.toLowerCase();
    if (RegExp(r'(s|ss|sh|ch|x|z|ge|ce|se|ze)$').hasMatch(w)) return '/ɪz/';
    if (RegExp(r'(p|t|k|f|th|pe|te|ke|fe)$').hasMatch(w)) return '/s/';
    return '/z/';
  }

  /// a atau an (berdasarkan bunyi awal).
  static String article(String word) {
    final String w = word.trim().toLowerCase();
    if (w.isEmpty) return 'a';
    for (final String p in const ['hour', 'honest', 'honour', 'honor', 'heir']) {
      if (w.startsWith(p)) return 'an';
    }
    for (final String p in const ['uni', 'use', 'usu', 'eu', 'one', 'once', 'ewe', 'uk']) {
      if (w.startsWith(p)) return 'a';
    }
    return _isVowel(w[0]) ? 'an' : 'a';
  }

  /// "one apple", "three apples", "no apples", "some water"
  static String countPhrase(String noun, int n) {
    final EnPlural p = plural(noun);
    if (!p.countable) return n == 0 ? 'no ${p.singular}' : 'some ${p.singular}';
    if (n == 0) return 'no ${p.plural}';
    if (n == 1) return '${article(p.singular)} ${p.singular}';
    return '${numberWord(n)} ${p.plural}';
  }

  static String thereBe(String noun, int n) {
    final EnPlural p = plural(noun);
    final bool many = p.countable && n != 1;
    return 'There ${many ? 'are' : 'is'} ${countPhrase(noun, n)}.';
  }

  static const List<String> _ones = ['zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen'];
  static const List<String> _tens = ['', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];

  static String numberWord(int n) {
    if (n < 0) return 'minus ${numberWord(-n)}';
    if (n < 20) return _ones[n];
    if (n < 100) return _tens[n ~/ 10] + (n % 10 == 0 ? '' : '-${_ones[n % 10]}');
    if (n < 1000) return '${_ones[n ~/ 100]} hundred${n % 100 == 0 ? '' : ' and ${numberWord(n % 100)}'}';
    if (n < 1000000) return '${numberWord(n ~/ 1000)} thousand${n % 1000 == 0 ? '' : (n % 1000 < 100 ? ' and ' : ' ')}${n % 1000 == 0 ? '' : numberWord(n % 1000)}';
    return '$n';
  }

  // --------------------------------------------------------------------------
  // KATA KERJA
  // --------------------------------------------------------------------------
  /// [base, past, past participle, arti]
  static const List<List<String>> irregularVerbs = [
    ['arise', 'arose', 'arisen', 'muncul'], ['awake', 'awoke', 'awoken', 'bangun'], ['be', 'was/were', 'been', 'adalah, berada'],
    ['bear', 'bore', 'borne', 'menanggung'], ['beat', 'beat', 'beaten', 'mengalahkan'], ['become', 'became', 'become', 'menjadi'],
    ['begin', 'began', 'begun', 'mulai'], ['bend', 'bent', 'bent', 'membungkuk'], ['bet', 'bet', 'bet', 'bertaruh'],
    ['bite', 'bit', 'bitten', 'menggigit'], ['bleed', 'bled', 'bled', 'berdarah'], ['blow', 'blew', 'blown', 'meniup'],
    ['break', 'broke', 'broken', 'memecahkan'], ['bring', 'brought', 'brought', 'membawa'], ['build', 'built', 'built', 'membangun'],
    ['burn', 'burnt', 'burnt', 'membakar'], ['buy', 'bought', 'bought', 'membeli'], ['catch', 'caught', 'caught', 'menangkap'],
    ['choose', 'chose', 'chosen', 'memilih'], ['come', 'came', 'come', 'datang'], ['cost', 'cost', 'cost', 'berharga'],
    ['cut', 'cut', 'cut', 'memotong'], ['deal', 'dealt', 'dealt', 'menangani'], ['dig', 'dug', 'dug', 'menggali'],
    ['do', 'did', 'done', 'melakukan'], ['draw', 'drew', 'drawn', 'menggambar'], ['dream', 'dreamt', 'dreamt', 'bermimpi'],
    ['drink', 'drank', 'drunk', 'minum'], ['drive', 'drove', 'driven', 'menyetir'], ['eat', 'ate', 'eaten', 'makan'],
    ['fall', 'fell', 'fallen', 'jatuh'], ['feed', 'fed', 'fed', 'memberi makan'], ['feel', 'felt', 'felt', 'merasa'],
    ['fight', 'fought', 'fought', 'berkelahi'], ['find', 'found', 'found', 'menemukan'], ['fly', 'flew', 'flown', 'terbang'],
    ['forget', 'forgot', 'forgotten', 'lupa'], ['forgive', 'forgave', 'forgiven', 'memaafkan'], ['freeze', 'froze', 'frozen', 'membeku'],
    ['get', 'got', 'got/gotten', 'mendapat'], ['give', 'gave', 'given', 'memberi'], ['go', 'went', 'gone', 'pergi'],
    ['grow', 'grew', 'grown', 'tumbuh'], ['hang', 'hung', 'hung', 'menggantung'], ['have', 'had', 'had', 'memiliki'],
    ['hear', 'heard', 'heard', 'mendengar'], ['hide', 'hid', 'hidden', 'bersembunyi'], ['hit', 'hit', 'hit', 'memukul'],
    ['hold', 'held', 'held', 'memegang'], ['hurt', 'hurt', 'hurt', 'melukai'], ['keep', 'kept', 'kept', 'menyimpan'],
    ['know', 'knew', 'known', 'tahu'], ['lay', 'laid', 'laid', 'meletakkan'], ['lead', 'led', 'led', 'memimpin'],
    ['learn', 'learnt', 'learnt', 'belajar'], ['leave', 'left', 'left', 'meninggalkan'], ['lend', 'lent', 'lent', 'meminjamkan'],
    ['let', 'let', 'let', 'membiarkan'], ['lie', 'lay', 'lain', 'berbaring'], ['light', 'lit', 'lit', 'menyalakan'],
    ['lose', 'lost', 'lost', 'kehilangan'], ['make', 'made', 'made', 'membuat'], ['mean', 'meant', 'meant', 'berarti'],
    ['meet', 'met', 'met', 'bertemu'], ['pay', 'paid', 'paid', 'membayar'], ['put', 'put', 'put', 'menaruh'],
    ['quit', 'quit', 'quit', 'berhenti'], ['read', 'read', 'read', 'membaca'], ['ride', 'rode', 'ridden', 'mengendarai'],
    ['ring', 'rang', 'rung', 'berdering'], ['rise', 'rose', 'risen', 'naik, terbit'], ['run', 'ran', 'run', 'berlari'],
    ['say', 'said', 'said', 'berkata'], ['see', 'saw', 'seen', 'melihat'], ['seek', 'sought', 'sought', 'mencari'],
    ['sell', 'sold', 'sold', 'menjual'], ['send', 'sent', 'sent', 'mengirim'], ['set', 'set', 'set', 'mengatur'],
    ['shake', 'shook', 'shaken', 'mengguncang'], ['shine', 'shone', 'shone', 'bersinar'], ['shoot', 'shot', 'shot', 'menembak'],
    ['show', 'showed', 'shown', 'menunjukkan'], ['shut', 'shut', 'shut', 'menutup'], ['sing', 'sang', 'sung', 'bernyanyi'],
    ['sink', 'sank', 'sunk', 'tenggelam'], ['sit', 'sat', 'sat', 'duduk'], ['sleep', 'slept', 'slept', 'tidur'],
    ['slide', 'slid', 'slid', 'meluncur'], ['speak', 'spoke', 'spoken', 'berbicara'], ['spend', 'spent', 'spent', 'menghabiskan'],
    ['split', 'split', 'split', 'membelah'], ['spread', 'spread', 'spread', 'menyebar'], ['stand', 'stood', 'stood', 'berdiri'],
    ['steal', 'stole', 'stolen', 'mencuri'], ['stick', 'stuck', 'stuck', 'menempel'], ['sting', 'stung', 'stung', 'menyengat'],
    ['strike', 'struck', 'struck', 'memukul, mogok'], ['swear', 'swore', 'sworn', 'bersumpah'], ['sweep', 'swept', 'swept', 'menyapu'],
    ['swim', 'swam', 'swum', 'berenang'], ['swing', 'swung', 'swung', 'berayun'], ['take', 'took', 'taken', 'mengambil'],
    ['teach', 'taught', 'taught', 'mengajar'], ['tear', 'tore', 'torn', 'merobek'], ['tell', 'told', 'told', 'memberi tahu'],
    ['think', 'thought', 'thought', 'berpikir'], ['throw', 'threw', 'thrown', 'melempar'], ['understand', 'understood', 'understood', 'memahami'],
    ['wake', 'woke', 'woken', 'bangun'], ['wear', 'wore', 'worn', 'memakai'], ['weep', 'wept', 'wept', 'menangis'],
    ['win', 'won', 'won', 'menang'], ['write', 'wrote', 'written', 'menulis'], ['fit', 'fit', 'fit', 'cocok'],
    ['bind', 'bound', 'bound', 'mengikat'], ['breed', 'bred', 'bred', 'berkembang biak'], ['flee', 'fled', 'fled', 'melarikan diri'],
    ['forbid', 'forbade', 'forbidden', 'melarang'], ['overcome', 'overcame', 'overcome', 'mengatasi'], ['upset', 'upset', 'upset', 'membuat kesal'],
    // — tambahan (menuju ±200 kata kerja tak beraturan) —
    ['abide', 'abode', 'abode', 'menaati'], ['babysit', 'babysat', 'babysat', 'mengasuh anak'], ['behold', 'beheld', 'beheld', 'memandang'],
    ['bid', 'bid', 'bid', 'menawar'], ['broadcast', 'broadcast', 'broadcast', 'menyiarkan'], ['burst', 'burst', 'burst', 'meledak'],
    ['cast', 'cast', 'cast', 'melemparkan'], ['cling', 'clung', 'clung', 'berpegangan'], ['creep', 'crept', 'crept', 'merayap'],
    ['dive', 'dove/dived', 'dived', 'menyelam'], ['dwell', 'dwelt', 'dwelt', 'tinggal, berdiam'], ['fling', 'flung', 'flung', 'melontarkan'],
    ['forecast', 'forecast', 'forecast', 'meramalkan'], ['foresee', 'foresaw', 'foreseen', 'meramalkan'], ['forsake', 'forsook', 'forsaken', 'meninggalkan'],
    ['grind', 'ground', 'ground', 'menggiling'], ['kneel', 'knelt', 'knelt', 'berlutut'], ['knit', 'knit', 'knit', 'merajut'],
    ['lean', 'leant', 'leant', 'bersandar'], ['leap', 'leapt', 'leapt', 'melompat'], ['mislead', 'misled', 'misled', 'menyesatkan'],
    ['mistake', 'mistook', 'mistaken', 'salah mengira'], ['misunderstand', 'misunderstood', 'misunderstood', 'salah paham'], ['mow', 'mowed', 'mown', 'memotong rumput'],
    ['outdo', 'outdid', 'outdone', 'mengungguli'], ['outrun', 'outran', 'outrun', 'berlari lebih cepat'], ['overeat', 'overate', 'overeaten', 'makan berlebihan'],
    ['overhear', 'overheard', 'overheard', 'tak sengaja mendengar'], ['oversee', 'oversaw', 'overseen', 'mengawasi'], ['oversleep', 'overslept', 'overslept', 'kesiangan'],
    ['overtake', 'overtook', 'overtaken', 'menyalip'], ['overthrow', 'overthrew', 'overthrown', 'menggulingkan'], ['proofread', 'proofread', 'proofread', 'mengoreksi tulisan'],
    ['prove', 'proved', 'proven', 'membuktikan'], ['rebuild', 'rebuilt', 'rebuilt', 'membangun kembali'], ['redo', 'redid', 'redone', 'mengulang'],
    ['repay', 'repaid', 'repaid', 'membayar kembali'], ['retell', 'retold', 'retold', 'menceritakan kembali'], ['rewrite', 'rewrote', 'rewritten', 'menulis ulang'],
    ['rid', 'rid', 'rid', 'menyingkirkan'], ['saw', 'sawed', 'sawn', 'menggergaji'], ['sew', 'sewed', 'sewn', 'menjahit'],
    ['shave', 'shaved', 'shaven', 'mencukur'], ['shed', 'shed', 'shed', 'menggugurkan'], ['shrink', 'shrank', 'shrunk', 'menyusut'],
    ['smell', 'smelt', 'smelt', 'mencium bau'], ['sneak', 'snuck', 'snuck', 'menyelinap'], ['sow', 'sowed', 'sown', 'menabur'],
    ['speed', 'sped', 'sped', 'melaju'], ['spell', 'spelt', 'spelt', 'mengeja'], ['spill', 'spilt', 'spilt', 'menumpahkan'],
    ['spin', 'spun', 'spun', 'berputar'], ['spit', 'spat', 'spat', 'meludah'], ['spoil', 'spoilt', 'spoilt', 'merusak, memanjakan'],
    ['spring', 'sprang', 'sprung', 'melompat, memancar'], ['stink', 'stank', 'stunk', 'berbau busuk'], ['stride', 'strode', 'stridden', 'melangkah lebar'],
    ['string', 'strung', 'strung', 'merangkai'], ['strive', 'strove', 'striven', 'berjuang'], ['swell', 'swelled', 'swollen', 'membengkak'],
    ['thrive', 'thrived', 'thrived', 'berkembang pesat'], ['thrust', 'thrust', 'thrust', 'mendorong'], ['tread', 'trod', 'trodden', 'menginjak'],
    ['undergo', 'underwent', 'undergone', 'menjalani'], ['undertake', 'undertook', 'undertaken', 'melaksanakan'], ['undo', 'undid', 'undone', 'membatalkan'],
    ['unwind', 'unwound', 'unwound', 'bersantai'], ['uphold', 'upheld', 'upheld', 'menjunjung'], ['weave', 'wove', 'woven', 'menenun'],
    ['wed', 'wed', 'wed', 'menikah'], ['wet', 'wet', 'wet', 'membasahi'], ['wind', 'wound', 'wound', 'memutar, melilit'],
    ['withdraw', 'withdrew', 'withdrawn', 'menarik (uang)'], ['withhold', 'withheld', 'withheld', 'menahan'], ['withstand', 'withstood', 'withstood', 'bertahan'],
    ['wring', 'wrung', 'wrung', 'memeras'], ['sling', 'slung', 'slung', 'menyandang'], ['outgrow', 'outgrew', 'outgrown', 'tumbuh melebihi'],
    ['override', 'overrode', 'overridden', 'mengesampingkan'], ['overdo', 'overdid', 'overdone', 'berlebihan'], ['misspell', 'misspelt', 'misspelt', 'salah mengeja'],
    ['mishear', 'misheard', 'misheard', 'salah dengar'], ['reset', 'reset', 'reset', 'mengatur ulang'], ['resell', 'resold', 'resold', 'menjual kembali'],
    ['rethink', 'rethought', 'rethought', 'memikirkan ulang']
  ];

  static const List<List<String>> regularVerbs = [
    ['play', 'bermain'], ['watch', 'menonton'], ['study', 'belajar'], ['stop', 'berhenti'], ['plan', 'merencanakan'], ['visit', 'mengunjungi'],
    ['cook', 'memasak'], ['clean', 'membersihkan'], ['help', 'membantu'], ['dance', 'menari'], ['live', 'tinggal'], ['carry', 'membawa'],
    ['cry', 'menangis'], ['enjoy', 'menikmati'], ['open', 'membuka'], ['listen', 'mendengarkan'], ['wait', 'menunggu'], ['need', 'membutuhkan'],
    ['want', 'ingin'], ['decide', 'memutuskan'], ['travel', 'bepergian'], ['prefer', 'lebih suka'], ['admit', 'mengakui'], ['agree', 'setuju'],
    ['try', 'mencoba'], ['jump', 'melompat'], ['laugh', 'tertawa'], ['kiss', 'mencium'], ['wash', 'mencuci'], ['fix', 'memperbaiki'],
    ['rain', 'hujan'], ['walk', 'berjalan'], ['talk', 'berbicara'], ['work', 'bekerja'], ['answer', 'menjawab'], ['ask', 'bertanya'],
    ['call', 'menelepon'], ['love', 'mencintai'], ['hope', 'berharap'], ['shop', 'berbelanja'], ['drop', 'menjatuhkan'], ['plant', 'menanam'],
    ['add', 'menambahkan'], ['allow', 'mengizinkan'], ['arrive', 'tiba'], ['believe', 'percaya'], ['borrow', 'meminjam'], ['brush', 'menyikat'],
    ['change', 'mengubah'], ['check', 'memeriksa'], ['climb', 'memanjat'], ['close', 'menutup'], ['collect', 'mengumpulkan'], ['complete', 'menyelesaikan'],
    ['count', 'menghitung'], ['cover', 'menutupi'], ['create', 'menciptakan'], ['describe', 'menggambarkan'], ['destroy', 'menghancurkan'], ['die', 'meninggal'],
    ['discover', 'menemukan'], ['dress', 'berpakaian'], ['explain', 'menjelaskan'], ['fill', 'mengisi'], ['finish', 'menyelesaikan'], ['follow', 'mengikuti'],
    ['guess', 'menebak'], ['happen', 'terjadi'], ['hate', 'membenci'], ['hurry', 'bergegas'], ['improve', 'meningkatkan'], ['invite', 'mengundang'],
    ['join', 'bergabung'], ['kick', 'menendang'], ['kill', 'membunuh'], ['like', 'menyukai'], ['look', 'melihat'], ['marry', 'menikahi'],
    ['miss', 'merindukan'], ['move', 'pindah'], ['offer', 'menawarkan'], ['order', 'memesan'], ['paint', 'mengecat'], ['pass', 'lulus, melewati'],
    ['pick', 'memetik'], ['practice', 'berlatih'], ['pray', 'berdoa'], ['prepare', 'menyiapkan'], ['protect', 'melindungi'], ['pull', 'menarik'],
    ['push', 'mendorong'], ['reach', 'mencapai'], ['receive', 'menerima'], ['remember', 'mengingat'], ['repeat', 'mengulang'], ['reply', 'membalas'],
    ['rest', 'beristirahat'], ['return', 'kembali'], ['save', 'menyimpan'], ['serve', 'melayani'], ['share', 'berbagi'], ['smile', 'tersenyum'],
    ['start', 'memulai'], ['stay', 'tinggal, menginap'], ['support', 'mendukung'], ['surprise', 'mengejutkan'], ['thank', 'berterima kasih'], ['touch', 'menyentuh'],
    ['turn', 'berbelok'], ['type', 'mengetik'], ['use', 'menggunakan'], ['worry', 'khawatir'], ['wish', 'berharap'], ['clap', 'bertepuk tangan'],
    ['hug', 'memeluk'], ['nod', 'mengangguk'], ['rob', 'merampok'], ['beg', 'memohon'], ['occur', 'terjadi'], ['refer', 'merujuk'],
    ['permit', 'mengizinkan'], ['control', 'mengendalikan'], ['regret', 'menyesal'], ['copy', 'menyalin'], ['apply', 'melamar'], ['obey', 'menaati'],
  ];

  static const Set<String> _doubleFinal = {'begin', 'prefer', 'refer', 'admit', 'occur', 'permit', 'forget', 'regret', 'control', 'commit', 'submit', 'equip', 'upset', 'omit', 'quit', 'forbid'};

  static bool _shouldDouble(String w) {
    if (_doubleFinal.contains(w)) return true;
    if (w.length < 3) return false;
    // satu suku kata berpola konsonan-vokal-konsonan (bukan w/x/y): stop, plan, run, swim
    return RegExp(r'^[^aeiou]*[aeiou][^aeiouwxy]$').hasMatch(w);
  }

  static String sForm(String b) {
    if (b == 'be') return 'is';
    if (b == 'have') return 'has';
    if (b == 'do') return 'does';
    if (b == 'go') return 'goes';
    if (RegExp(r'(s|ss|sh|ch|x|z|o)$').hasMatch(b)) return '${b}es';
    if (RegExp(r'[^aeiou]y$').hasMatch(b)) return '${b.substring(0, b.length - 1)}ies';
    return '${b}s';
  }

  static String ingForm(String b) {
    if (b == 'be') return 'being';
    if (b.endsWith('ie')) return '${b.substring(0, b.length - 2)}ying';
    if (b.endsWith('e') && !b.endsWith('ee') && !b.endsWith('oe') && !b.endsWith('ye') && b.length > 2) return '${b.substring(0, b.length - 1)}ing';
    if (_shouldDouble(b)) return '$b${b[b.length - 1]}ing';
    return '${b}ing';
  }

  static (String, String) _regularEd(String b) {
    if (b.endsWith('e')) return ('${b}d', 'Berakhiran -e → cukup tambah -d.');
    if (RegExp(r'[^aeiou]y$').hasMatch(b)) return ('${b.substring(0, b.length - 1)}ied', 'Konsonan + y → y diganti -ied.');
    if (_shouldDouble(b)) return ('$b${b[b.length - 1]}ed', 'Pola konsonan–vokal–konsonan bertekanan → huruf akhir digandakan.');
    return ('${b}ed', 'Kata kerja beraturan → tambah -ed.');
  }

  static EnVerbForms? _cache(String b) => _formsCache[b];
  static final Map<String, EnVerbForms> _formsCache = <String, EnVerbForms>{};

  /// Semua bentuk kata kerja dari bentuk dasar (tak beraturan dicari di tabel).
  static EnVerbForms forms(String base) {
    final String b = base.trim().toLowerCase();
    final EnVerbForms? hit = _cache(b);
    if (hit != null) return hit;
    EnVerbForms f;
    final List<String>? irr = irregularVerbs.cast<List<String>?>().firstWhere((v) => v![0] == b, orElse: () => null);
    if (irr != null) {
      f = EnVerbForms(base: b, past: irr[1], pp: irr[2], ing: ingForm(b), s: sForm(b), meaning: irr[3], regular: false, note: 'Tidak beraturan — V2 & V3 harus dihafal.');
    } else {
      final List<String>? reg = regularVerbs.cast<List<String>?>().firstWhere((v) => v![0] == b, orElse: () => null);
      final (String, String) ed = _regularEd(b);
      f = EnVerbForms(base: b, past: ed.$1, pp: ed.$1, ing: ingForm(b), s: sForm(b), meaning: reg?[1] ?? '', regular: true, note: ed.$2);
    }
    _formsCache[b] = f;
    return f;
  }

  static bool isIrregular(String base) => irregularVerbs.any((v) => v[0] == base.trim().toLowerCase());

  /// Cara membaca akhiran -ed: /t/, /d/, atau /ɪd/.
  static String edSound(String base, String past) {
    if (!past.endsWith('ed') || isIrregular(base)) return '—';
    final String b = base.toLowerCase();
    if (RegExp(r'(t|d|te|de)$').hasMatch(b)) return '/ɪd/';
    if (RegExp(r'(p|k|s|ss|sh|ch|x|f|gh|ce|pe|ke)$').hasMatch(b)) return '/t/';
    return '/d/';
  }

  // --------------------------------------------------------------------------
  // PERBANDINGAN
  // --------------------------------------------------------------------------
  static const Map<String, String> comparisonRules = {
    'er': 'Satu suku kata → tambah -er / -est.',
    'r': 'Berakhiran -e → tambah -r / -st.',
    'double': 'Konsonan–vokal–konsonan → huruf akhir digandakan (big → bigger).',
    'ier': 'Dua suku kata berakhiran -y → -ier / -iest.',
    'more': 'Dua suku kata atau lebih → more … / the most …',
    'irregular': 'Tidak beraturan: harus dihafal.',
  };

  static const Map<String, List<String>> _irrComp = {
    'good': ['better', 'best'], 'well': ['better', 'best'], 'bad': ['worse', 'worst'], 'far': ['farther', 'farthest'],
    'little': ['less', 'least'], 'many': ['more', 'most'], 'much': ['more', 'most'], 'old': ['older', 'oldest'],
  };
  static const Set<String> _twoSyllableEr = {'clever', 'narrow', 'quiet', 'simple', 'gentle', 'shallow'};

  static int syllables(String w) {
    final String s = w.toLowerCase().replaceAll(RegExp(r'e$'), '');
    final int n = RegExp(r'[aeiouy]+').allMatches(s).length;
    return n < 1 ? 1 : n;
  }

  static EnComparison compare(String adj) {
    final String a = adj.trim().toLowerCase();
    if (_irrComp.containsKey(a) && a != 'old') return EnComparison(a, _irrComp[a]![0], 'the ${_irrComp[a]![1]}', 'irregular');
    final int syl = syllables(a);
    if (syl >= 2 && a.endsWith('y') && !_isVowel(a[a.length - 2])) {
      final String st = a.substring(0, a.length - 1);
      return EnComparison(a, '${st}ier', 'the ${st}iest', 'ier');
    }
    if (syl == 1 || _twoSyllableEr.contains(a)) {
      if (a.endsWith('e')) return EnComparison(a, '${a}r', 'the ${a}st', 'r');
      if (syl == 1 && RegExp(r'^[^aeiou]*[aeiou][^aeiouwxy]$').hasMatch(a)) return EnComparison(a, '$a${a[a.length - 1]}er', 'the $a${a[a.length - 1]}est', 'double');
      return EnComparison(a, '${a}er', 'the ${a}est', 'er');
    }
    return EnComparison(a, 'more $a', 'the most $a', 'more');
  }
}
