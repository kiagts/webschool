// ============================================================================
// DAFTAR MATERI BAWAAN SETIAP LAB (sama dengan teraschool addon_engines.dart)
// Dipakai bila dokumen addon belum berisi content_ids (addon lama).
// ============================================================================

class LabItem {
  final String id, title, category;
  const LabItem(this.id, this.title, this.category);
}

class LabCatalog {
  static const Map<String, List<LabItem>> byEngine = {
    'physics_sim': [
      LabItem('glbb', 'Gerak Lurus (GLB & GLBB)', 'Mekanika'),
      LabItem('parabola', 'Gerak Parabola', 'Mekanika'),
      LabItem('newton', 'Hukum Newton: Bidang Miring', 'Mekanika'),
      LabItem('melingkar', 'Gerak Melingkar Beraturan', 'Mekanika'),
      LabItem('bandul', 'Bandul Sederhana', 'Mekanika'),
      LabItem('pegas', 'Getaran Pegas (Hukum Hooke)', 'Mekanika'),
      LabItem('tumbukan', 'Momentum & Tumbukan', 'Mekanika'),
      LabItem('archimedes', 'Hukum Archimedes', 'Mekanika'),
      LabItem('gelombang', 'Gelombang pada Tali', 'Gelombang & Optik'),
      LabItem('doppler', 'Efek Doppler', 'Gelombang & Optik'),
      LabItem('optik', 'Lensa & Cermin', 'Gelombang & Optik'),
      LabItem('snellius', 'Pembiasan Cahaya (Snellius)', 'Gelombang & Optik'),
      LabItem('kalor', 'Kalor & Perubahan Wujud', 'Termodinamika'),
      LabItem('gas', 'Gas Ideal (PV = nRT)', 'Termodinamika'),
      LabItem('rangkaian', 'Rangkaian Listrik (Hukum Ohm)', 'Listrik & Magnet'),
      LabItem('induksi', 'Induksi Elektromagnetik (Faraday)', 'Listrik & Magnet'),
      LabItem('fotolistrik', 'Efek Fotolistrik', 'Fisika Modern'),
    ],
    'chem_lab': [
      LabItem('rak_zat', 'Rak Zat & Reaksi Bebas', 'Laboratorium'),
      LabItem('pembakaran', 'Reaksi Pembakaran (H₂, CH₄, Mg)', 'Jenis Reaksi'),
      LabItem('logam_air', 'Logam Alkali + Air', 'Jenis Reaksi'),
      LabItem('pendesakan', 'Pendesakan Logam (Deret Volta)', 'Jenis Reaksi'),
      LabItem('logam_asam', 'Logam + Asam', 'Jenis Reaksi'),
      LabItem('pengendapan', 'Reaksi Pengendapan (AgCl, PbI₂, Cu(OH)₂)', 'Jenis Reaksi'),
      LabItem('netralisasi', 'Asam–Basa & Netralisasi', 'Jenis Reaksi'),
      LabItem('karbonat', 'Karbonat + Asam (CO₂)', 'Jenis Reaksi'),
      LabItem('katalis', 'Katalis (H₂O₂ + MnO₂)', 'Laju Reaksi'),
      LabItem('dekomposisi', 'Dekomposisi Termal (CaCO₃, NaHCO₃)', 'Laju Reaksi'),
      LabItem('elektrolisis', 'Elektrolisis Air', 'Elektrokimia'),
      LabItem('uji_makanan', 'Uji Bahan Makanan (Amilum, Benedict, Biuret)', 'Biokimia'),
      LabItem('wujud_zat', 'Perubahan Wujud & Titik Didih', 'Materi'),
      LabItem('tabel_periodik', 'Tabel Periodik & Konfigurasi Elektron', 'Struktur Atom'),
      LabItem('molekul_3d', 'Bentuk Molekul 3D', 'Struktur Atom'),
      LabItem('penyetaraan', 'Penyetaraan Persamaan Reaksi', 'Stoikiometri'),
    ],
    'bio_lab': [
      LabItem('pertumbuhan', 'Pertumbuhan Tanaman', 'Tumbuhan'),
      LabItem('fotosintesis', 'Fotosintesis (Percobaan Ingenhousz)', 'Tumbuhan'),
      LabItem('jaringan_tumbuhan', 'Jaringan & Anatomi Tumbuhan', 'Tumbuhan'),
      LabItem('struktur_sel', 'Struktur Sel', 'Sel & Molekuler'),
      LabItem('osmosis', 'Osmosis & Plasmolisis', 'Sel & Molekuler'),
      LabItem('enzim', 'Kerja Enzim Katalase', 'Sel & Molekuler'),
      LabItem('pembelahan', 'Pembelahan Sel (Mitosis & Meiosis)', 'Sel & Molekuler'),
      LabItem('sintesis_protein', 'Sintesis Protein', 'Sel & Molekuler'),
      LabItem('mendel', 'Persilangan Mendel', 'Genetika & Evolusi'),
      LabItem('seleksi_alam', 'Seleksi Alam (Ngengat Biston)', 'Genetika & Evolusi'),
      LabItem('predator_mangsa', 'Interaksi Predator–Mangsa', 'Ekologi'),
      LabItem('bakteri', 'Pertumbuhan Populasi Bakteri', 'Ekologi'),
      LabItem('jantung', 'Jantung & Peredaran Darah', 'Tubuh Manusia'),
      LabItem('pernapasan', 'Sistem Pernapasan', 'Tubuh Manusia'),
      LabItem('impuls_saraf', 'Impuls Saraf & Potensial Aksi', 'Tubuh Manusia'),
      LabItem('pencernaan', 'Sistem Pencernaan', 'Tubuh Manusia'),
      LabItem('anatomi_3d', 'Model Anatomi 3D (organ dapat diurai)', 'Model 3D'),
    ],
    'math_graph': [
      LabItem('fungsi_linear', 'Fungsi Linear & Gradien', 'Fungsi'),
      LabItem('fungsi_kuadrat', 'Fungsi Kuadrat & Parabola', 'Fungsi'),
      LabItem('trigonometri', 'Grafik Trigonometri', 'Fungsi'),
      LabItem('eksponen_log', 'Eksponen & Logaritma', 'Fungsi'),
      LabItem('turunan', 'Turunan & Garis Singgung', 'Kalkulus'),
      LabItem('integral', 'Integral & Luas Daerah', 'Kalkulus'),
      LabItem('bangun_datar', 'Bangun Datar (luas & keliling)', 'Geometri'),
      LabItem('bangun_ruang', 'Bangun Ruang 3D (volume & jaring-jaring)', 'Geometri'),
      LabItem('transformasi', 'Transformasi Geometri', 'Geometri'),
      LabItem('vektor', 'Vektor & Resultan', 'Geometri'),
      LabItem('statistik', 'Statistik & Diagram Data', 'Statistika'),
      LabItem('peluang', 'Peluang & Simulasi Acak', 'Statistika'),
    ],
    'history_globe': [
      LabItem('hadean', 'Eon Hadean — Bumi lautan magma', 'Sejarah Bumi'),
      LabItem('arkean', 'Eon Arkean — benua purba & kehidupan pertama', 'Sejarah Bumi'),
      LabItem('proterozoikum', 'Proterozoikum — oksigen & Rodinia', 'Sejarah Bumi'),
      LabItem('kriogenium', 'Kriogenium — Bumi Bola Salju', 'Sejarah Bumi'),
      LabItem('kambrium', 'Ediakara & Kambrium — ledakan kehidupan', 'Sejarah Bumi'),
      LabItem('karbon', 'Ordovisium–Karbon — kehidupan naik ke darat', 'Sejarah Bumi'),
      LabItem('pangea', 'Permian–Trias — superbenua Pangea', 'Sejarah Bumi'),
      LabItem('jura', 'Jura — Pangea mulai pecah', 'Sejarah Bumi'),
      LabItem('kapur', 'Kapur — punahnya dinosaurus', 'Sejarah Bumi'),
      LabItem('paleogen', 'Paleogen — zaman mamalia', 'Sejarah Bumi'),
      LabItem('neogen', 'Neogen — leluhur manusia', 'Sejarah Bumi'),
      LabItem('pleistosen', 'Pleistosen — zaman es & Paparan Sunda', 'Prasejarah'),
      LabItem('neolitikum', 'Neolitikum & penyebaran Austronesia', 'Prasejarah'),
      LabItem('perunggu', 'Zaman Perunggu — peradaban awal', 'Dunia Kuno'),
      LabItem('besi', 'Zaman Besi', 'Dunia Kuno'),
      LabItem('klasik', 'Kekaisaran Klasik', 'Dunia Kuno'),
      LabItem('jalur_sutra', 'Romawi, Han & Jalur Sutra', 'Dunia Kuno'),
      LabItem('hindu_buddha', 'Kerajaan Hindu-Buddha awal Nusantara', 'Nusantara'),
      LabItem('sriwijaya', 'Sriwijaya & Mataram Kuno', 'Nusantara'),
      LabItem('singhasari', 'Kahuripan, Kediri & Singhasari', 'Nusantara'),
      LabItem('majapahit', 'Kemaharajaan Majapahit', 'Nusantara'),
      LabItem('kesultanan', 'Kesultanan Islam & datangnya Eropa', 'Nusantara'),
      LabItem('voc', 'VOC & kerajaan-kerajaan Nusantara', 'Kolonial'),
      LabItem('hindia_belanda', 'Hindia Belanda & perlawanan rakyat', 'Kolonial'),
      LabItem('kebangkitan', 'Kebangkitan Nasional', 'Indonesia Modern'),
      LabItem('jepang', 'Pendudukan Jepang & Proklamasi', 'Indonesia Modern'),
      LabItem('orde_lama', 'Revolusi & Orde Lama', 'Indonesia Modern'),
      LabItem('orde_baru', 'Orde Baru', 'Indonesia Modern'),
      LabItem('reformasi', 'Reformasi & dunia modern', 'Indonesia Modern'),
      LabItem('wilayah', 'Peta Wilayah ±45 Kerajaan & Kekaisaran', 'Peta'),
    ],
    'english_grammar': [
      LabItem('tense_simulator', 'Simulator Tenses (adegan beranimasi)', 'Tenses'),
      LabItem('tense_timeline', '16 Tenses (garis waktu & rumus)', 'Tenses'),
      LabItem('sentence_builder', 'Susun Kalimat (drag & drop)', 'Grammar'),
      LabItem('passive', 'Kalimat Aktif → Pasif', 'Grammar'),
      LabItem('plural', 'Singular & Plural (kata apa saja)', 'Grammar'),
      LabItem('verb_forms', 'Pengubah Kata: V1–V2–V3 (±205 irregular)', 'Grammar'),
      LabItem('preposition', 'Preposisi lengkap (tempat, waktu, arah)', 'Grammar'),
      LabItem('comparison', 'Perbandingan (-er/-est, more/most)', 'Grammar'),
      LabItem('vocab', 'Kosakata bergambar (21 tema)', 'Kosakata'),
      LabItem('games', 'Permainan: Hujan Gambar, Tebak Gambar, Pasangkan', 'Kosakata'),
      LabItem('reading', 'Reading & Listening (7 jenis teks)', 'Skills'),
      LabItem('speaking', 'Speaking & Dialog (penilaian ucapan)', 'Skills'),
    ],
  };

  static List<LabItem> of(String? engine) => byEngine[engine] ?? const <LabItem>[];

  /// Inti lab yang SELALU tampil — tidak ikut daftar isi addon (contentIds)
  /// yang diatur superadmin. Dipakai untuk fitur bawaan gratis.
  static const Map<String, Set<String>> core = {
    'english_grammar': {'vocab', 'games'},
  };

  static Set<String> coreOf(String? engine) => core[engine] ?? const <String>{};
}
