// ============================================================================
// LAB BAHASA INGGRIS — ISI MATERI (SMA kelas 10–11, Kurikulum Merdeka)
// Kosakata bertema · teks bacaan & simakan · ungkapan & dialog · susun kalimat
// Semua teks ditulis khusus untuk aplikasi ini.
// ============================================================================

import 'english_vocab_extra.dart';

class EnWord {
  final String word;
  final String pos; // part of speech
  final String ipa;
  final String meaning;
  final String example;
  final String emoji;

  /// Gambar dari paket JSON ("assets/x.png" atau URL) — null = pakai emoji.
  final String? image;
  const EnWord(this.word, this.pos, this.ipa, this.meaning, this.example, this.emoji, {this.image});
}

class EnTheme {
  final String id, title, titleId, emoji;
  final List<EnWord> words;

  /// Mode/game yang diizinkan paket JSON (kosong = semua).
  final List<String> games;
  const EnTheme(this.id, this.title, this.titleId, this.emoji, this.words, {this.games = const []});
  bool allows(String g) => games.isEmpty || games.contains(g);
}

class EnQuestion {
  final String q;
  final List<String> options;
  final int answer;
  final String why;
  const EnQuestion(this.q, this.options, this.answer, this.why);
}

class EnText {
  final String id, title, genre, genreId, emoji;
  final String purpose;
  /// paragraf; tiap paragraf diberi label struktur teks (mis. "Orientation").
  final List<List<String>> parts; // [label, isi]
  final Map<String, String> glossary;
  final List<EnQuestion> questions;
  const EnText({required this.id, required this.title, required this.genre, required this.genreId, required this.emoji, required this.purpose, required this.parts, required this.glossary, required this.questions});

  String get fullText => parts.map((p) => p[1]).join('\n\n');
}

class EnLine {
  final String speaker; // 'A' / 'B'
  final String text;
  const EnLine(this.speaker, this.text);
}

class EnExpression {
  final String id, title, titleId, emoji;
  final List<List<String>> phrases; // [kategori, frasa]
  final String roleA, roleB, situation;
  final List<EnLine> dialog;
  const EnExpression({required this.id, required this.title, required this.titleId, required this.emoji, required this.phrases, required this.roleA, required this.roleB, required this.situation, required this.dialog});
}

class EnBuildItem {
  final String topic;
  final String sentence; // jawaban benar
  final String hintId; // arti bahasa Indonesia
  final List<String> alsoAccept;
  const EnBuildItem(this.topic, this.sentence, this.hintId, [this.alsoAccept = const <String>[]]);
  List<String> get tiles => sentence.replaceAll(RegExp(r'[.?!,]'), '').split(' ');
  String get end => sentence.endsWith('?') ? '?' : (sentence.endsWith('!') ? '!' : '.');
}

class EnPassiveItem {
  final String active, passive, tenseId, note;
  const EnPassiveItem(this.active, this.passive, this.tenseId, this.note);
}

class EnglishLabData {
  /// Semua tema kosakata (dasar + tambahan bergambar).
  static List<EnTheme> get allThemes => <EnTheme>[...EnglishVocabExtra.themes, ...themes];

