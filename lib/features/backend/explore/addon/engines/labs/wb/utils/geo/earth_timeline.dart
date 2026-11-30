// ============================================================================
// [PRO] LINIMASA BUMI — dari pembentukan Bumi (4.600 juta tahun lalu) sampai kini
// ----------------------------------------------------------------------------
// Slider 0..1 dibagi menjadi:
//   0,00–0,28  Zaman geologi (skala logaritma, 4.600 → 2,6 juta tahun lalu):
//              lautan magma, benua purba, Bumi bola salju, Pangea, pecahnya benua
//   0,28–0,36  Zaman es (2,6 juta → 12.000 tahun lalu): lapisan es & paparan
//              Sunda/Sahul/Bering yang muncul karena muka laut turun ±120 m
//   0,36–0,40  Neolitikum (10.000 → 3.000 SM)
//   0,40–1,00  Sejarah (3000 SM → 2025 M), linear — bisa dilangkahkan per tahun
// Wilayah kerajaan/negara bawaan diinterpolasi per tahun (meluas dari ibu kota,
// menyusut, muncul/hilang perlahan). Bila file GeoJSON sejarah dipasang di
// assets/maps/history/, batas nyata dipakai dan dipudar-silangkan antar-tahun.
// ============================================================================

import 'dart:math' as math;
import 'dart:ui';

class EarthLook {
  final double drift; // 0 = posisi benua kini, 1 = posisi Pangea
  final double lava; // lautan magma (Hadean)
  final double archean; // benua purba kecil
  final double snowball; // Bumi bola salju
  final double iceAge; // lapisan es zaman es (overlay)
  final double seaLevel; // meter relatif kini (negatif = turun)
  final double ancientTint; // nuansa "peta kuno" untuk masa sejarah
  final double barren; // daratan tandus (sebelum tumbuhan darat ±470 juta tahun lalu)
  const EarthLook({this.drift = 0, this.lava = 0, this.archean = 0, this.snowball = 0, this.iceAge = 0, this.seaLevel = 0, this.ancientTint = 0, this.barren = 0});

  /// Permukaan perlu digambar prosedural (bukan foto satelit).
  bool get procedural => drift > 0.002 || lava > 0.002 || archean > 0.002 || snowball > 0.002 || barren > 0.002;

  /// Kunci kasar untuk menentukan kapan permukaan perlu dihitung ulang.
  int get signature => Object.hash((drift * 80).round(), (lava * 16).round(), (archean * 16).round(), (snowball * 16).round(), (barren * 8).round());
}

class HistKey {
  final int year;
  final List<String> members; // 'ISO' atau 'ISO@minLon,minLat,maxLon,maxLat'
  const HistKey(this.year, this.members);
}

class HistEntity {
  final String id, name, desc;
  final int from, to;
  final double capLat, capLon;
  final int color;
  final List<HistKey> keys;
  const HistEntity(this.id, this.name, this.from, this.to, this.capLat, this.capLon, this.color, this.desc, this.keys);
}

class EraInfo {
  final double from, to; // tahun
  final String title, summary, extra;
  const EraInfo(this.from, this.to, this.title, this.summary, [this.extra = '']);
}

class EarthTimeline {
  static const double pGeoEnd = 0.28, pIceEnd = 0.36, pNeoEnd = 0.40;
  static const double maStart = 4600, maGeoEnd = 2.6;
  static const double yHistStart = -3000, yHistEnd = 2025;

  // --------------------------------------------------------------------------
  // PEMETAAN SLIDER ↔ TAHUN
  // --------------------------------------------------------------------------
  /// Tahun (negatif = sebelum Masehi / tahun lalu).
  static double yearOf(double p) {
    final double x = p.clamp(0.0, 1.0);
    if (x < pGeoEnd) {
      final double f = x / pGeoEnd;
      final double ma = math.exp(math.log(maStart) + (math.log(maGeoEnd) - math.log(maStart)) * f);
      return -ma * 1e6;
    }
    if (x < pIceEnd) {
      final double f = (x - pGeoEnd) / (pIceEnd - pGeoEnd);
      final double bp = math.exp(math.log(2.6e6) + (math.log(12000) - math.log(2.6e6)) * f);
      return -bp;
    }
    if (x < pNeoEnd) {
      final double f = (x - pIceEnd) / (pNeoEnd - pIceEnd);
      return -12000 + (yHistStart + 12000) * f;
    }
    final double f = (x - pNeoEnd) / (1 - pNeoEnd);
    return yHistStart + (yHistEnd - yHistStart) * f;
  }

  static double progressOf(double year) {
    if (year <= -12000) {
      if (year <= -2.6e6) {
        final double ma = (-year / 1e6).clamp(maGeoEnd, maStart);
        return pGeoEnd * (math.log(ma) - math.log(maStart)) / (math.log(maGeoEnd) - math.log(maStart));
      }
      final double bp = (-year).clamp(12000.0, 2.6e6);
      return pGeoEnd + (pIceEnd - pGeoEnd) * (math.log(bp) - math.log(2.6e6)) / (math.log(12000) - math.log(2.6e6));
    }
    if (year < yHistStart) return pIceEnd + (pNeoEnd - pIceEnd) * (year + 12000) / (yHistStart + 12000);
    return (pNeoEnd + (1 - pNeoEnd) * (year - yHistStart) / (yHistEnd - yHistStart)).clamp(0.0, 1.0);
  }

  static String formatYear(double y) {
    if (y <= -1e9) {
      final double ga = -y / 1e9;
      return '${ga.toStringAsFixed(ga >= 4 ? 2 : 1).replaceAll('.', ',')} miliar tahun lalu';
    }
    if (y <= -1e6) {
      final double ma = -y / 1e6;
      return '${ma >= 100 ? ma.round() : ma.toStringAsFixed(1).replaceAll('.', ',')} juta tahun lalu';
    }
    if (y <= -12000) return '${(-y / 1000).round()} ribu tahun lalu';
    final int yr = y.round();
    if (yr < 0) return '${-yr} SM';
    if (yr == 0) return '1 SM';
    return '$yr M';
  }

