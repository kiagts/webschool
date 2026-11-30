// ============================================================================
// KONTEN LAB SEJARAH per materi: ringkasan, mengapa penting, linimasa
// peristiwa kunci (dengan lokasi untuk globe), tokoh/temuan, dan kuis.
// Tahun: negatif = sebelum Masehi / tahun lalu. Lokasi opsional (lat, lon).
// ============================================================================

class HEv {
  final double year;
  final String when, title, desc;
  final double? lat, lon;
  const HEv(this.year, this.when, this.title, this.desc, [this.lat, this.lon]);
  bool get hasPlace => lat != null && lon != null;
}

class HQ {
  final String q;
  final List<String> options;
  final int answer;
  final String explanation;
  const HQ(this.q, this.options, this.answer, [this.explanation = '']);
  Map<String, dynamic> toJson() => {'q': q, 'options': options, 'answer': answer, 'explanation': explanation};
}

class HTopic {
  final String summary, why;
  final List<HEv> events;
  final List<String> figures; // "Nama — peran"
  final List<HQ> quiz;
  const HTopic({required this.summary, this.why = '', this.events = const [], this.figures = const [], this.quiz = const []});
}

class HistoryTopics {
  static HTopic? of(String id) => all[id];

  static const Map<String, HTopic> all = {
    // ------------------------------------------------------------ SEJARAH BUMI
    'hadean': HTopic(
      summary: 'Bumi terbentuk sekitar 4,54 miliar tahun lalu dari gumpalan debu dan batuan di sekitar Matahari muda. Permukaannya berupa lautan magma panas, dan Bulan diperkirakan terbentuk dari tabrakan raksasa.',
      why: 'Masa awal ini menentukan susunan Bumi: inti besi, mantel, kerak, dan Bulan yang menstabilkan kemiringan sumbu Bumi.',
      events: [
        HEv(-4.54e9, '±4,54 miliar th lalu', 'Bumi terbentuk', 'Debu dan planetesimal saling menempel (akresi) membentuk Bumi.'),
        HEv(-4.5e9, '±4,5 miliar th lalu', 'Tabrakan dengan Theia', 'Hipotesis tabrakan raksasa: pecahan tabrakan berkumpul menjadi Bulan.'),
        HEv(-4.4e9, '±4,4 miliar th lalu', 'Zirkon Jack Hills', 'Kristal zirkon tertua menunjukkan sudah ada kerak dan air.', -26.1, 117.0),
      ],
      figures: ['Zirkon Jack Hills — mineral tertua di Bumi (Australia Barat)', 'Hipotesis tabrakan raksasa — penjelasan asal Bulan'],
      quiz: [
        HQ('Bulan diperkirakan terbentuk dari …', ['tabrakan Bumi dengan Theia', 'pecahan Matahari', 'asteroid yang tertangkap', 'letusan gunung api'], 0),
        HQ('Umur Bumi diperkirakan sekitar …', ['4,54 miliar tahun', '450 juta tahun', '10.000 tahun', '13,8 miliar tahun'], 0, '13,8 miliar tahun adalah umur alam semesta.'),
        HQ('Permukaan Bumi pada Eon Hadean berupa …', ['lautan magma', 'lapisan es', 'hutan pakis', 'gurun pasir'], 0),
      ],
    ),
    'arkean': HTopic(
      summary: 'Kerak Bumi mendingin, lautan terbentuk, dan muncul inti-inti benua kecil (kraton). Kehidupan pertama berupa mikroba; cianobakteri membentuk stromatolit di laut dangkal.',
      why: 'Di sinilah kehidupan bermula — dan cianobakteri kelak mengubah atmosfer Bumi dengan oksigen.',
      events: [
        HEv(-4.0e9, '±4,0 miliar th lalu', 'Batuan tertua', 'Gneis Acasta di Kanada termasuk batuan tertua yang diketahui.', 65.2, -115.5),
        HEv(-3.5e9, '±3,5 miliar th lalu', 'Stromatolit Pilbara', 'Jejak koloni mikroba tertua yang meyakinkan.', -21.0, 119.5),
        HEv(-3.0e9, '±3 miliar th lalu', 'Fotosintesis berkembang', 'Cianobakteri mulai melepaskan oksigen ke laut.'),
      ],
      figures: ['Cianobakteri — mikroba berfotosintesis', 'Stromatolit — lapisan batu buatan koloni mikroba'],
      quiz: [
        HQ('Stromatolit dibentuk oleh …', ['koloni mikroba (cianobakteri)', 'dinosaurus', 'tumbuhan berbunga', 'ikan purba'], 0),
        HQ('Atmosfer pada Eon Arkean …', ['hampir tanpa oksigen bebas', 'kaya oksigen seperti sekarang', 'berupa es padat', 'tidak ada sama sekali'], 0),
        HQ('Kraton adalah …', ['inti benua tertua yang stabil', 'jenis hewan purba', 'gunung api bawah laut', 'nama samudra purba'], 0),
      ],
    ),
    'proterozoikum': HTopic(
      summary: 'Oksigen dari cianobakteri menumpuk di atmosfer (Peristiwa Oksidasi Besar). Muncul sel eukariot yang memiliki inti sel, dan benua-benua bergabung menjadi superbenua Rodinia.',
      why: 'Oksigen memungkinkan kehidupan yang lebih kompleks dan membentuk lapisan ozon pelindung.',
      events: [
        HEv(-2.4e9, '±2,4 miliar th lalu', 'Peristiwa Oksidasi Besar', 'Oksigen mulai menumpuk di atmosfer; besi di laut mengendap menjadi batuan berpita.'),
        HEv(-1.8e9, '±2–1,8 miliar th lalu', 'Sel eukariot pertama', 'Sel dengan inti dan organel — leluhur hewan, tumbuhan, dan jamur.'),
        HEv(-1.1e9, '±1,1 miliar th lalu', 'Superbenua Rodinia', 'Hampir semua benua bergabung menjadi satu.'),
        HEv(-7.5e8, '±750 juta th lalu', 'Rodinia pecah', 'Pecahnya Rodinia mengubah iklim dunia.'),
      ],
      figures: ['Formasi besi berpita — bukti naiknya oksigen', 'Rodinia — superbenua sebelum Pangea'],
      quiz: [
        HQ('Peristiwa Oksidasi Besar disebabkan oleh …', ['fotosintesis cianobakteri', 'letusan gunung api', 'tabrakan asteroid', 'aktivitas manusia'], 0),
        HQ('Rodinia adalah …', ['superbenua', 'samudra purba', 'pegunungan', 'hewan purba'], 0),
        HQ('Ciri sel eukariot adalah …', ['memiliki inti sel', 'tidak bermembran', 'selalu bersel satu', 'tidak berDNA'], 0),
      ],
    ),
    'kriogenium': HTopic(
      summary: 'Bumi mengalami glasiasi ekstrem: es menutupi daratan dan lautan hingga dekat khatulistiwa — dikenal sebagai hipotesis "Bumi Bola Salju".',
      why: 'Setelah es mencair, kehidupan multisel berkembang pesat — mungkin dipicu perubahan besar ini.',
      events: [
        HEv(-7.17e8, '±717 juta th lalu', 'Glasiasi Sturtian', 'Es meluas ke seluruh dunia selama puluhan juta tahun.'),
        HEv(-6.5e8, '±650 juta th lalu', 'Glasiasi Marinoan', 'Gelombang zaman es global kedua.'),
        HEv(-6.35e8, '±635 juta th lalu', 'Es mencair', 'CO₂ dari gunung api menumpuk dan memanaskan Bumi kembali.'),
      ],
      figures: ['Endapan glasial di daerah tropis purba — bukti utama', 'Batuan karbonat penutup — tanda pemanasan cepat'],
      quiz: [
        HQ('"Bumi Bola Salju" berarti …', ['es menutupi hampir seluruh Bumi', 'Bumi berbentuk bola sempurna', 'hujan salju di gurun', 'kutub tanpa es'], 0),
        HQ('Apa yang mengakhiri Bumi Bola Salju?', ['penumpukan CO₂ dari gunung api', 'Matahari padam', 'tabrakan Bulan', 'hutan terbakar'], 0),
        HQ('Kriogenium terjadi sekitar …', ['720–635 juta tahun lalu', '66 juta tahun lalu', '10.000 tahun lalu', '4,5 miliar tahun lalu'], 0),
      ],
    ),
    'kambrium': HTopic(
      summary: 'Hewan bertubuh lunak (biota Ediakara) muncul, lalu pada Ledakan Kambrium hampir semua kelompok besar hewan muncul di laut dalam waktu relatif singkat — termasuk trilobit.',
      why: 'Rencana tubuh hewan modern (mata, kaki, cangkang) bermula di sini.',
      events: [
        HEv(-5.75e8, '±575 juta th lalu', 'Biota Ediakara', 'Hewan multisel bertubuh lunak berbentuk daun dan cakram.'),
        HEv(-5.39e8, '±539 juta th lalu', 'Ledakan Kambrium', 'Hewan bercangkang dan bermata bermunculan di laut.'),
        HEv(-5.18e8, '±518 juta th lalu', 'Fosil Chengjiang', 'Fosil hewan Kambrium yang sangat terawetkan di Tiongkok.', 24.7, 102.9),
        HEv(-5.08e8, '±508 juta th lalu', 'Burgess Shale', 'Situs fosil terkenal di Pegunungan Rocky, Kanada.', 51.4, -116.5),
      ],
      figures: ['Trilobit — artropoda laut khas Kambrium', 'Anomalocaris — predator puncak Kambrium'],
      quiz: [
        HQ('Ledakan Kambrium adalah …', ['munculnya banyak kelompok hewan secara cepat', 'letusan gunung terbesar', 'tabrakan asteroid', 'zaman es global'], 0),
        HQ('Hewan khas Kambrium adalah …', ['trilobit', 'dinosaurus', 'mamut', 'harimau'], 0),
        HQ('Di mana hewan Kambrium hidup?', ['di laut', 'di gurun', 'di hutan pakis', 'di udara'], 0),
      ],
    ),
    'karbon': HTopic(
      summary: 'Tumbuhan, lalu hewan, berpindah ke darat. Ikan berkembang pesat (Devon), sebagian ikan bersirip lobus menjadi amfibi. Pada Zaman Karbon, hutan pakis raksasa terkubur menjadi batu bara.',
      why: 'Sebagian besar batu bara yang dipakai manusia berasal dari hutan Zaman Karbon.',
      events: [
        HEv(-4.7e8, '±470 juta th lalu', 'Tumbuhan darat pertama', 'Tumbuhan mirip lumut mulai menutupi daratan.'),
        HEv(-3.75e8, '±375 juta th lalu', 'Tiktaalik', 'Ikan bersirip mirip kaki — peralihan dari air ke darat.', 77.5, -88.0),
        HEv(-3.12e8, '±312 juta th lalu', 'Reptil pertama', 'Hylonomus bertelur bercangkang di darat.', 45.5, -64.4),
        HEv(-3.0e8, '±300 juta th lalu', 'Hutan batu bara', 'Rawa pakis raksasa; serangga raksasa seperti Meganeura.'),
      ],
      figures: ['Tiktaalik — "fishapod" peralihan', 'Meganeura — capung raksasa bersayap ±70 cm'],
      quiz: [
        HQ('Batu bara banyak terbentuk pada zaman …', ['Karbon', 'Kambrium', 'Jura', 'Pleistosen'], 0),
        HQ('Tiktaalik penting karena …', ['peralihan ikan ke hewan darat', 'dinosaurus terbesar', 'burung pertama', 'mamalia pertama'], 0),
        HQ('Telur bercangkang memungkinkan reptil …', ['bertelur di darat', 'bernapas di air', 'terbang', 'berfotosintesis'], 0),
      ],
    ),
    'pangea': HTopic(
      summary: 'Semua benua menyatu menjadi superbenua Pangea, dikelilingi samudra Panthalassa. Akhir Permian ditandai kepunahan massal terbesar; pada Trias muncul dinosaurus dan mamalia pertama.',
      why: 'Kepunahan Permian menghapus ±90% spesies laut — kehidupan lalu "dimulai ulang".',
      events: [
        HEv(-3.35e8, '±335 juta th lalu', 'Pangea terbentuk', 'Benua-benua bertabrakan menjadi satu daratan raksasa.'),
        HEv(-2.52e8, '±252 juta th lalu', 'Kepunahan Permian', 'Letusan Perangkap Siberia memicu pemanasan dan laut miskin oksigen.', 65.0, 100.0),
        HEv(-2.33e8, '±233 juta th lalu', 'Dinosaurus pertama', 'Fosil dinosaurus awal ditemukan di Ischigualasto, Argentina.', -30.0, -68.0),
      ],
      figures: ['Alfred Wegener — pencetus teori pergeseran benua (1912)', 'Perangkap Siberia — letusan lava raksasa'],
      quiz: [
        HQ('Pangea adalah …', ['superbenua gabungan semua benua', 'samudra purba', 'nama dinosaurus', 'zaman es'], 0),
        HQ('Kepunahan massal terbesar terjadi di akhir zaman …', ['Permian', 'Kapur', 'Pleistosen', 'Kambrium'], 0),
        HQ('Pencetus teori pergeseran benua adalah …', ['Alfred Wegener', 'Charles Darwin', 'Isaac Newton', 'Galileo'], 0),
      ],
    ),
    'jura': HTopic(
      summary: 'Pangea terbelah menjadi Laurasia di utara dan Gondwana di selatan; Samudra Atlantik mulai terbuka. Dinosaurus raksasa seperti sauropoda berjaya, dan muncul burung awal.',
      why: 'Posisi benua mulai mengarah ke peta yang kita kenal sekarang.',
      events: [
        HEv(-2.0e8, '±200 juta th lalu', 'Pangea mulai pecah', 'Retakan membentuk cikal bakal Samudra Atlantik.'),
        HEv(-1.55e8, '±155 juta th lalu', 'Sauropoda raksasa', 'Brachiosaurus dan Diplodocus menjelajah daratan.'),
        HEv(-1.5e8, '±150 juta th lalu', 'Archaeopteryx', 'Hewan bersayap dan berbulu — peralihan dinosaurus ke burung.', 48.9, 11.0),
      ],
      figures: ['Archaeopteryx — "burung purba" dari Solnhofen, Jerman', 'Laurasia & Gondwana — dua benua hasil pecahan Pangea'],
      quiz: [
        HQ('Pangea terpecah menjadi …', ['Laurasia dan Gondwana', 'Asia dan Afrika', 'Rodinia dan Pangea', 'Sunda dan Sahul'], 0),
        HQ('Archaeopteryx menunjukkan hubungan dinosaurus dengan …', ['burung', 'ikan', 'mamalia', 'serangga'], 0),
        HQ('Samudra yang mulai terbuka pada Zaman Jura adalah …', ['Atlantik', 'Pasifik', 'Hindia', 'Arktik'], 0),
      ],
    ),
    'kapur': HTopic(
      summary: 'Tumbuhan berbunga muncul dan India bergerak cepat ke utara. Zaman ini berakhir 66 juta tahun lalu ketika asteroid menghantam Chicxulub (Meksiko) dan dinosaurus non-burung punah.',
      why: 'Punahnya dinosaurus membuka jalan bagi mamalia — termasuk leluhur manusia.',
      events: [
        HEv(-1.3e8, '±130 juta th lalu', 'Tumbuhan berbunga', 'Bunga dan buah muncul, serangga penyerbuk berkembang.'),
        HEv(-6.8e7, '±68 juta th lalu', 'Tyrannosaurus rex', 'Predator besar di Amerika Utara.'),
        HEv(-6.6e7, '66 juta th lalu', 'Asteroid Chicxulub', 'Tumbukan memicu kepunahan massal; ±75% spesies punah.', 21.3, -89.5),
      ],
      figures: ['Kawah Chicxulub — bukti tumbukan asteroid', 'Lapisan iridium K–Pg — jejak debu asteroid di seluruh dunia'],
      quiz: [
        HQ('Dinosaurus non-burung punah sekitar …', ['66 juta tahun lalu', '6.600 tahun lalu', '252 juta tahun lalu', '1 juta tahun lalu'], 0),
        HQ('Kawah tumbukan asteroid itu ada di …', ['Meksiko', 'Indonesia', 'Mesir', 'Rusia'], 0),
        HQ('Tumbuhan yang muncul pada Zaman Kapur adalah …', ['tumbuhan berbunga', 'lumut pertama', 'pakis pertama', 'ganggang'], 0),
      ],
    ),
    'paleogen': HTopic(
      summary: 'Setelah dinosaurus punah, mamalia berkembang ke berbagai bentuk: kuda awal, paus, primata. India menabrak Asia dan mulai mengangkat Pegunungan Himalaya.',
      why: 'Himalaya terbentuk dan masih terus naik hingga kini.',
      events: [
        HEv(-5.6e7, '±56 juta th lalu', 'Pemanasan PETM', 'Pemanasan global cepat; hutan tropis meluas hingga kutub.'),
        HEv(-5.0e7, '±50 juta th lalu', 'India menabrak Asia', 'Awal terbentuknya Himalaya dan Dataran Tinggi Tibet.', 28.0, 84.0),
        HEv(-4.9e7, '±49 juta th lalu', 'Paus berkaki', 'Pakicetus — leluhur paus yang masih hidup di darat.', 33.0, 72.0),
        HEv(-3.4e7, '±34 juta th lalu', 'Antartika membeku', 'Lapisan es Antartika mulai terbentuk.'),
      ],
      figures: ['Pakicetus — leluhur paus dari Pakistan', 'Himalaya — hasil tabrakan lempeng India–Eurasia'],
      quiz: [
        HQ('Himalaya terbentuk karena …', ['tabrakan India dengan Asia', 'letusan gunung api', 'erosi sungai', 'tumbukan asteroid'], 0),
        HQ('Paleogen sering disebut zaman …', ['mamalia', 'dinosaurus', 'trilobit', 'manusia modern'], 0),
        HQ('Leluhur paus semula hidup di …', ['darat', 'gurun es', 'udara', 'gua'], 0),
      ],
    ),
    'neogen': HTopic(
      summary: 'Benua hampir di posisi sekarang dan iklim mendingin. Di Afrika, garis keturunan manusia (hominin) berpisah dari kera besar dan mulai berjalan tegak.',
      why: 'Berjalan dengan dua kaki adalah langkah awal evolusi manusia.',
      events: [
        HEv(-7.0e6, '±7 juta th lalu', 'Sahelanthropus', 'Salah satu hominin tertua, ditemukan di Chad.', 16.0, 18.0),
        HEv(-3.66e6, '±3,66 juta th lalu', 'Jejak kaki Laetoli', 'Jejak hominin berjalan tegak di abu vulkanik, Tanzania.', -3.2, 35.2),
        HEv(-3.2e6, '±3,2 juta th lalu', '"Lucy"', 'Fosil Australopithecus afarensis di Ethiopia.', 11.1, 40.6),
        HEv(-3.0e6, '±3 juta th lalu', 'Tanah Genting Panama', 'Amerika Utara dan Selatan tersambung.', 9.0, -79.5),
      ],
      figures: ['"Lucy" — Australopithecus afarensis', 'Jejak Laetoli — bukti berjalan tegak'],
      quiz: [
        HQ('Leluhur manusia awal banyak ditemukan di benua …', ['Afrika', 'Eropa', 'Australia', 'Antartika'], 0),
        HQ('"Lucy" adalah fosil …', ['Australopithecus', 'dinosaurus', 'mamut', 'Homo sapiens'], 0),
        HQ('Jejak kaki Laetoli membuktikan hominin …', ['berjalan tegak', 'bisa terbang', 'hidup di laut', 'membuat api'], 0),
      ],
    ),
    // ------------------------------------------------------------ PRASEJARAH
    'pleistosen': HTopic(
      summary: 'Zaman es datang silih berganti. Muka laut turun ±120 m sehingga Sumatra, Jawa, dan Kalimantan menyatu dengan Asia (Paparan Sunda), sedangkan Papua menyatu dengan Australia (Paparan Sahul). Homo erectus hidup di Jawa.',
      why: 'Daratan Sunda menjadi jembatan bagi manusia purba dan hewan Asia masuk ke Nusantara.',
      events: [
        HEv(-1.5e6, '±1,5–1 juta th lalu', 'Homo erectus di Sangiran', 'Sangiran (Sragen) menyimpan ±50% fosil Homo erectus dunia.', -7.45, 110.83),
        HEv(-1.0e6, '±1 juta th lalu', 'Pithecanthropus di Trinil', 'Ditemukan Eugène Dubois pada 1891 di tepi Bengawan Solo.', -7.37, 111.35),
        HEv(-6.0e4, '±100–50 ribu th lalu', 'Homo floresiensis', '"Manusia hobbit" di Liang Bua, Flores.', -8.53, 120.44),
        HEv(-6.5e4, '±65–50 ribu th lalu', 'Manusia modern ke Sahul', 'Homo sapiens menyeberang laut menuju Papua–Australia.', -6.0, 141.0),
      ],
      figures: ['Eugène Dubois — penemu Pithecanthropus erectus (1891)', 'G.H.R. von Koenigswald — peneliti fosil Sangiran (1930-an)'],
      quiz: [
        HQ('Paparan Sunda menghubungkan Sumatra, Jawa, dan Kalimantan dengan …', ['Asia daratan', 'Australia', 'Papua', 'Filipina'], 0),
        HQ('Situs Sangiran terkenal dengan fosil …', ['Homo erectus', 'dinosaurus', 'trilobit', 'mamut'], 0),
        HQ('Penemu Pithecanthropus erectus di Trinil adalah …', ['Eugène Dubois', 'Alfred Wegener', 'Raffles', 'Darwin'], 0),
      ],
    ),
    'neolitikum': HTopic(
      summary: 'Manusia mulai bercocok tanam dan beternak (Revolusi Neolitik). Penutur Austronesia dari Taiwan berlayar ke selatan dan menyebar ke Nusantara membawa padi, gerabah, dan kapak persegi.',
      why: 'Sebagian besar bahasa daerah di Indonesia termasuk rumpun Austronesia.',
      events: [
        HEv(-10000, '±10.000 SM', 'Revolusi pertanian', 'Pertanian awal di Bulan Sabit Subur (Timur Tengah).', 33.0, 44.0),
        HEv(-3000, '±3000 SM', 'Austronesia dari Taiwan', 'Penutur Austronesia mulai berlayar ke selatan.', 23.7, 121.0),
        HEv(-2000, '±2000 SM', 'Tiba di Nusantara', 'Desa-desa bercocok tanam, gerabah, rumah panggung.', -2.0, 118.0),
        HEv(-1500, '±1500–500 SM', 'Tradisi megalitik', 'Menhir, dolmen, dan punden berundak untuk pemujaan leluhur.', -7.15, 107.5),
      ],
      figures: ['Penutur Austronesia — pelaut ulung dengan perahu bercadik', 'Kapak persegi & kapak lonjong — alat batu Neolitik'],
      quiz: [
        HQ('Ciri utama Zaman Neolitikum adalah …', ['bercocok tanam & menetap', 'berburu saja', 'membuat besi', 'menulis prasasti'], 0),
        HQ('Penutur Austronesia diperkirakan berasal dari …', ['Taiwan', 'Mesir', 'Eropa', 'Amerika'], 0),
        HQ('Menhir termasuk peninggalan tradisi …', ['megalitik', 'kolonial', 'Islam', 'modern'], 0),
      ],
    ),
    // ------------------------------------------------------------ DUNIA KUNO
    'perunggu': HTopic(
      summary: 'Manusia mencampur tembaga dan timah menjadi perunggu. Lahir peradaban sungai pertama: Sumeria (Mesopotamia), Mesir Kuno (Nil), Lembah Indus, dan Tiongkok (Huang He), lengkap dengan tulisan, kota, dan hukum.',
      why: 'Tulisan pertama menandai berakhirnya prasejarah dan dimulainya sejarah.',
      events: [
        HEv(-3200, '±3200 SM', 'Tulisan paku', 'Bangsa Sumeria menulis di lempeng tanah liat di Uruk.', 31.3, 45.6),
        HEv(-2560, '±2560 SM', 'Piramida Agung Giza', 'Dibangun untuk Firaun Khufu.', 29.98, 31.13),
        HEv(-2500, '±2500 SM', 'Mohenjo-daro', 'Kota terencana dengan saluran air di Lembah Indus.', 27.3, 68.1),
        HEv(-1754, '±1754 SM', 'Hukum Hammurabi', 'Kitab hukum tertulis dari Babilonia.', 32.5, 44.4),
      ],
      figures: ['Hammurabi — raja Babilonia, pembuat kitab hukum', 'Khufu — firaun pembangun Piramida Agung'],
      quiz: [
        HQ('Perunggu adalah campuran …', ['tembaga dan timah', 'besi dan karbon', 'emas dan perak', 'batu dan tanah liat'], 0),
        HQ('Tulisan paku berasal dari bangsa …', ['Sumeria', 'Romawi', 'Maya', 'Viking'], 0),
        HQ('Peradaban Mesir Kuno tumbuh di tepi Sungai …', ['Nil', 'Indus', 'Gangga', 'Mekong'], 0),
      ],
    ),
    'besi': HTopic(
      summary: 'Setelah runtuhnya banyak kerajaan Zaman Perunggu, besi menjadi logam utama untuk alat dan senjata. Bangsa Fenisia menyebarkan alfabet; di Asia Tenggara berkembang kebudayaan Dong Son yang nekara perunggunya sampai ke Nusantara.',
      why: 'Alfabet Fenisia adalah leluhur huruf Latin yang kita pakai sekarang.',
      events: [
        HEv(-1177, '±1177 SM', 'Keruntuhan Zaman Perunggu', 'Banyak kerajaan di Mediterania timur runtuh.'),
        HEv(-1050, '±1050 SM', 'Alfabet Fenisia', 'Huruf sederhana yang mudah dipelajari, dari Byblos.', 34.1, 35.6),
        HEv(-500, '±500 SM', 'Kebudayaan Dong Son', 'Nekara dan moko perunggu menyebar ke Nusantara (masa perundagian).', 19.9, 105.8),
      ],
      figures: ['Bangsa Fenisia — pedagang laut pembawa alfabet', 'Nekara perunggu — genderang upacara, banyak ditemukan di Nusantara'],
      quiz: [
        HQ('Alfabet modern berakar dari tulisan bangsa …', ['Fenisia', 'Sumeria', 'Tiongkok', 'Inka'], 0),
        HQ('Nekara perunggu di Nusantara dipengaruhi kebudayaan …', ['Dong Son', 'Romawi', 'Maya', 'Viking'], 0),
        HQ('Masa logam di Indonesia disebut juga masa …', ['perundagian', 'kolonial', 'reformasi', 'paleolitikum'], 0),
      ],
    ),
    'klasik': HTopic(
      summary: 'Kekaisaran besar bermunculan: Persia Akhemeniyah, Yunani klasik dengan demokrasi Athena, kerajaan Alexander Agung, Maurya di India, dan Qin yang menyatukan Tiongkok.',
      why: 'Gagasan tentang demokrasi, filsafat, dan negara terpusat lahir pada masa ini.',
      events: [
        HEv(-550, '550 SM', 'Persia Akhemeniyah', 'Koresh Agung mendirikan kekaisaran terbesar saat itu.', 29.9, 52.9),
        HEv(-508, '±508 SM', 'Demokrasi Athena', 'Warga laki-laki Athena ikut memutuskan urusan kota.', 37.97, 23.72),
        HEv(-330, '336–323 SM', 'Alexander Agung', 'Menaklukkan wilayah dari Yunani hingga India.', 31.2, 29.9),
        HEv(-221, '221 SM', 'Qin menyatukan Tiongkok', 'Qin Shi Huang menyeragamkan tulisan, ukuran, dan mata uang.', 34.3, 108.7),
      ],
      figures: ['Koresh Agung — pendiri Persia', 'Ashoka — raja Maurya penyebar Buddha', 'Qin Shi Huang — kaisar pertama Tiongkok'],
      quiz: [
        HQ('Demokrasi awal berkembang di kota …', ['Athena', 'Roma', 'Babilonia', 'Kairo'], 0),
        HQ('Kaisar pertama yang menyatukan Tiongkok adalah …', ['Qin Shi Huang', 'Kubilai Khan', 'Ashoka', 'Alexander'], 0),
        HQ('Raja Maurya yang menyebarkan agama Buddha adalah …', ['Ashoka', 'Koresh', 'Hammurabi', 'Augustus'], 0),
      ],
    ),
    'jalur_sutra': HTopic(
      summary: 'Kekaisaran Romawi di barat dan Dinasti Han di timur terhubung lewat Jalur Sutra darat dan jalur laut. Rempah, sutra, dan gagasan berpindah antarbenua — Nusantara ikut dalam jalur perdagangan laut.',
      why: 'Perdagangan menjadi jalan masuknya agama dan budaya India ke Nusantara.',
      events: [
        HEv(-130, '±130 SM', 'Zhang Qian membuka jalur barat', 'Utusan Han menjelajah Asia Tengah — awal Jalur Sutra.', 34.3, 108.9),
        HEv(-27, '27 SM', 'Kekaisaran Romawi', 'Augustus menjadi kaisar pertama Romawi.', 41.9, 12.5),
        HEv(100, '±abad 1–2 M', 'Jalur rempah laut', 'Kapal dagang menghubungkan India, Nusantara, dan Tiongkok.', -2.0, 107.0),
        HEv(476, '476 M', 'Romawi Barat runtuh', 'Akhir Kekaisaran Romawi Barat.', 45.4, 12.3),
      ],
      figures: ['Zhang Qian — penjelajah Dinasti Han', 'Augustus — kaisar pertama Romawi'],
      quiz: [
        HQ('Jalur Sutra menghubungkan …', ['Tiongkok dengan Eropa/Timur Tengah', 'Amerika dengan Afrika', 'Australia dengan Asia', 'Kutub utara dan selatan'], 0),
        HQ('Kaisar pertama Romawi adalah …', ['Augustus', 'Julius Caesar', 'Nero', 'Konstantinus'], 0),
        HQ('Nusantara ikut dalam perdagangan dunia lewat …', ['jalur laut (rempah)', 'jalur kereta', 'jalur udara', 'tidak ikut'], 0),
      ],
    ),
    // ------------------------------------------------------------ NUSANTARA
    'hindu_buddha': HTopic(
      summary: 'Pengaruh Hindu-Buddha masuk lewat perdagangan. Kerajaan tertua yang tercatat adalah Kutai di Kalimantan Timur, disusul Tarumanagara di Jawa Barat dan Kalingga di Jawa Tengah.',
      why: 'Masuknya tulisan (aksara Pallawa) menandai awal masa sejarah di Indonesia.',
      events: [
        HEv(400, '±abad 4–5 M', 'Kutai (Mulawarman)', 'Tujuh prasasti Yupa beraksara Pallawa di Muara Kaman.', -0.2, 116.7),
        HEv(450, '±abad 5 M', 'Tarumanagara (Purnawarman)', 'Prasasti Ciaruteun dengan telapak kaki raja.', -6.53, 106.69),
        HEv(650, '±abad 7 M', 'Kalingga (Ratu Shima)', 'Terkenal dengan hukum yang tegas dan adil.', -6.6, 110.7),
      ],
      figures: ['Mulawarman — raja Kutai', 'Purnawarman — raja Tarumanagara', 'Ratu Shima — penguasa Kalingga'],
      quiz: [
        HQ('Kerajaan Hindu tertua di Indonesia adalah …', ['Kutai', 'Majapahit', 'Sriwijaya', 'Demak'], 0),
        HQ('Prasasti peninggalan Kutai disebut …', ['Yupa', 'Kedukan Bukit', 'Ciaruteun', 'Negarakertagama'], 0),
        HQ('Aksara yang dipakai pada prasasti awal adalah …', ['Pallawa', 'Latin', 'Arab', 'Kawi modern'], 0),
      ],
    ),
    'sriwijaya': HTopic(
      summary: 'Sriwijaya menjadi kerajaan maritim Buddha yang menguasai Selat Malaka. Di Jawa Tengah, Mataram Kuno (wangsa Syailendra dan Sanjaya) membangun Borobudur dan Prambanan.',
      why: 'Sriwijaya menjadi pusat belajar agama Buddha; Borobudur kini Warisan Dunia UNESCO.',
      events: [
        HEv(671, '671 M', 'I-Tsing di Sriwijaya', 'Biksu Tiongkok belajar bahasa Sanskerta di Sriwijaya.', -2.99, 104.76),
        HEv(682, '682 M', 'Prasasti Kedukan Bukit', 'Perjalanan suci Dapunta Hyang Sri Jayanasa.', -2.99, 104.76),
        HEv(825, '±800–825 M', 'Candi Borobudur', 'Dibangun wangsa Syailendra; candi Buddha terbesar di dunia.', -7.6079, 110.2038),
        HEv(856, '856 M', 'Candi Prambanan', 'Kompleks candi Hindu Siwa, diresmikan masa Rakai Pikatan.', -7.752, 110.491),
      ],
      figures: ['Dapunta Hyang Sri Jayanasa — pendiri Sriwijaya', 'Samaratungga — raja Syailendra, Borobudur', 'Rakai Pikatan — raja Mataram, Prambanan'],
      quiz: [
        HQ('Sriwijaya terkenal sebagai kerajaan …', ['maritim', 'agraris pedalaman', 'kolonial', 'Islam pertama'], 0),
        HQ('Candi Borobudur bercorak agama …', ['Buddha', 'Hindu', 'Islam', 'Kristen'], 0),
        HQ('Pusat Kerajaan Sriwijaya diperkirakan di sekitar …', ['Palembang', 'Surabaya', 'Makassar', 'Banjarmasin'], 0),
      ],
    ),
    'singhasari': HTopic(
      summary: 'Airlangga memerintah Kahuripan lalu membagi kerajaannya menjadi Janggala dan Kediri. Kediri terkenal dengan sastra (Jayabaya). Ken Arok mendirikan Singhasari, yang mencapai puncak pada masa Kertanegara.',
      why: 'Cita-cita Kertanegara mempersatukan Nusantara diteruskan oleh Majapahit.',
      events: [
        HEv(1019, '1019 M', 'Airlangga naik takhta', 'Membangun kembali kerajaan setelah pralaya.', -7.6, 112.6),
        HEv(1045, '±1045 M', 'Janggala & Kediri', 'Kerajaan dibagi untuk dua putra Airlangga.', -7.82, 112.01),
        HEv(1157, '1157 M', 'Kakawin Bharatayuddha', 'Ditulis Mpu Sedah & Mpu Panuluh masa Jayabaya.', -7.82, 112.01),
        HEv(1275, '1275 M', 'Ekspedisi Pamalayu', 'Kertanegara mengirim pasukan ke Sumatra.', -7.9, 112.65),
      ],
      figures: ['Airlangga — raja Kahuripan', 'Ken Arok — pendiri Singhasari (1222)', 'Kertanegara — raja terbesar Singhasari'],
      quiz: [
        HQ('Pendiri Kerajaan Singhasari adalah …', ['Ken Arok', 'Hayam Wuruk', 'Airlangga', 'Raden Patah'], 0),
        HQ('Ekspedisi Pamalayu dikirim oleh raja …', ['Kertanegara', 'Jayabaya', 'Mulawarman', 'Purnawarman'], 0),
        HQ('Airlangga membagi kerajaannya menjadi …', ['Janggala dan Kediri', 'Sunda dan Galuh', 'Demak dan Pajang', 'Pasai dan Aceh'], 0),
      ],
    ),
    'majapahit': HTopic(
      summary: 'Didirikan Raden Wijaya (1293) di Trowulan, Majapahit mencapai puncak pada masa Hayam Wuruk dengan Mahapatih Gajah Mada yang bersumpah mempersatukan Nusantara (Sumpah Palapa).',
      why: 'Majapahit sering disebut inspirasi persatuan wilayah Nusantara; semboyan Bhinneka Tunggal Ika berasal dari Kakawin Sutasoma masa ini.',
      events: [
        HEv(1293, '1293 M', 'Majapahit berdiri', 'Raden Wijaya memukul mundur pasukan Mongol.', -7.56, 112.38),
        HEv(1336, '1336 M', 'Sumpah Palapa', 'Gajah Mada bersumpah tidak menikmati palapa sebelum Nusantara bersatu.', -7.56, 112.38),
        HEv(1365, '1365 M', 'Negarakertagama', 'Ditulis Mpu Prapanca, menggambarkan wilayah Majapahit.', -7.56, 112.38),
        HEv(1405, '1404–1406 M', 'Perang Paregreg', 'Perang saudara yang melemahkan Majapahit.', -7.56, 112.38),
      ],
      figures: ['Raden Wijaya — pendiri Majapahit', 'Hayam Wuruk — raja pada masa puncak', 'Gajah Mada — mahapatih, Sumpah Palapa', 'Mpu Tantular — penulis Sutasoma'],
      quiz: [
        HQ('Sumpah Palapa diucapkan oleh …', ['Gajah Mada', 'Hayam Wuruk', 'Raden Wijaya', 'Ken Arok'], 0),
        HQ('Semboyan Bhinneka Tunggal Ika berasal dari kitab …', ['Sutasoma', 'Negarakertagama', 'Pararaton', 'Bharatayuddha'], 0),
        HQ('Pusat Kerajaan Majapahit berada di …', ['Trowulan', 'Palembang', 'Kutai', 'Banten'], 0),
      ],
    ),
    'kesultanan': HTopic(
      summary: 'Islam menyebar lewat perdagangan dan dakwah. Berdiri Samudra Pasai, Malaka, Demak, Aceh, Banten, Ternate–Tidore, dan Gowa-Tallo. Pada abad ke-16, bangsa Eropa (Portugis, Spanyol, lalu Belanda) datang mencari rempah.',
      why: 'Jatuhnya Malaka ke Portugis (1511) mengubah peta perdagangan Asia Tenggara.',
      events: [
        HEv(1297, '±1297 M', 'Samudra Pasai', 'Makam Sultan Malik as-Saleh — kesultanan Islam awal.', 5.15, 97.15),
        HEv(1511, '1511 M', 'Malaka jatuh ke Portugis', 'Pedagang Muslim berpindah ke pelabuhan lain di Nusantara.', 2.19, 102.25),
        HEv(1512, '1512 M', 'Portugis tiba di Maluku', 'Mencari cengkih dan pala di Ternate.', 0.79, 127.38),
        HEv(1596, '1596 M', 'Cornelis de Houtman di Banten', 'Kapal Belanda pertama tiba di Nusantara.', -6.03, 106.15),
      ],
      figures: ['Raden Patah — pendiri Kesultanan Demak', 'Sultan Iskandar Muda — puncak kejayaan Aceh', 'Wali Songo — penyebar Islam di Jawa'],
      quiz: [
        HQ('Kesultanan Islam awal di Nusantara adalah …', ['Samudra Pasai', 'Majapahit', 'Tarumanagara', 'Kutai'], 0),
        HQ('Malaka jatuh ke tangan Portugis pada tahun …', ['1511', '1602', '1945', '1293'], 0),
        HQ('Bangsa Eropa datang ke Maluku terutama untuk mencari …', ['rempah-rempah', 'emas', 'minyak bumi', 'kopi'], 0),
      ],
    ),
    // ------------------------------------------------------------ KOLONIAL
    'voc': HTopic(
      summary: 'Belanda mendirikan VOC (1602) untuk memonopoli rempah. VOC menjadikan Batavia pusat kekuasaan, memaksakan monopoli di Maluku, dan menghadapi perlawanan kerajaan-kerajaan seperti Mataram dan Gowa.',
      why: 'Monopoli VOC mengubah ekonomi dan politik Nusantara selama hampir dua abad.',
      events: [
        HEv(1602, '1602', 'VOC didirikan', 'Kongsi dagang Belanda dengan hak monopoli.'),
        HEv(1619, '1619', 'Batavia didirikan', 'J.P. Coen merebut Jayakarta dan menamainya Batavia.', -6.13, 106.81),
        HEv(1628, '1628–1629', 'Sultan Agung menyerang Batavia', 'Mataram dua kali menyerbu Batavia.', -6.13, 106.81),
        HEv(1667, '1667', 'Perjanjian Bongaya', 'Gowa (Sultan Hasanuddin) terpaksa tunduk pada VOC.', -5.13, 119.41),
        HEv(1799, '31 Des 1799', 'VOC dibubarkan', 'Bangkrut karena korupsi dan utang.'),
      ],
      figures: ['Jan Pieterszoon Coen — pendiri Batavia', 'Sultan Agung — raja Mataram', 'Sultan Hasanuddin — "Ayam Jantan dari Timur"'],
      quiz: [
        HQ('VOC didirikan pada tahun …', ['1602', '1799', '1945', '1511'], 0),
        HQ('Batavia sekarang bernama …', ['Jakarta', 'Bandung', 'Surabaya', 'Semarang'], 0),
        HQ('Sultan Hasanuddin berasal dari Kerajaan …', ['Gowa', 'Mataram', 'Banten', 'Aceh'], 0),
      ],
    ),
    'hindia_belanda': HTopic(
      summary: 'Setelah VOC bubar, Nusantara dikuasai langsung pemerintah Belanda (sempat diselingi Inggris). Kebijakan tanam paksa menyengsarakan rakyat, dan muncul perlawanan besar: Diponegoro, Padri, dan Aceh.',
      why: 'Penderitaan dan perlawanan rakyat menumbuhkan benih kesadaran kebangsaan.',
      events: [
        HEv(1808, '1808–1811', 'Jalan Raya Pos Daendels', 'Jalan Anyer–Panarukan dibangun dengan kerja paksa.', -6.9, 109.1),
        HEv(1825, '1825–1830', 'Perang Diponegoro', 'Perang Jawa yang sangat mahal bagi Belanda.', -7.8, 110.36),
        HEv(1830, '1830', 'Tanam Paksa', 'Van den Bosch mewajibkan petani menanam tanaman ekspor.', -7.0, 110.4),
        HEv(1873, '1873–1904', 'Perang Aceh', 'Perlawanan panjang Teuku Umar dan Cut Nyak Dhien.', 5.55, 95.32),
        HEv(1901, '1901', 'Politik Etis', 'Kebijakan irigasi, edukasi, emigrasi.'),
      ],
      figures: ['Pangeran Diponegoro — pemimpin Perang Jawa', 'Tuanku Imam Bonjol — Perang Padri', 'Cut Nyak Dhien — pejuang Aceh'],
      quiz: [
        HQ('Jalan Anyer–Panarukan dibangun pada masa …', ['Daendels', 'Raffles', 'Coen', 'van den Bosch'], 0),
        HQ('Perang Diponegoro berlangsung tahun …', ['1825–1830', '1945–1949', '1602–1619', '1873–1904'], 0),
        HQ('Tanam Paksa dicetuskan oleh …', ['van den Bosch', 'Daendels', 'Raffles', 'Coen'], 0),
      ],
    ),
    // ------------------------------------------------------------ INDONESIA MODERN
    'kebangkitan': HTopic(
      summary: 'Kaum terpelajar mendirikan organisasi modern untuk memajukan bangsa: Budi Utomo, Sarekat Islam, Indische Partij, hingga para pemuda mengikrarkan Sumpah Pemuda.',
      why: 'Perjuangan berubah dari perlawanan daerah menjadi gerakan nasional yang terorganisasi.',
      events: [
        HEv(1908, '20 Mei 1908', 'Budi Utomo', 'Didirikan pelajar STOVIA — kini Hari Kebangkitan Nasional.', -6.18, 106.83),
        HEv(1912, '1912', 'Sarekat Islam & Indische Partij', 'Organisasi massa dan partai politik pertama.', -7.57, 110.82),
        HEv(1927, '1927', 'Partai Nasional Indonesia', 'Didirikan Soekarno di Bandung.', -6.92, 107.61),
        HEv(1928, '28 Okt 1928', 'Sumpah Pemuda', 'Satu tanah air, satu bangsa, menjunjung bahasa persatuan.', -6.18, 106.84),
      ],
      figures: ['dr. Soetomo & dr. Wahidin Sudirohusodo — Budi Utomo', 'H.O.S. Tjokroaminoto — Sarekat Islam', 'Tiga Serangkai — Indische Partij'],
      quiz: [
        HQ('Hari Kebangkitan Nasional diperingati setiap tanggal …', ['20 Mei', '28 Oktober', '17 Agustus', '10 November'], 0),
        HQ('Sumpah Pemuda diikrarkan pada tahun …', ['1928', '1908', '1945', '1912'], 0),
        HQ('Budi Utomo didirikan oleh pelajar …', ['STOVIA', 'ITB', 'UI', 'Taman Siswa'], 0),
      ],
    ),
    'jepang': HTopic(
      summary: 'Jepang mengalahkan Belanda pada 1942 dan menduduki Indonesia. Menjelang kekalahan Jepang, BPUPKI dan PPKI dibentuk. Setelah Jepang menyerah, Soekarno–Hatta memproklamasikan kemerdekaan pada 17 Agustus 1945.',
      why: 'Proklamasi adalah lahirnya negara Indonesia yang merdeka dan berdaulat.',
      events: [
        HEv(1942.2, '8 Maret 1942', 'Belanda menyerah di Kalijati', 'Awal pendudukan Jepang.', -6.53, 107.66),
        HEv(1945.4, '29 Mei–1 Juni 1945', 'Sidang BPUPKI', 'Lahirnya rumusan Pancasila (1 Juni).', -6.18, 106.83),
        HEv(1945.6, '6 Agustus 1945', 'Bom Hiroshima', 'Jepang menyerah kepada Sekutu pada 15 Agustus.', 34.39, 132.45),
        HEv(1945.62, '16 Agustus 1945', 'Peristiwa Rengasdengklok', 'Golongan muda mendesak proklamasi segera.', -6.15, 107.29),
        HEv(1945.63, '17 Agustus 1945', 'Proklamasi Kemerdekaan', 'Dibacakan di Jl. Pegangsaan Timur 56, Jakarta.', -6.2, 106.84),
      ],
      figures: ['Soekarno & Mohammad Hatta — proklamator', 'Fatmawati — penjahit bendera pusaka', 'Sayuti Melik — pengetik naskah proklamasi'],
      quiz: [
        HQ('Proklamasi kemerdekaan dibacakan pada …', ['17 Agustus 1945', '1 Juni 1945', '28 Oktober 1928', '10 November 1945'], 0),
        HQ('Tokoh yang menjahit bendera pusaka adalah …', ['Fatmawati', 'Cut Nyak Dhien', 'R.A. Kartini', 'Dewi Sartika'], 0),
        HQ('Peristiwa Rengasdengklok terjadi karena …', ['golongan muda mendesak proklamasi segera', 'Belanda menyerang', 'sidang BPUPKI', 'Sumpah Pemuda'], 0),
      ],
    ),
    'orde_lama': HTopic(
      summary: 'Indonesia mempertahankan kemerdekaan lewat pertempuran dan diplomasi hingga pengakuan kedaulatan 1949. Pada 1950-an diadakan Pemilu pertama dan Konferensi Asia Afrika; Dekrit 1959 memulai Demokrasi Terpimpin.',
      why: 'Diplomasi dan perjuangan bersenjata bersama-sama memenangkan pengakuan dunia.',
      events: [
        HEv(1945.86, '10 Nov 1945', 'Pertempuran Surabaya', 'Kini diperingati sebagai Hari Pahlawan.', -7.25, 112.75),
        HEv(1949.9, '27 Des 1949', 'Pengakuan kedaulatan', 'Hasil Konferensi Meja Bundar di Den Haag.', 52.08, 4.31),
        HEv(1955.3, 'April 1955', 'Konferensi Asia Afrika', 'Di Bandung; melahirkan Dasasila Bandung.', -6.92, 107.61),
        HEv(1955.7, '1955', 'Pemilu pertama', 'Memilih anggota DPR dan Konstituante.'),
        HEv(1959.5, '5 Juli 1959', 'Dekrit Presiden', 'Kembali ke UUD 1945, Demokrasi Terpimpin.', -6.17, 106.82),
      ],
      figures: ['Bung Tomo — pengobar semangat Surabaya', 'Jenderal Soedirman — pemimpin gerilya', 'Mohammad Hatta — ketua delegasi KMB'],
      quiz: [
        HQ('Hari Pahlawan (10 November) memperingati …', ['Pertempuran Surabaya', 'Sumpah Pemuda', 'Proklamasi', 'KAA'], 0),
        HQ('Konferensi Asia Afrika 1955 diadakan di …', ['Bandung', 'Jakarta', 'Yogyakarta', 'Den Haag'], 0),
        HQ('Pengakuan kedaulatan Indonesia oleh Belanda terjadi tahun …', ['1949', '1945', '1955', '1959'], 0),
      ],
    ),
    'orde_baru': HTopic(
      summary: 'Setelah 1965, Soeharto memimpin pemerintahan Orde Baru selama ±32 tahun dengan fokus pembangunan ekonomi (Repelita) dan stabilitas. Krisis moneter 1997–1998 mengguncang negara.',
      why: 'Pembangunan pesat berjalan bersama pembatasan kebebasan politik — dan berakhir dengan tuntutan reformasi.',
      events: [
        HEv(1966.2, '11 Maret 1966', 'Supersemar', 'Surat perintah kepada Soeharto untuk memulihkan keamanan.', -6.6, 106.8),
        HEv(1967.6, '8 Agustus 1967', 'ASEAN berdiri', 'Indonesia salah satu pendiri, di Bangkok.', 13.75, 100.5),
        HEv(1969, '1969', 'Repelita I', 'Rencana pembangunan lima tahun pertama.'),
        HEv(1984, '1984', 'Swasembada beras', 'Indonesia mencukupi kebutuhan beras sendiri.'),
        HEv(1997.6, '1997–1998', 'Krisis moneter', 'Rupiah anjlok, harga melonjak.'),
      ],
      figures: ['Soeharto — presiden ke-2', 'Adam Malik — Menlu, ikut mendirikan ASEAN'],
      quiz: [
        HQ('Supersemar dikeluarkan pada …', ['11 Maret 1966', '17 Agustus 1945', '21 Mei 1998', '5 Juli 1959'], 0),
        HQ('ASEAN didirikan pada tahun …', ['1967', '1955', '1998', '1945'], 0),
        HQ('Program pembangunan lima tahunan Orde Baru disebut …', ['Repelita', 'Nawacita', 'Dekrit', 'Supersemar'], 0),
      ],
    ),
    'reformasi': HTopic(
      summary: 'Gerakan mahasiswa 1998 mendorong Soeharto mundur. Era Reformasi membawa pemilu multipartai, amandemen UUD 1945, otonomi daerah, dan pemilihan presiden langsung.',
      why: 'Rakyat kini memilih presiden dan kepala daerah secara langsung.',
      events: [
        HEv(1998.4, '21 Mei 1998', 'Soeharto mundur', 'B.J. Habibie menjadi presiden.', -6.17, 106.82),
        HEv(1999.4, '1999', 'Pemilu multipartai', 'Diikuti 48 partai politik.'),
        HEv(2002, '1999–2002', 'Amandemen UUD 1945', 'Empat kali perubahan; masa jabatan presiden dibatasi.'),
        HEv(2004.5, '2004', 'Pilpres langsung pertama', 'Presiden dipilih langsung oleh rakyat.'),
        HEv(2004.98, '26 Des 2004', 'Tsunami Aceh', 'Bencana besar yang mendorong perdamaian Aceh (2005).', 5.55, 95.32),
      ],
      figures: ['B.J. Habibie — presiden ke-3', 'Abdurrahman Wahid — presiden ke-4', 'Megawati Soekarnoputri — presiden ke-5'],
      quiz: [
        HQ('Soeharto mengundurkan diri pada …', ['21 Mei 1998', '11 Maret 1966', '17 Agustus 1945', '1 Juni 1945'], 0),
        HQ('Pemilihan presiden secara langsung pertama kali pada tahun …', ['2004', '1999', '1955', '2014'], 0),
        HQ('Salah satu hasil Reformasi adalah …', ['amandemen UUD 1945', 'Dekrit Presiden', 'Supersemar', 'Tanam Paksa'], 0),
      ],
    ),
    'wilayah': HTopic(
      summary: 'Jelajahi perubahan wilayah ±45 kerajaan dan kekaisaran dunia. Geser waktu, ketuk nama wilayah, dan lihat bagaimana batas-batas kekuasaan muncul, meluas, lalu menghilang.',
      why: 'Peta yang bergerak membantu memahami bahwa batas negara selalu berubah sepanjang sejarah.',
      events: [
        HEv(117, '117 M', 'Romawi terluas', 'Masa Kaisar Trajanus.', 41.9, 12.5),
        HEv(1279, '1279 M', 'Kekaisaran Mongol', 'Kekaisaran darat bersambung terluas dalam sejarah.', 47.9, 106.9),
        HEv(1350, '±1350 M', 'Majapahit', 'Pengaruhnya meliputi sebagian besar Nusantara.', -7.56, 112.38),
        HEv(1683, '1683 M', 'Utsmaniyah di Wina', 'Puncak perluasan ke Eropa tengah.', 48.2, 16.37),
      ],
      figures: ['Jenghis Khan — pendiri Kekaisaran Mongol', 'Trajanus — kaisar Romawi'],
      quiz: [
        HQ('Kekaisaran darat bersambung terluas dalam sejarah adalah …', ['Mongol', 'Romawi', 'Majapahit', 'Persia'], 0),
        HQ('Wilayah Romawi paling luas pada masa kaisar …', ['Trajanus', 'Nero', 'Augustus', 'Konstantinus'], 0),
        HQ('Batas wilayah kerajaan sepanjang sejarah …', ['selalu berubah', 'tidak pernah berubah', 'hanya berubah di Eropa', 'ditentukan alam saja'], 0),
      ],
    ),
  };
}
