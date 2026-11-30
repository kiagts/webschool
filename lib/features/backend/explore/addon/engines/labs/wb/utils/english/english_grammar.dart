// ============================================================================
// LAB BAHASA INGGRIS — MESIN TATA BAHASA (tanpa dependensi Flutter, mudah diuji)
// Konjugasi 12+ tense, kalimat positif/negatif/tanya, kalimat pasif.
// ============================================================================

class EnVerb {
  final String base, past, pp;
  final String? third; // bentuk -s tak beraturan (mis. has, goes)
  final String? ing;
  final String id; // arti bahasa Indonesia
  const EnVerb(this.base, this.past, this.pp, this.id, {this.third, this.ing});

  String get s {
    if (third != null) return third!;
    final String b = base;
    if (RegExp(r'(s|x|z|ch|sh|o)$').hasMatch(b)) return '${b}es';
    if (RegExp(r'[^aeiou]y$').hasMatch(b)) return '${b.substring(0, b.length - 1)}ies';
    return '${b}s';
  }

  String get ingForm {
    if (ing != null) return ing!;
    final String b = base;
    if (b.endsWith('ie')) return '${b.substring(0, b.length - 2)}ying';
    if (b.endsWith('e') && !b.endsWith('ee') && b != 'be') return '${b.substring(0, b.length - 1)}ing';
    return '${b}ing';
  }
}

class EnSubject {
  final String word;
  final bool third; // he / she / it / nama
  final bool plural; // we / you / they
  final bool i;
  const EnSubject(this.word, {this.third = false, this.plural = false, this.i = false});

  String get be => i ? 'am' : (third ? 'is' : 'are');
  String get wasWere => (i || third) ? 'was' : 'were';
  String get have => third ? 'has' : 'have';
  String get doDoes => third ? 'does' : 'do';
  String get objectForm => const {'I': 'me', 'He': 'him', 'She': 'her', 'We': 'us', 'They': 'them', 'You': 'you', 'It': 'it'}[word] ?? word;
}

enum EnForm { positive, negative, question }

class EnTense {
  final String id;
  final String name;
  final String nameId;
  final String formulaPos, formulaNeg, formulaQ;
  final String use;
  final List<String> signals;
  // garis waktu: titik/rentang relatif terhadap "sekarang" (0). Satuan bebas -3..3.
  final double start, end;
  final double? ref; // titik acuan lain (past perfect, future perfect)
  final bool progressive;
  const EnTense({
    required this.id,
    required this.name,
    required this.nameId,
    required this.formulaPos,
    required this.formulaNeg,
    required this.formulaQ,
    required this.use,
    required this.signals,
    required this.start,
    required this.end,
    this.ref,
    this.progressive = false,
  });
}

class EnglishGrammar {
  static const List<EnSubject> subjects = [
    EnSubject('I', i: true),
    EnSubject('You', plural: true),
    EnSubject('He', third: true),
    EnSubject('She', third: true),
    EnSubject('We', plural: true),
    EnSubject('They', plural: true),
    EnSubject('Rina', third: true),
    EnSubject('My parents', plural: true),
  ];