  // --------------------------------------------------------------------------
  // TAMPILAN BUMI
  // --------------------------------------------------------------------------
  static double _sm(double a, double b, double x) {
    final double t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  static EarthLook lookOf(double year) {
    if (year <= -2.6e6) {
      final double ma = -year / 1e6;
      final double lv = ma >= 4000 ? _sm(4000, 4400, ma) : 0.0; // 1 di ±4.400 juta tahun lalu, 0 di 4.000
      final double arch = ma >= 2500 ? ((ma - 2500) / 1500).clamp(0.0, 1.0) : 0.0;
      final double snow = (1 - ((ma - 680).abs() / 70)).clamp(0.0, 1.0);
      final double drift = ma >= 200 ? 1.0 : _sm(0, 200, ma);
      final double barren = ma >= 480 ? 1.0 : (ma <= 420 ? 0.0 : (ma - 420) / 60);
      return EarthLook(drift: drift, lava: lv, archean: arch, snowball: snow, barren: barren);
    }
    if (year <= -11700) {
      final double bp = -year;
      // siklus glasial: puncak terakhir (LGM) ±26–19 ribu tahun lalu
      double ice;
      if (bp > 115000) {
        ice = 0.55 + 0.25 * math.sin(math.log(bp) * 7.3).abs();
      } else {
        ice = 0.35 + 0.65 * (1 - ((bp - 22000).abs() / 60000).clamp(0.0, 1.0));
        if (bp < 19000) ice = ((bp - 11700) / 7300).clamp(0.0, 1.0);
      }
      return EarthLook(iceAge: ice, seaLevel: -120 * ice);
    }
    if (year < -6000) {
      final double f = ((year + 11700) / 5700).clamp(0.0, 1.0);
      return EarthLook(iceAge: (1 - f) * 0.15, seaLevel: -60 * (1 - f), ancientTint: 0.35);
    }
    return EarthLook(ancientTint: (0.35 * (1900 - year) / 2500).clamp(0.0, 0.35));
  }

  // --------------------------------------------------------------------------
  // INFORMASI ZAMAN
  // --------------------------------------------------------------------------
  static const List<EraInfo> eras = [
    EraInfo(-4.6e9, -4.0e9, 'Eon Hadean — Bumi lautan magma', 'Bumi baru terbentuk dari piringan debu Matahari; permukaan berupa lautan magma. Tabrakan dengan Theia membentuk Bulan.', 'Atmosfer beracun, tanpa kehidupan'),
    EraInfo(-4.0e9, -2.5e9, 'Eon Arkean — benua purba & kehidupan pertama', 'Kerak mendingin, lautan terbentuk, muncul benua-benua kecil (kraton). Bakteri dan stromatolit menjadi kehidupan pertama.', 'Lautan kaya besi, langit jingga'),
    EraInfo(-2.5e9, -0.72e9, 'Eon Proterozoikum — oksigen & superbenua Rodinia', 'Fotosintesis cianobakteri mengisi atmosfer dengan oksigen (Peristiwa Oksidasi Besar). Benua bergabung menjadi Rodinia.', 'Muncul sel eukariot'),
    EraInfo(-0.72e9, -0.635e9, 'Kriogenium — Bumi Bola Salju', 'Hampir seluruh permukaan Bumi tertutup es hingga ke khatulistiwa.', 'Glasiasi global'),
    EraInfo(-0.635e9, -0.485e9, 'Ediakara & Kambrium — ledakan kehidupan', 'Hewan bertubuh lunak lalu ledakan Kambrium: hampir semua filum hewan muncul di laut.', 'Trilobit menguasai laut'),
    EraInfo(-0.485e9, -0.299e9, 'Ordovisium–Karbon — kehidupan naik ke darat', 'Tumbuhan & hewan berpindah ke darat, hutan pakis raksasa membentuk batu bara (Karbon).', 'Ikan bertulang, amfibi, reptil pertama'),
    EraInfo(-0.299e9, -0.201e9, 'Permian–Trias — superbenua Pangea', 'Semua benua menyatu menjadi Pangea yang dikelilingi samudra Panthalassa. Kepunahan massal Permian lalu munculnya dinosaurus.', 'Iklim kering di pedalaman Pangea'),
    EraInfo(-0.201e9, -0.145e9, 'Jura — Pangea mulai pecah', 'Pangea terbelah menjadi Laurasia (utara) dan Gondwana (selatan); Samudra Atlantik mulai terbuka.', 'Zaman keemasan dinosaurus'),
    EraInfo(-0.145e9, -0.066e9, 'Kapur — benua bergerak ke posisi kini', 'India bergerak ke utara, Amerika Selatan berpisah dari Afrika. Diakhiri asteroid Chicxulub dan punahnya dinosaurus.', 'Tumbuhan berbunga muncul'),
    EraInfo(-0.066e9, -0.023e9, 'Paleogen — zaman mamalia', 'Mamalia berkembang pesat. India menabrak Asia membentuk Himalaya.', 'Iklim hangat'),
    EraInfo(-0.023e9, -2.6e6, 'Neogen — kera besar & leluhur manusia', 'Benua hampir seperti sekarang. Muncul leluhur manusia di Afrika.', 'Iklim mulai mendingin'),
    EraInfo(-2.6e6, -11700, 'Pleistosen — zaman es', 'Lapisan es meluas & menyusut berulang. Muka laut turun ±120 m sehingga Paparan Sunda (Sumatra–Jawa–Kalimantan) dan Sahul (Papua–Australia) menjadi daratan. Homo erectus hidup di Jawa (Sangiran).', 'Manusia purba Pithecanthropus erectus'),
    EraInfo(-11700, -3000, 'Holosen awal — Neolitikum', 'Es mencair, muka laut naik dan memisahkan pulau-pulau. Manusia mulai bertani dan beternak; penutur Austronesia menyebar ke Nusantara (±2000 SM).', 'Revolusi pertanian'),
    EraInfo(-3000, -1200, 'Zaman Perunggu — peradaban awal', 'Mesir Kuno, Mesopotamia, Lembah Indus, dan Dinasti Shang. Di Nusantara: budaya Neolitikum & kedatangan Austronesia.', 'Tulisan & kota pertama'),
    EraInfo(-1200, -500, 'Zaman Besi', 'Bangsa Assyria, Babilonia, Zhou, dan polis Yunani. Di Asia Tenggara berkembang budaya Dong Son (nekara perunggu).', 'Logam besi menyebar'),
    EraInfo(-500, 1, 'Kekaisaran Klasik', 'Persia, Aleksander Agung, Maurya, Republik Romawi, dan Dinasti Han.', 'Jalur Sutra dibuka'),
    EraInfo(1, 400, 'Romawi, Han & Jalur Sutra', 'Kekaisaran Romawi dan Han menghubungkan Eurasia lewat Jalur Sutra dan jalur laut. Bandar dagang awal muncul di Nusantara.', 'Perdagangan rempah awal'),
    EraInfo(400, 650, 'Kerajaan Hindu-Buddha awal Nusantara', 'Kutai (prasasti Yupa) dan Tarumanagara. Romawi Barat runtuh (476 M).', 'Pengaruh India di Nusantara'),
    EraInfo(650, 1000, 'Kemaharajaan Sriwijaya & Mataram Kuno', 'Sriwijaya menguasai Selat Malaka; Medang/Mataram Kuno membangun Borobudur & Prambanan. Dinasti Tang dan Kekhalifahan Abbasiyah berjaya.', 'Pusat agama Buddha Asia Tenggara'),
    EraInfo(1000, 1290, 'Kahuripan, Kediri & Singhasari', 'Airlangga, Kediri, lalu Singhasari di Jawa Timur. Dinasti Song, Perang Salib, dan bangkitnya Mongol.', 'Kesusastraan Jawa Kuno'),
    EraInfo(1290, 1500, 'Kemaharajaan Majapahit', 'Hayam Wuruk dan Gajah Mada (Sumpah Palapa) menyatukan Nusantara; Kesultanan Malaka berdiri. Mongol, Ming, dan Utsmaniyah.', 'Islam mulai menyebar di pesisir'),
    EraInfo(1500, 1600, 'Kesultanan Islam & datangnya Eropa', 'Demak, Aceh, Banten, Ternate. Portugis merebut Malaka (1511), Spanyol tiba di Maluku.', 'Penjelajahan samudra'),
    EraInfo(1600, 1800, 'VOC & kerajaan-kerajaan Nusantara', 'VOC berdiri (1602) dan membangun Batavia (1619). Mataram Islam (Sultan Agung), Gowa-Tallo (Sultan Hasanuddin). Mughal & Qing.', 'Monopoli rempah'),
    EraInfo(1800, 1900, 'Hindia Belanda & perlawanan rakyat', 'Perang Diponegoro (1825–1830), Perang Padri, Perang Aceh; Tanam Paksa (1830). Revolusi Industri di Eropa.', 'Kolonialisme Eropa memuncak'),
    EraInfo(1900, 1942, 'Kebangkitan Nasional', 'Politik Etis, Budi Utomo (1908), Sarekat Islam, Sumpah Pemuda (1928). Perang Dunia I (1914–1918).', 'Organisasi pergerakan'),
    EraInfo(1942, 1945, 'Pendudukan Jepang & Perang Dunia II', 'Jepang menduduki Hindia Belanda; BPUPKI & PPKI dibentuk. Proklamasi Kemerdekaan RI 17 Agustus 1945.', 'Indonesia merdeka'),
    EraInfo(1945, 1966, 'Revolusi & Orde Lama', 'Perang mempertahankan kemerdekaan, KMB (1949), Konferensi Asia-Afrika (1955), Irian Barat kembali (1963).', 'Perang Dingin dimulai'),
    EraInfo(1966, 1998, 'Orde Baru', 'Pembangunan, ASEAN berdiri (1967). Akhir Perang Dingin dan runtuhnya Uni Soviet (1991).', 'Globalisasi'),
    EraInfo(1998, 2026, 'Reformasi & dunia modern', 'Reformasi 1998, otonomi daerah, Indonesia anggota G20. Peta negara berdaulat masa kini.', 'Era digital'),
  ];

  static EraInfo eraOf(double year) {
    for (final EraInfo e in eras) {
      if (year >= e.from && year < e.to) return e;
    }
    return year < eras.first.from ? eras.first : eras.last;
  }

  /// Pilihan cepat untuk slider: [label, tahun, warna].
  static const List<List<Object>> presets = [
    ['Bumi lahir', -4.5e9, 0xFFF97316],
    ['Bola salju', -6.8e8, 0xFFBAE6FD],
    ['Pangea', -2.5e8, 0xFFD97706],
    ['Dinosaurus', -1.0e8, 0xFF65A30D],
    ['Zaman es', -21000.0, 0xFFE0F2FE],
    ['Mesir Kuno', -2500.0, 0xFFFACC15],
    ['500 SM', -500.0, 0xFFEF4444],
    ['Romawi & Han', 100.0, 0xFFDC2626],
    ['Sriwijaya', 850.0, 0xFF10B981],
    ['Majapahit', 1350.0, 0xFFF43F5E],
    ['Kesultanan', 1600.0, 0xFF22C55E],
    ['Hindia Belanda', 1900.0, 0xFFF97316],
    ['Proklamasi', 1945.0, 0xFFEF4444],
    ['Kini', 2025.0, 0xFF38BDF8],
  ];

  // --------------------------------------------------------------------------
  // WILAYAH BAWAAN (dipakai bila GeoJSON sejarah tidak dipasang)
  // --------------------------------------------------------------------------
  static const List<String> _rome = ['ITA', 'ESP', 'PRT', 'FRA', 'BEL', 'CHE', 'AUT', 'SVN', 'HRV', 'BIH', 'SRB', 'MNE', 'ALB', 'MKD', 'GRC', 'BGR', 'ROU@20,43.5,28,48', 'TUR', 'CYP', 'SYR', 'LBN', 'ISR', 'PSE', 'JOR', 'EGY@24,22,37,32', 'TUN', 'LBY@9,29,25,33.5', 'DZA@-2,34,9,37.5', 'MAR@-7,33,-1,36', 'GBR@-6,50,2,55.5'];
  static const List<String> _mongol = ['MNG', 'CHN', 'KAZ', 'RUS@37,42,120,62', 'IRN', 'IRQ', 'AFG', 'TKM', 'UZB', 'KGZ', 'TJK', 'KOR', 'PRK', 'UKR', 'GEO', 'ARM', 'AZE'];
  static const List<String> _ottomanPeak = ['TUR', 'GRC', 'BGR', 'MKD', 'ALB', 'SRB', 'BIH', 'MNE', 'HUN', 'ROU', 'MDA', 'UKR@29,44,38,47', 'SYR', 'LBN', 'ISR', 'PSE', 'JOR', 'IRQ', 'KWT', 'EGY', 'LBY@9,25,25,33.5', 'TUN', 'DZA@-2,32,9,37.5', 'SAU@34,16,45,32', 'YEM', 'CYP', 'GEO@40,41,46,43.5'];
  static const List<String> _british = ['GBR', 'IRL', 'CAN', 'AUS', 'NZL', 'IND', 'PAK', 'BGD', 'MMR', 'LKA', 'MYS', 'SGP', 'ZAF', 'EGY', 'SDN', 'KEN', 'UGA', 'NGA', 'GHA', 'ZWE', 'ZMB', 'MWI', 'BWA'];
  static const List<String> _russian = ['RUS', 'KAZ', 'UZB', 'TKM', 'KGZ', 'TJK', 'UKR', 'BLR', 'FIN', 'POL@17,50,24,55', 'LTU', 'LVA', 'EST', 'GEO', 'ARM', 'AZE', 'MDA'];
  static const List<String> _ussr = ['RUS', 'KAZ', 'UZB', 'TKM', 'KGZ', 'TJK', 'UKR', 'BLR', 'LTU', 'LVA', 'EST', 'GEO', 'ARM', 'AZE', 'MDA'];
  static const List<String> _eu = ['AUT', 'BEL', 'BGR', 'HRV', 'CYP', 'CZE', 'DNK', 'EST', 'FIN', 'FRA', 'DEU', 'GRC', 'HUN', 'IRL', 'ITA', 'LVA', 'LTU', 'LUX', 'MLT', 'NLD', 'POL', 'PRT', 'ROU', 'SVK', 'SVN', 'ESP', 'SWE'];
  static const List<String> _japan42 = ['JPN', 'KOR', 'PRK', 'TWN', 'PHL', 'IDN', 'MYS', 'SGP', 'MMR', 'THA', 'VNM', 'LAO', 'KHM', 'CHN@110,20,125,42', 'TLS', 'BRN'];
  static const List<String> _umayyad = ['SYR', 'LBN', 'ISR', 'PSE', 'JOR', 'IRQ', 'SAU@35,16,52,32', 'EGY', 'IRN', 'AFG', 'TKM', 'UZB', 'PAK@60,24,72,30', 'LBY', 'TUN', 'DZA@-2,32,9,37.5', 'MAR@-10,28,-1,36', 'ESP', 'PRT', 'YEM', 'KWT'];

  static const List<HistEntity> entities = [
    HistEntity('egypt', 'Mesir Kuno', -3100, -30, 29.98, 31.13, 0xFFEAB308, 'Peradaban di Lembah Sungai Nil: piramida, hieroglif, firaun.', [
      HistKey(-3100, ['EGY@29.5,24,33,31.5']),
      HistKey(-1450, ['EGY@24,20,36,32', 'SDN@29,17,35,22', 'ISR', 'LBN', 'SYR@35,32,38,36.5']),
      HistKey(-1000, ['EGY@24,22,36,32']),
    ]),
    HistEntity('mesopotamia', 'Mesopotamia (Akkadia–Babilonia)', -2300, -539, 32.54, 44.42, 0xFFF59E0B, 'Peradaban di antara Sungai Tigris & Efrat; Kode Hammurabi.', [
      HistKey(-2300, ['IRQ@42,30,48,37']),
      HistKey(-1750, ['IRQ', 'SYR@38,33,42,37']),
      HistKey(-600, ['IRQ', 'SYR', 'KWT', 'JOR', 'ISR', 'LBN']),
    ]),
    HistEntity('indus', 'Peradaban Lembah Indus', -2600, -1900, 27.3, 68.1, 0xFFA16207, 'Kota terencana Harappa & Mohenjo-daro.', [
      HistKey(-2600, ['PAK@66,24,75,33']),
      HistKey(-2200, ['PAK', 'IND@68,20,78,31']),
    ]),
    HistEntity('shang_zhou', 'Shang – Zhou', -1600, -221, 34.6, 112.4, 0xFFF97316, 'Dinasti awal Tiongkok; tulisan tulang ramalan, filsafat Konfusius.', [
      HistKey(-1600, ['CHN@108,32,120,38']),
      HistKey(-800, ['CHN@104,28,122,40']),
    ]),
    HistEntity('persia', 'Persia Akhemeniyah', -550, -330, 29.93, 52.89, 0xFF8B5CF6, 'Kekaisaran terluas pertama: Kurus Agung & Darius; jalan raya kerajaan.', [
      HistKey(-550, ['IRN@44,28,58,38']),
      HistKey(-500, ['IRN', 'AFG', 'PAK@60,24,72,36', 'TKM', 'UZB@56,37,72,42', 'IRQ', 'SYR', 'LBN', 'ISR', 'JOR', 'TUR@26,36,45,42', 'EGY@24,22,37,32', 'ARM', 'AZE']),
    ]),
    HistEntity('alexander', 'Kekaisaran Aleksander Agung', -334, -323, 32.54, 44.42, 0xFF0EA5E9, 'Aleksander dari Makedonia menaklukkan Persia hingga India.', [
      HistKey(-334, ['GRC', 'MKD', 'TUR@26,36,45,42']),
      HistKey(-323, ['GRC', 'MKD', 'TUR', 'EGY@24,22,37,32', 'SYR', 'IRQ', 'IRN', 'AFG', 'PAK@60,24,74,36', 'TKM', 'UZB@56,37,72,42', 'LBN', 'ISR', 'JOR']),
    ]),
    HistEntity('maurya', 'Kekaisaran Maurya', -322, -185, 25.6, 85.1, 0xFFFB923C, 'Chandragupta & Ashoka menyatukan India dan menyebarkan agama Buddha.', [
      HistKey(-322, ['IND@78,22,90,30']),
      HistKey(-260, ['IND@68,12,92,35', 'PAK', 'BGD', 'NPL', 'AFG@60,30,72,37']),
    ]),
    HistEntity('rome', 'Romawi', -264, 476, 41.9, 12.5, 0xFFEF4444, 'Dari Republik Romawi hingga Kekaisaran yang menguasai seluruh Laut Tengah.', [
      HistKey(-264, ['ITA']),
      HistKey(-100, ['ITA', 'ESP', 'PRT', 'FRA@-5,43,8,46', 'GRC', 'TUR@26,36,32,42', 'TUN', 'MKD', 'ALB']),
      HistKey(117, _rome),
      HistKey(395, _rome),
      HistKey(476, ['ITA']),
    ]),
    HistEntity('byzantine', 'Romawi Timur (Bizantium)', 395, 1453, 41.01, 28.98, 0xFFC026D3, 'Berpusat di Konstantinopel; bertahan seribu tahun setelah Romawi Barat runtuh.', [
      HistKey(395, ['GRC', 'TUR', 'BGR', 'MKD', 'EGY@24,22,37,32', 'SYR', 'LBN', 'ISR', 'JOR']),
      HistKey(555, ['GRC', 'TUR', 'BGR', 'MKD', 'EGY@24,22,37,32', 'SYR', 'LBN', 'ISR', 'JOR', 'ITA', 'TUN', 'LBY@9,29,25,33.5', 'ESP@-6,36,0,39']),
      HistKey(1000, ['GRC', 'TUR', 'BGR', 'MKD', 'ALB', 'ITA@15,37,19,41']),
      HistKey(1400, ['GRC@21,37,27,42', 'TUR@26,40,30,42']),
      HistKey(1453, ['TUR@28,40.8,29.5,41.3']),
    ]),
    HistEntity('han', 'Dinasti Han', -202, 220, 34.3, 108.9, 0xFFF59E0B, 'Membuka Jalur Sutra; penemuan kertas.', [
      HistKey(-202, ['CHN@100,22,122,42']),
      HistKey(-100, ['CHN@73,18,128,43', 'VNM@102,16,110,23.5', 'PRK']),
    ]),
    HistEntity('kutai', 'Kerajaan Kutai', 350, 1635, -0.43, 116.98, 0xFF22C55E, 'Kerajaan Hindu tertua di Nusantara (prasasti Yupa, Raja Mulawarman).', [
      HistKey(350, ['IDN@115.5,-1.2,117.8,0.8']),
    ]),
    HistEntity('taruma', 'Tarumanagara', 358, 669, -6.2, 106.8, 0xFF84CC16, 'Kerajaan di Jawa bagian barat; prasasti Ciaruteun, Raja Purnawarman.', [
      HistKey(358, ['IDN@106,-7.3,107.6,-6']),
      HistKey(500, ['IDN@105.2,-7.6,108.6,-5.9']),
    ]),
    HistEntity('sriwijaya', 'Kemaharajaan Sriwijaya', 671, 1377, -2.99, 104.76, 0xFF10B981, 'Kerajaan maritim yang menguasai Selat Malaka; pusat pembelajaran Buddha.', [
      HistKey(671, ['IDN@102,-4,106,-1.5']),
      HistKey(800, ['IDN@95,-8,116,6', 'MYS@99,0,105,7', 'SGP', 'THA@97,5,103,12']),
      HistKey(1100, ['IDN@95,-8,116,6', 'MYS@99,0,105,7', 'SGP', 'THA@97,5,103,12']),
      HistKey(1290, ['IDN@100,-4,106,1']),
    ]),
    HistEntity('medang', 'Medang (Mataram Kuno)', 732, 1016, -7.6, 110.2, 0xFF14B8A6, 'Dinasti Syailendra & Sanjaya; Candi Borobudur dan Prambanan.', [
      HistKey(732, ['IDN@109.5,-8.2,111,-7']),
      HistKey(900, ['IDN@106.5,-8.8,114.5,-6']),
    ]),
    HistEntity('umayyad', 'Kekhalifahan Umayyah', 661, 750, 33.51, 36.29, 0xFF16A34A, 'Berpusat di Damaskus; meluas dari Spanyol sampai Asia Tengah.', [
      HistKey(661, ['SYR', 'LBN', 'ISR', 'PSE', 'JOR', 'IRQ', 'SAU@35,16,52,32', 'EGY']),
      HistKey(720, _umayyad),
    ]),
    HistEntity('abbasid', 'Kekhalifahan Abbasiyah', 750, 1258, 33.31, 44.36, 0xFF059669, 'Berpusat di Baghdad; Bait al-Hikmah dan zaman keemasan ilmu pengetahuan.', [
      HistKey(750, ['IRQ', 'SYR', 'IRN', 'EGY', 'JOR', 'LBN', 'ISR', 'PSE', 'KWT', 'SAU@35,16,52,32', 'YEM', 'TUN', 'LBY@9,29,25,33.5', 'TKM', 'UZB', 'AFG', 'PAK@60,24,72,30']),
      HistKey(950, ['IRQ', 'SYR', 'IRN@44,26,58,38', 'SAU@35,16,52,32', 'KWT', 'JOR']),
      HistKey(1200, ['IRQ@40,29,48,37']),
    ]),
    HistEntity('tang', 'Dinasti Tang', 618, 907, 34.3, 108.9, 0xFFFBBF24, 'Zaman keemasan budaya Tiongkok; hubungan dengan Sriwijaya.', [
      HistKey(618, ['CHN@100,20,122,40']),
      HistKey(700, ['CHN@73,18,125,45', 'KGZ', 'VNM@102,16,108,23.5']),
    ]),
    HistEntity('song', 'Dinasti Song', 960, 1279, 30.27, 120.15, 0xFFFDE047, 'Kemajuan teknologi: kompas, mesiu, percetakan.', [
      HistKey(960, ['CHN@97,18,125,42']),
      HistKey(1127, ['CHN@103,18,122,34']),
    ]),
    HistEntity('singhasari', 'Kediri – Singhasari', 1042, 1292, -7.9, 112.6, 0xFFF472B6, 'Kerajaan di Jawa Timur; Kertanegara memperluas pengaruh ke Melayu.', [
      HistKey(1042, ['IDN@110.5,-8.6,113,-7']),
      HistKey(1280, ['IDN@105,-8.8,116,-6', 'IDN@102,-2,104,0.5']),
    ]),
    HistEntity('mongol', 'Kekaisaran Mongol', 1206, 1368, 47.2, 102.8, 0xFF64748B, 'Jenghis Khan dan penerusnya membangun kekaisaran darat terluas dalam sejarah.', [
      HistKey(1206, ['MNG']),
      HistKey(1240, ['MNG', 'CHN@73,32,125,50', 'KAZ', 'UZB', 'TKM', 'KGZ', 'TJK', 'RUS@40,45,120,60', 'IRN@44,30,63,40']),
      HistKey(1279, _mongol),
      HistKey(1360, _mongol),
      HistKey(1368, ['MNG']),
    ]),
    HistEntity('majapahit', 'Kemaharajaan Majapahit', 1293, 1527, -7.55, 112.38, 0xFFF43F5E, 'Hayam Wuruk & Gajah Mada (Sumpah Palapa) menyatukan Nusantara.', [
      HistKey(1293, ['IDN@111,-8.6,113.5,-7']),
      HistKey(1350, ['IDN', 'TLS', 'MYS', 'SGP', 'BRN']),
      HistKey(1389, ['IDN', 'TLS', 'MYS', 'SGP', 'BRN']),
      HistKey(1478, ['IDN@105,-9,116,-5.8']),
      HistKey(1527, ['IDN@111,-8.6,113,-7']),
    ]),
    HistEntity('ottoman', 'Kesultanan Utsmaniyah', 1299, 1922, 41.01, 28.98, 0xFFDC2626, 'Menaklukkan Konstantinopel (1453); menguasai tiga benua selama berabad-abad.', [
      HistKey(1299, ['TUR@28,39,32,41']),
      HistKey(1453, ['TUR', 'GRC', 'BGR', 'MKD', 'ALB', 'SRB', 'BIH', 'MNE']),
      HistKey(1600, _ottomanPeak),
      HistKey(1800, _ottomanPeak),
      HistKey(1914, ['TUR', 'SYR', 'LBN', 'ISR', 'PSE', 'JOR', 'IRQ', 'SAU@36,16,45,30', 'YEM']),
      HistKey(1922, ['TUR']),
    ]),
    HistEntity('ming', 'Dinasti Ming', 1368, 1644, 39.9, 116.4, 0xFFFACC15, 'Pelayaran Laksamana Cheng Ho ke Nusantara; Tembok Besar diperkuat.', [
      HistKey(1368, ['CHN@97,18,125,42']),
    ]),
    HistEntity('qing', 'Dinasti Qing', 1644, 1912, 39.9, 116.4, 0xFFEAB308, 'Dinasti terakhir Tiongkok; wilayah terluas pada abad ke-18.', [
      HistKey(1644, ['CHN@100,20,125,42']),
      HistKey(1760, ['CHN', 'MNG', 'TWN', 'KAZ@75,42,85,48']),
    ]),
    HistEntity('malaka', 'Kesultanan Malaka', 1400, 1511, 2.19, 102.25, 0xFF06B6D4, 'Bandar dagang terbesar Asia Tenggara; jatuh ke Portugis 1511.', [
      HistKey(1400, ['MYS@101.5,1.8,103,3']),
      HistKey(1470, ['MYS@99,1,104.5,7', 'IDN@98,-1,104,4']),
    ]),
    HistEntity('demak', 'Kesultanan Demak', 1475, 1554, -6.89, 110.64, 0xFF22C55E, 'Kerajaan Islam pertama di Jawa; Wali Songo.', [
      HistKey(1475, ['IDN@110,-7.3,111.2,-6.3']),
      HistKey(1527, ['IDN@105,-8.8,114,-6']),
    ]),
    HistEntity('aceh', 'Kesultanan Aceh', 1496, 1904, 5.55, 95.32, 0xFF15803D, 'Mencapai puncak di masa Sultan Iskandar Muda; Perang Aceh melawan Belanda.', [
      HistKey(1496, ['IDN@95,4.5,96.5,6']),
      HistKey(1636, ['IDN@94.8,-1,101,6', 'MYS@100,3,104,7']),
      HistKey(1800, ['IDN@94.8,2,98.5,6']),
    ]),
    HistEntity('banten', 'Kesultanan Banten', 1527, 1813, -6.03, 106.15, 0xFF4ADE80, 'Bandar lada di Selat Sunda; Sultan Ageng Tirtayasa.', [
      HistKey(1527, ['IDN@105,-7.2,107,-5.8']),
      HistKey(1650, ['IDN@103.5,-7.2,107,-3.5']),
    ]),
    HistEntity('ternate', 'Ternate & Tidore', 1257, 1914, 0.79, 127.38, 0xFFA3E635, 'Kesultanan penghasil cengkih di Maluku; Sultan Baabullah mengusir Portugis.', [
      HistKey(1257, ['IDN@127,0,128,1.5']),
      HistKey(1580, ['IDN@120,-4,131,3']),
    ]),
    HistEntity('gowa', 'Kesultanan Gowa-Tallo', 1300, 1669, -5.2, 119.45, 0xFF34D399, 'Kerajaan maritim Makassar; Sultan Hasanuddin "Ayam Jantan dari Timur".', [
      HistKey(1300, ['IDN@119,-5.8,120.2,-4.8']),
      HistKey(1640, ['IDN@118.5,-9,124,-1']),
    ]),
    HistEntity('mataram', 'Kesultanan Mataram', 1586, 1755, -7.8, 110.4, 0xFF65A30D, 'Sultan Agung menyerang VOC di Batavia (1628–1629); terbagi oleh Perjanjian Giyanti 1755.', [
      HistKey(1586, ['IDN@109.8,-8.2,111.2,-7.3']),
      HistKey(1640, ['IDN@106,-8.8,114.5,-6.2']),
    ]),
    HistEntity('mughal', 'Kesultanan Mughal', 1526, 1857, 27.18, 78.01, 0xFFFB923C, 'Babur hingga Aurangzeb; Taj Mahal.', [
      HistKey(1526, ['IND@72,25,80,32', 'PAK@68,28,75,36']),
      HistKey(1700, ['IND@68,12,92,36', 'PAK', 'BGD', 'AFG@60,31,72,37']),
      HistKey(1800, ['IND@75,26,79,30']),
    ]),
    HistEntity('voc', 'VOC & Hindia Belanda', 1619, 1942, -6.13, 106.81, 0xFFF97316, 'Batavia (1619) menjadi pusat VOC; setelah 1800 menjadi koloni Hindia Belanda.', [
      HistKey(1619, ['IDN@106.4,-6.6,107.2,-5.9']),
      HistKey(1800, ['IDN@105,-8.9,115,-5.8']),
      HistKey(1910, ['IDN']),
    ]),
    HistEntity('japan', 'Kekaisaran Jepang', 1895, 1945, 35.68, 139.69, 0xFFE11D48, 'Ekspansi Jepang di Asia Timur & Tenggara; menduduki Indonesia 1942–1945.', [
      HistKey(1895, ['JPN', 'TWN']),
      HistKey(1937, ['JPN', 'TWN', 'KOR', 'PRK', 'CHN@116,38,132,48']),
      HistKey(1942, _japan42),
      HistKey(1945, _japan42),
    ]),
    HistEntity('british', 'Imperium Britania', 1700, 1997, 51.5, -0.12, 0xFFDB2777, 'Imperium tempat "matahari tak pernah terbenam".', [
      HistKey(1700, ['GBR', 'IRL']),
      HistKey(1800, ['GBR', 'IRL', 'CAN@-80,42,-52,52', 'IND@78,20,90,26', 'AUS@145,-38,152,-28']),
      HistKey(1920, _british),
      HistKey(1950, _british),
      HistKey(1997, ['GBR']),
    ]),
    HistEntity('russia', 'Kekaisaran Rusia', 1547, 1917, 59.94, 30.31, 0xFF6366F1, 'Meluas dari Eropa Timur hingga Pasifik.', [
      HistKey(1547, ['RUS@30,50,60,62']),
      HistKey(1700, ['RUS@30,45,140,72']),
      HistKey(1900, _russian),
    ]),
    HistEntity('ussr', 'Uni Soviet', 1922, 1991, 55.75, 37.62, 0xFFB91C1C, 'Negara komunis terbesar; bubar pada 1991.', [
      HistKey(1922, _ussr),
    ]),
    HistEntity('usa', 'Amerika Serikat', 1776, 2026, 38.9, -77.04, 0xFF3B82F6, 'Merdeka 1776; meluas ke barat hingga Pasifik.', [
      HistKey(1776, ['USA@-85,30,-67,45']),
      HistKey(1850, ['USA@-125,25,-67,49']),
      HistKey(1959, ['USA']),
    ]),
    HistEntity('ri', 'Republik Indonesia', 1945, 2026, -6.2, 106.85, 0xFF34D399, 'Proklamasi 17 Agustus 1945; NKRI dari Sabang sampai Merauke.', [
      HistKey(1945, ['IDN@95,-11,125,6']),
      HistKey(1963, ['IDN']),
    ]),
    HistEntity('prc', 'Republik Rakyat Tiongkok', 1949, 2026, 39.9, 116.4, 0xFFF59E0B, 'Berdiri 1949.', [
      HistKey(1949, ['CHN']),
    ]),
    HistEntity('india', 'Republik India', 1947, 2026, 28.61, 77.21, 0xFFFB923C, 'Merdeka dari Britania 1947.', [
      HistKey(1947, ['IND']),
    ]),
    HistEntity('rf', 'Federasi Rusia', 1991, 2026, 55.75, 37.62, 0xFF818CF8, 'Penerus utama Uni Soviet.', [
      HistKey(1991, ['RUS']),
    ]),
    HistEntity('eu', 'Uni Eropa', 1993, 2026, 50.85, 4.35, 0xFF2563EB, 'Kesatuan ekonomi & politik negara-negara Eropa.', [
      HistKey(1993, _eu),
    ]),
    HistEntity('aus', 'Australia', 1901, 2026, -35.28, 149.13, 0xFFF59E0B, 'Federasi Australia berdiri 1901.', [
      HistKey(1901, ['AUS']),
    ]),
  ];

  static List<double>? _box(String spec) {
    final int at = spec.indexOf('@');
    if (at < 0) return null;
    return spec.substring(at + 1).split(',').map(double.parse).toList();
  }

  static String _iso(String spec) {
    final int at = spec.indexOf('@');
    return at < 0 ? spec : spec.substring(0, at);
  }

  /// Wilayah aktif pada [year]. Setiap anggota: {iso, box (minLon,minLat,maxLon,maxLat) atau null=penuh,
  /// grow: [boxA, boxB, f] untuk interpolasi yang memerlukan bbox negara}, ditambah alfa muncul/hilang.
  static List<Map<String, dynamic>> activeAt(double year) {
    final List<Map<String, dynamic>> out = <Map<String, dynamic>>[];
    for (final HistEntity e in entities) {
      if (year < e.from || year > e.to) continue;
      final double span = (e.to - e.from).toDouble();
      final double fadeLen = math.min(25.0, span * 0.15);
      final double alpha = math.min(1.0, math.min((year - e.from) / math.max(1, fadeLen), (e.to - year) / math.max(1, fadeLen))).clamp(0.15, 1.0);
      // keyframe pengapit
      HistKey a = e.keys.first, b = e.keys.first;
      for (final HistKey k in e.keys) {
        if (k.year <= year) a = k;
      }
      b = a;
      for (final HistKey k in e.keys) {
        if (k.year > year) {
          b = k;
          break;
        }
      }
      final double f = identical(a, b) || b.year == a.year ? 0 : ((year - a.year) / (b.year - a.year)).clamp(0.0, 1.0);
      final double fe = f * f * (3 - 2 * f);
      // anggota: gabungan A & B, dicocokkan per (iso, urutan kemunculan)
      final List<Map<String, dynamic>> members = <Map<String, dynamic>>[];
      final Map<String, int> seenA = <String, int>{}, seenB = <String, int>{};
      final Map<String, List<double>?> boxA = <String, List<double>?>{}, boxB = <String, List<double>?>{};
      final List<String> order = <String>[];
      for (final String s in a.members) {
        final String iso = _iso(s);
        final int n = seenA[iso] = (seenA[iso] ?? 0) + 1;
        final String key = '$iso#$n';
        boxA[key] = _box(s);
        if (!order.contains(key)) order.add(key);
      }
      for (final String s in b.members) {
        final String iso = _iso(s);
        final int n = seenB[iso] = (seenB[iso] ?? 0) + 1;
        final String key = '$iso#$n';
        boxB[key] = _box(s);
        if (!order.contains(key)) order.add(key);
      }
      for (final String key in order) {
        members.add(<String, dynamic>{
          'iso': key.split('#').first,
          'inA': boxA.containsKey(key),
          'inB': boxB.containsKey(key),
          'boxA': boxA[key],
          'boxB': boxB[key],
          'f': fe,
        });
      }
      out.add(<String, dynamic>{
        'id': e.id,
        'name': e.name,
        'period': '${formatYear(e.from.toDouble())} – ${e.to >= 2025 ? 'kini' : formatYear(e.to.toDouble())}',
        'color': Color(e.color),
        'centerLat': e.capLat,
        'centerLon': e.capLon,
        'desc': e.desc,
        'members': members,
        'alpha': alpha,
      });
    }
    return out;
  }

  // --------------------------------------------------------------------------
  // GEOJSON SEJARAH (opsional) — assets/maps/history/world_<tahun>.geojson
  // --------------------------------------------------------------------------
  static const List<int> snapshotYears = [
    -10000, -8000, -5000, -4000, -3000, -2000, -1500, -1000, -700, -500, -400, -323, -300, -200, -100, -1, 100, 200, 300, 400, 500, 600, 700, 800, 900, 1000, 1100, 1200, 1279, 1300, 1400, 1492, 1500, 1530, 1600, 1650, 1700, 1715, 1783, 1800, 1815, 1878, 1880, 1900, 1914, 1920, 1930, 1938, 1945, 1960, 1994, 2000, 2010,
  ];

  static String snapshotPath(int year) => 'assets/maps/history/world_${year < 0 ? 'bc${-year}' : '$year'}.geojson';

  /// Dua snapshot pengapit [year] dan bobot campurannya (0 = pertama, 1 = kedua).
  static (int, int, double) snapshotsFor(double year) {
    if (year <= snapshotYears.first) return (snapshotYears.first, snapshotYears.first, 0.0);
    if (year >= snapshotYears.last) return (snapshotYears.last, snapshotYears.last, 0.0);
    for (int i = 0; i < snapshotYears.length - 1; i++) {
      final int a = snapshotYears[i], b = snapshotYears[i + 1];
      if (year >= a && year <= b) return (a, b, (year - a) / (b - a));
    }
    return (snapshotYears.last, snapshotYears.last, 0.0);
  }

  // --------------------------------------------------------------------------
  // ZAMAN ES — lapisan es & paparan benua yang muncul (lon, lat)
  // --------------------------------------------------------------------------
  static const List<List<double>> iceSheets = [
    // Laurentide + Cordillera (Amerika Utara)
    [-150, 62, -138, 56, -125, 48, -110, 46, -96, 39, -82, 39, -72, 41, -63, 45, -55, 51, -60, 59, -70, 63, -82, 68, -95, 74, -118, 74, -138, 70, -150, 66],
    // Fennoskandia + Inggris (Eropa)
    [-11, 54, -4, 50, 4, 51.5, 14, 52, 26, 52, 38, 56, 50, 62, 64, 68, 60, 76, 30, 80, 14, 74, 3, 64, -8, 59],
    // Patagonia
    [-76, -40, -71, -38, -70, -50, -73, -56, -76, -50],
  ];

  static const List<List<double>> exposedShelves = [
    // Paparan Sunda (Sumatra–Jawa–Kalimantan–Semenanjung menyatu)
    [95, 6, 99, 10, 104, 14, 109, 15, 112, 10, 118, 7.5, 119, 1, 117, -4, 114, -8.6, 108, -8.8, 105.5, -7, 102, -4.5, 98.5, -1, 95, 2.5],
    // Paparan Sahul (Papua–Australia menyatu)
    [129, -9, 134, -5, 141, -3, 147, -6, 150, -9.5, 146, -15, 142, -11, 137, -12, 132, -12, 129, -14],
    // Beringia (sisi Asia)
    [160, 60, 168, 63, 175, 65, 180, 66, 180, 61, 172, 59, 163, 57],
    // Beringia (sisi Amerika)
    [-180, 61, -180, 66, -170, 70, -160, 71, -158, 66, -163, 61, -170, 58],
    // Doggerland (Laut Utara)
    [-5, 50, 2, 50, 8, 53.5, 8, 57, 2, 58, -2, 56, -4, 53],
  ];

  /// Label samudra & superbenua untuk zaman geologi.
  static List<List<Object>> geoLabels(double year) {
    final double ma = -year / 1e6;
    if (year > -2.6e6) return const [];
    if (ma >= 4000) return const [['LAUTAN MAGMA', 10.0, 20.0]];
    if (ma >= 2500) return const [['Kraton purba', 10.0, 30.0], ['Samudra purba', -20.0, -140.0]];
    if (ma >= 720) return const [['RODINIA', -10.0, 20.0], ['Samudra Mirovia', 10.0, -150.0]];
    if (ma >= 635) return const [['BUMI BOLA SALJU', 0.0, 20.0]];
    if (ma >= 300) return const [['Gondwana', -35.0, 15.0], ['Laurentia', 15.0, -20.0], ['Baltika', 35.0, 20.0]];
    if (ma >= 175) return const [['PANGEA', 5.0, 10.0], ['Samudra PANTHALASSA', 0.0, -140.0], ['Laut Tethys', 15.0, 55.0]];
    if (ma >= 66) return const [['Laurasia', 40.0, 10.0], ['Gondwana', -35.0, 15.0], ['Samudra Atlantik muda', 15.0, -35.0]];
    return const [['Amerika', 15.0, -95.0], ['Afrika', 5.0, 20.0], ['Eurasia', 50.0, 80.0], ['India → Asia', 18.0, 76.0]];
  }
}
