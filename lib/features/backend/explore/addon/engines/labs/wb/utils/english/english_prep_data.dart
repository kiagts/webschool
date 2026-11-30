// ============================================================================
// LAB BAHASA INGGRIS — DATA PREPOSISI LENGKAP (tanpa Flutter)
// • Tempat, gerak/arah, waktu, lainnya (cara/alat/tujuan/sebab), kolokasi
// • Setiap preposisi punya adegan animasi (scene), arti, contoh & terjemahan
// ============================================================================

enum EnPrepGroup { place, move, time, other }

class EnPrep {
  final String word;
  final EnPrepGroup group;
  final String scene; // id adegan animasi (lihat english_prep_scene.dart)
  final String meaning;
  final String example;
  final String exampleId;
  final String? tip;
  const EnPrep(this.word, this.group, this.scene, this.meaning, this.example, this.exampleId, [this.tip]);

  /// Kata yang disorot di contoh (bisa beberapa kata, mis. "in front of").
  String get key => word.split(' / ').first.split(' … ').first;
}

class EnColloc {
  final String phrase, kind, meaning, example, exampleId;
  const EnColloc(this.phrase, this.kind, this.meaning, this.example, this.exampleId);
  String get prep => phrase.split(' ').last;
  String get head => phrase.substring(0, phrase.length - prep.length).trim();
}

class EnPrepData {
  static const Map<EnPrepGroup, String> groupName = {
    EnPrepGroup.place: 'Tempat',
    EnPrepGroup.move: 'Gerak',
    EnPrepGroup.time: 'Waktu',
    EnPrepGroup.other: 'Lainnya',
  };

  static List<EnPrep> of(EnPrepGroup g) => [for (final EnPrep p in all) if (p.group == g) p];