  static const List<EnVerb> verbs = [
    EnVerb('study', 'studied', 'studied', 'belajar'),
    EnVerb('play', 'played', 'played', 'bermain'),
    EnVerb('watch', 'watched', 'watched', 'menonton'),
    EnVerb('visit', 'visited', 'visited', 'mengunjungi'),
    EnVerb('cook', 'cooked', 'cooked', 'memasak'),
    EnVerb('clean', 'cleaned', 'cleaned', 'membersihkan'),
    EnVerb('help', 'helped', 'helped', 'membantu'),
    EnVerb('plant', 'planted', 'planted', 'menanam'),
    EnVerb('stop', 'stopped', 'stopped', 'berhenti', ing: 'stopping'),
    EnVerb('write', 'wrote', 'written', 'menulis'),
    EnVerb('read', 'read', 'read', 'membaca'),
    EnVerb('eat', 'ate', 'eaten', 'makan'),
    EnVerb('drink', 'drank', 'drunk', 'minum'),
    EnVerb('go', 'went', 'gone', 'pergi', third: 'goes'),
    EnVerb('do', 'did', 'done', 'mengerjakan', third: 'does'),
    EnVerb('have', 'had', 'had', 'memiliki', third: 'has'),
    EnVerb('make', 'made', 'made', 'membuat'),
    EnVerb('take', 'took', 'taken', 'mengambil'),
    EnVerb('buy', 'bought', 'bought', 'membeli'),
    EnVerb('build', 'built', 'built', 'membangun'),
    EnVerb('see', 'saw', 'seen', 'melihat'),
    EnVerb('speak', 'spoke', 'spoken', 'berbicara'),
    EnVerb('swim', 'swam', 'swum', 'berenang', ing: 'swimming'),
    EnVerb('run', 'ran', 'run', 'berlari', ing: 'running'),
    EnVerb('teach', 'taught', 'taught', 'mengajar'),
    EnVerb('send', 'sent', 'sent', 'mengirim'),
  ];

