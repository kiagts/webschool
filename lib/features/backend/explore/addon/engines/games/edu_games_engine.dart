// ============================================================================
// ENGINE ADDON: GAME EDUKASI  (engine id: "edu_games")
// Satu engine memuat 20 jenis game. Setiap materi JSON = satu game, dengan
// "type" menentukan jenisnya. Materi "word_list" dimainkan sebagai beberapa
// game sekaligus lewat "play_as" (satu data, banyak game).
// Skor: kunci "<idMateri>" atau "<idMateri>:<jenis>" (word_list) atau
//       "<idPetualangan>:<idLevel>" (petualangan).
// ============================================================================

import 'package:material_ui/material_ui.dart';

import '../engine_api.dart';
import 'adventure.dart';
import 'game_kit.dart';
import 'games_arcade.dart';
import 'games_board.dart';
import 'games_concept.dart';
import 'games_word.dart';

class EduGames {
  static const String catAll = 'Semua';
  static const String catAdventure = 'Petualangan';
  static const String catWord = 'Kata';
  static const String catConcept = 'Konsep';
  static const String catArcade = 'Arcade';
  static const String catBoard = 'Papan & Kuis';
  static const List<String> categories = [catAll, catAdventure, catWord, catConcept, catArcade, catBoard];

  /// Jenis materi lama yang bisa langsung dimainkan.
  static const Map<String, String> aliases = {'quiz_set': 'quiz', 'tts': 'crossword'};

  static const List<String> defaultPlayAs = ['crossword', 'word_search', 'scramble', 'guess_word'];

