// ============================================================================
// LAB BAHASA INGGRIS — MESIN SINGULAR ⇄ PLURAL (kata benda apa saja)
// ----------------------------------------------------------------------------
// Tidak bergantung pada daftar kata tetap: setiap kata benda yang diketik
// diproses dengan urutan
//   1. kamus pengecualian (±600 kata: tak beraturan, Latin/Yunani, Italia,
//      Prancis, Ibrani, -o, -f/-fe, bentuk sama, uncountable, selalu jamak)
//   2. akhiran gabungan (policewoman, grandchild, salesperson, goldfish …)
//   3. aturan ejaan umum (-s, -es, -ies, -ys, -ves, -oes, -zzes, -ch /k/ …)
// Juga menangani frasa & kata majemuk (mother-in-law → mothers-in-law,
// passer-by → passers-by, cup of tea → cups of tea, attorney general →
// attorneys general, woman doctor → women doctors), singkatan (CD → CDs),
// angka (1990 → 1990s), huruf (a → a's), nama diri (Kennedy → Kennedys),
// pelestarian huruf kapital, deteksi kata yang SUDAH jamak, dan kebalikannya
// (plural → singular). Tanpa dependensi Flutter (mudah diuji).
// ============================================================================

enum EnCountability { countable, uncountable, both, pluralOnly, same }

class EnPluralResult {
  final String input; // teks yang diketik (dirapikan)
  final String singular; // bentuk tunggal (frasa)
  final String plural; // bentuk jamak utama
  final List<String> alternatives; // bentuk jamak lain yang juga benar
  final String ruleId;
  final String explanation; // penjelasan Bahasa Indonesia
  final EnCountability countability;
  final bool known; // ditemukan di kamus pengecualian
  final bool looksPlural; // input tampaknya sudah jamak
  final String? unit; // wadah untuk uncountable ("glass") atau "pair"
  final String head; // kata inti tunggal (untuk a/an & bunyi akhiran)
  final String note; // catatan tambahan (mis. "kata sifat")
  const EnPluralResult({
    required this.input,
    required this.singular,
    required this.plural,
    this.alternatives = const <String>[],
    required this.ruleId,
    required this.explanation,
    this.countability = EnCountability.countable,
    this.known = false,
    this.looksPlural = false,
    this.unit,
    required this.head,
    this.note = '',
  });

  bool get countable => countability == EnCountability.countable || countability == EnCountability.both || countability == EnCountability.same;
  bool get changes => plural != singular;

  String get countabilityLabel => const {
        EnCountability.countable: 'Countable (bisa dihitung)',
        EnCountability.uncountable: 'Uncountable (tak terhitung)',
        EnCountability.both: 'Countable & uncountable',
        EnCountability.pluralOnly: 'Selalu jamak (plural only)',
        EnCountability.same: 'Tunggal = jamak',
      }[countability]!;

  /// Cara membaca akhiran jamak.
  String get endingSound {
    switch (ruleId) {
      case 'regular':
      case 'ys':
      case 'fs':
      case 'os':
      case 'ful':
      case 'acronym':
      case 'number':
      case 'proper':
      case 'compound':
        return EnglishPlural.sSound(head);
      case 'es':
      case 'zzes':
        return '/ɪz/';
      case 'ies':
      case 'ves':
      case 'oes':
        return '/z/';
      default:
        return '—';
    }
  }

  String get possessiveSingular => "$singular's";
  String get possessivePlural => plural.endsWith('s') ? "$plural'" : "$plural's";