  // --------------------------------------------------------------------------
  // KOSAKATA
  // --------------------------------------------------------------------------
  static const List<EnTheme> themes = [
    EnTheme('daily', 'Daily Activities', 'Kegiatan sehari-hari', '⏰', [
      EnWord('wake up', 'phrasal verb', '/weɪk ʌp/', 'bangun tidur', 'I wake up at five every morning.', '⏰'),
      EnWord('take a shower', 'phrase', '/teɪk ə ˈʃaʊə/', 'mandi', 'She takes a shower before breakfast.', '🚿'),
      EnWord('have breakfast', 'phrase', '/hæv ˈbrekfəst/', 'sarapan', 'We have breakfast together at 6.30.', '🍳'),
      EnWord('brush teeth', 'phrase', '/brʌʃ tiːθ/', 'menggosok gigi', 'Brush your teeth twice a day.', '🪥'),
      EnWord('commute', 'verb', '/kəˈmjuːt/', 'pergi-pulang (kerja/sekolah)', 'My father commutes to Surabaya by train.', '🚆'),
      EnWord('homework', 'noun', '/ˈhəʊmwɜːk/', 'pekerjaan rumah (PR)', 'I do my homework after dinner.', '📚'),
      EnWord('do the dishes', 'phrase', '/duː ðə ˈdɪʃɪz/', 'mencuci piring', 'It is my turn to do the dishes.', '🍽️'),
      EnWord('sweep', 'verb', '/swiːp/', 'menyapu', 'He sweeps the yard every Sunday.', '🧹'),
      EnWord('take a nap', 'phrase', '/teɪk ə næp/', 'tidur siang', 'Grandma takes a nap after lunch.', '😴'),
      EnWord('go to bed', 'phrase', '/ɡəʊ tə bed/', 'pergi tidur', 'Students should go to bed before ten.', '🛏️'),
    ]),
    EnTheme('people', 'Describing People', 'Mendeskripsikan orang', '🧑', [
      EnWord('generous', 'adjective', '/ˈdʒenərəs/', 'murah hati, dermawan', 'My uncle is generous; he often helps his neighbours.', '🎁'),
      EnWord('diligent', 'adjective', '/ˈdɪlɪdʒənt/', 'rajin', 'Sari is a diligent student who never misses class.', '📝'),
      EnWord('humble', 'adjective', '/ˈhʌmbl/', 'rendah hati', 'Although he is famous, he stays humble.', '🙏'),
      EnWord('curly', 'adjective', '/ˈkɜːli/', 'keriting', 'She has long curly hair.', '👩‍🦱'),
      EnWord('slim', 'adjective', '/slɪm/', 'ramping', 'The athlete is tall and slim.', '🧍'),
      EnWord('friendly', 'adjective', '/ˈfrendli/', 'ramah', 'The people in my village are very friendly.', '😊'),
      EnWord('confident', 'adjective', '/ˈkɒnfɪdənt/', 'percaya diri', 'Be confident when you speak in front of the class.', '💪'),
      EnWord('honest', 'adjective', '/ˈɒnɪst/', 'jujur', 'An honest person always tells the truth.', '🤝'),
      EnWord('patient', 'adjective', '/ˈpeɪʃnt/', 'sabar', 'Our teacher is patient with every student.', '🧘'),
      EnWord('cheerful', 'adjective', '/ˈtʃɪəfl/', 'periang', 'My little sister is always cheerful.', '😄'),
    ]),
    EnTheme('jobs', 'Jobs & Professions', 'Pekerjaan & profesi', '👩‍⚕️', [
      EnWord('farmer', 'noun', '/ˈfɑːmə/', 'petani', 'The farmer plants rice in the rainy season.', '👨‍🌾'),
      EnWord('fisherman', 'noun', '/ˈfɪʃəmən/', 'nelayan', 'The fisherman goes to sea before dawn.', '🎣'),
      EnWord('nurse', 'noun', '/nɜːs/', 'perawat', 'The nurse checks the patient’s temperature.', '👩‍⚕️'),
      EnWord('engineer', 'noun', '/ˌendʒɪˈnɪə/', 'insinyur', 'An engineer designed this bridge.', '👷'),
      EnWord('architect', 'noun', '/ˈɑːkɪtekt/', 'arsitek', 'The architect draws the plan of the house.', '📐'),
      EnWord('journalist', 'noun', '/ˈdʒɜːnəlɪst/', 'wartawan', 'A journalist writes news for the newspaper.', '📰'),
      EnWord('pilot', 'noun', '/ˈpaɪlət/', 'pilot', 'The pilot flies the plane to Bali.', '✈️'),
      EnWord('chef', 'noun', '/ʃef/', 'koki', 'The chef cooks delicious rendang.', '👨‍🍳'),
      EnWord('programmer', 'noun', '/ˈprəʊɡræmə/', 'pemrogram', 'A programmer writes code for apps.', '💻'),
      EnWord('entrepreneur', 'noun', '/ˌɒntrəprəˈnɜː/', 'wirausahawan', 'She became an entrepreneur selling batik online.', '🛍️'),
    ]),
    EnTheme('environment', 'Environment', 'Lingkungan hidup', '🌳', [
      EnWord('pollution', 'noun', '/pəˈluːʃn/', 'polusi, pencemaran', 'Air pollution is a serious problem in big cities.', '🏭'),
      EnWord('recycle', 'verb', '/ˌriːˈsaɪkl/', 'mendaur ulang', 'We recycle plastic bottles at school.', '♻️'),
      EnWord('deforestation', 'noun', '/diːˌfɒrɪˈsteɪʃn/', 'penggundulan hutan', 'Deforestation destroys the home of orangutans.', '🪓'),
      EnWord('flood', 'noun', '/flʌd/', 'banjir', 'The flood damaged many houses.', '🌊'),
      EnWord('drought', 'noun', '/draʊt/', 'kekeringan', 'The long drought made the rice fields dry.', '🏜️'),
      EnWord('reduce', 'verb', '/rɪˈdjuːs/', 'mengurangi', 'Reduce the use of plastic bags.', '📉'),
      EnWord('renewable', 'adjective', '/rɪˈnjuːəbl/', 'terbarukan', 'Solar power is a renewable energy source.', '☀️'),
      EnWord('waste', 'noun', '/weɪst/', 'sampah, limbah', 'Do not throw waste into the river.', '🗑️'),
      EnWord('endangered', 'adjective', '/ɪnˈdeɪndʒəd/', 'terancam punah', 'The Javan rhino is an endangered animal.', '🦏'),
      EnWord('global warming', 'noun', '/ˌɡləʊbl ˈwɔːmɪŋ/', 'pemanasan global', 'Global warming makes the ice melt.', '🌡️'),
    ]),
    EnTheme('tech', 'Technology', 'Teknologi', '📱', [
      EnWord('device', 'noun', '/dɪˈvaɪs/', 'perangkat', 'A smartphone is a useful device.', '📱'),
      EnWord('download', 'verb', '/ˌdaʊnˈləʊd/', 'mengunduh', 'Download the file before class.', '⬇️'),
      EnWord('upload', 'verb', '/ˌʌpˈləʊd/', 'mengunggah', 'She uploaded her video to the school website.', '⬆️'),
      EnWord('password', 'noun', '/ˈpɑːswɜːd/', 'kata sandi', 'Never share your password with anyone.', '🔑'),
      EnWord('battery', 'noun', '/ˈbætri/', 'baterai', 'My phone battery is almost empty.', '🔋'),
      EnWord('screen', 'noun', '/skriːn/', 'layar', 'Do not look at the screen for too long.', '🖥️'),
      EnWord('hoax', 'noun', '/həʊks/', 'berita bohong', 'Check the source so you do not spread a hoax.', '🚫'),
      EnWord('artificial intelligence', 'noun', '/ˌɑːtɪfɪʃl ɪnˈtelɪdʒəns/', 'kecerdasan buatan', 'Artificial intelligence can translate languages.', '🤖'),
      EnWord('robot', 'noun', '/ˈrəʊbɒt/', 'robot', 'The robot helps workers in the factory.', '🦾'),
      EnWord('printer', 'noun', '/ˈprɪntə/', 'pencetak', 'The printer in the library is broken.', '🖨️'),
    ]),
    EnTheme('tourism', 'Places & Tourism', 'Tempat & pariwisata', '🏝️', [
      EnWord('temple', 'noun', '/ˈtempl/', 'candi, kuil', 'Borobudur is the largest Buddhist temple in the world.', '🛕'),
      EnWord('beach', 'noun', '/biːtʃ/', 'pantai', 'Kuta Beach is famous for its sunset.', '🏖️'),
      EnWord('waterfall', 'noun', '/ˈwɔːtəfɔːl/', 'air terjun', 'We swam under the waterfall.', '💧'),
      EnWord('volcano', 'noun', '/vɒlˈkeɪnəʊ/', 'gunung berapi', 'Mount Bromo is an active volcano.', '🌋'),
      EnWord('museum', 'noun', '/mjuˈziːəm/', 'museum', 'The museum keeps old weapons and coins.', '🏛️'),
      EnWord('souvenir', 'noun', '/ˌsuːvəˈnɪə/', 'cendera mata', 'I bought a batik souvenir for my mother.', '🎁'),
      EnWord('ticket', 'noun', '/ˈtɪkɪt/', 'tiket', 'How much is the entrance ticket?', '🎫'),
      EnWord('island', 'noun', '/ˈaɪlənd/', 'pulau', 'Indonesia has more than seventeen thousand islands.', '🏝️'),
      EnWord('scenery', 'noun', '/ˈsiːnəri/', 'pemandangan', 'The scenery from the hill is breathtaking.', '🏞️'),
      EnWord('tourist', 'noun', '/ˈtʊərɪst/', 'wisatawan', 'Many tourists visit Lake Toba every year.', '🧳'),
    ]),
    EnTheme('health', 'Health', 'Kesehatan', '🩺', [
      EnWord('fever', 'noun', '/ˈfiːvə/', 'demam', 'He stayed at home because he had a fever.', '🤒'),
      EnWord('cough', 'noun', '/kɒf/', 'batuk', 'Cover your mouth when you cough.', '😷'),
      EnWord('headache', 'noun', '/ˈhedeɪk/', 'sakit kepala', 'I have a headache because I slept late.', '🤕'),
      EnWord('medicine', 'noun', '/ˈmedsn/', 'obat', 'Take the medicine three times a day.', '💊'),
      EnWord('healthy', 'adjective', '/ˈhelθi/', 'sehat', 'Eating vegetables keeps you healthy.', '🥦'),
      EnWord('exercise', 'noun', '/ˈeksəsaɪz/', 'olahraga, latihan', 'Do some exercise every morning.', '🏃'),
      EnWord('injury', 'noun', '/ˈɪndʒəri/', 'cedera', 'The player got an injury on his knee.', '🩹'),
      EnWord('appointment', 'noun', '/əˈpɔɪntmənt/', 'janji temu', 'I have an appointment with the dentist.', '📅'),
      EnWord('recover', 'verb', '/rɪˈkʌvə/', 'pulih', 'I hope you recover soon.', '💚'),
      EnWord('nutrition', 'noun', '/njuˈtrɪʃn/', 'gizi', 'Good nutrition is important for growing teenagers.', '🍎'),
    ]),
    EnTheme('feelings', 'Feelings', 'Perasaan', '😊', [
      EnWord('happy', 'adjective', '/ˈhæpi/', 'senang', 'I am happy to see you again.', '😊'),
      EnWord('nervous', 'adjective', '/ˈnɜːvəs/', 'gugup', 'She was nervous before the speech contest.', '😬'),
      EnWord('proud', 'adjective', '/praʊd/', 'bangga', 'My parents are proud of my achievement.', '🏆'),
      EnWord('disappointed', 'adjective', '/ˌdɪsəˈpɔɪntɪd/', 'kecewa', 'He was disappointed with the result.', '😞'),
      EnWord('grateful', 'adjective', '/ˈɡreɪtfl/', 'bersyukur, berterima kasih', 'I am grateful for your help.', '🙏'),
      EnWord('angry', 'adjective', '/ˈæŋɡri/', 'marah', 'Do not make decisions when you are angry.', '😠'),
      EnWord('surprised', 'adjective', '/səˈpraɪzd/', 'terkejut', 'We were surprised by the birthday party.', '😲'),
      EnWord('bored', 'adjective', '/bɔːd/', 'bosan', 'I feel bored when I have nothing to do.', '🥱'),
      EnWord('worried', 'adjective', '/ˈwʌrid/', 'khawatir', 'Mother is worried because it is raining hard.', '😟'),
      EnWord('excited', 'adjective', '/ɪkˈsaɪtɪd/', 'bersemangat, antusias', 'The students are excited about the field trip.', '🤩'),
    ]),
  ];