  static final Map<String, GameDef> defs = {
    for (final GameDef d in <GameDef>[
      // ---- kata
      GameDef(
        id: 'crossword',
        label: 'TTS Interaktif',
        category: catWord,
        icon: Icons.grid_on_rounded,
        color: GameColors.blue,
        blurb: 'Isi kotak teka-teki silang sesuai petunjuk mendatar & menurun.',
        build: (a) => CrosswordGame(args: a),
        problem: CrosswordGame.problem,
      ),
      GameDef(
        id: 'word_search',
        label: 'Cari Kata',
        category: catWord,
        icon: Icons.manage_search_rounded,
        color: GameColors.teal,
        blurb: 'Geser jari di kotak huruf untuk menemukan semua kata.',
        build: (a) => WordSearchGame(args: a),
        problem: WordSearchGame.problem,
      ),
      GameDef(
        id: 'scramble',
        label: 'Susun Huruf',
        category: catWord,
        icon: Icons.shuffle_rounded,
        color: GameColors.orange,
        blurb: 'Susun huruf acak menjadi kata yang benar.',
        build: (a) => ScrambleGame(args: a),
        problem: ScrambleGame.problem,
      ),
      GameDef(
        id: 'guess_word',
        label: 'Tebak Kata',
        category: catWord,
        icon: Icons.bubble_chart_rounded,
        color: GameColors.pink,
        blurb: 'Tebak huruf satu per satu sebelum semua balon pecah.',
        build: (a) => GuessWordGame(args: a),
        problem: GuessWordGame.problem,
      ),
      GameDef(
        id: 'fill_blank',
        label: 'Isi Rumpang',
        category: catWord,
        icon: Icons.short_text_rounded,
        color: GameColors.purple,
        blurb: 'Lengkapi bagian kalimat yang kosong.',
        build: (a) => FillBlankGame(args: a),
        problem: FillBlankGame.problem,
      ),
      // ---- konsep
      GameDef(
        id: 'matching',
        label: 'Pasangkan',
        category: catConcept,
        icon: Icons.link_rounded,
        color: GameColors.blue,
        blurb: 'Ketuk kiri lalu kanan untuk memasangkan yang cocok.',
        build: (a) => MatchingGame(args: a),
        problem: MatchingGame.problem,
      ),
      GameDef(
        id: 'sequence',
        label: 'Urutkan',
        category: catConcept,
        icon: Icons.format_list_numbered_rounded,
        color: GameColors.orange,
        blurb: 'Seret kartu ke urutan yang benar.',
        build: (a) => SequenceGame(args: a),
        problem: SequenceGame.problem,
      ),
      GameDef(
        id: 'categorize',
        label: 'Kelompokkan',
        category: catConcept,
        icon: Icons.category_rounded,
        color: GameColors.teal,
        blurb: 'Masukkan setiap kartu ke kelompok yang tepat.',
        build: (a) => CategorizeGame(args: a),
        problem: CategorizeGame.problem,
      ),
      GameDef(
        id: 'true_false',
        label: 'Benar–Salah Kilat',
        category: catConcept,
        icon: Icons.thumbs_up_down_rounded,
        color: GameColors.good,
        blurb: 'Geser kanan untuk BENAR, kiri untuk SALAH. Kumpulkan combo!',
        build: (a) => TrueFalseGame(args: a),
        problem: TrueFalseGame.problem,
      ),
      GameDef(
        id: 'memory',
        label: 'Kartu Memori',
        category: catConcept,
        icon: Icons.style_rounded,
        color: GameColors.purple,
        blurb: 'Balik dua kartu dan temukan pasangannya.',
        build: (a) => MemoryGame(args: a),
        problem: MemoryGame.problem,
      ),
      GameDef(
        id: 'odd_one_out',
        label: 'Cari yang Beda',
        category: catConcept,
        icon: Icons.filter_center_focus_rounded,
        color: GameColors.pink,
        blurb: 'Temukan satu yang tidak termasuk kelompoknya.',
        build: (a) => OddOneOutGame(args: a),
        problem: OddOneOutGame.problem,
      ),
      GameDef(
        id: 'label_image',
        label: 'Labeli Gambar',
        category: catConcept,
        icon: Icons.label_important_outline_rounded,
        color: GameColors.gold,
        blurb: 'Pasang label pada bagian gambar yang tepat.',
        build: (a) => LabelImageGame(args: a),
        problem: LabelImageGame.problem,
      ),
      // ---- arcade
      GameDef(
        id: 'catch_answer',
        label: 'Tangkap Jawaban',
        category: catArcade,
        icon: Icons.touch_app_rounded,
        color: GameColors.orange,
        blurb: 'Jawaban berjatuhan — ketuk yang benar, hindari yang salah!',
        build: (a) => CatchAnswerGame(args: a),
        problem: CatchAnswerGame.problem,
      ),
      GameDef(
        id: 'math_race',
        label: 'Hitung Kilat',
        category: catArcade,
        icon: Icons.calculate_rounded,
        color: GameColors.blue,
        blurb: 'Jawab hitungan secepat mungkin sebelum waktu habis.',
        build: (a) => MathRaceGame(args: a),
      ),
      GameDef(
        id: 'picture_reveal',
        label: 'Tebak Gambar',
        category: catArcade,
        icon: Icons.image_search_rounded,
        color: GameColors.teal,
        blurb: 'Jawab soal untuk membuka kotak, lalu tebak gambarnya.',
        build: (a) => PictureRevealGame(args: a),
        problem: PictureRevealGame.problem,
      ),
      GameDef(
        id: 'spin_wheel',
        label: 'Roda Soal',
        category: catArcade,
        icon: Icons.casino_rounded,
        color: GameColors.pink,
        blurb: 'Putar roda, jawab soal, kumpulkan poin.',
        build: (a) => SpinWheelGame(args: a),
        problem: SpinWheelGame.problem,
      ),
      // ---- papan & kuis
      GameDef(
        id: 'quiz',
        label: 'Kuis Kilat',
        category: catBoard,
        icon: Icons.quiz_rounded,
        color: GameColors.purple,
        blurb: 'Jawab soal pilihan ganda, raih jawaban beruntun.',
        build: (a) => QuizGame(args: a),
        problem: QuizGame.problem,
      ),
      GameDef(
        id: 'snakes_ladders',
        label: 'Ular Tangga Edukasi',
        category: catBoard,
        icon: Icons.stairs_rounded,
        color: GameColors.good,
        blurb: 'Lempar dadu. Di kaki tangga & kepala ular kamu harus menjawab soal.',
        build: (a) => SnakesLaddersGame(args: a),
        problem: SnakesLaddersGame.problem,
      ),
      GameDef(
        id: 'quiz_ladder',
        label: 'Tangga Juara',
        category: catBoard,
        icon: Icons.emoji_events_rounded,
        color: GameColors.gold,
        blurb: 'Naiki tangga soal yang makin sulit. Ada bantuan 50:50 & ganti soal.',
        build: (a) => QuizLadderGame(args: a),
        problem: QuizLadderGame.problem,
      ),
      // ---- petualangan (dibuka lewat AdventurePage)
      GameDef(id: 'adventure', label: 'Petualangan', category: catAdventure, icon: Icons.explore_rounded, color: GameColors.teal, blurb: 'Jelajahi peta level, ikuti cerita, dan taklukkan tantangan.', build: (a) => const SizedBox.shrink()),
    ])
      d.id: d,
  };