  static const List<EnPrep> all = [
    // ------------------------------------------------------------------ TEMPAT
    EnPrep('on', EnPrepGroup.place, 'on', 'di atas (menempel)', 'The cat is on the box.', 'Kucing ada di atas kotak.', 'on = menyentuh permukaan. Bandingkan dengan above (tidak menyentuh).'),
    EnPrep('on top of', EnPrepGroup.place, 'on', 'di puncak / di bagian paling atas', 'The cat is on top of the box.', 'Kucing ada di puncak kotak.'),
    EnPrep('above', EnPrepGroup.place, 'above', 'di atas (tidak menempel)', 'The cat is above the box.', 'Kucing ada di atas kotak (melayang).', 'above = lebih tinggi tanpa menyentuh. Lihat bayangannya di tutup kotak.'),
    EnPrep('over', EnPrepGroup.place, 'above', 'di atas (menutupi / tepat di atas)', 'A lamp hangs over the table.', 'Lampu tergantung di atas meja.', 'over sering berarti tepat di atas atau menutupi; above lebih umum "lebih tinggi".'),
    EnPrep('in', EnPrepGroup.place, 'in', 'di dalam', 'The cat is in the box.', 'Kucing ada di dalam kotak.', 'in dipakai untuk ruang tertutup/berbatas: in the box, in the room, in Jakarta.'),
    EnPrep('inside', EnPrepGroup.place, 'in', 'di bagian dalam', 'The cat is inside the box.', 'Kucing ada di bagian dalam kotak.'),
    EnPrep('within', EnPrepGroup.place, 'in', 'di dalam batas', 'Stay within the school area.', 'Tetaplah di dalam area sekolah.'),
    EnPrep('outside', EnPrepGroup.place, 'outside', 'di luar', 'The cat is outside the box.', 'Kucing ada di luar kotak.'),
    EnPrep('at', EnPrepGroup.place, 'at', 'di (titik/tempat tertentu)', 'The cat is at the door.', 'Kucing ada di pintu.', 'at untuk titik/lokasi tertentu: at the door, at school, at the bus stop.'),
    EnPrep('under', EnPrepGroup.place, 'under', 'di bawah', 'The cat is under the chair.', 'Kucing ada di bawah kursi.'),
    EnPrep('below', EnPrepGroup.place, 'under', 'di bawah (lebih rendah)', 'The ball is below the chair.', 'Bola ada di bawah kursi.', 'below = lebih rendah posisinya; under = tepat di bawah/tertutup.'),
    EnPrep('beneath', EnPrepGroup.place, 'under', 'di bawah (formal)', 'The cat sleeps beneath the chair.', 'Kucing tidur di bawah kursi.'),
    EnPrep('underneath', EnPrepGroup.place, 'under', 'di bawah (tertutup)', 'The cat hides underneath the chair.', 'Kucing bersembunyi di bawah kursi.'),
    EnPrep('behind', EnPrepGroup.place, 'behind', 'di belakang', 'The cat is behind the box.', 'Kucing ada di belakang kotak.'),
    EnPrep('in front of', EnPrepGroup.place, 'front', 'di depan', 'The cat is in front of the box.', 'Kucing ada di depan kotak.'),
    EnPrep('next to', EnPrepGroup.place, 'next', 'di samping (tepat bersebelahan)', 'The cat is next to the box.', 'Kucing ada di samping kotak.'),
    EnPrep('beside', EnPrepGroup.place, 'next', 'di sebelah', 'The cat sits beside the box.', 'Kucing duduk di sebelah kotak.', 'beside = di sebelah; besides (dengan s) = selain itu.'),
    EnPrep('by', EnPrepGroup.place, 'next', 'di dekat / di tepi', 'The cat is by the box.', 'Kucing ada di dekat kotak.'),
    EnPrep('near', EnPrepGroup.place, 'near', 'dekat', 'The cat is near the chair.', 'Kucing ada di dekat kursi.'),
    EnPrep('close to', EnPrepGroup.place, 'near', 'dekat dengan', 'The cat is close to the chair.', 'Kucing dekat dengan kursi.'),
    EnPrep('far from', EnPrepGroup.place, 'far', 'jauh dari', 'The cat is far from the chair.', 'Kucing jauh dari kursi.'),
    EnPrep('between', EnPrepGroup.place, 'between', 'di antara (dua benda)', 'The cat is between the box and the chair.', 'Kucing ada di antara kotak dan kursi.', 'between untuk dua benda; among untuk tiga atau lebih.'),
    EnPrep('among', EnPrepGroup.place, 'among', 'di antara (banyak benda)', 'The cat is among the balls.', 'Kucing ada di antara bola-bola.'),
    EnPrep('opposite', EnPrepGroup.place, 'opposite', 'berhadapan / di seberang', 'The cat sits opposite the chair.', 'Kucing duduk berhadapan dengan kursi.'),
    EnPrep('across from', EnPrepGroup.place, 'opposite', 'di seberang', 'The cat is across from the chair.', 'Kucing ada di seberang kursi.'),
    EnPrep('against', EnPrepGroup.place, 'against', 'bersandar pada', 'The cat leans against the box.', 'Kucing bersandar pada kotak.'),
    // ------------------------------------------------------------------ GERAK / ARAH
    EnPrep('to', EnPrepGroup.move, 'to', 'ke (tujuan)', 'The cat walks to the house.', 'Kucing berjalan ke rumah.'),
    EnPrep('from', EnPrepGroup.move, 'from', 'dari (asal)', 'The cat walks from the house.', 'Kucing berjalan dari rumah.'),
    EnPrep('into', EnPrepGroup.move, 'into', 'masuk ke dalam', 'The cat jumps into the box.', 'Kucing melompat masuk ke dalam kotak.', 'into = gerakan masuk; in = posisi di dalam.'),
    EnPrep('out of', EnPrepGroup.move, 'out_of', 'keluar dari', 'The cat jumps out of the box.', 'Kucing melompat keluar dari kotak.'),
    EnPrep('onto', EnPrepGroup.move, 'onto', 'naik ke atas', 'The cat jumps onto the box.', 'Kucing melompat ke atas kotak.', 'onto = gerakan ke atas permukaan; on = posisinya.'),
    EnPrep('off', EnPrepGroup.move, 'off', 'turun dari / lepas dari', 'The cat jumps off the box.', 'Kucing melompat turun dari kotak.'),
    EnPrep('through', EnPrepGroup.move, 'through', 'menembus / melalui (dari sisi ke sisi)', 'The cat runs through the tunnel.', 'Kucing berlari melalui terowongan.'),
    EnPrep('across', EnPrepGroup.move, 'across', 'menyeberangi', 'The cat walks across the bridge.', 'Kucing berjalan menyeberangi jembatan.'),
    EnPrep('along', EnPrepGroup.move, 'along', 'menyusuri', 'The cat walks along the river.', 'Kucing berjalan menyusuri sungai.'),
    EnPrep('around', EnPrepGroup.move, 'around', 'mengelilingi', 'The cat runs around the tree.', 'Kucing berlari mengelilingi pohon.'),
    EnPrep('over', EnPrepGroup.move, 'over', 'melewati di atas (melompati)', 'The cat jumps over the fence.', 'Kucing melompati pagar.'),
    EnPrep('under', EnPrepGroup.move, 'under_move', 'lewat di bawah', 'The cat crawls under the fence.', 'Kucing merangkak lewat di bawah pagar.'),
    EnPrep('up', EnPrepGroup.move, 'up', 'naik', 'The cat climbs up the stairs.', 'Kucing menaiki tangga.'),
    EnPrep('down', EnPrepGroup.move, 'down', 'turun', 'The cat runs down the stairs.', 'Kucing berlari menuruni tangga.'),
    EnPrep('past', EnPrepGroup.move, 'past', 'melewati (di samping)', 'The cat walks past the house.', 'Kucing berjalan melewati rumah.'),
    EnPrep('towards', EnPrepGroup.move, 'towards', 'menuju ke arah', 'The cat runs towards the ball.', 'Kucing berlari ke arah bola.'),
    EnPrep('away from', EnPrepGroup.move, 'away', 'menjauh dari', 'The cat runs away from the box.', 'Kucing berlari menjauh dari kotak.'),
    EnPrep('via', EnPrepGroup.move, 'via', 'lewat / melalui (rute)', 'The cat goes home via the bridge.', 'Kucing pulang lewat jembatan.'),
    // ------------------------------------------------------------------ WAKTU
    EnPrep('at', EnPrepGroup.time, 't_at', 'pada (jam / saat tertentu)', 'School starts at seven o\'clock.', 'Sekolah dimulai pukul tujuh.', 'at untuk jam & momen: at 7 o\'clock, at noon, at night, at the weekend (UK).'),
    EnPrep('on', EnPrepGroup.time, 't_on', 'pada (hari / tanggal)', 'We have English on Monday.', 'Kita belajar Bahasa Inggris pada hari Senin.', 'on untuk hari & tanggal: on Monday, on 17 August, on my birthday.'),
    EnPrep('in', EnPrepGroup.time, 't_in', 'pada / di (bulan, tahun, musim, bagian hari)', 'My birthday is in July.', 'Ulang tahunku di bulan Juli.', 'in untuk rentang panjang: in July, in 2025, in the morning, in the rainy season.'),
    EnPrep('since', EnPrepGroup.time, 't_since', 'sejak (titik awal)', 'I have lived here since 2020.', 'Saya tinggal di sini sejak 2020.', 'since + titik waktu (since 2020); for + lamanya (for five years).'),
    EnPrep('for', EnPrepGroup.time, 't_for', 'selama (lamanya)', 'I have studied for two hours.', 'Saya sudah belajar selama dua jam.'),
    EnPrep('during', EnPrepGroup.time, 't_during', 'selama (berlangsungnya suatu kejadian)', 'Don\'t talk during the test.', 'Jangan berbicara selama ujian.'),
    EnPrep('before', EnPrepGroup.time, 't_before', 'sebelum', 'Wash your hands before lunch.', 'Cuci tanganmu sebelum makan siang.'),
    EnPrep('after', EnPrepGroup.time, 't_after', 'sesudah', 'We play football after school.', 'Kami bermain sepak bola sesudah sekolah.'),
    EnPrep('until / till', EnPrepGroup.time, 't_until', 'sampai (terus berlangsung hingga)', 'The shop is open until nine.', 'Toko buka sampai pukul sembilan.', 'until = terus sampai; by = paling lambat.'),
    EnPrep('by', EnPrepGroup.time, 't_by', 'paling lambat / sebelum', 'Submit your homework by Friday.', 'Kumpulkan PR paling lambat hari Jumat.'),
    EnPrep('from … to', EnPrepGroup.time, 't_from_to', 'dari … sampai …', 'I study from seven to nine.', 'Saya belajar dari pukul tujuh sampai sembilan.'),
    EnPrep('between … and', EnPrepGroup.time, 't_between', 'antara … dan …', 'Call me between six and seven.', 'Telepon aku antara pukul enam dan tujuh.'),
    EnPrep('within', EnPrepGroup.time, 't_within', 'dalam waktu (tidak lebih dari)', 'I will reply within an hour.', 'Saya akan membalas dalam waktu satu jam.'),
    EnPrep('throughout', EnPrepGroup.time, 't_throughout', 'sepanjang (seluruh waktu)', 'It rained throughout the day.', 'Hujan turun sepanjang hari.'),
    EnPrep('past', EnPrepGroup.time, 't_past', 'lewat (jam)', 'It\'s half past seven.', 'Sekarang pukul setengah delapan.', 'half past seven = 7.30 (bukan setengah tujuh!).'),
    EnPrep('ago', EnPrepGroup.time, 't_ago', 'yang lalu', 'I met her two days ago.', 'Saya bertemu dengannya dua hari yang lalu.', 'ago diletakkan SETELAH lamanya: two days ago.'),
    // ------------------------------------------------------------------ LAINNYA
    EnPrep('with', EnPrepGroup.other, 'o_with', 'dengan / bersama', 'The cat plays with a ball.', 'Kucing bermain dengan bola.'),
    EnPrep('without', EnPrepGroup.other, 'o_without', 'tanpa', 'The cat sleeps without a blanket.', 'Kucing tidur tanpa selimut.'),
    EnPrep('by', EnPrepGroup.other, 'o_by', 'dengan (alat/kendaraan) / oleh', 'I go to school by bus.', 'Saya pergi ke sekolah naik bus.', 'by + kendaraan tanpa "the": by bus, by car, by train; tapi on foot.'),
    EnPrep('about', EnPrepGroup.other, 'o_about', 'tentang', 'This is a book about cats.', 'Ini buku tentang kucing.'),
    EnPrep('for', EnPrepGroup.other, 'o_for', 'untuk', 'This gift is for the cat.', 'Hadiah ini untuk si kucing.'),
    EnPrep('of', EnPrepGroup.other, 'o_of', 'dari / milik / berisi', 'The cat drinks a cup of milk.', 'Kucing minum secangkir susu.'),
    EnPrep('like', EnPrepGroup.other, 'o_like', 'seperti', 'The cat roars like a lion.', 'Kucing mengaum seperti singa.'),
    EnPrep('as', EnPrepGroup.other, 'o_as', 'sebagai', 'The cat works as a guard.', 'Kucing bekerja sebagai penjaga.', 'as = sebagai (peran sebenarnya); like = seperti (perbandingan).'),
    EnPrep('except', EnPrepGroup.other, 'o_except', 'kecuali', 'All the balls are blue except one.', 'Semua bola biru kecuali satu.'),
    EnPrep('despite', EnPrepGroup.other, 'o_despite', 'meskipun', 'The cat plays outside despite the rain.', 'Kucing bermain di luar meskipun hujan.', 'despite / in spite of + kata benda (bukan kalimat).'),
    EnPrep('in spite of', EnPrepGroup.other, 'o_despite', 'meskipun', 'In spite of the rain, the cat is happy.', 'Meskipun hujan, kucing tetap senang.'),
    EnPrep('because of', EnPrepGroup.other, 'o_because', 'karena (+ kata benda)', 'The cat is wet because of the rain.', 'Kucing basah karena hujan.', 'because of + kata benda; because + kalimat.'),
    EnPrep('due to', EnPrepGroup.other, 'o_because', 'disebabkan oleh', 'The game was cancelled due to the rain.', 'Pertandingan dibatalkan karena hujan.'),
    EnPrep('instead of', EnPrepGroup.other, 'o_instead', 'alih-alih / sebagai ganti', 'The cat drinks milk instead of water.', 'Kucing minum susu, bukan air.'),
    EnPrep('according to', EnPrepGroup.other, 'o_according', 'menurut', 'According to the book, cats sleep a lot.', 'Menurut buku itu, kucing banyak tidur.'),
    EnPrep('in addition to', EnPrepGroup.other, 'o_addition', 'selain (dan juga)', 'In addition to a ball, the cat has yarn.', 'Selain bola, kucing juga punya benang wol.'),
    EnPrep('on behalf of', EnPrepGroup.other, 'o_behalf', 'atas nama / mewakili', 'The cat speaks on behalf of its friends.', 'Kucing berbicara atas nama teman-temannya.'),
  ];