  // --------------------------------------------------------------------------
  // BACAAN & SIMAKAN
  // --------------------------------------------------------------------------
  static const List<EnText> texts = [
    EnText(
      id: 'borobudur',
      title: 'Borobudur Temple',
      genre: 'Descriptive Text',
      genreId: 'Teks deskriptif',
      emoji: '🛕',
      purpose: 'Menggambarkan ciri-ciri suatu tempat, orang, atau benda secara khusus.',
      parts: [
        ['Identification', 'Borobudur is a ninth-century Buddhist temple in Magelang, Central Java. It is the largest Buddhist temple in the world, and UNESCO listed it as a World Heritage Site in 1991.'],
        ['Description', 'The temple is built from about two million blocks of andesite stone. It has nine stacked platforms: six square ones and three round ones on top. A large stupa crowns the centre of the highest platform.'],
        ['Description', 'The walls are decorated with 2,672 relief panels that tell stories about daily life and the teachings of Buddha. There are also 504 statues of Buddha. Many of them sit inside small bell-shaped stupas with holes in their walls.'],
        ['Description', 'Visitors usually walk around each level clockwise while climbing to the top. Many people come early in the morning to watch the sunrise over the green hills and the volcanoes around the temple.'],
      ],
      glossary: {'heritage': 'warisan', 'stacked': 'bertumpuk', 'crowns': 'memahkotai', 'relief': 'pahatan timbul', 'clockwise': 'searah jarum jam', 'sunrise': 'matahari terbit'},
      questions: [
        EnQuestion('What is the text mainly about?', ['The history of Buddhism', 'The description of Borobudur Temple', 'How to travel to Magelang', 'The volcanoes in Central Java'], 1, 'Seluruh paragraf menggambarkan ciri-ciri Candi Borobudur.'),
        EnQuestion('How many round platforms does the temple have?', ['Two', 'Three', 'Six', 'Nine'], 1, '“six square ones and three round ones on top”.'),
        EnQuestion('What do the relief panels tell?', ['The building process', 'Stories of daily life and Buddha’s teachings', 'The names of the kings', 'Rules for visitors'], 1, 'Paragraf 3 kalimat pertama.'),
        EnQuestion('The word “crowns” in paragraph 2 is closest in meaning to …', ['destroys', 'sits on top of', 'surrounds', 'supports from below'], 1, 'Stupa besar berada di puncak (memahkotai) bagian tengah.'),
        EnQuestion('Why do many people come early in the morning?', ['To avoid the ticket fee', 'To watch the sunrise', 'To pray inside the stupas', 'Because the temple closes at noon'], 1, 'Paragraf terakhir.'),
      ],
    ),
    EnText(
      id: 'holiday_bromo',
      title: 'My Trip to Mount Bromo',
      genre: 'Recount Text',
      genreId: 'Teks recount',
      emoji: '🌋',
      purpose: 'Menceritakan kembali pengalaman atau peristiwa di masa lalu secara berurutan.',
      parts: [
        ['Orientation', 'Last holiday, my family and I went to Mount Bromo in East Java. We left Surabaya on Friday evening and stayed at a small guest house in Cemoro Lawang.'],
        ['Event 1', 'At three in the morning, we woke up and wore our thickest jackets because the air was very cold. A jeep took us to Penanjakan hill. We waited there with hundreds of other tourists.'],
        ['Event 2', 'When the sun finally rose, the sky turned orange and pink. Mount Bromo, Mount Batok and Mount Semeru appeared above a sea of fog. Everybody took pictures. It was the most beautiful view I had ever seen.'],
        ['Event 3', 'After that, we crossed the sea of sand and rode horses to the foot of the crater. We climbed about two hundred and fifty steps and looked down into the smoking crater.'],
        ['Reorientation', 'We went home in the afternoon. I was very tired, but I was happy. I hope I can visit Bromo again someday.'],
      ],
      glossary: {'guest house': 'penginapan', 'thickest': 'paling tebal', 'fog': 'kabut', 'crater': 'kawah', 'foot': 'kaki (gunung)', 'someday': 'suatu hari nanti'},
      questions: [
        EnQuestion('What is the purpose of the text?', ['To describe Mount Bromo', 'To retell the writer’s experience', 'To persuade readers to travel', 'To explain how volcanoes form'], 1, 'Recount menceritakan pengalaman masa lalu.'),
        EnQuestion('Why did they wear thick jackets?', ['It was raining', 'The air was very cold', 'They rode horses', 'It was a dress code'], 1, 'Paragraf 2.'),
        EnQuestion('Which mountains appeared above the fog?', ['Bromo, Batok and Semeru', 'Merapi and Merbabu', 'Rinjani and Agung', 'Bromo and Arjuno'], 0, 'Paragraf 3.'),
        EnQuestion('In “the most beautiful view I had ever seen”, the verb “had seen” is in the …', ['simple past', 'past perfect', 'present perfect', 'past continuous'], 1, 'had + V3 = past perfect.'),
        EnQuestion('The last paragraph is called …', ['orientation', 'complication', 'reorientation', 'resolution'], 2, 'Penutup recount berisi kesan pribadi = reorientation.'),
      ],
    ),
    EnText(
      id: 'malin_kundang',
      title: 'Malin Kundang',
      genre: 'Narrative Text',
      genreId: 'Teks naratif (legenda)',
      emoji: '⛵',
      purpose: 'Menghibur pembaca dengan cerita yang memiliki konflik dan pesan moral.',
      parts: [
        ['Orientation', 'Long ago, on the coast of West Sumatra, there lived a poor widow and her only son, Malin Kundang. They lived happily although their life was hard.'],
        ['Complication', 'When Malin grew up, he left his village to work on a merchant ship. Years later, he became rich and married a beautiful woman. One day, his big ship anchored at his old village. His mother ran to the harbour and hugged him. However, Malin felt ashamed of his poor, old mother in front of his wife. He pushed her away and said, “I don’t know you, old woman!”'],
        ['Resolution', 'His mother was heartbroken. She prayed, “If he is really my son, punish him.” Soon a storm came and destroyed the ship. Malin’s body slowly turned into stone.'],
        ['Coda', 'People believe that a rock on Air Manis Beach is Malin Kundang. The story teaches us to respect and love our parents.'],
      ],
      glossary: {'widow': 'janda', 'merchant ship': 'kapal dagang', 'anchored': 'berlabuh', 'ashamed': 'malu', 'heartbroken': 'patah hati', 'turned into': 'berubah menjadi'},
      questions: [
        EnQuestion('Where did the story happen?', ['East Java', 'West Sumatra', 'South Sulawesi', 'Bali'], 1, 'Orientation.'),
        EnQuestion('Why did Malin push his mother away?', ['She was angry', 'He was ashamed of her', 'She asked for money', 'He did not hear her'], 1, '“Malin felt ashamed of his poor, old mother”.'),
        EnQuestion('What is the complication of the story?', ['Malin left his village', 'Malin refused to admit his mother', 'The storm destroyed the ship', 'Malin married a rich woman'], 1, 'Puncak masalah: Malin menyangkal ibunya.'),
        EnQuestion('What is the moral value?', ['Work hard to become rich', 'Respect and love your parents', 'Never travel by ship', 'Marry a beautiful person'], 1, 'Coda.'),
        EnQuestion('“His big ship anchored at his old village.” The word “anchored” means …', ['sank', 'stopped and stayed', 'sailed away', 'was repaired'], 1, 'anchor = berlabuh.'),
      ],
    ),
    EnText(
      id: 'komodo',
      title: 'Komodo Dragons',
      genre: 'Report Text',
      genreId: 'Teks laporan (report)',
      emoji: '🦎',
      purpose: 'Menyajikan informasi umum tentang sesuatu secara ilmiah dan objektif.',
      parts: [
        ['General classification', 'The Komodo dragon is the largest living lizard in the world. It lives only on a few islands in East Nusa Tenggara, such as Komodo, Rinca and Flores.'],
        ['Description: body', 'An adult Komodo dragon can grow up to three metres long and weigh more than seventy kilograms. It has rough grey skin, a long strong tail, sharp claws and a yellow forked tongue.'],
        ['Description: behaviour', 'Komodo dragons are carnivores. They eat deer, wild pigs and buffalo. They use their tongue to smell food from several kilometres away. Their bite contains venom that weakens the prey.'],
        ['Description: conservation', 'Today, Komodo dragons are an endangered species. The government protects them in Komodo National Park, which became a UNESCO World Heritage Site in 1991.'],
      ],
      glossary: {'lizard': 'kadal', 'claws': 'cakar', 'forked': 'bercabang', 'carnivores': 'pemakan daging', 'venom': 'bisa (racun)', 'prey': 'mangsa'},
      questions: [
        EnQuestion('What is the text about?', ['A trip to Flores', 'General information about Komodo dragons', 'How to protect pets', 'The story of a dragon'], 1, 'Report = informasi umum.'),
        EnQuestion('How do Komodo dragons find food?', ['By using their eyes', 'By smelling with their tongue', 'By hearing', 'By following other animals'], 1, 'Paragraf 3.'),
        EnQuestion('“Their bite contains venom that weakens the prey.” The word “prey” refers to …', ['the dragons', 'the animals they hunt', 'the tourists', 'the islands'], 1, 'Prey = hewan yang diburu.'),
        EnQuestion('Which statement is TRUE?', ['They live all over Indonesia', 'They are herbivores', 'They are endangered', 'They are small lizards'], 2, 'Paragraf 4.'),
      ],
    ),
    EnText(
      id: 'nasi_goreng',
      title: 'How to Make Fried Rice',
      genre: 'Procedure Text',
      genreId: 'Teks prosedur',
      emoji: '🍳',
      purpose: 'Memberi petunjuk cara melakukan atau membuat sesuatu melalui langkah berurutan.',
      parts: [
        ['Goal', 'Fried rice is a simple and delicious dish. Here is how to make it for two people.'],
        ['Materials', 'You need two plates of cooked rice, two eggs, three cloves of garlic, four shallots, two chillies, two tablespoons of sweet soy sauce, salt and cooking oil.'],
        ['Steps', 'First, slice the garlic, shallots and chillies. Next, heat the oil in a frying pan and fry the sliced spices until they smell good. Then, push them aside, crack the eggs into the pan and scramble them.'],
        ['Steps', 'After that, add the rice and stir everything well. Pour in the sweet soy sauce and add some salt. Stir for about three minutes. Finally, serve the fried rice on a plate with slices of cucumber and crackers.'],
      ],
      glossary: {'cloves': 'siung', 'shallots': 'bawang merah', 'slice': 'mengiris', 'crack': 'memecahkan (telur)', 'scramble': 'mengorak-arik', 'stir': 'mengaduk'},
      questions: [
        EnQuestion('What is the purpose of the text?', ['To describe fried rice', 'To tell how to make fried rice', 'To tell a story about cooking', 'To compare two dishes'], 1, 'Teks prosedur.'),
        EnQuestion('What should you do right after frying the spices?', ['Add the rice', 'Crack and scramble the eggs', 'Serve the rice', 'Slice the chillies'], 1, 'Urutan: then … crack the eggs.'),
        EnQuestion('Which word shows the last step?', ['First', 'Next', 'Then', 'Finally'], 3, 'Kata penghubung urutan.'),
        EnQuestion('Most sentences in the steps use …', ['past tense', 'imperative sentences', 'passive voice', 'questions'], 1, 'Kalimat perintah: slice, heat, add, stir.'),
      ],
    ),
    EnText(
      id: 'plastic',
      title: 'We Must Reduce Plastic Waste',
      genre: 'Analytical Exposition',
      genreId: 'Teks eksposisi analitis',
      emoji: '♻️',
      purpose: 'Meyakinkan pembaca bahwa suatu pendapat benar dengan argumen dan bukti.',
      parts: [
        ['Thesis', 'Indonesia produces millions of tonnes of plastic waste every year, and much of it ends up in rivers and the sea. I believe that every student must reduce the use of single-use plastic.'],
        ['Argument 1', 'Firstly, plastic takes hundreds of years to break down. A plastic bag that we use for only ten minutes can stay in the environment for centuries.'],
        ['Argument 2', 'Secondly, plastic harms animals. Turtles often mistake plastic bags for jellyfish and eat them. Tiny pieces of plastic, called microplastics, have even been found in the fish that we eat.'],
        ['Argument 3', 'Thirdly, reducing plastic is easy. We can bring our own water bottle, lunch box and shopping bag. If every student does this, our school can save thousands of plastic items every month.'],
        ['Reiteration', 'Therefore, it is clear that we must act now. Small changes in our daily habits can protect our environment for the next generation.'],
      ],
      glossary: {'single-use': 'sekali pakai', 'break down': 'terurai', 'centuries': 'berabad-abad', 'mistake': 'mengira (keliru)', 'habits': 'kebiasaan', 'generation': 'generasi'},
      questions: [
        EnQuestion('What is the writer’s opinion?', ['Plastic is cheap and useful', 'Students must reduce single-use plastic', 'Turtles like jellyfish', 'Schools should sell plastic bottles'], 1, 'Thesis di paragraf 1.'),
        EnQuestion('Why do turtles eat plastic bags?', ['They are hungry', 'They think the bags are jellyfish', 'Plastic is sweet', 'People feed them'], 1, 'Argument 2.'),
        EnQuestion('What is the function of the last paragraph?', ['To give a new argument', 'To restate the writer’s opinion', 'To tell a story', 'To describe plastic'], 1, 'Reiteration = penegasan ulang.'),
        EnQuestion('“Firstly, secondly, thirdly” are used to …', ['compare ideas', 'order the arguments', 'show contrast', 'give examples'], 1, 'Penanda urutan argumen.'),
      ],
    ),
    EnText(
      id: 'tsunami',
      title: 'How a Tsunami Happens',
      genre: 'Explanation Text',
      genreId: 'Teks eksplanasi',
      emoji: '🌊',
      purpose: 'Menjelaskan proses terjadinya fenomena alam atau sosial.',
      parts: [
        ['General statement', 'A tsunami is a series of huge sea waves. Indonesia often experiences tsunamis because it lies on the Pacific Ring of Fire.'],
        ['Sequence', 'Most tsunamis are caused by earthquakes under the sea. When two plates of the Earth’s crust move suddenly, the sea floor rises or falls. This pushes a large amount of water upward.'],
        ['Sequence', 'In the deep ocean, the waves travel very fast but are not very high. As they reach shallow water near the coast, they slow down and grow taller. Sometimes the sea water near the beach goes back far from the shore before the big wave arrives.'],
        ['Concluding', 'Because of this, people living near the coast should move to higher ground immediately after a strong earthquake or when they see the sea suddenly go back.'],
      ],
      glossary: {'series': 'rangkaian', 'crust': 'kerak (bumi)', 'sea floor': 'dasar laut', 'shallow': 'dangkal', 'shore': 'garis pantai', 'immediately': 'segera'},
      questions: [
        EnQuestion('What mostly causes a tsunami?', ['Strong wind', 'Earthquakes under the sea', 'Heavy rain', 'Ships'], 1, 'Paragraf 2.'),
        EnQuestion('What happens to the waves in shallow water?', ['They disappear', 'They slow down and grow taller', 'They become faster', 'They turn into fog'], 1, 'Paragraf 3.'),
        EnQuestion('What is a warning sign of a tsunami?', ['The sea suddenly goes back', 'The sky turns orange', 'Birds sing', 'The water becomes warm'], 0, 'Paragraf 3–4.'),
        EnQuestion('The text is organised by …', ['orientation–complication–resolution', 'general statement–sequence of explanation', 'thesis–arguments–reiteration', 'goal–materials–steps'], 1, 'Struktur teks eksplanasi.'),
      ],
    ),
  ];

