// ============================================================================
// [PRO] MODEL ANATOMI REALISTIS (.GLB)
// ----------------------------------------------------------------------------
// Sumber: BodyParts3D, © The Database Center for Life Science (DBCLS),
// lisensi CC BY-SA 2.1 Japan — https://creativecommons.org/licenses/by-sa/2.1/jp/
// Versi .glb yang disederhanakan & dikelompokkan per bagian (dengan warna):
// github.com/kanatsarbasov866-star/abkz-3d (folder anatomy/, lisensi sama).
//
// Urutan pemuatan: aset lokal (assets/models/anatomy/…) → repo GitHub Anda
// (yhayaks/ifpBlackBoardModels/<id>.glb) → repo sumber → CDN jsDelivr.
// Nama bagian berbahasa Kazakh di file asli diterjemahkan otomatis ke
// bahasa Indonesia beserta fungsinya (lihat [AnatomyModels.localize]).
// ============================================================================

import 'object_3d_models.dart';

class AnatomyModels {
  static const String credit = 'BodyParts3D © DBCLS · CC BY-SA 2.1 JP';
  static const String _src = 'https://raw.githubusercontent.com/kanatsarbasov866-star/abkz-3d/main/anatomy';

  static const List<Remote3DModelEntry> entries = <Remote3DModelEntry>[
    Remote3DModelEntry(
      id: 'anat_heart_bp3d',
      title: 'Jantung Manusia (Realistis)',
      subtitle: 'Otot jantung, arteri koroner, vena, katup mitral/trikuspidal/pulmonal, otot papilaris • $credit',
      category: 'Anatomi Realistis',
      url: 'asset://assets/models/anatomy/heart.glb',
      mirrorUrl: '$_src/heart.glb',
    ),
    Remote3DModelEntry(
      id: 'anat_lungs_bp3d',
      title: 'Paru-paru & Trakea (Realistis)',
      subtitle: 'Lobus paru kanan (3) & kiri (2) serta trakea • $credit',
      category: 'Anatomi Realistis',
      url: 'asset://assets/models/anatomy/lungs.glb',
      mirrorUrl: '$_src/lungs.glb',
    ),
    Remote3DModelEntry(
      id: 'anat_brain_bp3d',
      title: 'Otak Manusia per Lobus (Realistis)',
      subtitle: 'Lobus frontal, parietal, temporal, oksipital, insula, serebelum, batang otak, ventrikel • $credit',
      category: 'Anatomi Realistis',
      url: 'asset://assets/models/anatomy/brain.glb',
      mirrorUrl: '$_src/brain.glb',
    ),
    Remote3DModelEntry(
      id: 'anat_digestive_bp3d',
      title: 'Sistem Pencernaan (Realistis)',
      subtitle: 'Kerongkongan, lambung, hati, kantong empedu, pankreas, duodenum, usus halus & besar • $credit',
      category: 'Anatomi Realistis',
      url: 'asset://assets/models/anatomy/digestive.glb',
      mirrorUrl: '$_src/digestive.glb',
    ),
    Remote3DModelEntry(
      id: 'anat_urinary_bp3d',
      title: 'Ginjal & Kandung Kemih (Realistis)',
      subtitle: 'Sistem ekskresi • $credit',
      category: 'Anatomi Realistis',
      url: 'asset://assets/models/anatomy/urinary.glb',
      mirrorUrl: '$_src/urinary.glb',
    ),
    Remote3DModelEntry(
      id: 'anat_skeleton_bp3d',
      title: 'Rangka Manusia Lengkap (Realistis)',
      subtitle: '27 kelompok tulang: tengkorak, tulang belakang, rusuk, anggota gerak • $credit',
      category: 'Anatomi Realistis',
      url: 'asset://assets/models/anatomy/skeleton.glb',
      mirrorUrl: '$_src/skeleton.glb',
    ),
  ];