  static GameDef? of(String? type) => defs[aliases[type] ?? type];
}

class _Entry {
  final String key; // kunci skor
  final String moduleId;
  final GameDef def;
  final Map<String, dynamic> data;
  const _Entry(this.key, this.moduleId, this.def, this.data);
  String get title => gStr(data['title'], def.label);
  bool get isAdventure => def.id == 'adventure';
}

class EduGamesEngine extends StatefulWidget {
  final AddonEngineContext ctx;
  const EduGamesEngine({super.key, required this.ctx});
  @override
  State<EduGamesEngine> createState() => _EduGamesEngineState();
}

class _EduGamesEngineState extends State<EduGamesEngine> {
  late final Map<String, dynamic> _scores = Map<String, dynamic>.from(widget.ctx.scores);
  late final Map<String, Map<String, dynamic>> _modules = {
    for (final Map<String, dynamic> m in widget.ctx.pack.modules)
      if (gStr(m['id']).isNotEmpty) gStr(m['id']): m,
  };
  late final List<_Entry> _entries = _build();
  String _cat = EduGames.catAll;

  List<_Entry> _build() {
    final List<_Entry> out = <_Entry>[];
    for (final Map<String, dynamic> m in widget.ctx.pack.modules) {
      final String id = gStr(m['id']);
      final String type = gStr(m['type']);
      if (id.isEmpty || gBool(m['hidden'], false)) continue;
      if (type == 'word_list') {
        final List<String> as = gStrs(m['play_as']).isEmpty ? EduGames.defaultPlayAs : gStrs(m['play_as']);
        for (final String g in as) {
          final GameDef? d = EduGames.of(g);
          if (d != null && d.id != 'adventure') out.add(_Entry('$id:${d.id}', id, d, {...m, 'type': d.id}));
        }
        continue;
      }
      final GameDef? d = EduGames.of(type);
      if (d != null) out.add(_Entry(id, id, d, m));
    }
    return out;
  }

  int _stars(_Entry e) {
    if (e.isAdventure) return 0;
    final Map? s = _scores[e.key] as Map?;
    return s == null ? -1 : GameOutcome.starsFor(gInt(s['best'], 0), gInt(s['total'], 1));
  }

  (int, int, int) _advProgress(_Entry e) {
    final List<AdvLevel> lv = parseAdventure(e.data);
    int stars = 0, done = 0, max = 0;
    for (final AdvLevel l in lv) {
      final Map? s = _scores['${e.key}:${l.id}'] as Map?;
      final bool scored = !l.storyOnly && l.choices.isEmpty;
      if (scored) max += 3;
      if (s != null) {
        done++;
        if (scored) stars += GameOutcome.starsFor(gInt(s['best'], 0), gInt(s['total'], 1));
      }
    }
    return (stars, max, lv.isEmpty ? 0 : (done * 100 ~/ lv.length).clamp(0, 100));
  }

  void _report(String key, int score, int total) {
    final Map<String, dynamic> prev = Map<String, dynamic>.from(_scores[key] as Map? ?? const {});
    final int best = gInt(prev['best'], -1);
    _scores[key] = {'best': score > best ? score : best, 'total': total, 'last': score, 'played': gInt(prev['played'], 0) + 1};
    widget.ctx.onScore(key, score, total);
    if (mounted) setState(() {});
  }