  // --------------------------------------------------------------------------
  // UNGKAPAN & DIALOG
  // --------------------------------------------------------------------------
  static const List<EnExpression> expressions = [
    EnExpression(
      id: 'opinion',
      title: 'Asking & Giving Opinion',
      titleId: 'Meminta & memberi pendapat',
      emoji: '💬',
      phrases: [
        ['Asking', 'What do you think about …?'],
        ['Asking', 'What is your opinion on …?'],
        ['Asking', 'How do you feel about …?'],
        ['Giving', 'I think …'],
        ['Giving', 'In my opinion, …'],
        ['Giving', 'From my point of view, …'],
        ['Agreeing', 'I totally agree with you.'],
        ['Disagreeing', 'I’m afraid I disagree, because …'],
      ],
      roleA: 'Dina',
      roleB: 'Raka',
      situation: 'Dina dan Raka membicarakan rencana sekolah melarang ponsel di kelas.',
      dialog: [
        EnLine('A', 'Raka, have you heard about the new rule? Phones are not allowed in class.'),
        EnLine('B', 'Yes, I have. What do you think about it?'),
        EnLine('A', 'In my opinion, it is a good rule. Many students play games during lessons.'),
        EnLine('B', 'I see your point, but I’m afraid I disagree. We sometimes need phones to search for information.'),
        EnLine('A', 'That’s true. Maybe teachers can allow phones only for learning activities.'),
        EnLine('B', 'I totally agree with you. That sounds fair.'),
      ],
    ),
    EnExpression(
      id: 'suggestion',
      title: 'Suggestion & Offer',
      titleId: 'Saran & tawaran',
      emoji: '💡',
      phrases: [
        ['Suggesting', 'Why don’t you …?'],
        ['Suggesting', 'You should …'],
        ['Suggesting', 'How about …-ing?'],
        ['Offering', 'Can I help you?'],
        ['Offering', 'Would you like …?'],
        ['Accepting', 'Yes, please. That would be great.'],
        ['Refusing', 'No, thank you. I can manage.'],
      ],
      roleA: 'Nisa',
      roleB: 'Bayu',
      situation: 'Bayu terlihat bingung menyiapkan presentasi.',
      dialog: [
        EnLine('A', 'You look worried, Bayu. Can I help you?'),
        EnLine('B', 'Yes, please. I have to give a presentation tomorrow, but I’m very nervous.'),
        EnLine('A', 'Why don’t you practise in front of a mirror tonight?'),
        EnLine('B', 'That’s a good idea. What else should I do?'),
        EnLine('A', 'How about making short notes? They will help you remember the points.'),
        EnLine('B', 'Thanks a lot, Nisa. Would you like to listen to my practice later?'),
        EnLine('A', 'Sure, I’d love to.'),
      ],
    ),
    EnExpression(
      id: 'intention',
      title: 'Expressing Intention',
      titleId: 'Menyatakan niat / rencana',
      emoji: '🎯',
      phrases: [
        ['Asking', 'What are you going to do …?'],
        ['Asking', 'Do you have any plans for …?'],
        ['Stating', 'I’m going to …'],
        ['Stating', 'I intend to …'],
        ['Stating', 'I’m planning to …'],
        ['Stating', 'I would like to …'],
      ],
      roleA: 'Tari',
      roleB: 'Fajar',
      situation: 'Tari dan Fajar membicarakan rencana liburan semester.',
      dialog: [
        EnLine('A', 'The semester holiday is coming. Do you have any plans, Fajar?'),
        EnLine('B', 'Yes. I’m going to visit my grandparents in Lombok.'),
        EnLine('A', 'Wow, that sounds fun! What are you going to do there?'),
        EnLine('B', 'I’m planning to help my grandfather in his rice field and go snorkelling.'),
        EnLine('A', 'Nice. I intend to join an English course during the holiday.'),
        EnLine('B', 'Good for you. I hope your English gets better and better.'),
      ],
    ),
    EnExpression(
      id: 'congrats',
      title: 'Congratulating & Complimenting',
      titleId: 'Memberi selamat & pujian',
      emoji: '🎉',
      phrases: [
        ['Congratulating', 'Congratulations on …!'],
        ['Congratulating', 'I’m happy for you.'],
        ['Complimenting', 'Well done!'],
        ['Complimenting', 'You did a great job.'],
        ['Complimenting', 'What a beautiful …!'],
        ['Responding', 'Thank you. It’s very kind of you to say so.'],
      ],
      roleA: 'Bu Ani (guru)',
      roleB: 'Rizky',
      situation: 'Rizky baru saja menjuarai lomba debat bahasa Inggris tingkat provinsi.',
      dialog: [
        EnLine('A', 'Rizky! Congratulations on winning the debate competition!'),
        EnLine('B', 'Thank you very much, Ma’am. I couldn’t do it without your guidance.'),
        EnLine('A', 'You did a great job. Your arguments were very clear.'),
        EnLine('B', 'It’s very kind of you to say so. I practised every day.'),
        EnLine('A', 'Well done. The whole school is proud of you.'),
      ],
    ),
    EnExpression(
      id: 'sympathy',
      title: 'Expressing Sympathy',
      titleId: 'Menyatakan simpati',
      emoji: '🤗',
      phrases: [
        ['Sympathy', 'I’m sorry to hear that.'],
        ['Sympathy', 'That must be hard for you.'],
        ['Sympathy', 'I know how you feel.'],
        ['Encouraging', 'Don’t worry. Everything will be fine.'],
        ['Encouraging', 'I hope you get well soon.'],
        ['Responding', 'Thank you for your concern.'],
      ],
      roleA: 'Lia',
      roleB: 'Dimas',
      situation: 'Dimas tidak masuk sekolah tiga hari karena sakit.',
      dialog: [
        EnLine('A', 'Hi, Dimas. You were absent for three days. What happened?'),
        EnLine('B', 'I had a high fever, so the doctor told me to rest at home.'),
        EnLine('A', 'I’m sorry to hear that. Do you feel better now?'),
        EnLine('B', 'Yes, a little. But I’m worried about the lessons I missed.'),
        EnLine('A', 'Don’t worry. You can borrow my notes.'),
        EnLine('B', 'Thank you for your concern, Lia. You are a good friend.'),
      ],
    ),
    EnExpression(
      id: 'invitation',
      title: 'Invitation',
      titleId: 'Ajakan / undangan',
      emoji: '✉️',
      phrases: [
        ['Inviting', 'Would you like to come to …?'],
        ['Inviting', 'Let’s …'],
        ['Inviting', 'How about joining us …?'],
        ['Accepting', 'I’d love to. Thank you.'],
        ['Accepting', 'Sure, why not?'],
        ['Declining', 'I’m sorry, I can’t. I have to …'],
      ],
      roleA: 'Rani',
      roleB: 'Andi',
      situation: 'Rani mengajak Andi menghadiri pameran sains sekolah.',
      dialog: [
        EnLine('A', 'Andi, would you like to come to the science fair on Saturday?'),
        EnLine('B', 'I’d love to. What time does it start?'),
        EnLine('A', 'It starts at nine in the morning. How about joining our team to present the robot?'),
        EnLine('B', 'I’m sorry, I can’t join the team. I have to help my mother in the morning.'),
        EnLine('A', 'That’s okay. Just come after you finish.'),
        EnLine('B', 'Sure. See you on Saturday!'),
      ],
    ),
    EnExpression(
      id: 'direction',
      title: 'Asking & Giving Directions',
      titleId: 'Menanyakan & memberi arah',
      emoji: '🧭',
      phrases: [
        ['Asking', 'Excuse me, how can I get to …?'],
        ['Asking', 'Is there a … near here?'],
        ['Giving', 'Go straight ahead.'],
        ['Giving', 'Turn left / right at the …'],
        ['Giving', 'It’s next to / opposite / between …'],
        ['Thanking', 'Thank you for your help.'],
      ],
      roleA: 'Turis',
      roleB: 'Siswa',
      situation: 'Seorang turis asing bertanya arah ke museum kota.',
      dialog: [
        EnLine('A', 'Excuse me, how can I get to the city museum?'),
        EnLine('B', 'Go straight ahead along this road and turn left at the traffic lights.'),
        EnLine('A', 'Turn left at the traffic lights. And then?'),
        EnLine('B', 'Walk about one hundred metres. The museum is opposite the post office.'),
        EnLine('A', 'Is it far from here?'),
        EnLine('B', 'No, it is only a ten-minute walk.'),
        EnLine('A', 'Thank you for your help.'),
        EnLine('B', 'You’re welcome. Enjoy your visit!'),
      ],
    ),
  ];