  /// nama asli (huruf kecil) → [nama Indonesia, fungsi singkat]
  static const Map<String, List<String>> _parts = <String, List<String>>{
    // otak
    'төбе бөлігі': ['Lobus parietal', 'Mengolah rangsang sentuhan, suhu, nyeri, dan posisi tubuh.'],
    'ішкі құрылымдар': ['Struktur dalam (talamus & ganglia basal)', 'Talamus meneruskan sinyal indra; ganglia basal mengatur gerak.'],
    'ми бағаны': ['Batang otak', 'Mengatur napas, denyut jantung, dan refleks; jalur saraf ke sumsum tulang belakang.'],
    'маңдай бөлігі': ['Lobus frontal', 'Berpikir, merencanakan, kepribadian, bicara (area Broca), dan gerak sadar.'],
    'мишық': ['Otak kecil (serebelum)', 'Mengatur keseimbangan dan koordinasi gerak.'],
    'аралшық': ['Insula', 'Kesadaran tubuh, rasa (pengecap), dan emosi.'],
    'ми қарыншалары': ['Ventrikel otak', 'Rongga berisi cairan serebrospinal yang melindungi otak.'],
    'самай бөлігі': ['Lobus temporal', 'Pendengaran, memori, dan pemahaman bahasa (area Wernicke).'],
    'шүйде бөлігі': ['Lobus oksipital', 'Pusat penglihatan.'],
    'басқа бөліктер': ['Bagian lain', 'Struktur pendukung lainnya.'],
    // pencernaan
    'өңеш': ['Kerongkongan (esofagus)', 'Mendorong makanan ke lambung dengan gerak peristaltik.'],
    'асқазан': ['Lambung', 'Mencerna protein dengan pepsin & HCl; menyimpan makanan sementara.'],
    'бауыр': ['Hati', 'Menghasilkan empedu, menetralkan racun, menyimpan glikogen.'],
    'өт қабы': ['Kantong empedu', 'Menyimpan empedu untuk mengemulsi lemak.'],
    'ұйқы безі': ['Pankreas', 'Menghasilkan enzim pencernaan (amilase, tripsin, lipase) dan hormon insulin.'],
    'он екі елі ішек': ['Usus dua belas jari (duodenum)', 'Tempat bercampurnya empedu & getah pankreas dengan makanan.'],
    'аш ішек': ['Usus halus', 'Pencernaan kimiawi akhir dan penyerapan sari makanan oleh vili.'],
    'тоқ ішек': ['Usus besar', 'Menyerap air & mineral, membentuk feses.'],
    // jantung
    'жүрек веналары': ['Vena jantung', 'Mengalirkan darah miskin O₂ dari otot jantung.'],
    'тәждік (коронарлық) артериялар': ['Arteri koroner', 'Memberi darah kaya O₂ untuk otot jantung sendiri.'],
    'емізікше бұлшықеттер': ['Otot papilaris', 'Menarik tali katup agar katup tidak terbalik saat sistol.'],
    'митрал (қос жармалы) қақпақша': ['Katup mitral (bikuspidal)', 'Antara serambi kiri dan bilik kiri; mencegah darah kembali.'],
    'үш жармалы қақпақша': ['Katup trikuspidal', 'Antara serambi kanan dan bilik kanan.'],
    'жүрек бұлшықеті (қабырғасы)': ['Otot jantung (miokardium)', 'Dinding jantung yang berkontraksi memompa darah.'],
    'өкпе бағанасының қақпақшасы': ['Katup pulmonal', 'Antara bilik kanan dan arteri pulmonalis.'],
    // paru-paru
    'оң өкпе: ортаңғы бөлік': ['Paru kanan: lobus tengah', 'Tempat pertukaran gas di alveolus.'],
    'оң өкпе: төменгі бөлік': ['Paru kanan: lobus bawah', 'Tempat pertukaran gas di alveolus.'],
    'оң өкпе: жоғарғы бөлік': ['Paru kanan: lobus atas', 'Tempat pertukaran gas di alveolus.'],
    'сол өкпе: төменгі бөлік': ['Paru kiri: lobus bawah', 'Paru kiri hanya 2 lobus karena memberi ruang untuk jantung.'],
    'сол өкпе: жоғарғы бөлік': ['Paru kiri: lobus atas', 'Paru kiri hanya 2 lobus karena memberi ruang untuk jantung.'],
    'кеңірдек': ['Trakea (batang tenggorok)', 'Saluran udara bercincin tulang rawan menuju bronkus.'],
    // ginjal
    'бүйрек': ['Ginjal', 'Menyaring darah membentuk urin (nefron: filtrasi, reabsorpsi, augmentasi).'],
    'қуық': ['Kandung kemih', 'Menampung urin sementara sebelum dikeluarkan.'],
    // rangka
    'өкше сүйегі': ['Tulang tumit (kalkaneus)', 'Menumpu berat badan saat berdiri.'],
    'қол саусақтарының сүйектері': ['Tulang jari tangan (falang)', 'Tulang pipa pendek penyusun jari.'],
    'кеуде омыртқалары': ['Ruas tulang belakang dada (torakal)', '12 ruas tempat melekatnya tulang rusuk.'],
    'омыртқааралық дискілер': ['Cakram antarruas', 'Tulang rawan peredam guncangan di antara ruas tulang belakang.'],
    'тізе тобығы': ['Tempurung lutut (patela)', 'Melindungi sendi lutut.'],
    'тобық (асық) сүйегі': ['Tulang loncat (talus)', 'Menghubungkan tungkai bawah dengan kaki.'],
    'шыбық сүйек': ['Tulang betis (fibula)', 'Tulang kecil di sisi luar tungkai bawah.'],
    'аяқ саусақтарының сүйектері': ['Tulang jari kaki (falang)', 'Membantu keseimbangan saat berjalan.'],
    'бас сүйек': ['Tengkorak', 'Melindungi otak dan membentuk wajah.'],
    'сегізкөз': ['Tulang kelangkang (sakrum)', '5 ruas yang menyatu, bagian dari panggul.'],
    'жауырын': ['Tulang belikat (skapula)', 'Tempat melekat otot bahu dan lengan.'],
    'қабырғалар': ['Tulang rusuk', '12 pasang, melindungi jantung dan paru-paru.'],
    'қабырға шеміршектері': ['Tulang rawan rusuk', 'Menghubungkan rusuk ke tulang dada agar dada lentur saat bernapas.'],
    'төс сүйегі': ['Tulang dada (sternum)', 'Tempat bertemunya tulang rusuk di depan.'],
    'білезік сүйектері': ['Tulang pergelangan tangan (karpal)', '8 tulang pendek.'],
    'асықты жілік': ['Tulang kering (tibia)', 'Tulang pipa utama tungkai bawah.'],
    'алақан сүйектері': ['Tulang telapak tangan (metakarpal)', '5 tulang pipa pendek.'],
    'ортан жілік': ['Tulang paha (femur)', 'Tulang terpanjang dan terkuat di tubuh.'],
    'аяқ басының сүйектері': ['Tulang pergelangan kaki (tarsal)', '7 tulang pendek.'],
    'астыңғы жақ сүйегі': ['Rahang bawah (mandibula)', 'Satu-satunya tulang tengkorak yang dapat digerakkan.'],
    'басқа сүйектер': ['Tulang lainnya', 'Tulang leher, pinggang, dll.'],
    'шынтақ сүйек': ['Tulang hasta (ulna)', 'Tulang lengan bawah sisi kelingking.'],
    'кәрі жілік': ['Tulang pengumpil (radius)', 'Tulang lengan bawah sisi ibu jari.'],
    'бұғана': ['Tulang selangka (klavikula)', 'Menghubungkan bahu dengan tulang dada.'],
    'тоқпан жілік': ['Tulang lengan atas (humerus)', 'Tulang pipa lengan atas.'],
    'жамбас сүйегі': ['Tulang panggul (pelvis)', 'Menopang tubuh bagian atas dan melindungi organ panggul.'],
    'табан сүйектері': ['Tulang telapak kaki (metatarsal)', '5 tulang pipa pendek.'],
  };

  /// Terjemahkan nama bagian model BodyParts3D (Kazakh) ke bahasa Indonesia.
  /// Aman dipanggil untuk model apa pun: bagian yang tidak dikenali dibiarkan.
  static int localize(Object3DElement model) {
    int hit = 0;
    for (final SubComponent3D c in model.components) {
      String key = c.name.value.trim().toLowerCase();
      // parser bisa menambahkan " (material)" di belakang nama
      final int paren = key.indexOf(' (');
      List<String>? tr = _parts[key];
      if (tr == null && paren > 0) {
        tr = _parts[key.substring(0, paren)];
      }
      if (tr == null) continue;
      c.name.value = tr[0];
      c.roleDescription.value = tr[1];
      hit++;
    }
    if (hit > 0) {
      model.subtitle.value = model.subtitle.value.contains('BodyParts3D') ? model.subtitle.value : '${model.subtitle.value} • $credit'.trim();
    }
    return hit;
  }

  static Remote3DModelEntry? byId(String id) {
    for (final Remote3DModelEntry e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }
}