  // ------------------------------------------------------------------ KOLOKASI
  static const List<String> collocKinds = ['Kata sifat + prep', 'Kata kerja + prep', 'Kata benda + prep'];

  static const List<EnColloc> collocations = [
    EnColloc('interested in', 'Kata sifat + prep', 'tertarik pada', 'She is interested in science.', 'Dia tertarik pada sains.'),
    EnColloc('good at', 'Kata sifat + prep', 'pandai dalam', 'He is good at math.', 'Dia pandai matematika.'),
    EnColloc('bad at', 'Kata sifat + prep', 'buruk dalam', 'I am bad at drawing.', 'Saya buruk dalam menggambar.'),
    EnColloc('afraid of', 'Kata sifat + prep', 'takut pada', 'My sister is afraid of spiders.', 'Adikku takut laba-laba.'),
    EnColloc('proud of', 'Kata sifat + prep', 'bangga pada', 'We are proud of our school.', 'Kami bangga pada sekolah kami.'),
    EnColloc('fond of', 'Kata sifat + prep', 'gemar akan', 'She is fond of reading.', 'Dia gemar membaca.'),
    EnColloc('tired of', 'Kata sifat + prep', 'bosan dengan', 'I am tired of waiting.', 'Saya bosan menunggu.'),
    EnColloc('full of', 'Kata sifat + prep', 'penuh dengan', 'The box is full of toys.', 'Kotak itu penuh mainan.'),
    EnColloc('aware of', 'Kata sifat + prep', 'sadar akan', 'Are you aware of the rules?', 'Apakah kamu sadar akan aturannya?'),
    EnColloc('capable of', 'Kata sifat + prep', 'mampu', 'She is capable of leading the team.', 'Dia mampu memimpin tim.'),
    EnColloc('jealous of', 'Kata sifat + prep', 'iri pada', 'He is jealous of his brother.', 'Dia iri pada kakaknya.'),
    EnColloc('responsible for', 'Kata sifat + prep', 'bertanggung jawab atas', 'You are responsible for your task.', 'Kamu bertanggung jawab atas tugasmu.'),
    EnColloc('famous for', 'Kata sifat + prep', 'terkenal karena', 'Bali is famous for its beaches.', 'Bali terkenal karena pantainya.'),
    EnColloc('ready for', 'Kata sifat + prep', 'siap untuk', 'Are you ready for the test?', 'Apakah kamu siap untuk ujian?'),
    EnColloc('late for', 'Kata sifat + prep', 'terlambat untuk', 'Don\'t be late for school.', 'Jangan terlambat ke sekolah.'),
    EnColloc('sorry for', 'Kata sifat + prep', 'menyesal atas', 'I am sorry for the mistake.', 'Saya menyesal atas kesalahan itu.'),
    EnColloc('different from', 'Kata sifat + prep', 'berbeda dari', 'My bag is different from yours.', 'Tasku berbeda dari tasmu.'),
    EnColloc('similar to', 'Kata sifat + prep', 'mirip dengan', 'Your idea is similar to mine.', 'Idemu mirip dengan ideku.'),
    EnColloc('kind to', 'Kata sifat + prep', 'baik kepada', 'Be kind to animals.', 'Bersikap baiklah kepada hewan.'),
    EnColloc('married to', 'Kata sifat + prep', 'menikah dengan', 'She is married to a doctor.', 'Dia menikah dengan seorang dokter.'),
    EnColloc('angry with', 'Kata sifat + prep', 'marah kepada (orang)', 'Mom is angry with me.', 'Ibu marah kepadaku.'),
    EnColloc('happy with', 'Kata sifat + prep', 'senang dengan', 'I am happy with my score.', 'Saya senang dengan nilaiku.'),
    EnColloc('satisfied with', 'Kata sifat + prep', 'puas dengan', 'The teacher is satisfied with our work.', 'Guru puas dengan hasil kerja kami.'),
    EnColloc('worried about', 'Kata sifat + prep', 'khawatir tentang', 'Don\'t be worried about the exam.', 'Jangan khawatir tentang ujiannya.'),
    EnColloc('excited about', 'Kata sifat + prep', 'bersemangat tentang', 'We are excited about the trip.', 'Kami bersemangat tentang perjalanannya.'),
    EnColloc('keen on', 'Kata sifat + prep', 'sangat suka', 'He is keen on football.', 'Dia sangat suka sepak bola.'),
    EnColloc('surprised at', 'Kata sifat + prep', 'terkejut akan', 'I was surprised at the news.', 'Saya terkejut akan berita itu.'),
    EnColloc('made of', 'Kata sifat + prep', 'terbuat dari (bahan terlihat)', 'This table is made of wood.', 'Meja ini terbuat dari kayu.'),
    EnColloc('made from', 'Kata sifat + prep', 'terbuat dari (bahan berubah)', 'Paper is made from wood.', 'Kertas dibuat dari kayu.'),
    EnColloc('listen to', 'Kata kerja + prep', 'mendengarkan', 'Listen to the teacher.', 'Dengarkan guru.'),
    EnColloc('look at', 'Kata kerja + prep', 'melihat ke', 'Look at the board.', 'Lihat ke papan tulis.'),
    EnColloc('look for', 'Kata kerja + prep', 'mencari', 'I am looking for my pen.', 'Saya sedang mencari pulpenku.'),
    EnColloc('look after', 'Kata kerja + prep', 'merawat / menjaga', 'She looks after her little brother.', 'Dia menjaga adiknya.'),
    EnColloc('wait for', 'Kata kerja + prep', 'menunggu', 'We are waiting for the bus.', 'Kami sedang menunggu bus.'),
    EnColloc('depend on', 'Kata kerja + prep', 'bergantung pada', 'It depends on the weather.', 'Itu bergantung pada cuaca.'),
    EnColloc('rely on', 'Kata kerja + prep', 'mengandalkan', 'You can rely on me.', 'Kamu bisa mengandalkanku.'),
    EnColloc('believe in', 'Kata kerja + prep', 'percaya pada', 'I believe in you.', 'Aku percaya padamu.'),
    EnColloc('belong to', 'Kata kerja + prep', 'milik', 'This book belongs to Rina.', 'Buku ini milik Rina.'),
    EnColloc('agree with', 'Kata kerja + prep', 'setuju dengan', 'I agree with you.', 'Aku setuju denganmu.'),
    EnColloc('apologize for', 'Kata kerja + prep', 'minta maaf atas', 'He apologized for being late.', 'Dia minta maaf karena terlambat.'),
    EnColloc('arrive at', 'Kata kerja + prep', 'tiba di (tempat kecil)', 'We arrived at the station.', 'Kami tiba di stasiun.'),
    EnColloc('arrive in', 'Kata kerja + prep', 'tiba di (kota/negara)', 'They arrived in Bandung.', 'Mereka tiba di Bandung.'),
    EnColloc('ask for', 'Kata kerja + prep', 'meminta', 'Ask for help if you need it.', 'Mintalah bantuan jika perlu.'),
    EnColloc('care about', 'Kata kerja + prep', 'peduli tentang', 'We care about the environment.', 'Kami peduli pada lingkungan.'),
    EnColloc('consist of', 'Kata kerja + prep', 'terdiri dari', 'The team consists of five students.', 'Tim terdiri dari lima siswa.'),
    EnColloc('dream of', 'Kata kerja + prep', 'bermimpi tentang', 'She dreams of becoming a pilot.', 'Dia bermimpi menjadi pilot.'),
    EnColloc('laugh at', 'Kata kerja + prep', 'menertawakan', 'Don\'t laugh at others.', 'Jangan menertawakan orang lain.'),
    EnColloc('pay for', 'Kata kerja + prep', 'membayar untuk', 'I paid for the tickets.', 'Saya membayar tiketnya.'),
    EnColloc('think about', 'Kata kerja + prep', 'memikirkan', 'Think about your future.', 'Pikirkan masa depanmu.'),
    EnColloc('talk to', 'Kata kerja + prep', 'berbicara dengan', 'Can I talk to you?', 'Bolehkah aku bicara denganmu?'),
    EnColloc('worry about', 'Kata kerja + prep', 'khawatir tentang', 'Don\'t worry about it.', 'Jangan khawatirkan itu.'),
    EnColloc('succeed in', 'Kata kerja + prep', 'berhasil dalam', 'She succeeded in passing the test.', 'Dia berhasil lulus ujian.'),
    EnColloc('insist on', 'Kata kerja + prep', 'bersikeras', 'He insisted on paying.', 'Dia bersikeras membayar.'),
    EnColloc('focus on', 'Kata kerja + prep', 'fokus pada', 'Focus on your lesson.', 'Fokuslah pada pelajaranmu.'),
    EnColloc('deal with', 'Kata kerja + prep', 'menangani', 'How do you deal with stress?', 'Bagaimana kamu menangani stres?'),
    EnColloc('apply for', 'Kata kerja + prep', 'melamar', 'She applied for a scholarship.', 'Dia melamar beasiswa.'),
    EnColloc('complain about', 'Kata kerja + prep', 'mengeluh tentang', 'They complained about the noise.', 'Mereka mengeluhkan kebisingan.'),
    EnColloc('participate in', 'Kata kerja + prep', 'ikut serta dalam', 'All students participate in the event.', 'Semua siswa ikut serta dalam acara.'),
    EnColloc('prepare for', 'Kata kerja + prep', 'bersiap untuk', 'We prepare for the exam.', 'Kami bersiap untuk ujian.'),
    EnColloc('search for', 'Kata kerja + prep', 'mencari', 'They search for the lost cat.', 'Mereka mencari kucing yang hilang.'),
    EnColloc('reason for', 'Kata benda + prep', 'alasan untuk', 'What is the reason for your absence?', 'Apa alasan ketidakhadiranmu?'),
    EnColloc('solution to', 'Kata benda + prep', 'solusi untuk', 'We found a solution to the problem.', 'Kami menemukan solusi untuk masalah itu.'),
    EnColloc('answer to', 'Kata benda + prep', 'jawaban untuk', 'Do you know the answer to question 5?', 'Tahukah kamu jawaban soal nomor 5?'),
    EnColloc('key to', 'Kata benda + prep', 'kunci menuju', 'Practice is the key to success.', 'Latihan adalah kunci sukses.'),
    EnColloc('interest in', 'Kata benda + prep', 'minat pada', 'He has an interest in music.', 'Dia punya minat pada musik.'),
    EnColloc('increase in', 'Kata benda + prep', 'kenaikan', 'There is an increase in prices.', 'Ada kenaikan harga.'),
    EnColloc('cause of', 'Kata benda + prep', 'penyebab', 'What is the cause of the flood?', 'Apa penyebab banjir itu?'),
    EnColloc('example of', 'Kata benda + prep', 'contoh dari', 'Give me an example of a noun.', 'Beri aku contoh kata benda.'),
    EnColloc('advantage of', 'Kata benda + prep', 'keuntungan dari', 'What is the advantage of reading?', 'Apa keuntungan membaca?'),
    EnColloc('need for', 'Kata benda + prep', 'kebutuhan akan', 'There is a need for more teachers.', 'Ada kebutuhan akan lebih banyak guru.'),
  ];
}