  // --------------------------------------------------------------------------
  // SUSUN KALIMAT (drag & drop)
  // --------------------------------------------------------------------------
  static const List<EnBuildItem> builder = [
    EnBuildItem('Simple Present', 'She usually goes to school by bike.', 'Dia biasanya pergi ke sekolah naik sepeda.'),
    EnBuildItem('Simple Present', 'Does your brother play football every Sunday?', 'Apakah adikmu bermain sepak bola setiap Minggu?'),
    EnBuildItem('Present Continuous', 'The students are cleaning the classroom now.', 'Para siswa sedang membersihkan kelas sekarang.'),
    EnBuildItem('Present Perfect', 'I have never visited Raja Ampat.', 'Saya belum pernah mengunjungi Raja Ampat.'),
    EnBuildItem('Simple Past', 'We watched the sunrise at Penanjakan yesterday.', 'Kami menonton matahari terbit di Penanjakan kemarin.'),
    EnBuildItem('Simple Past', 'Did you finish your homework last night?', 'Apakah kamu menyelesaikan PR tadi malam?'),
    EnBuildItem('Past Continuous', 'I was reading a novel when the lights went out.', 'Saya sedang membaca novel ketika lampu padam.'),
    EnBuildItem('Past Perfect', 'The train had left before we arrived.', 'Kereta sudah berangkat sebelum kami tiba.'),
    EnBuildItem('Future', 'They are going to plant mangroves next week.', 'Mereka akan menanam bakau minggu depan.'),
    EnBuildItem('Future', 'I will help you with your project.', 'Saya akan membantumu mengerjakan proyek.'),
    EnBuildItem('Passive Voice', 'Borobudur was built in the ninth century.', 'Borobudur dibangun pada abad ke-9.'),
    EnBuildItem('Passive Voice', 'The waste is recycled into new products.', 'Sampah didaur ulang menjadi produk baru.'),
    EnBuildItem('Conditional 1', 'If it rains tomorrow, we will stay at home.', 'Jika besok hujan, kami akan tinggal di rumah.', ['We will stay at home if it rains tomorrow.']),
    EnBuildItem('Conditional 2', 'If I had a lot of money, I would travel around the world.', 'Jika saya punya banyak uang, saya akan berkeliling dunia.', ['I would travel around the world if I had a lot of money.']),
    EnBuildItem('Conditional 3', 'If she had studied harder, she would have passed the test.', 'Seandainya dia belajar lebih giat, dia akan lulus ujian.'),
    EnBuildItem('Reported Speech', 'He said that he was tired.', 'Dia berkata bahwa dia lelah.'),
    EnBuildItem('Question Tag', 'You are a new student, aren’t you?', 'Kamu siswa baru, bukan?'),
    EnBuildItem('Comparison', 'Mount Semeru is higher than Mount Bromo.', 'Gunung Semeru lebih tinggi daripada Gunung Bromo.'),
    EnBuildItem('Comparison', 'Komodo is the largest lizard in the world.', 'Komodo adalah kadal terbesar di dunia.'),
    EnBuildItem('Procedure', 'First, slice the onions into small pieces.', 'Pertama, iris bawang menjadi potongan kecil.'),
  ];