  static const List<EnTense> tenses = [
    EnTense(
      id: 'simple_present',
      name: 'Simple Present',
      nameId: 'Kebiasaan, fakta, jadwal',
      formulaPos: 'S + V1 (-s/-es untuk he/she/it)',
      formulaNeg: 'S + do/does + not + V1',
      formulaQ: 'Do/Does + S + V1 …?',
      use: 'Kebiasaan atau rutinitas, fakta umum/kebenaran ilmiah, dan jadwal tetap.',
      signals: ['every day', 'usually', 'always', 'often', 'sometimes', 'never', 'on Mondays'],
      start: -2.6,
      end: 2.6,
    ),
    EnTense(
      id: 'present_continuous',
      name: 'Present Continuous',
      nameId: 'Sedang terjadi sekarang',
      formulaPos: 'S + am/is/are + V-ing',
      formulaNeg: 'S + am/is/are + not + V-ing',
      formulaQ: 'Am/Is/Are + S + V-ing …?',
      use: 'Kegiatan yang sedang berlangsung saat ini atau rencana dekat yang sudah pasti.',
      signals: ['now', 'right now', 'at the moment', 'Look!', 'Listen!'],
      start: -0.5,
      end: 0.5,
      progressive: true,
    ),
    EnTense(
      id: 'present_perfect',
      name: 'Present Perfect',
      nameId: 'Sudah terjadi, hasilnya terasa sekarang',
      formulaPos: 'S + have/has + V3',
      formulaNeg: 'S + have/has + not + V3',
      formulaQ: 'Have/Has + S + V3 …?',
      use: 'Pengalaman, kejadian yang baru saja selesai, atau keadaan dari masa lalu sampai sekarang.',
      signals: ['already', 'just', 'yet', 'ever', 'never', 'since 2020', 'for two years'],
      start: -1.8,
      end: 0,
    ),
    EnTense(
      id: 'present_perfect_continuous',
      name: 'Present Perfect Continuous',
      nameId: 'Sudah berlangsung dan masih berlanjut',
      formulaPos: 'S + have/has + been + V-ing',
      formulaNeg: 'S + have/has + not + been + V-ing',
      formulaQ: 'Have/Has + S + been + V-ing …?',
      use: 'Kegiatan yang dimulai di masa lalu dan masih berlangsung hingga sekarang (menekankan durasi).',
      signals: ['for three hours', 'since this morning', 'all day', 'how long'],
      start: -1.8,
      end: 0.15,
      progressive: true,
    ),
    EnTense(
      id: 'simple_past',
      name: 'Simple Past',
      nameId: 'Terjadi dan selesai di masa lampau',
      formulaPos: 'S + V2',
      formulaNeg: 'S + did + not + V1',
      formulaQ: 'Did + S + V1 …?',
      use: 'Kejadian yang terjadi dan selesai pada waktu tertentu di masa lalu (teks recount & narrative).',
      signals: ['yesterday', 'last week', 'two days ago', 'in 2019', 'when I was a child'],
      start: -1.6,
      end: -1.6,
    ),
    EnTense(
      id: 'past_continuous',
      name: 'Past Continuous',
      nameId: 'Sedang terjadi di masa lampau',
      formulaPos: 'S + was/were + V-ing',
      formulaNeg: 'S + was/were + not + V-ing',
      formulaQ: 'Was/Were + S + V-ing …?',
      use: 'Kegiatan yang sedang berlangsung pada saat tertentu di masa lalu, sering disela kejadian lain (when/while).',
      signals: ['at 8 p.m. yesterday', 'while', 'when', 'at that time'],
      start: -2.0,
      end: -1.0,
      progressive: true,
    ),
    EnTense(
      id: 'past_perfect',
      name: 'Past Perfect',
      nameId: 'Sudah terjadi sebelum kejadian lampau lain',
      formulaPos: 'S + had + V3',
      formulaNeg: 'S + had + not + V3',
      formulaQ: 'Had + S + V3 …?',
      use: 'Kejadian yang selesai lebih dulu sebelum kejadian lain di masa lalu.',
      signals: ['before', 'after', 'by the time', 'already … when'],
      start: -2.3,
      end: -2.3,
      ref: -1.2,
    ),
    EnTense(
      id: 'past_perfect_continuous',
      name: 'Past Perfect Continuous',
      nameId: 'Sudah sedang berlangsung sebelum kejadian lampau lain',
      formulaPos: 'S + had + been + V-ing',
      formulaNeg: 'S + had + not + been + V-ing',
      formulaQ: 'Had + S + been + V-ing …?',
      use: 'Kegiatan yang sudah berlangsung beberapa lama sebelum kejadian lain di masa lalu (menekankan lamanya).',
      signals: ['for two hours before', 'since morning when', 'by the time … had been'],
      start: -2.6,
      end: -1.25,
      ref: -1.2,
      progressive: true,
    ),
    EnTense(
      id: 'simple_future',
      name: 'Simple Future (will)',
      nameId: 'Akan terjadi / keputusan spontan',
      formulaPos: 'S + will + V1',
      formulaNeg: 'S + will + not (won\'t) + V1',
      formulaQ: 'Will + S + V1 …?',
      use: 'Prediksi, janji, tawaran, atau keputusan yang diambil saat berbicara.',
      signals: ['tomorrow', 'next week', 'soon', 'in 2030', 'I think'],
      start: 1.6,
      end: 1.6,
    ),
    EnTense(
      id: 'future_continuous',
      name: 'Future Continuous',
      nameId: 'Akan sedang berlangsung',
      formulaPos: 'S + will + be + V-ing',
      formulaNeg: 'S + will + not + be + V-ing',
      formulaQ: 'Will + S + be + V-ing …?',
      use: 'Kegiatan yang akan sedang berlangsung pada waktu tertentu di masa depan.',
      signals: ['at this time tomorrow', 'at 9 a.m. next Monday'],
      start: 1.0,
      end: 2.0,
      progressive: true,
    ),
    EnTense(
      id: 'future_perfect',
      name: 'Future Perfect',
      nameId: 'Sudah selesai sebelum waktu tertentu di masa depan',
      formulaPos: 'S + will + have + V3',
      formulaNeg: 'S + will + not + have + V3',
      formulaQ: 'Will + S + have + V3 …?',
      use: 'Kegiatan yang sudah selesai sebelum suatu titik waktu di masa depan.',
      signals: ['by next month', 'by the end of the year', 'by 2030'],
      start: 1.1,
      end: 1.1,
      ref: 2.1,
    ),
    EnTense(
      id: 'future_perfect_continuous',
      name: 'Future Perfect Continuous',
      nameId: 'Akan sudah sedang berlangsung sampai waktu tertentu di masa depan',
      formulaPos: 'S + will + have + been + V-ing',
      formulaNeg: 'S + will + not + have + been + V-ing',
      formulaQ: 'Will + S + have + been + V-ing …?',
      use: 'Menekankan lamanya kegiatan yang terus berlangsung sampai suatu titik di masa depan.',
      signals: ['for 5 years by 2030', 'by next June … for', 'by the time … for'],
      start: -0.4,
      end: 2.05,
      ref: 2.1,
      progressive: true,
    ),
    EnTense(
      id: 'past_future',
      name: 'Past Future (would)',
      nameId: 'Akan … (dilihat dari masa lalu)',
      formulaPos: 'S + would + V1',
      formulaNeg: 'S + would + not + V1',
      formulaQ: 'Would + S + V1 …?',
      use: 'Rencana/janji yang dibuat di masa lalu, banyak dipakai dalam kalimat tidak langsung (reported speech).',
      signals: ['the next day', 'the following week', 'said that … would'],
      start: -0.8,
      end: -0.8,
      ref: -1.8,
    ),
    EnTense(
      id: 'past_future_continuous',
      name: 'Past Future Continuous',
      nameId: 'Akan sedang … (dilihat dari masa lalu)',
      formulaPos: 'S + would + be + V-ing',
      formulaNeg: 'S + would + not + be + V-ing',
      formulaQ: 'Would + S + be + V-ing …?',
      use: 'Kegiatan yang (menurut sudut pandang masa lalu) akan sedang berlangsung pada saat tertentu sesudahnya.',
      signals: ['at that time the next day', 'said that … would be'],
      start: -1.1,
      end: -0.5,
      ref: -1.8,
      progressive: true,
    ),
    EnTense(
      id: 'past_future_perfect',
      name: 'Past Future Perfect',
      nameId: 'Akan sudah … (dilihat dari masa lalu); pengandaian lampau',
      formulaPos: 'S + would + have + V3',
      formulaNeg: 'S + would + not + have + V3',
      formulaQ: 'Would + S + have + V3 …?',
      use: 'Sesuatu yang seharusnya sudah selesai menurut sudut pandang masa lalu; juga dipakai pada conditional tipe 3.',
      signals: ['by then', 'if … had …, … would have', 'said that … would have'],
      start: -0.9,
      end: -0.9,
      ref: -1.8,
    ),
    EnTense(
      id: 'past_future_perfect_continuous',
      name: 'Past Future Perfect Continuous',
      nameId: 'Akan sudah sedang … (dilihat dari masa lalu)',
      formulaPos: 'S + would + have + been + V-ing',
      formulaNeg: 'S + would + not + have + been + V-ing',
      formulaQ: 'Would + S + have + been + V-ing …?',
      use: 'Menekankan lamanya kegiatan yang (menurut sudut pandang masa lalu) akan sudah berlangsung sampai titik tertentu.',
      signals: ['for a year by then', 'said that … would have been'],
      start: -1.5,
      end: -0.55,
      ref: -1.8,
      progressive: true,
    ),
    EnTense(
      id: 'going_to',
      name: 'Be Going To',
      nameId: 'Rencana / niat yang sudah dipikirkan',
      formulaPos: 'S + am/is/are + going to + V1',
      formulaNeg: 'S + am/is/are + not + going to + V1',
      formulaQ: 'Am/Is/Are + S + going to + V1 …?',
      use: 'Rencana yang sudah diputuskan sebelumnya atau prediksi berdasarkan bukti yang terlihat.',
      signals: ['tomorrow', 'next holiday', 'this weekend', 'Look at the clouds!'],
      start: 1.4,
      end: 1.4,
      ref: 0,
    ),
  ];