  /// Contoh kalimat yang dibentuk otomatis untuk kata ini.
  List<String> get examples {
    final String s = singular, p = plural;
    final String a = EnglishPlural.article(s);
    switch (countability) {
      case EnCountability.uncountable:
        final String u = unit ?? 'piece';
        final String us = EnglishPlural.pluralize(u).plural;
        return [
          'There is some $s.',
          'How much $s do you need?',
          'I need ${EnglishPlural.article(u)} $u of $s.',
          'She bought two $us of $s.',
          '${_cap(s)} is important.',
        ];
      case EnCountability.pluralOnly:
        return [
          'These $p are new.',
          'My $p are on the table.',
          if (unit == 'pair') ...['I bought a pair of $p.', 'She has three pairs of $p.'] else 'The $p were very useful.',
        ];
      case EnCountability.same:
        return [
          'I can see one $s.',
          'There are many $p.',
          'Look! Three $p are over there.',
          'How many $p are there?',
        ];
      case EnCountability.countable:
      case EnCountability.both:
        return [
          'This is $a $s. These are $p.',
          'There is one $s. There are three $p.',
          'How many $p do you have?',
          'The $s is here. The $p are here.',
          if (countability == EnCountability.both) 'Uncountable: There is some $s. / How much $s …?',
        ];
    }
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class EnSingularResult {
  final String input, singular;
  final List<String> alternatives;
  final String explanation;
  final bool wasPlural;
  const EnSingularResult(this.input, this.singular, this.alternatives, this.explanation, this.wasPlural);
}

class _W {
  final String plural;
  final List<String> alts;
  final String rule, expl;
  final EnCountability count;
  final bool known;
  final String? unit;
  final String note;
  const _W(this.plural, this.rule, this.expl, {this.alts = const <String>[], this.count = EnCountability.countable, this.known = false, this.unit, this.note = ''});
}

class EnglishPlural {
  // ==========================================================================
  // ATURAN (untuk tampilan)
  // ==========================================================================
  static const Map<String, String> rules = {
    'regular': 'Umumnya tambah -s.',
    'pronoun': 'Kata ganti/penunjuk: punya pasangan jamak sendiri (this → these, it → they, is → are).',
    'es': 'Berakhiran -s, -ss, -sh, -ch, -x, -z → tambah -es.',
    'ies': 'Konsonan + y → y diganti -ies.',
    'ys': 'Vokal + y → cukup tambah -s.',
    'ves': 'Berakhiran -f / -fe → diganti -ves.',
    'fs': 'Berakhiran -f / -fe (pengecualian) → cukup tambah -s.',
    'oes': 'Konsonan + o (kata tertentu) → tambah -es.',
    'os': 'Berakhiran -o (vokal + o, kata serapan, singkatan) → cukup tambah -s.',
    'men': 'Berakhiran -man → -men.',
    'irregular': 'Tidak beraturan: bentuknya berubah dan harus dihafal.',
    'same': 'Bentuk tunggal = jamak (tidak berubah).',
    'latin': 'Serapan Latin/Yunani: -us → -i, -is → -es, -on/-um → -a, -a → -ae, -ex/-ix → -ices.',
    'foreign': 'Serapan Prancis/Italia/Ibrani: -eau → -eaux, -o → -i, + -im.',
    'uncountable': 'Tak terhitung (uncountable): tidak punya bentuk jamak; pakai some / much / a glass of / a piece of.',
    'tantum': 'Selalu jamak (plural only): dipakai dengan kata kerja jamak; hitung dengan "a pair of …".',
    'zzes': 'Satu vokal + z → z digandakan + -es (quiz → quizzes).',
    'compound': 'Kata majemuk: yang dijamakkan adalah kata intinya.',
    'acronym': 'Singkatan: cukup tambah -s kecil (CDs, ATMs) — tanpa apostrof.',
    'number': 'Angka/tahun: tambah -s (the 1990s).',
    'letter': "Huruf: tambah 's agar tidak membingungkan (mind your p's and q's).",
    'proper': 'Nama diri (keluarga): tambah -s, atau -es setelah s, x, z, ch, sh; -y tidak berubah (the Kennedys).',
    'ful': 'Berakhiran -ful (ukuran) → tambah -s di akhir (spoonfuls).',
    'notnoun': 'Bukan kata benda: kata sifat/keterangan tidak punya bentuk jamak.',
  };

  // ==========================================================================
  // KAMUS
  // ==========================================================================
  /// Tak beraturan murni.
  static const Map<String, List<String>> _irregular = {
    'man': ['men'], 'woman': ['women'], 'child': ['children'], 'person': ['people', 'persons'], 'foot': ['feet'], 'tooth': ['teeth'],
    'goose': ['geese'], 'mouse': ['mice', 'mouses'], 'louse': ['lice'], 'ox': ['oxen'], 'die': ['dice', 'dies'], 'penny': ['pennies', 'pence'],
    'brother': ['brothers', 'brethren'], 'cow': ['cows', 'kine'], 'genus': ['genera'], 'corpus': ['corpora', 'corpuses'], 'opus': ['opuses'],
    'quiz': ['quizzes'], 'beau': ['beaux', 'beaus'], 'staff': ['staffs', 'staves'], 'money': ['moneys', 'monies'], 'cherub': ['cherubim', 'cherubs'],
    'seraph': ['seraphim', 'seraphs'], 'kibbutz': ['kibbutzim'], 'goy': ['goyim'], 'graffito': ['graffiti'], 'paparazzo': ['paparazzi'],
    'phenomenon': ['phenomena'], 'criterion': ['criteria'], 'automaton': ['automata', 'automatons'], 'polyhedron': ['polyhedra', 'polyhedrons'],
    'ganglion': ['ganglia', 'ganglions'], 'octopus': ['octopuses', 'octopi'], 'platypus': ['platypuses'], 'hippopotamus': ['hippopotamuses', 'hippopotami'],
    'rhinoceros': ['rhinoceroses', 'rhinos'], 'mongoose': ['mongooses'], 'by': ['bys'], 'yes': ['yeses'], 'no': ['noes', 'nos'], 'mr': ['messrs'], 'madam': ['madams', 'mesdames'],
    'sphinx': ['sphinxes', 'sphinges'], 'iris': ['irises'], 'axis': ['axes'], 'testis': ['testes'], 'ovum': ['ova'], 'stoma': ['stomata', 'stomas'],
    'stigma': ['stigmata', 'stigmas'], 'schema': ['schemata', 'schemas'], 'dogma': ['dogmas', 'dogmata'], 'lemma': ['lemmas', 'lemmata'], 'carcinoma': ['carcinomas', 'carcinomata'],
  };

  /// Latin / Yunani (bentuk utama dulu).
  static const Map<String, List<String>> _latin = {
    // -us → -i
    'alumnus': ['alumni'], 'cactus': ['cacti', 'cactuses'], 'fungus': ['fungi', 'funguses'], 'nucleus': ['nuclei'], 'radius': ['radii', 'radiuses'],
    'stimulus': ['stimuli'], 'syllabus': ['syllabi', 'syllabuses'], 'focus': ['foci', 'focuses'], 'locus': ['loci'], 'bacillus': ['bacilli'], 'magus': ['magi'],
    'terminus': ['termini', 'terminuses'], 'nautilus': ['nautiluses', 'nautili'], 'papyrus': ['papyri', 'papyruses'], 'thesaurus': ['thesauri', 'thesauruses'],
    'uterus': ['uteri', 'uteruses'], 'calculus': ['calculi'], 'gladiolus': ['gladioli'], 'stylus': ['styli', 'styluses'], 'tumulus': ['tumuli'],
    'incubus': ['incubi'], 'succubus': ['succubi'], 'sarcophagus': ['sarcophagi'], 'esophagus': ['esophagi'], 'oesophagus': ['oesophagi'], 'humerus': ['humeri'],
    'bronchus': ['bronchi'], 'embolus': ['emboli'], 'fetus': ['fetuses'], 'virus': ['viruses'], 'campus': ['campuses'], 'bonus': ['bonuses'],
    // -is → -es
    'analysis': ['analyses'], 'basis': ['bases'], 'crisis': ['crises'], 'diagnosis': ['diagnoses'], 'ellipsis': ['ellipses'], 'hypothesis': ['hypotheses'],
    'oasis': ['oases'], 'paralysis': ['paralyses'], 'parenthesis': ['parentheses'], 'synopsis': ['synopses'], 'synthesis': ['syntheses'], 'thesis': ['theses'],
    'emphasis': ['emphases'], 'neurosis': ['neuroses'], 'prognosis': ['prognoses'], 'metamorphosis': ['metamorphoses'], 'nemesis': ['nemeses'],
    'antithesis': ['antitheses'], 'prosthesis': ['prostheses'], 'mitosis': ['mitoses'], 'meiosis': ['meioses'], 'osmosis': ['osmoses'], 'psychosis': ['psychoses'],
    'thrombosis': ['thromboses'], 'cirrhosis': ['cirrhoses'], 'apotheosis': ['apotheoses'], 'catharsis': ['catharses'], 'periphrasis': ['periphrases'],
    // -um → -a
    'bacterium': ['bacteria'], 'curriculum': ['curricula', 'curriculums'], 'datum': ['data'], 'medium': ['media', 'mediums'], 'memorandum': ['memoranda', 'memorandums'],
    'millennium': ['millennia', 'millenniums'], 'stratum': ['strata'], 'symposium': ['symposia', 'symposiums'], 'erratum': ['errata'], 'addendum': ['addenda'],
    'aquarium': ['aquariums', 'aquaria'], 'referendum': ['referendums', 'referenda'], 'stadium': ['stadiums', 'stadia'], 'forum': ['forums', 'fora'],
    'consortium': ['consortia', 'consortiums'], 'spectrum': ['spectra', 'spectrums'], 'maximum': ['maxima', 'maximums'], 'minimum': ['minima', 'minimums'],
    'optimum': ['optima', 'optimums'], 'quantum': ['quanta'], 'podium': ['podiums', 'podia'], 'cranium': ['crania', 'craniums'], 'atrium': ['atria', 'atriums'],
    'auditorium': ['auditoriums', 'auditoria'], 'moratorium': ['moratoriums', 'moratoria'], 'sanatorium': ['sanatoriums', 'sanatoria'], 'emporium': ['emporiums', 'emporia'],
    'gymnasium': ['gymnasiums', 'gymnasia'], 'honorarium': ['honorariums', 'honoraria'], 'compendium': ['compendiums', 'compendia'], 'continuum': ['continua', 'continuums'],
    'cerebellum': ['cerebella', 'cerebellums'], 'flagellum': ['flagella'], 'cilium': ['cilia'], 'epithelium': ['epithelia'], 'mycelium': ['mycelia'],
    'septum': ['septa'], 'serum': ['serums', 'sera'], 'vacuum': ['vacuums', 'vacua'], 'momentum': ['momenta', 'momentums'], 'ultimatum': ['ultimatums', 'ultimata'],
    'candelabrum': ['candelabra'], 'desideratum': ['desiderata'], 'scrotum': ['scrota', 'scrotums'], 'labium': ['labia'], 'phylum': ['phyla'],
    // -on → -a
    'mitochondrion': ['mitochondria'], 'tetrahedron': ['tetrahedra', 'tetrahedrons'], 'octahedron': ['octahedra', 'octahedrons'], 'protozoon': ['protozoa'],
    'spermatozoon': ['spermatozoa'], 'noumenon': ['noumena'], 'oxymoron': ['oxymorons', 'oxymora'],
    // -a → -ae
    'alga': ['algae'], 'larva': ['larvae'], 'vertebra': ['vertebrae', 'vertebras'], 'antenna': ['antennae', 'antennas'], 'formula': ['formulas', 'formulae'],
    'nebula': ['nebulae', 'nebulas'], 'alumna': ['alumnae'], 'supernova': ['supernovae', 'supernovas'], 'nova': ['novae', 'novas'], 'amoeba': ['amoebas', 'amoebae'],
    'aurora': ['auroras', 'aurorae'], 'persona': ['personas', 'personae'], 'minutia': ['minutiae'], 'vita': ['vitae'], 'lamina': ['laminae', 'laminas'],
    'cornea': ['corneas', 'corneae'], 'retina': ['retinas', 'retinae'], 'pupa': ['pupae', 'pupas'], 'hypha': ['hyphae'], 'trachea': ['tracheae', 'tracheas'],
    'scapula': ['scapulae', 'scapulas'], 'tibia': ['tibiae', 'tibias'], 'fibula': ['fibulae', 'fibulas'], 'ulna': ['ulnae', 'ulnas'], 'patella': ['patellae', 'patellas'],
    'placenta': ['placentas', 'placentae'], 'vagina': ['vaginas', 'vaginae'], 'lacuna': ['lacunae', 'lacunas'], 'macula': ['maculae'], 'papilla': ['papillae'],
    // -ex / -ix → -ices
    'index': ['indexes', 'indices'], 'appendix': ['appendices', 'appendixes'], 'matrix': ['matrices', 'matrixes'], 'vertex': ['vertices', 'vertexes'],
    'vortex': ['vortices', 'vortexes'], 'apex': ['apexes', 'apices'], 'cortex': ['cortices', 'cortexes'], 'helix': ['helices', 'helixes'], 'codex': ['codices'],
    'simplex': ['simplexes', 'simplices'], 'radix': ['radices', 'radixes'], 'cervix': ['cervices', 'cervixes'], 'calix': ['calices'],
    'murex': ['murices'], 'silex': ['silices'], 'fornix': ['fornices'],
  };

  /// Prancis / Italia.
  static const Map<String, List<String>> _foreign = {
    'bureau': ['bureaus', 'bureaux'], 'plateau': ['plateaus', 'plateaux'], 'chateau': ['chateaux', 'chateaus'], 'château': ['châteaux'], 'tableau': ['tableaux', 'tableaus'],
    'gateau': ['gateaux'], 'portmanteau': ['portmanteaus', 'portmanteaux'], 'trousseau': ['trousseaux', 'trousseaus'], 'adieu': ['adieus', 'adieux'],
    'milieu': ['milieus', 'milieux'], 'chapeau': ['chapeaux', 'chapeaus'], 'flambeau': ['flambeaux', 'flambeaus'], 'rondeau': ['rondeaux'], 'bandeau': ['bandeaux', 'bandeaus'],
    'libretto': ['librettos', 'libretti'], 'tempo': ['tempos', 'tempi'], 'virtuoso': ['virtuosos', 'virtuosi'], 'concerto': ['concertos', 'concerti'], 'soprano': ['sopranos', 'soprani'],
    'cello': ['cellos', 'celli'], 'maestro': ['maestros', 'maestri'], 'solo': ['solos', 'soli'], 'crescendo': ['crescendos', 'crescendi'], 'intermezzo': ['intermezzos', 'intermezzi'],
    'scherzo': ['scherzos', 'scherzi'], 'bambino': ['bambinos', 'bambini'], 'putto': ['putti'], 'lira': ['lire', 'liras'],
    'faux pas': ['faux pas'], 'chassis': ['chassis'], 'corps': ['corps'], 'rendezvous': ['rendezvous'], 'bourgeois': ['bourgeois'], 'patois': ['patois'], 'precis': ['precis'],
  };

  /// Konsonan + o → -es (utama) — dengan bentuk alternatif bila ada.
  static const Map<String, List<String>> _oes = {
    'echo': ['echoes'], 'embargo': ['embargoes'], 'hero': ['heroes'], 'potato': ['potatoes'], 'tomato': ['tomatoes'], 'torpedo': ['torpedoes'], 'veto': ['vetoes'],
    'volcano': ['volcanoes', 'volcanos'], 'mosquito': ['mosquitoes', 'mosquitos'], 'buffalo': ['buffaloes', 'buffalo', 'buffalos'], 'domino': ['dominoes'],
    'cargo': ['cargoes', 'cargos'], 'tornado': ['tornadoes', 'tornados'], 'motto': ['mottoes', 'mottos'], 'grotto': ['grottoes', 'grottos'], 'mango': ['mangoes', 'mangos'],
    'zero': ['zeros', 'zeroes'], 'halo': ['haloes', 'halos'], 'go': ['goes'], 'banjo': ['banjos', 'banjoes'], 'flamingo': ['flamingos', 'flamingoes'],
    'ghetto': ['ghettos', 'ghettoes'], 'innuendo': ['innuendos', 'innuendoes'], 'manifesto': ['manifestos', 'manifestoes'], 'memento': ['mementos', 'mementoes'],
    'desperado': ['desperadoes', 'desperados'], 'fresco': ['frescoes', 'frescos'], 'hobo': ['hoboes', 'hobos'], 'lasso': ['lassos', 'lassoes'], 'mulatto': ['mulattoes'],
    'peccadillo': ['peccadilloes', 'peccadillos'], 'portico': ['porticoes', 'porticos'], 'stucco': ['stuccoes', 'stuccos'], 'tuxedo': ['tuxedos', 'tuxedoes'],
    'archipelago': ['archipelagos', 'archipelagoes'], 'calico': ['calicoes', 'calicos'], 'farrago': ['farragoes'], 'fiasco': ['fiascos', 'fiascoes'], 'gecko': ['geckos', 'geckoes'],
    'mistletoe': ['mistletoes'], 'noe': ['noes'],
  };

  /// -f / -fe → -ves (utama), dengan alternatif.
  static const Map<String, List<String>> _ves = {
    'leaf': ['leaves'], 'loaf': ['loaves'], 'thief': ['thieves'], 'sheaf': ['sheaves'], 'shelf': ['shelves'], 'elf': ['elves'], 'self': ['selves'], 'wolf': ['wolves'],
    'calf': ['calves'], 'half': ['halves'], 'knife': ['knives'], 'wife': ['wives'], 'life': ['lives'], 'scarf': ['scarves', 'scarfs'], 'wharf': ['wharves', 'wharfs'],
    'hoof': ['hooves', 'hoofs'], 'dwarf': ['dwarfs', 'dwarves'], 'turf': ['turfs', 'turves'], 'handkerchief': ['handkerchiefs', 'handkerchieves'],
    'midwife': ['midwives'], 'housewife': ['housewives'], 'penknife': ['penknives'], 'jackknife': ['jackknives'], 'werewolf': ['werewolves'], 'bookshelf': ['bookshelves'],
    'yourself': ['yourselves'],
    'still life': ['still lifes'], 'afterlife': ['afterlives'], 'lowlife': ['lowlifes', 'lowlives'], 'wildlife': ['wildlife'], 'nightlife': ['nightlife'],
  };

  /// -f / -fe yang cukup + s.
  static const Set<String> _fs = {
    'roof', 'chief', 'belief', 'proof', 'cliff', 'chef', 'safe', 'giraffe', 'reef', 'brief', 'cafe', 'café', 'gulf', 'cuff', 'puff', 'sniff', 'staff', 'stuff',
    'tariff', 'sheriff', 'plaintiff', 'bailiff', 'mastiff', 'motif', 'serif', 'riff', 'spoof', 'goof', 'hoof', 'oaf', 'waif', 'fief', 'grief', 'kerchief', 'mischief',
    'carafe', 'gaffe', 'strafe', 'fife', 'rife', 'golf', 'dwarf', 'surf', 'turf', 'scarf', 'wharf', 'beef', 'clef', 'muff', 'bluff', 'scruff', 'ruff',
  };

  /// -ch dibaca /k/ → cukup + s.
  static const Set<String> _chK = {
    'stomach', 'monarch', 'epoch', 'patriarch', 'matriarch', 'oligarch', 'tech', 'loch', 'eunuch', 'czech', 'triptych', 'conch', 'lough', 'stomachache', 'tetrarch',
    'hierarch', 'heresiarch', 'pentateuch', 'ouch', 'mach', 'bach', 'reich', 'dich', 'chech', 'psych', 'diptych', 'polyptych', 'distich', 'hemistich', 'synch', 'sync',
  };

  /// Satu vokal + z → -zzes.
  static const Set<String> _zz = {'quiz', 'fez', 'whiz', 'biz', 'friz', 'swiz'};

  /// Bentuk tunggal = jamak.
  static const Map<String, List<String>> _same = {
    'sheep': [], 'deer': [], 'fish': ['fishes'], 'moose': [], 'swine': [], 'bison': [], 'salmon': [], 'trout': [], 'cod': [], 'tuna': ['tunas'], 'shrimp': ['shrimps'],
    'squid': ['squids'], 'aircraft': [], 'spacecraft': [], 'hovercraft': [], 'watercraft': [], 'airship': [], 'series': [], 'species': [], 'means': [], 'offspring': ['offsprings'],
    'headquarters': [], 'crossroads': [], 'barracks': [], 'gallows': [], 'corps': [], 'chassis': [], 'swiss': [], 'chinese': [], 'japanese': [], 'portuguese': [],
    'vietnamese': [], 'lebanese': [], 'sudanese': [], 'burmese': [], 'balinese': [], 'javanese': [], 'sundanese': [], 'taiwanese': [], 'nepalese': [], 'maltese': [],
    'senegalese': [], 'congolese': [], 'sioux': [], 'grouse': [], 'reindeer': [], 'pike': ['pikes'], 'carp': ['carps'], 'plaice': [], 'haddock': [], 'mackerel': ['mackerels'],
    'halibut': ['halibuts'], 'herring': ['herrings'], 'sardine': ['sardines'], 'elk': ['elks'], 'caribou': ['caribous'], 'antelope': ['antelopes'], 'quail': ['quails'],
    'goldfish': ['goldfishes'], 'catfish': ['catfishes'], 'swordfish': ['swordfishes'], 'starfish': ['starfishes'], 'jellyfish': ['jellyfishes'], 'shellfish': ['shellfishes'],
    'crayfish': ['crayfishes'], 'monkfish': [], 'tilapia': ['tilapias'], 'yak': ['yaks'], 'dozen': ['dozens'], 'hundred': ['hundreds'], 'thousand': ['thousands'],
    'million': ['millions'], 'billion': ['billions'], 'hertz': [], 'kudos': [], 'mews': [], 'innings': [], 'bellows': [], 'forceps': [], 'gross': [], 'pokemon': [],
  };

  /// Selalu jamak (plural only). Nilai true = dihitung dengan "pair".
  static const Map<String, bool> _tantum = {
    'scissors': true, 'trousers': true, 'jeans': true, 'pants': true, 'shorts': true, 'glasses': true, 'spectacles': true, 'goggles': true, 'binoculars': true,
    'pliers': true, 'tongs': true, 'tweezers': true, 'pajamas': true, 'pyjamas': true, 'tights': true, 'leggings': true, 'knickers': true, 'briefs': true, 'boxers': true,
    'headphones': true, 'earphones': true, 'shears': true, 'clippers': true, 'sunglasses': true, 'overalls': true, 'trunks': true, 'handcuffs': true, 'chopsticks': true,
    'clothes': false, 'goods': false, 'thanks': false, 'congratulations': false, 'belongings': false, 'outskirts': false, 'premises': false, 'surroundings': false,
    'earnings': false, 'savings': false, 'remains': false, 'riches': false, 'arms': false, 'police': false, 'cattle': false, 'people': false,
    'stairs': false, 'groceries': false, 'regards': false, 'whereabouts': false, 'proceeds': false, 'contents': false, 'manners': false, 'customs': false, 'odds': false,
    'valuables': false, 'troops': false, 'wages': false, 'annals': false, 'amends': false, 'arrears': false, 'oats': false, 'dregs': false, 'entrails': false,
    'measures': false, 'lodgings': false, 'quarters': false, 'tropics': false, 'clergy': false, 'livestock': false, 'poultry': false, 'vermin': false,
  };

  /// Uncountable (tak terhitung) → wadah/satuan yang umum.
  static const Map<String, String?> _uncount = {
    'advice': 'piece', 'information': 'piece', 'furniture': 'piece', 'luggage': 'piece', 'baggage': 'piece', 'equipment': 'piece', 'homework': 'piece', 'housework': null,
    'knowledge': null, 'news': 'piece', 'research': 'piece', 'evidence': 'piece', 'traffic': null, 'weather': null, 'music': 'piece', 'money': 'sum', 'rice': 'bowl',
    'salt': 'pinch', 'flour': 'bag', 'sand': 'grain', 'milk': 'glass', 'butter': 'block', 'honey': 'jar', 'jam': 'jar', 'oil': 'bottle',
    'air': 'breath', 'oxygen': 'tank', 'electricity': null, 'gasoline': 'litre', 'petrol': 'litre', 'gold': 'bar', 'silver': 'bar', 'wool': 'ball', 'cotton': 'ball',
    'jewelry': 'piece', 'jewellery': 'piece', 'mail': 'piece', 'machinery': 'piece', 'scenery': null, 'poetry': 'piece', 'software': 'piece', 'hardware': 'piece',
    'feedback': 'piece', 'progress': null, 'access': null, 'accommodation': null, 'behavior': null, 'behaviour': null, 'chaos': null, 'courage': null, 'education': null,
    'employment': null, 'fun': null, 'garbage': 'bag', 'rubbish': 'bag', 'trash': 'bag', 'grammar': null, 'health': null, 'help': null, 'intelligence': null, 'justice': null,
    'laughter': 'burst', 'leisure': null, 'luck': 'stroke', 'mathematics': null, 'physics': null, 'economics': null, 'politics': null, 'athletics': null, 'gymnastics': null,
    'ethics': null, 'linguistics': null, 'statistics': null, 'electronics': null, 'genetics': null, 'aerobics': null, 'acoustics': null, 'logistics': null, 'mechanics': null,
    'measles': null, 'mumps': null, 'diabetes': null, 'rabies': null, 'herpes': null, 'billiards': 'game', 'darts': 'game', 'checkers': 'game', 'chess': 'game',
    'permission': null, 'pollution': null, 'patience': null, 'peace': null, 'pork': 'kilo', 'beef': 'kilo', 'mutton': 'kilo', 'veal': 'kilo', 'bacon': 'slice', 'ham': 'slice',
    'snow': 'flake', 'sunshine': 'ray', 'thunder': 'clap', 'lightning': 'bolt', 'transport': null, 'transportation': null, 'vocabulary': null, 'violence': null, 'wealth': null,
    'wildlife': null, 'wisdom': 'word', 'toast': 'slice', 'soap': 'bar', 'shampoo': 'bottle', 'toothpaste': 'tube',
    'ketchup': 'bottle', 'mayonnaise': 'jar', 'yogurt': 'pot', 'yoghurt': 'pot', 'cereal': 'bowl', 'soup': 'bowl', 'porridge': 'bowl', 'popcorn': 'bag',
    'grass': 'blade', 'hay': 'bale', 'straw': 'bale', 'dust': 'speck', 'smoke': 'puff', 'steam': 'cloud', 'fog': 'patch', 'ice': 'cube', 'applause': 'round',
    'clothing': 'item', 'underwear': 'pair', 'footwear': 'pair', 'stationery': 'item', 'cutlery': 'piece', 'crockery': 'piece', 'pottery': 'piece', 'artwork': 'piece',
    'vegetation': null, 'foliage': null, 'gravel': 'load', 'mud': null, 'dirt': null, 'concrete': 'block', 'cement': 'bag', 'plastic': 'piece', 'aluminium': 'sheet', 'aluminum': 'sheet',
    'steel': 'bar', 'copper': 'piece', 'lead': 'piece', 'tin': null, 'blood': 'drop', 'sweat': 'drop', 'tea': 'cup', 'coffee': 'cup', 'juice': 'glass', 'wine': 'glass', 'beer': 'glass',
    'soda': 'can', 'vinegar': 'bottle', 'sauce': 'bottle', 'heat': null, 'warmth': null, 'darkness': null, 'happiness': null, 'sadness': null,
    'anger': null, 'love': null, 'hate': null, 'freedom': null, 'honesty': null, 'kindness': null, 'friendship': null, 'childhood': null, 'adulthood': null,
    'insurance': null, 'nutrition': null, 'cash': 'sum', 'change': null, 'currency': null, 'gossip': 'piece', 'slang': null, 'spelling': null, 'pronunciation': null, 'tuition': null,
    'homeland': null, 'merchandise': 'item', 'produce': null, 'fruit': 'piece', 'spinach': 'bunch', 'broccoli': 'head', 'lettuce': 'head',
    'celery': 'stick', 'asparagus': 'bunch', 'wheat': 'grain', 'barley': 'grain', 'paper': 'sheet', 'glass': 'sheet', 'wood': 'piece', 'timber': 'piece',
    'water': 'glass', 'sushi': 'piece', 'tofu': 'piece', 'tempeh': 'piece', 'tempe': 'piece', 'spaghetti': 'plate', 'pasta': 'plate', 'macaroni': 'plate', 'sambal': 'spoonful', 'broth': 'bowl', 'gravy': 'spoonful', 'rain': 'drop', 'sugar': 'spoonful', 'meat': 'piece', 'garlic': 'clove', 'corn': 'ear', 'chalk': 'piece', 'bread': 'loaf',
  };

  /// Bisa countable & uncountable (jamak beraturan, beri catatan).
  static const Map<String, String> _both = {
    'coffee': 'two coffees = dua cangkir kopi', 'tea': 'two teas = dua cangkir teh', 'juice': 'juices = jenis-jenis jus', 'wine': 'wines = jenis anggur',
    'beer': 'two beers = dua gelas bir', 'cheese': 'cheeses = jenis keju', 'cake': 'a cake (sebuah kue utuh) / some cake (sepotong)', 'chocolate': 'a chocolate (sebutir cokelat)',
    'chicken': 'a chicken (ayam hidup) / some chicken (daging ayam)', 'fish': 'fish (ikan) — fishes = jenis-jenis ikan', 'fruit': 'fruits = jenis buah',
    'glass': 'a glass (gelas) / glass (kaca)', 'hair': 'a hair (sehelai) / hair (rambut)', 'iron': 'an iron (setrika) / iron (besi)', 'light': 'a light (lampu) / light (cahaya)',
    'paper': 'a paper (koran/makalah) / paper (kertas)', 'room': 'a room (kamar) / room (ruang/tempat)', 'space': 'a space (tempat kosong) / space (luar angkasa)',
    'time': 'times (kali) / time (waktu)', 'work': 'works (karya) / work (pekerjaan)', 'experience': 'experiences (pengalaman tertentu) / experience (pengalaman kerja)',
    'business': 'a business (perusahaan) / business (bisnis)', 'noise': 'a noise (sebuah bunyi) / noise (kebisingan)', 'art': 'the arts / art', 'success': 'a success / success',
    'food': 'foods = jenis makanan', 'stone': 'a stone (batu) / stone (bahan batu)', 'wood': 'woods (hutan) / wood (kayu)',
    'lamb': 'a lamb (anak domba) / lamb (daging domba)', 'rope': 'a rope / rope', 'ice cream': 'two ice creams = dua es krim',
    'film': 'a film / film (bahan film)', 'metal': 'metals = jenis logam', 'life': 'lives / life', 'death': 'deaths / death', 'crime': 'crimes / crime', 'war': 'wars / war',
    'fear': 'fears / fear', 'beauty': 'a beauty (orang cantik) / beauty', 'talent': 'talents / talent', 'competition': 'a competition (lomba) / competition (persaingan)',
    'history': 'histories (riwayat) / history (sejarah)', 'sound': 'a sound / sound', 'plastic': 'plastics = jenis plastik',
    'wind': 'winds / wind',
    'pizza': 'a pizza / some pizza', 'egg': 'an egg / some egg (di makanan)', 'potato': 'a potato / some potato (masakan)', 'cloth': 'a cloth (lap) / cloth (kain)',
  };

  /// Gabungan: akhiran → (jamak akhiran, ruleId)
  static const List<List<String>> _suffixIrregular = [
    ['woman', 'women', 'men'], ['man', 'men', 'men'], ['child', 'children', 'irregular'], ['foot', 'feet', 'irregular'], ['tooth', 'teeth', 'irregular'],
    ['mouse', 'mice', 'irregular'], ['louse', 'lice', 'irregular'], ['goose', 'geese', 'irregular'], ['person', 'people', 'irregular'],
    ['fish', 'fish', 'same'], ['sheep', 'sheep', 'same'], ['deer', 'deer', 'same'], ['craft', 'craft', 'same'], ['wife', 'wives', 'ves'], ['knife', 'knives', 'ves'],
    ['wolf', 'wolves', 'ves'], ['shelf', 'shelves', 'ves'], ['leaf', 'leaves', 'ves'], ['loaf', 'loaves', 'ves'], ['thief', 'thieves', 'ves'], ['self', 'selves', 'ves'],
  ];

  /// Kata berakhiran -man yang BUKAN gabungan "man".
  static const Set<String> _manNot = {
    'human', 'german', 'roman', 'talisman', 'shaman', 'caiman', 'cayman', 'ottoman', 'walkman', 'doberman', 'dolman', 'brahman', 'firman', 'hetman', 'leman', 'oman',
    'ataman', 'desman', 'superhuman', 'nonhuman', 'inhuman', 'catamaran', 'romaine', 'pullman', 'mussulman', 'yataghan', 'hindustan', 'turkoman',
  };
  static const Set<String> _suffixNot = {'blouse', 'mongoose', 'handicraft', 'witchcraft', 'statecraft', 'stagecraft', 'craft', 'woodcraft', 'barefoot', 'sawtooth', 'still life'};

  /// Kata tunggal berakhiran -s (bukan jamak).
  static const Set<String> _singularS = {
    'bus', 'gas', 'lens', 'atlas', 'canvas', 'iris', 'plus', 'minus', 'alias', 'bias', 'yes', 'this', 'chaos', 'cosmos', 'ethos', 'pathos', 'thermos', 'kudos', 'news',
    'bonus', 'campus', 'census', 'chorus', 'circus', 'status', 'apparatus', 'prospectus', 'sinus', 'walrus', 'abacus', 'virus', 'octopus', 'platypus', 'fetus', 'focus',
    'genius', 'onus', 'surplus', 'impetus', 'hiatus', 'stimulus', 'nexus', 'lotus', 'cactus', 'asparagus', 'rhinoceros', 'albatross', 'tennis', 'basis', 'axis',
    'analysis', 'crisis', 'thesis', 'oasis', 'emphasis', 'penis', 'pelvis', 'trellis', 'mantis', 'chassis', 'species', 'series', 'means', 'fungus', 'radius',
    'hippopotamus', 'omnibus', 'syllabus', 'terminus', 'thesaurus', 'uterus', 'mucus', 'humus', 'pus', 'us', 'his', 'is', 'was', 'has', 'does', 'goes', 'mathematics',
    'physics', 'economics', 'politics', 'ethics', 'diabetes', 'measles', 'mumps', 'rabies', 'herpes', 'billiards', 'darts', 'checkers', 'chess', 'dais', 'debris',
    'corps', 'precis', 'rendezvous', 'bourgeois', 'patois', 'chamois', 'marquis', 'pancreas', 'christmas', 'texas', 'paris', 'arkansas', 'carcass', 'bypass', 'mattress',
  };

  /// Kata tunggal berakhiran -ie (jamaknya -ies, tunggalnya -ie bukan -y).
  static const Set<String> _ieWords = {
    'movie', 'cookie', 'pie', 'tie', 'lie', 'die', 'calorie', 'zombie', 'hippie', 'brownie', 'selfie', 'rookie', 'genie', 'prairie', 'lingerie', 'auntie', 'bootie',
    'sortie', 'birdie', 'goalie', 'hoodie', 'junkie', 'newbie', 'smoothie', 'veggie', 'yuppie', 'groupie', 'oldie', 'freebie', 'eyrie', 'magpie', 'menagerie',
    'reverie', 'coterie', 'boogie', 'collie', 'cutie', 'pixie', 'nightie', 'kiddie', 'beanie', 'aussie', 'budgie', 'cabbie', 'caddie', 'camaraderie', 'eerie',
    'foodie', 'girlie', 'hottie', 'indie', 'lassie', 'meanie', 'mountie', 'potpie', 'quickie', 'sweetie', 'techie', 'townie', 'walkie-talkie', 'bogie', 'specie',
    'necktie', 'bowtie', 'hogtie', 'talkie', 'stogie', 'organdie', 'lie-in', 'rotisserie', 'gaucherie', 'brasserie', 'patisserie', 'boulangerie', 'charcuterie',
  };

  /// Tunggal berakhiran -use (houses → house, bukan hous).
  static const Set<String> _useWords = {
    'house', 'cause', 'blouse', 'spouse', 'excuse', 'fuse', 'abuse', 'muse', 'refuse', 'ruse', 'use', 'clause', 'pause', 'sauce', 'mouse', 'recluse', 'warehouse',
    'greenhouse', 'lighthouse', 'farmhouse', 'courthouse', 'treehouse', 'doghouse', 'henhouse', 'bathhouse', 'clubhouse', 'playhouse', 'schoolhouse', 'outhouse', 'statehouse',
  };

  /// Kata berakhiran -ache/-iche dsb. (aches → ache, bukan ach).
  static const List<String> _cheEnds = ['ache', 'cache', 'niche', 'quiche', 'cliche', 'cliché', 'avalanche', 'moustache', 'mustache', 'panache', 'psyche', 'creche', 'douche', 'microfiche', 'attache', 'gouache', 'pastiche', 'barouche', 'cartouche', 'louche', 'tranche', 'blanche', 'carte blanche', 'apache'];

  /// Kata berakhiran -men yang tunggal.
  static const Set<String> _menSingular = {'omen', 'amen', 'semen', 'specimen', 'abdomen', 'regimen', 'acumen', 'hymen', 'stamen', 'ramen', 'yemen', 'lumen', 'albumen', 'bitumen', 'cerumen', 'dolmen', 'foramen', 'rumen', 'tegmen', 'germen', 'gravamen'};

  /// Singkatan populer yang mengandung vokal.
  static const Set<String> _acronyms = {'ATM', 'USB', 'UFO', 'CEO', 'VIP', 'ID', 'OS', 'API', 'IOU', 'ETA', 'URL', 'UPS', 'SUV', 'GPU', 'CPU', 'LED', 'LCD', 'PDF', 'FAQ', 'NGO', 'IQ', 'EU', 'UN', 'ISP', 'SIM', 'SMS', 'MRI', 'ICU', 'USP', 'AI', 'APK', 'EV', 'OTP', 'UI', 'UX', 'IDE', 'IP', 'ETF', 'ESP', 'IPO', 'OLED'};

  /// Kata sifat umum (bukan kata benda → tidak dijamakkan).
  static const Set<String> _adjectives = {
    'beautiful', 'careful', 'happy', 'sad', 'big', 'small', 'tall', 'short', 'good', 'bad', 'hot', 'cold', 'new', 'old', 'young', 'fast', 'slow', 'easy', 'difficult', 'hard',
    'soft', 'heavy', 'long', 'expensive', 'cheap', 'clean', 'dirty', 'rich', 'poor', 'strong', 'weak', 'quiet', 'loud', 'kind', 'angry', 'tired', 'hungry', 'thirsty',
    'busy', 'free', 'late', 'early', 'important', 'interesting', 'boring', 'famous', 'friendly', 'honest', 'lazy', 'smart', 'clever', 'brave', 'pretty', 'ugly', 'wonderful',
    'delicious', 'dangerous', 'healthy', 'modern', 'beautifully', 'quickly', 'slowly', 'very', 'really', 'always', 'never', 'often', 'useful', 'helpful',
  };

  /// Kata ganti & penunjuk → pasangan jamaknya.
  static const Map<String, String> _pronouns = {
    'this': 'these', 'that': 'those', 'it': 'they', 'he': 'they', 'she': 'they', 'i': 'we', 'me': 'us', 'him': 'them', 'her': 'them', 'my': 'our', 'mine': 'ours',
    'his': 'their', 'its': 'their', 'myself': 'ourselves', 'himself': 'themselves', 'herself': 'themselves', 'itself': 'themselves', 'oneself': 'themselves',
    'is': 'are', 'was': 'were', 'has': 'have', 'does': 'do', 'an': 'some', 'another': 'other', 'other': 'others', 'one': 'ones', 'someone': 'people', 'somebody': 'people',
    'everyone': 'everyone', 'anybody': 'anybody', 'each other': 'one another',
  };
  static const Set<String> _functionWords = {
    'and', 'or', 'but', 'so', 'because', 'if', 'when', 'while', 'although', 'of', 'in', 'on', 'at', 'to', 'from', 'with', 'without', 'under', 'over', 'between', 'into',
    'onto', 'for', 'about', 'very', 'too', 'also', 'not', 'please', 'hello', 'hi', 'the', 'these', 'those', 'they', 'we', 'us', 'them', 'our', 'their', 'ours', 'theirs',
    'you', 'your', 'yours', 'are', 'were', 'have', 'do', 'some', 'any', 'many', 'much', 'few', 'several', 'all', 'both', 'either', 'neither',
  };

  /// Penentu di depan kata (dibuang dari frasa).
  static const Set<String> _determiners = {'a', 'an', 'the', 'one', 'this', 'that', 'each', 'every', 'my', 'your', 'his', 'her', 'its', 'our', 'their'};
  static const Map<String, String> _detPlural = {'a': '', 'an': '', 'one': '', 'the': 'the', 'this': 'these', 'that': 'those', 'each': 'all the', 'every': 'all the', 'my': 'my', 'your': 'your', 'his': 'his', 'her': 'her', 'its': 'its', 'our': 'our', 'their': 'their'};

  /// Kata sifat yang mengikuti kata benda (attorney general).
  static const Set<String> _postpositive = {'general', 'martial', 'laureate', 'public', 'elect', 'designate', 'royal', 'extraordinary', 'plenipotentiary', 'militant', 'apparent', 'presumptive', 'emeritus'};
  static const Set<String> _particles = {'by', 'up', 'on', 'in', 'out', 'off', 'down', 'away', 'over'};

  // ==========================================================================
  // UTILITAS
  // ==========================================================================
  static bool _isVowel(String c) => 'aeiou'.contains(c);

  static String article(String word) {
    final String w = word.trim().toLowerCase();
    if (w.isEmpty) return 'a';
    for (final String p in const ['hour', 'honest', 'honour', 'honor', 'heir']) {
      if (w.startsWith(p)) return 'an';
    }
    for (final String p in const ['uni', 'use', 'usu', 'uti', 'ute', 'uri', 'eu', 'one', 'once', 'ewe', 'uk', 'ufo', 'ura', 'uro', 'ure']) {
      if (w.startsWith(p)) return 'a';
    }
    if (RegExp(r'^[aefhilmnorsx][a-z]?$').hasMatch(w) && w.length == 1) return 'an'; // huruf: an "f"
    return _isVowel(w[0]) ? 'an' : 'a';
  }

  /// Cara membaca akhiran -s / -es: /s/, /z/, atau /ɪz/.
  static String sSound(String word) {
    final String w = word.toLowerCase();
    if (RegExp(r'(s|ss|sh|ch|x|z|ge|ce|se|ze|dge)$').hasMatch(w)) return '/ɪz/';
    if (RegExp(r'(p|t|k|f|th|pe|te|ke|fe|ph|gh)$').hasMatch(w) && !w.endsWith('ough') && !w.endsWith('igh')) return '/s/';
    return '/z/';
  }

  static int _caseStyle(String w) {
    if (w.length > 1 && w == w.toUpperCase() && w != w.toLowerCase()) return 2; // UPPER
    if (w.isNotEmpty && w[0] == w[0].toUpperCase() && w[0] != w[0].toLowerCase()) return 1; // Title
    return 0;
  }

  static String _applyCase(String out, int style) {
    if (out.isEmpty) return out;
    if (style == 2) return out.toUpperCase();
    if (style == 1) return out[0].toUpperCase() + out.substring(1);
    return out;
  }

  static String _clean(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^[\s"“”‘’(\[]+|[\s.,!?;:"“”‘’)\]]+$'), '');

  // ==========================================================================
  // JAMAK SATU KATA
  // ==========================================================================
  static _W _word(String raw, {bool proper = false}) {
    final String n = raw.toLowerCase();
    if (n.isEmpty) return const _W('', 'regular', '');

    // kata ganti / penunjuk / to be
    final String? pro = _pronouns[n];
    if (pro != null && raw != 'a' && raw != 'A') {
      return _W(_applyCase(pro, _caseStyle(raw)), 'pronoun', 'Bukan kata benda, tetapi kata ganti/penunjuk/kata kerja bantu ini punya pasangan jamak: $raw → ${_applyCase(pro, _caseStyle(raw))}.', known: true, note: 'kata ganti');
    }
    if (_functionWords.contains(n)) {
      return _W(raw, 'notnoun', 'Ini kata tugas (penghubung/depan/keterangan), bukan kata benda — tidak punya bentuk jamak.', count: EnCountability.uncountable, known: true, note: 'bukan kata benda');
    }

    // angka & huruf & singkatan
    if (RegExp(r'^\d+$').hasMatch(n)) return _W('${raw}s', 'number', 'Angka/tahun → tambah -s: $raw → ${raw}s.');
    if (RegExp(r'^[a-z]$').hasMatch(n)) {
      return _W(raw == raw.toUpperCase() ? '${raw}s' : "$raw's", 'letter', rules['letter']!, alts: [raw == raw.toUpperCase() ? "$raw's" : '${raw}s']);
    }
    final bool allCaps = raw.length >= 2 && raw == raw.toUpperCase() && RegExp(r'[A-Z]').hasMatch(raw);
    if (allCaps && raw.length <= 5 && (!RegExp(r'[AEIOUY]').hasMatch(raw) || _acronyms.contains(raw))) {
      return _W('${raw}s', 'acronym', 'Singkatan → tambah -s kecil tanpa apostrof: $raw → ${raw}s.');
    }

    // nama diri
    if (proper) {
      if (RegExp(r'(s|x|z|ch|sh)$').hasMatch(n)) return _W('${raw}es', 'proper', 'Nama diri berakhiran s/x/z/ch/sh → tambah -es (the ${raw}es).');
      return _W('${raw}s', 'proper', 'Nama diri → cukup tambah -s; huruf -y tidak diubah (the ${raw}s).');
    }

    // bukan kata benda
    const Set<String> lyNouns = {'family', 'assembly', 'monopoly', 'oligopoly', 'anomaly', 'homily', 'melancholy', 'reply', 'supply', 'italy', 'july', 'ally', 'rally', 'tally', 'sally', 'holly', 'dolly', 'folly', 'jolly', 'gully', 'bully', 'lily', 'filly', 'doily', 'polly', 'quarterly', 'weekly', 'monthly', 'daily', 'roly-poly'};
    final bool lyWord = n.endsWith('ly') && n.length > 5 && !lyNouns.contains(n) && !const ['fly', 'belly', 'jelly', 'family', 'assembly', 'monopoly', 'potbelly'].any((e) => n.endsWith(e));
    if (_adjectives.contains(n) || lyWord) {
      return _W(raw, 'notnoun', 'Ini tampaknya kata sifat/keterangan, bukan kata benda — kata sifat bahasa Inggris tidak pernah dijamakkan (two red cars, bukan reds cars).', count: EnCountability.uncountable, known: true, note: 'bukan kata benda');
    }

    // selalu jamak
    if (_tantum.containsKey(n)) {
      final bool pair = _tantum[n]!;
      return _W(raw, 'tantum', '“$raw” selalu berbentuk jamak dan memakai kata kerja jamak (are/were).${pair ? ' Untuk menghitung pakai “a pair of $raw”.' : ''}${n == 'glasses' ? ' (Juga jamak dari glass = gelas.)' : ''}${n == 'people' ? ' (Jamak dari person.)' : ''}',
          count: EnCountability.pluralOnly, known: true, unit: pair ? 'pair' : null);
    }

    // tunggal = jamak
    if (_same.containsKey(n)) {
      final List<String> a = _same[n]!.map((x) => _applyCase(x, _caseStyle(raw))).toList();
      String why = 'Bentuk tunggal dan jamaknya sama: one $raw, two $raw.';
      if (n.endsWith('ese') || n == 'swiss' || n == 'sioux') why = 'Kata kebangsaan berakhiran -ese/-ss/-x: bentuknya sama (one Chinese, two Chinese).';
      if (n.endsWith('craft')) why = 'Kendaraan -craft: bentuknya sama (one aircraft, two aircraft).';
      if (n.endsWith('fish') && a.isNotEmpty) why = 'Ikan: biasanya sama (two $raw); bentuk -es dipakai untuk “berbagai jenis”.';
      if (n == 'dozen' || n == 'hundred' || n == 'thousand' || n == 'million' || n == 'billion') {
        why = 'Setelah angka tetap tunggal (three hundred people, two dozen eggs); jamak hanya bila tanpa angka (hundreds of people).';
      }
      return _W(raw, 'same', why, alts: a, count: EnCountability.same, known: true);
    }

    // uncountable (kecuali yang juga countable)
    if (_uncount.containsKey(n) && !_both.containsKey(n)) {
      String why = '“$raw” tak terhitung: tidak punya bentuk jamak dan memakai kata kerja tunggal (is).';
      if (n.endsWith('ics') || n.endsWith('s')) why = '“$raw” berakhiran -s tetapi tunggal & tak terhitung (${_applyCase(n, 1)} is …).';
      return _W(raw, 'uncountable', why, count: EnCountability.uncountable, known: true, unit: _uncount[n]);
    }

    final int cs = _caseStyle(raw);
    List<String> cased(List<String> l) => l.map((x) => _applyCase(x, cs)).toList();

    // kamus pengecualian
    if (_irregular.containsKey(n)) {
      final List<String> l = cased(_irregular[n]!);
      final String alsoTxt = l.length > 1 ? ' (juga: ${l.skip(1).join(', ')})' : '';
      String rule = 'irregular';
      String why = 'Tidak beraturan: $raw → ${l.first}$alsoTxt — harus dihafal.';
      final _W rf = _regularFallback(raw);
      if (n == 'quiz') {
        rule = 'zzes';
        why = rules['zzes']!;
      } else if (const {'cherub', 'seraph', 'kibbutz', 'goy'}.contains(n)) {
        rule = 'foreign';
        why = 'Serapan Ibrani: tambah -im ($raw → ${l.first}); bentuk Inggris -s juga dipakai.';
      } else if (n.endsWith('is')) {
        rule = l.first.toLowerCase() == rf.plural.toLowerCase() ? 'es' : 'latin';
        why = rule == 'es' ? 'Berakhiran -s → tambah -es: $raw → ${l.first}.' : 'Serapan Latin/Yunani -is → -es: $raw → ${l.first}.';
      } else if (l.first.toLowerCase() == rf.plural.toLowerCase()) {
        rule = rf.rule;
        why = 'Bentuk umum mengikuti aturan biasa: $raw → ${l.first}. Bentuk khusus: ${l.skip(1).join(', ')}.';
      } else if (n != 'person' && (n.endsWith('on') || n.endsWith('us') || n.endsWith('ma') || n.endsWith('um'))) {
        rule = 'latin';
        why = 'Serapan Latin/Yunani: $raw → ${l.first}$alsoTxt.';
      }
      if (n == 'person') why = 'Tidak beraturan: person → people (umum); persons dipakai dalam bahasa resmi/hukum.';
      if (n == 'mouse') why = 'Tidak beraturan: mouse → mice (hewan); mouses kadang dipakai untuk tetikus komputer.';
      if (n == 'die') why = 'die (dadu) → dice; die (cetakan logam) → dies.';
      if (n == 'penny') why = 'pennies = keping-keping koin; pence = nilai uang (50 pence).';
      if (n == 'money') why = 'money biasanya uncountable; moneys/monies hanya dalam bahasa keuangan resmi.';
      if (n == 'staff') why = 'staff (pegawai) biasanya kolektif; staffs = beberapa kelompok staf; staves = tongkat/garis paranada.';
      if (n == 'brother') why = 'brothers = saudara laki-laki (umum); brethren = anggota jemaah/perkumpulan (kuno/resmi).';
      if (n == 'mongoose') why = 'mongoose → mongooses (bukan “mongeese”: kata ini tidak berasal dari goose).';
      if (n == 'octopus') why = 'octopus → octopuses (paling tepat); octopi juga sering dipakai.';
      return _W(l.first, rule, why, alts: l.skip(1).toList(), known: true);
    }
    if (_latin.containsKey(n)) {
      final List<String> l = cased(_latin[n]!);
      String pattern;
      if (n.endsWith('us')) {
        pattern = l.first.endsWith('i') ? '-us → -i' : '-us → -uses';
      } else if (n.endsWith('is')) {
        pattern = '-is → -es';
      } else if (n.endsWith('um')) {
        pattern = l.first.endsWith('a') ? '-um → -a' : '-um → -ums';
      } else if (n.endsWith('on')) {
        pattern = '-on → -a';
      } else if (n.endsWith('a')) {
        pattern = l.first.endsWith('ae') ? '-a → -ae' : '-a → -as';
      } else {
        pattern = l.first.endsWith('ices') ? '-ex/-ix → -ices' : '-ex/-ix → -exes';
      }
      final bool notLatin = pattern == '-us → -uses';
      return _W(l.first, notLatin ? 'es' : 'latin', notLatin ? 'Berakhiran -us (bukan bentuk Latin -i) → tambah -es: $raw → ${l.first}.' : 'Serapan Latin/Yunani ($pattern): $raw → ${l.first}${l.length > 1 ? '. Bentuk lain yang juga benar: ${l.skip(1).join(', ')}' : ''}.',
          alts: l.skip(1).toList(), known: true);
    }
    if (_foreign.containsKey(n)) {
      final List<String> l = cased(_foreign[n]!);
      String why = 'Serapan asing: $raw → ${l.first}${l.length > 1 ? ' (juga: ${l.skip(1).join(', ')})' : ''}.';
      if (n.endsWith('eau') || n.endsWith('ieu')) why = 'Serapan Prancis -eau/-ieu → -eaux, dan bentuk Inggris -s juga benar: $raw → ${l.join(' / ')}.';
      if (n.endsWith('o')) why = 'Serapan Italia (musik/seni): bentuk Inggris -s paling umum, bentuk Italia -i juga dipakai: ${l.join(' / ')}.';
      if (l.first == raw) return _W(raw, 'same', 'Serapan Prancis: bentuk tunggal = jamak (tulisan sama, ucapan jamak berbunyi /z/).', count: EnCountability.same, known: true);
      return _W(l.first, 'foreign', why, alts: l.skip(1).toList(), known: true);
    }
    if (_oes.containsKey(n)) {
      final List<String> l = cased(_oes[n]!);
      final bool es = l.first.endsWith('oes');
      return _W(l.first, es ? 'oes' : 'os', es ? 'Konsonan + o (kata yang sudah lama dipakai) → tambah -es: $raw → ${l.first}${l.length > 1 ? ' (juga ${l.skip(1).join(', ')})' : ''}.' : 'Berakhiran -o → tambah -s: $raw → ${l.first} (bentuk -oes juga diterima).',
          alts: l.skip(1).toList(), known: true);
    }
    if (_ves.containsKey(n)) {
      final List<String> l = cased(_ves[n]!);
      if (l.first.endsWith('ves')) return _W(l.first, 'ves', '-f/-fe → -ves: $raw → ${l.first}${l.length > 1 ? ' (juga ${l.skip(1).join(', ')})' : ''}.', alts: l.skip(1).toList(), known: true);
      if (l.first == raw) return _W(raw, 'uncountable', '“$raw” tak terhitung.', count: EnCountability.uncountable, known: true);
      return _W(l.first, 'fs', '-f/-fe di sini cukup + s: $raw → ${l.first}${l.length > 1 ? ' (juga ${l.skip(1).join(', ')})' : ''}.', alts: l.skip(1).toList(), known: true);
    }

    // akhiran gabungan (policewoman, grandchild, salesperson, goldfish, midwife …)
    if (!_suffixNot.contains(n)) {
      for (final List<String> sx in _suffixIrregular) {
        final String suf = sx[0];
        if (n.endsWith(suf) && n.length > suf.length + 1) {
          if (suf == 'man' && (_manNot.contains(n) || n.endsWith('woman'))) continue;
          if (suf == 'craft' && !const {'aircraft', 'spacecraft', 'hovercraft', 'watercraft', 'airship', 'gunship'}.any((e) => n.endsWith(e))) continue;
          final String stem = raw.substring(0, raw.length - suf.length);
          final String pl = stem + _applyCase(sx[1], cs == 2 ? 2 : 0);
          final List<String> alts = <String>[];
          if (suf == 'person') alts.add(stem + _applyCase('persons', cs == 2 ? 2 : 0));
          if (suf == 'fish') alts.add('$raw${cs == 2 ? 'ES' : 'es'}');
          final String why = sx[2] == 'men'
              ? 'Kata majemuk dengan -man/-woman → -men/-women: $raw → $pl.'
              : sx[2] == 'same'
                  ? 'Kata majemuk dari “$suf” → bentuknya sama: one $raw, two $raw.'
                  : sx[2] == 'ves'
                      ? 'Kata majemuk dari “$suf” → ikut jamak $suf (${sx[1]}): $raw → $pl.'
                      : 'Kata majemuk dari “$suf” (jamaknya ${sx[1]}) → $raw → $pl.';
          return _W(pl, sx[2], why, alts: alts, count: sx[2] == 'same' ? EnCountability.same : EnCountability.countable, known: true);
        }
      }
    }

    // -ful (ukuran)
    if (n.endsWith('ful') && n.length > 5) {
      final String stem = raw.substring(0, raw.length - 3);
      return _W('${raw}${cs == 2 ? 'S' : 's'}', 'ful', 'Kata ukuran -ful → tambah -s di akhir: $raw → ${raw}s (bentuk lama: ${stem}sful).', alts: ['${stem}${cs == 2 ? 'SFUL' : 'sful'}']);
    }

    final String sfx = cs == 2 ? 'S' : 's', esfx = cs == 2 ? 'ES' : 'es';

    // -eau / -ieu
    if (n.endsWith('eau') || n.endsWith('ieu')) {
      return _W('$raw${cs == 2 ? 'X' : 'x'}', 'foreign', 'Serapan Prancis -eau → -eaux; bentuk Inggris -s juga benar.', alts: ['$raw$sfx']);
    }
    // -is → -es (Yunani)
    if (n.endsWith('sis') || n.endsWith('xis')) {
      final String pl = raw.substring(0, raw.length - 2) + esfx;
      return _W(pl, 'latin', 'Serapan Yunani -sis → -ses: $raw → $pl.');
    }
    // -ex / -ix (umum) & -x
    if (RegExp(r'(s|ss|sh|x|z)$').hasMatch(n)) {
      if (n.endsWith('z') && !n.endsWith('zz') && _zz.contains(n)) {
        final String pl = '$raw${cs == 2 ? 'ZES' : 'zes'}';
        return _W(pl, 'zzes', rules['zzes']!, known: true);
      }
      String why = 'Berakhiran -${n.endsWith('ss') ? 'ss' : n.endsWith('sh') ? 'sh' : n[n.length - 1]} → tambah -es: $raw → $raw$esfx.';
      final List<String> alts = <String>[];
      if (n == 'bus') alts.add('busses');
      if (n.endsWith('us') && n.length > 3) why = 'Berakhiran -us yang bukan bentuk Latin → tambah -es: $raw → $raw$esfx (jika serapan Latin, kadang -us → -i).';
      return _W('$raw$esfx', 'es', why, alts: alts);
    }
    if (n.endsWith('ch')) {
      if (_chK.contains(n) || n.endsWith('arch') && n.length > 5 && !const {'search', 'research', 'starch', 'parch'}.contains(n)) {
        return _W('$raw$sfx', 'regular', '-ch di sini dibaca /k/ → cukup tambah -s: $raw → $raw$sfx.', known: true);
      }
      return _W('$raw$esfx', 'es', 'Berakhiran -ch → tambah -es: $raw → $raw$esfx.');
    }
    // -y
    if (n.endsWith('y') && n.length > 1) {
      final String before = n[n.length - 2];
      if (n.endsWith('quy')) {
        final String pl = raw.substring(0, raw.length - 1) + (cs == 2 ? 'IES' : 'ies');
        return _W(pl, 'ies', '-quy (u dibaca seperti w, konsonan) → -quies: $raw → $pl.');
      }
      if (!_isVowel(before)) {
        final String pl = raw.substring(0, raw.length - 1) + (cs == 2 ? 'IES' : 'ies');
        return _W(pl, 'ies', 'Konsonan (${before}) + y → y diganti -ies: $raw → $pl.');
      }
      return _W('$raw$sfx', 'ys', 'Vokal ($before) + y → cukup tambah -s: $raw → $raw$sfx.');
    }
    // -o
    if (n.endsWith('o')) {
      if (n.length > 1 && _isVowel(n[n.length - 2])) return _W('$raw$sfx', 'os', 'Vokal + o → tambah -s: $raw → $raw$sfx.');
      return _W('$raw$sfx', 'os', 'Berakhiran -o (kata serapan/singkatan/modern) → tambah -s: $raw → $raw$sfx. Hanya kata tertentu (hero, potato, tomato, echo, veto…) yang -oes.');
    }
    // -f / -fe
    if (n.endsWith('f') || n.endsWith('fe')) {
      return _W('$raw$sfx', 'fs', '-f/-fe di kata ini cukup + s: $raw → $raw$sfx. (Hanya kata tertentu seperti leaf, knife, wife, wolf, half, shelf yang menjadi -ves.)', known: _fs.contains(n));
    }
    // -um / -on / -a / -us lain → beraturan
    return _W('$raw$sfx', 'regular', 'Aturan umum → tambah -s: $raw → $raw$sfx.');
  }

  // ==========================================================================
  // FRASA
  // ==========================================================================
  /// Ubah kata/frasa benda apa saja ke bentuk jamak.
  static EnPluralResult pluralize(String input, {bool proper = false}) {
    String text = _clean(input);
    if (text.isEmpty) return EnPluralResult(input: input, singular: '', plural: '', ruleId: 'regular', explanation: '', head: '');
    // penentu di depan (a/an/the/this …)
    String detOut = '';
    final List<String> parts0 = text.split(' ');
    if (parts0.length > 1 && _determiners.contains(parts0.first.toLowerCase())) {
      final String d = parts0.first.toLowerCase();
      detOut = _detPlural[d] ?? '';
      if (parts0.first[0] == parts0.first[0].toUpperCase() && detOut.isNotEmpty) detOut = detOut[0].toUpperCase() + detOut.substring(1);
      text = parts0.skip(1).join(' ');
    }
    String withDet(String s) => detOut.isEmpty ? s : '$detOut $s';

    final String low = text.toLowerCase();
    // frasa utuh yang ada di kamus (still life, faux pas, ice cream)
    if (_ves.containsKey(low) || _foreign.containsKey(low) || _both.containsKey(low) || _uncount.containsKey(low)) {
      return _finish(input, text, _word(text, proper: proper), head: text, prefix: '', suffix: '', withDet: withDet, proper: proper);
    }

    // "cup of tea" → "cups of tea"
    final RegExp ofRe = RegExp(r'^(.+?) (of|for|in|on|at|with|from|to|under|about) (.+)$', caseSensitive: false);
    final Match? ofM = ofRe.firstMatch(text);
    if (ofM != null && !text.contains('-')) {
      final String left = ofM.group(1)!, rest = ' ${ofM.group(2)} ${ofM.group(3)}';
      final List<String> lw = left.split(' ');
      final String head = lw.last;
      final String pre = lw.length > 1 ? '${lw.sublist(0, lw.length - 1).join(' ')} ' : '';
      final _W w = _word(head, proper: proper);
      return _finish(input, text, w, head: head, prefix: pre, suffix: rest, withDet: withDet, proper: proper, compound: 'Frasa “… ${ofM.group(2)} …”: yang dijamakkan kata benda pertama ($head).');
    }

    final List<String> words = text.split(' ');
    // kata majemuk dengan tanda hubung (satu token)
    if (words.length == 1 && text.contains('-') && !RegExp(r'^[\d-]+$').hasMatch(text)) {
      final List<String> seg = text.split('-');
      int headIdx = seg.length - 1;
      final List<String> sl = seg.map((e) => e.toLowerCase()).toList();
      final int prep = sl.indexWhere((e) => const {'in', 'of', 'at', 'on', 'de', 'to'}.contains(e));
      if (sl.length >= 3 && prep > 0) headIdx = 0; // mother-in-law, man-of-war, lady-in-waiting
      if (sl.length == 2 && _particles.contains(sl[1]) && RegExp(r'(er|or)s?$').hasMatch(sl[0])) headIdx = 0; // passer-by, runner-up
      if (sl.length == 2 && _postpositive.contains(sl[1])) headIdx = 0; // secretary-general, president-elect
      if (_particles.contains(sl[headIdx])) {
        // grown-up → grown-ups, stand-by → stand-bys
        final String pl = '$text${_caseStyle(seg[headIdx]) == 2 ? 'S' : 's'}';
        return EnPluralResult(input: input, singular: withDetSing(input, text), plural: withDet(pl), ruleId: 'compound', explanation: 'Kata majemuk berakhiran partikel (${seg[headIdx]}) → tambah -s di akhir: $text → $pl.', head: text);
      }
      final _W w = _word(seg[headIdx], proper: proper);
      final String pre = headIdx > 0 ? '${seg.sublist(0, headIdx).join('-')}-' : '';
      final String suf = headIdx < seg.length - 1 ? '-${seg.sublist(headIdx + 1).join('-')}' : '';
      final String why = headIdx == 0 ? 'Kata majemuk: yang dijamakkan kata intinya di depan (${seg[0]}), bukan bagian akhirnya.' : 'Kata majemuk dengan tanda hubung: kata terakhir yang dijamakkan.';
      final List<String> extra = <String>[];
      if (headIdx == 0 && sl.length == 2 && _postpositive.contains(sl[1]) && _guessSingular(seg[0]) == null) extra.add('${seg[0]}-${_word(seg[1]).plural}');
      return _finish(input, text, w, head: seg[headIdx], prefix: pre, suffix: suf, withDet: withDet, proper: proper, compound: why, extraAlts: extra);
    }

    if (words.length >= 2) {
      final String last = words.last.toLowerCase();
      // attorney general → attorneys general
      if (words.length == 2 && _postpositive.contains(last)) {
        final _W w = _word(words[0], proper: proper);
        return _finish(input, text, w, head: words[0], prefix: '', suffix: ' ${words[1]}', withDet: withDet, proper: proper, compound: 'Kata sifat “${words[1]}” berada di belakang kata benda → yang dijamakkan kata pertama.', extraAlts: _guessSingular(words[0]) == null ? ['${words[0]} ${_word(words[1]).plural}'] : const <String>[]);
      }
      // woman doctor → women doctors
      final String first = words.first.toLowerCase();
      if ((first == 'man' || first == 'woman') && words.length == 2) {
        final _W w1 = _word(words[0]), w2 = _word(words[1], proper: proper);
        final String pl = '${w1.plural} ${w2.plural}';
        return EnPluralResult(input: input, singular: withDetSing(input, text), plural: withDet(pl), ruleId: 'compound', explanation: 'Gabungan man/woman + kata benda → keduanya dijamakkan: $text → $pl.', head: words[1], alternatives: ['${words[0]} ${w2.plural}']);
      }
      // umum: kata terakhir adalah inti (red apple → red apples, bus stop → bus stops)
      final String pre = '${words.sublist(0, words.length - 1).join(' ')} ';
      final _W w = _word(words.last, proper: proper);
      return _finish(input, text, w, head: words.last, prefix: pre, suffix: '', withDet: withDet, proper: proper, compound: 'Frasa benda: kata pertama berfungsi seperti kata sifat dan tidak dijamakkan; yang dijamakkan kata terakhir (${words.last}).');
    }

    // satu kata (deteksi "sudah jamak" ada di _finish)
    return _finish(input, text, _word(text, proper: proper), head: text, prefix: '', suffix: '', withDet: withDet, proper: proper);
  }

  static String withDetSing(String input, String s) => s; // bentuk tunggal ditampilkan tanpa penentu

  static EnPluralResult _finish(String input, String text, _W w, {required String head, required String prefix, required String suffix, required String Function(String) withDet, String? compound, List<String> extraAlts = const <String>[], bool proper = false}) {
    // kata inti sudah jamak? (apples, red apples, cups of tea, daughters-in-law)
    bool looks = false;
    String already = '';
    if (!proper && !const {'tantum', 'same', 'uncountable', 'notnoun', 'acronym', 'number', 'letter', 'proper'}.contains(w.rule)) {
      final String? g = _guessSingular(head);
      if (g != null) {
        looks = true;
        already = '“$head” sudah berbentuk jamak; bentuk tunggalnya “$g”. ';
        head = g;
        w = _word(g);
        text = '$prefix$g$suffix';
      }
    }
    final String pl = '$prefix${w.plural}$suffix';
    String why = w.expl;
    if (compound != null) why = '$compound ${w.expl}';
    why = '$already$why';
    final List<String> alts = [for (final String a in w.alts) withDet('$prefix$a$suffix'), ...extraAlts.map(withDet)];
    final String singular = text;
    EnCountability count = w.count;
    final String hl = head.toLowerCase();
    String note = w.note;
    if (_both.containsKey(hl) || _both.containsKey(text.toLowerCase())) {
      count = EnCountability.both;
      note = _both[hl] ?? _both[text.toLowerCase()] ?? '';
    }
    String plural = withDet(pl);
    String rule = compound != null && w.rule == 'regular' ? 'compound' : w.rule;
    if (count == EnCountability.both && w.rule == 'uncountable') {
      // contoh: "coffee" → coffees (jenis/porsi)
      final _W reg = _regularFallback(head);
      plural = withDet('$prefix${reg.plural}$suffix');
      rule = reg.rule;
      why = '“$head” bisa countable maupun uncountable. Sebagai countable: $head → ${reg.plural}. ${reg.expl}';
    }
    return EnPluralResult(
      input: input,
      singular: singular,
      plural: plural,
      alternatives: alts.where((a) => a != plural).toSet().toList(),
      ruleId: rule,
      explanation: why.trim(),
      countability: count,
      known: w.known,
      looksPlural: looks,
      unit: w.unit,
      head: head,
      note: note,
    );
  }

  static _W _regularFallback(String raw) {
    final String n = raw.toLowerCase();
    if (RegExp(r'(s|ss|sh|ch|x|z)$').hasMatch(n)) return _W('${raw}es', 'es', 'Berakhiran -s/-sh/-ch/-x/-z → tambah -es.');
    if (RegExp(r'[^aeiou]y$').hasMatch(n)) return _W('${raw.substring(0, raw.length - 1)}ies', 'ies', 'Konsonan + y → -ies.');
    return _W('${raw}s', 'regular', 'Aturan umum → tambah -s.');
  }

  // ==========================================================================
  // JAMAK → TUNGGAL
  // ==========================================================================
  static Map<String, List<String>>? _reverse;
  static Map<String, List<String>> get _rev {
    final Map<String, List<String>>? r = _reverse;
    if (r != null) return r;
    final Map<String, List<String>> m = <String, List<String>>{};
    void add(Map<String, List<String>> src) {
      src.forEach((sg, pls) {
        for (final String p in pls) {
          final String k = p.trim();
          final String v = sg.trim();
          if (k == v || k.isEmpty) continue;
          (m[k] ??= <String>[]).add(v);
        }
      });
    }

    add(_irregular);
    add(_latin);
    add(_foreign);
    add(_oes);
    add(_ves);
    // dobel makna
    (m['bases'] ??= <String>[]).insert(0, 'base');
    (m['axes'] ??= <String>[]).insert(0, 'axe');
    (m['ellipses'] ??= <String>[]).add('ellipse');
    (m['dies'] ??= <String>[]).insert(0, 'die');
    for (final List<String> v in m.values) {
      final List<String> u = v.toSet().toList();
      v
        ..clear()
        ..addAll(u);
    }
    _reverse = m;
    return m;
  }

  /// Tebakan bentuk tunggal bila [word] tampaknya jamak; null bila tidak.
  static String? _guessSingular(String word) {
    final String n = word.toLowerCase();
    if (n.length < 3) return null;
    final int cs = _caseStyle(word);
    final List<String>? r = _rev[n];
    if (r != null && r.isNotEmpty) return _applyCase(r.first, cs);
    if (_singularS.contains(n) || _uncount.containsKey(n) || _same.containsKey(n) || _tantum.containsKey(n)) return null;
    // akhiran gabungan tak beraturan
    for (final List<String> p in const [
      ['women', 'woman'], ['children', 'child'], ['feet', 'foot'], ['teeth', 'tooth'], ['mice', 'mouse'], ['lice', 'louse'], ['geese', 'goose'], ['people', 'person'],
    ]) {
      if (n.endsWith(p[0]) && n != 'police') return _applyCase(n.substring(0, n.length - p[0].length) + p[1], cs);
    }
    if (n.endsWith('men') && !_menSingular.contains(n) && n.length > 4) return _applyCase('${n.substring(0, n.length - 3)}man', cs);
    if (!n.endsWith('s')) {
      if (n.endsWith('ae') && n.length > 4) return _applyCase(n.substring(0, n.length - 1), cs);
      return null;
    }
    if (n.endsWith('ss') || n.endsWith('us') || n.endsWith('is') || n.endsWith('ous') || n.endsWith('sis')) return null;
    String? sg;
    if (n.endsWith('ies') && n.length > 4) {
      final String ie = n.substring(0, n.length - 1);
      sg = _ieWords.contains(ie) ? ie : '${n.substring(0, n.length - 3)}y';
    } else if (n.endsWith('ves')) {
      final String stem = n.substring(0, n.length - 3);
      if (n.endsWith('wives') || n.endsWith('knives')) {
        sg = '${stem}fe';
      } else if (n.endsWith('selves')) {
        sg = '${stem}f';
      } else {
        sg = '${stem}ve'; // gloves, curves, olives
      }
    } else if (n.endsWith('oes')) {
      final String o = n.substring(0, n.length - 2);
      sg = _oes.containsKey(o) ? o : n.substring(0, n.length - 1);
    } else if (n.endsWith('zzes')) {
      final String z = n.substring(0, n.length - 3);
      sg = _zz.contains(z) ? z : n.substring(0, n.length - 2);
    } else if (n.endsWith('ches') || n.endsWith('shes')) {
      final String e = n.substring(0, n.length - 1);
      sg = _cheEnds.any((x) => e.endsWith(x)) ? e : n.substring(0, n.length - 2);
    } else if (n.endsWith('sses')) {
      sg = n.substring(0, n.length - 2);
    } else if (n.endsWith('xes')) {
      sg = n.substring(0, n.length - 2);
    } else if (n.endsWith('ses')) {
      final String stem = n.substring(0, n.length - 2); // tanpa "es"
      if (_singularS.contains(stem) || (stem.endsWith('us') && !_useWords.contains(n.substring(0, n.length - 1)) && !_useWords.any((u) => n.endsWith('${u}s')))) {
        sg = stem;
      } else {
        sg = n.substring(0, n.length - 1);
      }
    } else if (n.endsWith('es') && n.length > 3 && RegExp(r'[^aeiou]oes$').hasMatch(n)) {
      sg = n.substring(0, n.length - 2);
    } else {
      sg = n.substring(0, n.length - 1);
    }
    if (sg.length < 2) return null;
    // validasi: jamak dari tebakan harus kembali ke kata semula
    final _W back = _word(sg);
    final Set<String> forms = {back.plural.toLowerCase(), ...back.alts.map((e) => e.toLowerCase())};
    if (!forms.contains(n)) return null;
    return _applyCase(sg, cs);
  }

  /// Ubah kata/frasa jamak ke bentuk tunggal.
  static EnSingularResult singularize(String input) {
    final String text = _clean(input);
    if (text.isEmpty) return EnSingularResult(input, '', const <String>[], '', false);
    final List<String> words = text.split(' ');
    // frasa "cups of tea" → kata pertama
    final RegExp ofRe = RegExp(r'^(.+?) (of|for|in|on|at|with|from|to) (.+)$', caseSensitive: false);
    final Match? ofM = ofRe.firstMatch(text);
    String pre = '', head = words.last, suf = '';
    if (ofM != null) {
      final List<String> lw = ofM.group(1)!.split(' ');
      head = lw.last;
      pre = lw.length > 1 ? '${lw.sublist(0, lw.length - 1).join(' ')} ' : '';
      suf = ' ${ofM.group(2)} ${ofM.group(3)}';
    } else if (words.length == 1 && text.contains('-')) {
      final List<String> seg = text.split('-');
      final List<String> sl = seg.map((e) => e.toLowerCase()).toList();
      int hi = seg.length - 1;
      if ((sl.length >= 3 && sl.indexWhere((e) => const {'in', 'of', 'at', 'on'}.contains(e)) > 0) || (sl.length == 2 && _particles.contains(sl[1]) && sl[0].endsWith('s'))) hi = 0;
      head = seg[hi];
      pre = hi > 0 ? '${seg.sublist(0, hi).join('-')}-' : '';
      suf = hi < seg.length - 1 ? '-${seg.sublist(hi + 1).join('-')}' : '';
    } else if (words.length > 1) {
      pre = '${words.sublist(0, words.length - 1).join(' ')} ';
    }
    final String hl = head.toLowerCase();
    if (_tantum.containsKey(hl)) {
      return EnSingularResult(input, text, hl == 'glasses' ? <String>['${pre}glass$suf'] : (hl == 'people' ? <String>['${pre}person$suf'] : const <String>[]), '“$head” selalu jamak — tidak punya bentuk tunggal${_tantum[hl]! ? ' (pakai “a pair of $head”)' : ''}.', true);
    }
    if (_same.containsKey(hl)) return EnSingularResult(input, text, const <String>[], 'Bentuk tunggal = jamak: $head.', true);
    if (_uncount.containsKey(hl)) return EnSingularResult(input, text, const <String>[], '“$head” tak terhitung — tidak punya bentuk jamak/tunggal yang berbeda.', false);
    final String? sg = _guessSingular(head);
    if (sg == null) {
      return EnSingularResult(input, text, const <String>[], '“$head” tampaknya sudah tunggal (atau tidak dikenali sebagai jamak).', false);
    }
    final List<String> alts = <String>[];
    final List<String>? r = _rev[hl];
    if (r != null && r.length > 1) alts.addAll(r.skip(1).map((e) => '$pre${_applyCase(e, _caseStyle(head))}$suf'));
    final _W w = _word(sg);
    return EnSingularResult(input, '$pre$sg$suf', alts, '$head → $sg. ${w.expl}', true);
  }
}