  // --------------------------------------------------------------------------
  // KALIMAT AKTIF → PASIF
  // --------------------------------------------------------------------------
  static const List<EnPassiveItem> passives = [
    EnPassiveItem('The farmers plant rice every year.', 'Rice is planted by the farmers every year.', 'simple_present', 'Simple present: is/are + V3. “Rice” tak terhitung → is.'),
    EnPassiveItem('My mother cooks rendang on Eid.', 'Rendang is cooked by my mother on Eid.', 'simple_present', 'Objek “rendang” menjadi subjek; cooks → is cooked.'),
    EnPassiveItem('The students are cleaning the library.', 'The library is being cleaned by the students.', 'present_continuous', 'Present continuous: is/are being + V3.'),
    EnPassiveItem('Someone has stolen my bicycle.', 'My bicycle has been stolen.', 'present_perfect', 'Pelaku tidak jelas (someone) → “by someone” boleh dihilangkan.'),
    EnPassiveItem('The Dutch built this fort in 1650.', 'This fort was built by the Dutch in 1650.', 'simple_past', 'Simple past: was/were + V3.'),
    EnPassiveItem('The police arrested two thieves.', 'Two thieves were arrested by the police.', 'simple_past', 'Subjek baru jamak (two thieves) → were.'),
    EnPassiveItem('They were repairing the road at that time.', 'The road was being repaired at that time.', 'past_continuous', 'Past continuous: was/were being + V3.'),
    EnPassiveItem('The committee had prepared everything before the guests came.', 'Everything had been prepared by the committee before the guests came.', 'past_perfect', 'Past perfect: had been + V3.'),
    EnPassiveItem('The principal will open the art exhibition.', 'The art exhibition will be opened by the principal.', 'simple_future', 'Future: will be + V3.'),
    EnPassiveItem('We are going to paint the classroom.', 'The classroom is going to be painted.', 'going_to', 'Be going to: is/are going to be + V3. “By us” biasanya dihilangkan.'),
    EnPassiveItem('You must submit the assignment on Monday.', 'The assignment must be submitted on Monday.', 'modal', 'Modal: must/can/should + be + V3.'),
    EnPassiveItem('People speak English in many countries.', 'English is spoken in many countries.', 'simple_present', 'Pelaku umum (people) dihilangkan.'),
  ];
}