  /// Kelompok 16 tenses (going to = tambahan di luar 16).
  static String groupOf(String id) {
    if (id == 'going_to') return 'Tambahan';
    if (id.startsWith('past_future')) return 'Past Future';
    if (id.contains('present')) return 'Present';
    if (id.contains('past')) return 'Past';
    return 'Future';
  }

  static EnTense tense(String id) => tenses.firstWhere((t) => t.id == id, orElse: () => tenses.first);

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// Bentuk kalimat lengkap. [object] boleh kosong.
  static String build(String tenseId, EnSubject su, EnVerb v, String object, EnForm form) {
    final String s = su.word;
    final String o = object.trim().isEmpty ? '' : ' ${object.trim()}';
    String pos, neg, q;
    switch (tenseId) {
      case 'simple_present':
        pos = '$s ${su.third ? v.s : v.base}$o';
        neg = '$s ${su.doDoes} not ${v.base}$o';
        q = '${_cap(su.doDoes)} ${_low(s)} ${v.base}$o';
        break;
      case 'present_continuous':
        pos = '$s ${su.be} ${v.ingForm}$o';
        neg = '$s ${su.be} not ${v.ingForm}$o';
        q = '${_cap(su.be)} ${_low(s)} ${v.ingForm}$o';
        break;
      case 'present_perfect':
        pos = '$s ${su.have} ${v.pp}$o';
        neg = '$s ${su.have} not ${v.pp}$o';
        q = '${_cap(su.have)} ${_low(s)} ${v.pp}$o';
        break;
      case 'present_perfect_continuous':
        pos = '$s ${su.have} been ${v.ingForm}$o';
        neg = '$s ${su.have} not been ${v.ingForm}$o';
        q = '${_cap(su.have)} ${_low(s)} been ${v.ingForm}$o';
        break;
      case 'simple_past':
        pos = '$s ${v.past}$o';
        neg = '$s did not ${v.base}$o';
        q = 'Did ${_low(s)} ${v.base}$o';
        break;
      case 'past_continuous':
        pos = '$s ${su.wasWere} ${v.ingForm}$o';
        neg = '$s ${su.wasWere} not ${v.ingForm}$o';
        q = '${_cap(su.wasWere)} ${_low(s)} ${v.ingForm}$o';
        break;
      case 'past_perfect':
        pos = '$s had ${v.pp}$o';
        neg = '$s had not ${v.pp}$o';
        q = 'Had ${_low(s)} ${v.pp}$o';
        break;
      case 'simple_future':
        pos = '$s will ${v.base}$o';
        neg = '$s will not ${v.base}$o';
        q = 'Will ${_low(s)} ${v.base}$o';
        break;
      case 'going_to':
        pos = '$s ${su.be} going to ${v.base}$o';
        neg = '$s ${su.be} not going to ${v.base}$o';
        q = '${_cap(su.be)} ${_low(s)} going to ${v.base}$o';
        break;
      case 'future_continuous':
        pos = '$s will be ${v.ingForm}$o';
        neg = '$s will not be ${v.ingForm}$o';
        q = 'Will ${_low(s)} be ${v.ingForm}$o';
        break;
      case 'future_perfect':
        pos = '$s will have ${v.pp}$o';
        neg = '$s will not have ${v.pp}$o';
        q = 'Will ${_low(s)} have ${v.pp}$o';
        break;
      case 'past_future':
        pos = '$s would ${v.base}$o';
        neg = '$s would not ${v.base}$o';
        q = 'Would ${_low(s)} ${v.base}$o';
        break;
      case 'past_perfect_continuous':
        pos = '$s had been ${v.ingForm}$o';
        neg = '$s had not been ${v.ingForm}$o';
        q = 'Had ${_low(s)} been ${v.ingForm}$o';
        break;
      case 'future_perfect_continuous':
        pos = '$s will have been ${v.ingForm}$o';
        neg = '$s will not have been ${v.ingForm}$o';
        q = 'Will ${_low(s)} have been ${v.ingForm}$o';
        break;
      case 'past_future_continuous':
        pos = '$s would be ${v.ingForm}$o';
        neg = '$s would not be ${v.ingForm}$o';
        q = 'Would ${_low(s)} be ${v.ingForm}$o';
        break;
      case 'past_future_perfect':
        pos = '$s would have ${v.pp}$o';
        neg = '$s would not have ${v.pp}$o';
        q = 'Would ${_low(s)} have ${v.pp}$o';
        break;
      case 'past_future_perfect_continuous':
        pos = '$s would have been ${v.ingForm}$o';
        neg = '$s would not have been ${v.ingForm}$o';
        q = 'Would ${_low(s)} have been ${v.ingForm}$o';
        break;
      default:
        pos = neg = q = '';
    }
    switch (form) {
      case EnForm.positive:
        return '$pos.';
      case EnForm.negative:
        return '$neg.';
      case EnForm.question:
        return '$q?';
    }
  }