  Future<void> _play(_Entry e) async {
    if (e.isAdventure) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AdventurePage(
            advId: e.key,
            data: e.data,
            pack: widget.ctx.pack,
            color: e.def.color,
            scores: _scores,
            onScore: (k, s, t) => widget.ctx.onScore(k, s, t),
            modules: _modules,
            defOf: (t) => t == 'adventure' ? null : EduGames.of(t),
          ),
        ),
      );
      if (mounted) setState(() {});
      return;
    }
    await GamePlayPage.open(context, def: e.def, data: e.data, pack: widget.ctx.pack, onOutcome: (o) => _report(e.key, o.score, o.total));
  }

  @override
  Widget build(BuildContext context) {
    if (_entries.isEmpty) return const GameEmpty('Addon ini belum berisi game.');
    final Set<String> present = _entries.map((e) => e.def.category).toSet();
    final List<String> cats = EduGames.categories.where((c) => c == EduGames.catAll || present.contains(c)).toList();
    final List<_Entry> shown = _entries.where((e) => _cat == EduGames.catAll || e.def.category == _cat).toList();
    final List<_Entry> adv = shown.where((e) => e.isAdventure).toList();
    final List<_Entry> games = shown.where((e) => !e.isAdventure).toList();
    final int earned = _entries.where((e) => !e.isAdventure).fold<int>(0, (s, e) => s + (_stars(e) < 0 ? 0 : _stars(e))) + _entries.where((e) => e.isAdventure).fold<int>(0, (s, e) => s + _advProgress(e).$1);
    final int possible = _entries.where((e) => !e.isAdventure).length * 3 + _entries.where((e) => e.isAdventure).fold<int>(0, (s, e) => s + _advProgress(e).$2);
    final int played = _entries.where((e) => e.isAdventure ? _advProgress(e).$3 > 0 : _stars(e) >= 0).length;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [GameColors.purple, GameColors.blue]),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sports_esports_rounded, color: Colors.white, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_entries.length} game · $played sudah dimainkan',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(value: possible == 0 ? 0 : earned / possible, minHeight: 7, color: GameColors.gold, backgroundColor: Colors.white24),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    children: [
                      const Icon(Icons.star_rounded, color: GameColors.gold, size: 26),
                      Text(
                        '$earned/$possible',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (cats.length > 2)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 50,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                children: [
                  for (final String c in cats)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(label: Text(c), selected: c == _cat, onSelected: (_) => setState(() => _cat = c)),
                    ),
                ],
              ),
            ),
          ),
        for (final _Entry e in adv) SliverToBoxAdapter(child: _advCard(e)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 250, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.98),
            delegate: SliverChildBuilderDelegate((_, i) => _card(games[i]), childCount: games.length),
          ),
        ),
      ],
    );
  }

  Widget _advCard(_Entry e) {
    final (int st, int mx, int pct) = _advProgress(e);
    final int n = parseAdventure(e.data).length;
    final String cover = gStr(e.data['cover'] ?? e.data['map']);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      child: Material(
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _play(e),
          child: Ink(
            height: 132,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [GameColors.teal, Color(0xFF0E7490)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: Stack(
              children: [
                if (GameMedia.isPicture(cover))
                  Positioned.fill(
                    child: Opacity(opacity: 0.35, child: GameMedia(cover, widget.ctx.pack, fit: BoxFit.cover)),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                        child: Center(child: GameMedia(gStr((e.data['hero'] as Map?)?['avatar'], '🧭'), widget.ctx.pack, width: 52, height: 52, emojiSize: 40)),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'PETUALANGAN',
                              style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2),
                            ),
                            Text(
                              e.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '$n level · $pct% selesai · ⭐ $st/$mx',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 44),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(_Entry e) {
    final ThemeData th = Theme.of(context);
    final int s = _stars(e);
    final String diff = gStr(e.data['difficulty']);
    final String cover = gStr(e.data['cover'] ?? e.data['emoji']);
    return Material(
      color: th.cardColor,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      elevation: 0.5,
      child: InkWell(
        onTap: () => _play(e),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [e.def.color, e.def.color.withOpacity(0.65)]),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: cover.isNotEmpty ? Center(child: GameMedia(cover, widget.ctx.pack, width: 30, height: 30, emojiSize: 24)) : Icon(e.def.icon, color: Colors.white),
                  ),
                  const Spacer(),
                  if (diff.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: GameColors.purple.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        diff,
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: GameColors.purple),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                e.def.label.toUpperCase(),
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: e.def.color),
              ),
              const SizedBox(height: 2),
              Expanded(
                child: Text(
                  e.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, height: 1.2),
                ),
              ),
              Row(
                children: [
                  for (int k = 0; k < 3; k++) Icon(k < s ? Icons.star_rounded : Icons.star_outline_rounded, size: 18, color: k < s ? GameColors.gold : th.disabledColor.withOpacity(0.5)),
                  const Spacer(),
                  Icon(s < 0 ? Icons.play_arrow_rounded : Icons.replay_rounded, color: e.def.color),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