  /// "I" tetap kapital, nama diri tetap; selain itu huruf kecil di tengah kalimat.
  static String _low(String s) {
    if (s == 'I') return s;
    if (s.isNotEmpty && const ['He', 'She', 'We', 'They', 'You', 'It', 'My parents'].contains(s)) return s[0].toLowerCase() + s.substring(1);
    return s;
  }

  /// Kalimat pasif: Object + be (sesuai tense) + V3 (+ by agent).
  static String passive(String tenseId, String objectNoun, bool objectPlural, EnVerb v, {String agent = ''}) {
    final String by = agent.trim().isEmpty ? '' : ' by ${agent.trim()}';
    final String be;
    switch (tenseId) {
      case 'simple_present':
        be = objectPlural ? 'are' : 'is';
        break;
      case 'present_continuous':
        be = objectPlural ? 'are being' : 'is being';
        break;
      case 'present_perfect':
        be = objectPlural ? 'have been' : 'has been';
        break;
      case 'simple_past':
        be = objectPlural ? 'were' : 'was';
        break;
      case 'past_continuous':
        be = objectPlural ? 'were being' : 'was being';
        break;
      case 'past_perfect':
        be = 'had been';
        break;
      case 'simple_future':
        be = 'will be';
        break;
      case 'going_to':
        be = objectPlural ? 'are going to be' : 'is going to be';
        break;
      case 'future_perfect':
        be = 'will have been';
        break;
      case 'past_future':
        be = 'would be';
        break;
      case 'past_future_perfect':
        be = 'would have been';
        break;
      default:
        be = objectPlural ? 'are' : 'is';
    }
    return '${_cap(objectNoun)} $be ${v.pp}$by.';
  }

  /// Kemiripan dua kalimat (0..1) berdasarkan kata — untuk menilai ucapan.
  static double similarity(String a, String b) {
    List<String> words(String s) => s.toLowerCase().replaceAll(RegExp(r"[^a-z0-9' ]"), ' ').split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final List<String> wa = words(a), wb = words(b);
    if (wa.isEmpty || wb.isEmpty) return 0;
    // LCS kata
    final List<List<int>> dp = List.generate(wa.length + 1, (_) => List<int>.filled(wb.length + 1, 0));
    for (int i = 1; i <= wa.length; i++) {
      for (int j = 1; j <= wb.length; j++) {
        dp[i][j] = wa[i - 1] == wb[j - 1] ? dp[i - 1][j - 1] + 1 : (dp[i - 1][j] > dp[i][j - 1] ? dp[i - 1][j] : dp[i][j - 1]);
      }
    }
    return 2 * dp[wa.length][wb.length] / (wa.length + wb.length);
  }

  /// Normalisasi untuk membandingkan jawaban susun kalimat.
  static String norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
}
