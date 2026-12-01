// ============================================================================
// ENGINE MATERI: E-Course (ecourse) · Tutorial (tutorial) ·
//                Kuis & Latihan (quiz_set) · Flashcard (flashcard)
// Format JSON sama dengan template teraschool.
// Kunci skor: "<bab>:<pelajaran>" · "<tutorial>" · "<kuis>" · "<dek>".
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_notify.dart';

import '../engine_api.dart';
import '../games/game_kit.dart';
import 'content_kit.dart';

Widget _header(BuildContext context, {required String title, required String subtitle, required IconData icon, required Color color, double progress = -1, String? progressText}) => Padding(
  padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
  child: Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.35)!]),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(16)),
          child: Icon(icon, color: Colors.white, size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              if (progress >= 0) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: progress.clamp(0, 1).toDouble(), minHeight: 6, color: Colors.white, backgroundColor: Colors.white24),
                ),
                if (progressText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      progressText,
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    ),
  ),
);

List<Map<String, dynamic>> _modules(AddonEngineContext ctx, String type) => [
  for (final Map<String, dynamic> m in ctx.pack.modules)
    if (gStr(m['type']) == type) m,
];

// ============================================================================
// E-COURSE
// ============================================================================
class ECourseEngine extends StatefulWidget {
  final AddonEngineContext ctx;
  const ECourseEngine({super.key, required this.ctx});
  @override
  State<ECourseEngine> createState() => _ECourseEngineState();
}

class _Lesson {
  final Map<String, dynamic> chapter, data;
  final String key;
  const _Lesson(this.chapter, this.data, this.key);
  String get title => gStr(data['title'], 'Pelajaran');
}

class _ECourseEngineState extends State<ECourseEngine> {
  static const Color color = Color(0xFF0EA5E9);
  late final Map<String, dynamic> _scores = Map<String, dynamic>.from(widget.ctx.scores);
  late final List<Map<String, dynamic>> chapters = _modules(widget.ctx, 'course_chapter');
  late final List<Map<String, dynamic>> quizzes = _modules(widget.ctx, 'quiz_set');
  late final List<_Lesson> lessons = [
    for (final Map<String, dynamic> c in chapters)
      for (final Map<String, dynamic> l in gMaps(c['lessons'])) _Lesson(c, l, '${gStr(c['id'])}:${gStr(l['id'], gStr(l['title']))}'),
  ];

  int get _done => lessons.where((l) => scoreDone(_scores, l.key)).length;

  Future<void> _open(int i) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _LessonPage(state: this, index: i),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (lessons.isEmpty && quizzes.isEmpty) return const GameEmpty('E-course ini belum berisi bab.');
    final int next = lessons.indexWhere((l) => !scoreDone(_scores, l.key));
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _header(context, title: widget.ctx.addon.title ?? 'E-Course', subtitle: widget.ctx.addon.subtitle ?? '', icon: Icons.school_rounded, color: color, progress: lessons.isEmpty ? 0 : _done / lessons.length, progressText: '$_done dari ${lessons.length} pelajaran selesai'),
        if (next >= 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
            child: GameButton(_done == 0 ? 'Mulai belajar' : 'Lanjutkan: ${lessons[next].title}', icon: Icons.play_arrow_rounded, color: color, onTap: () => _open(next)),
          ),
        for (int ci = 0; ci < chapters.length; ci++) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: color,
                  child: Text(
                    '${ci + 1}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(gStr(chapters[ci]['title'], 'Bab ${ci + 1}'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                ),
              ],
            ),
          ),
          if (gStr(chapters[ci]['description']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(54, 0, 16, 4),
              child: Text(gStr(chapters[ci]['description']), style: const TextStyle(color: Colors.grey)),
            ),
          for (int li = 0; li < lessons.length; li++)
            if (identical(lessons[li].chapter, chapters[ci]))
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  tileColor: Theme.of(context).cardColor,
                  leading: Icon(scoreDone(_scores, lessons[li].key) ? Icons.check_circle_rounded : Icons.play_circle_outline_rounded, color: scoreDone(_scores, lessons[li].key) ? GameColors.good : color),
                  title: Text(lessons[li].title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: gInt(lessons[li].data['duration_min'], 0) > 0 ? Text('${gInt(lessons[li].data['duration_min'], 0)} menit') : null,
                  onTap: () => _open(li),
                ),
              ),
        ],
        if (quizzes.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 4),
            child: Text('Kuis & Ujian', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
          ),
          for (final Map<String, dynamic> q in quizzes) _QuizTile(ctx: widget.ctx, scores: _scores, module: q, color: color, onDone: () => setState(() {})),
        ],
      ],
    );
  }
}

class _LessonPage extends StatefulWidget {
  final _ECourseEngineState state;
  final int index;
  const _LessonPage({required this.state, required this.index});
  @override
  State<_LessonPage> createState() => _LessonPageState();
}

class _LessonPageState extends State<_LessonPage> {
  late int _i = widget.index;
  int _right = 0, _asked = 0;

  _ECourseEngineState get s => widget.state;

  void _finish({bool next = false}) {
    final _Lesson l = s.lessons[_i];
    final int quizCount = gMaps(l.data['blocks']).where((b) => gStr(b['type']) == 'quiz').length;
    recordScore(s._scores, s.widget.ctx, l.key, quizCount == 0 ? 1 : _right, quizCount == 0 ? 1 : quizCount);
    if (next && _i + 1 < s.lessons.length) {
      setState(() {
        _i++;
        _right = 0;
        _asked = 0;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final _Lesson l = s.lessons[_i];
    final List<Map<String, dynamic>> blocks = gMaps(l.data['blocks']);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            Text(gStr(l.chapter['title']), style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: LinearProgressIndicator(value: (_i + 1) / s.lessons.length, minHeight: 3, color: _ECourseEngineState.color),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            key: ValueKey<int>(_i),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            children: [
              for (final Map<String, dynamic> b in blocks)
                buildBlock(
                  context,
                  b,
                  s.widget.ctx,
                  _ECourseEngineState.color,
                  onQuiz: (ok) {
                    setState(() {
                      _asked++;
                      if (ok) _right++;
                    });
                  },
                ),
              const SizedBox(height: 24),
              Row(
                children: [
                  if (_i > 0)
                    Expanded(
                      child: GameButton('Sebelumnya', icon: Icons.arrow_back_rounded, color: _ECourseEngineState.color, outline: true, onTap: () => setState(() => _i--)),
                    ),
                  if (_i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: GameButton(_i + 1 < s.lessons.length ? 'Selesai & lanjut' : 'Selesai', icon: Icons.check_rounded, color: _ECourseEngineState.color, onTap: () => _finish(next: true)),
                  ),
                ],
              ),
              if (_asked > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Cek pemahaman: $_right dari $_asked benar',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// TUTORIAL
// ============================================================================
class TutorialEngine extends StatefulWidget {
  final AddonEngineContext ctx;
  const TutorialEngine({super.key, required this.ctx});
  @override
  State<TutorialEngine> createState() => _TutorialEngineState();
}

class _TutorialEngineState extends State<TutorialEngine> {
  static const Color color = Color(0xFFF97316);
  late final Map<String, dynamic> _scores = Map<String, dynamic>.from(widget.ctx.scores);
  late final List<Map<String, dynamic>> guides = _modules(widget.ctx, 'tutorial_guide');

  @override
  Widget build(BuildContext context) {
    if (guides.isEmpty) return const GameEmpty('Belum ada tutorial di addon ini.');
    final int done = guides.where((g) => scoreDone(_scores, gStr(g['id']))).length;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _header(context, title: widget.ctx.addon.title ?? 'Tutorial', subtitle: widget.ctx.addon.subtitle ?? '', icon: Icons.handyman_rounded, color: color, progress: done / guides.length, progressText: '$done dari ${guides.length} tutorial selesai'),
        for (final Map<String, dynamic> g in guides)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Material(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              elevation: 0.5,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _GuidePage(ctx: widget.ctx, scores: _scores, guide: g),
                    ),
                  );
                  if (mounted) setState(() {});
                },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(color: color.withOpacity(0.14), borderRadius: BorderRadius.circular(14)),
                        child: const Icon(Icons.format_list_numbered_rounded, color: color),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(gStr(g['title'], 'Tutorial'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              children: [
                                HudChip(icon: Icons.stairs_rounded, text: '${gMaps(g['steps']).length} langkah', color: color),
                                if (gInt(g['duration_min'], 0) > 0) HudChip(icon: Icons.timer_outlined, text: '${gInt(g['duration_min'], 0)} mnt', color: GameColors.blue),
                                if (gStr(g['level']).isNotEmpty) HudChip(icon: Icons.signal_cellular_alt_rounded, text: gStr(g['level']), color: GameColors.purple),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Icon(scoreDone(_scores, gStr(g['id'])) ? Icons.check_circle_rounded : Icons.chevron_right_rounded, color: scoreDone(_scores, gStr(g['id'])) ? GameColors.good : null),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _GuidePage extends StatefulWidget {
  final AddonEngineContext ctx;
  final Map<String, dynamic> scores;
  final Map<String, dynamic> guide;
  const _GuidePage({required this.ctx, required this.scores, required this.guide});
  @override
  State<_GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<_GuidePage> {
  static const Color color = _TutorialEngineState.color;
  late final List<Map<String, dynamic>> steps = gMaps(widget.guide['steps']);
  final PageController _pc = PageController();
  int _page = 0; // 0 = pengantar, 1..n = langkah, n+1 = selesai
  final Map<int, Set<int>> _checked = <int, Set<int>>{};
  int _right = 0;

  int get _last => steps.length + 1;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _go(int p) {
    _pc.animateToPage(p, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic> g = widget.guide;
    return Scaffold(
      appBar: AppBar(
        title: Text(gStr(g['title'], 'Tutorial'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(value: _page / _last, minHeight: 4, color: color),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pc,
              itemCount: _last + 1,
              onPageChanged: (p) => setState(() => _page = p),
              itemBuilder: (_, p) => Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(padding: const EdgeInsets.all(18), children: p == 0 ? _intro(g) : (p == _last ? _outro(g) : _step(p - 1))),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
              child: Row(
                children: [
                  if (_page > 0)
                    Expanded(
                      child: GameButton('Kembali', icon: Icons.arrow_back_rounded, color: color, outline: true, onTap: () => _go(_page - 1)),
                    ),
                  if (_page > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _page < _last
                        ? GameButton(_page == 0 ? 'Mulai' : (_page == steps.length ? 'Selesai' : 'Langkah berikutnya'), icon: Icons.arrow_forward_rounded, color: color, onTap: () => _go(_page + 1))
                        : GameButton('Tutup', icon: Icons.check_rounded, color: color, onTap: () => Navigator.of(context).pop()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _intro(Map<String, dynamic> g) => [
    Text(gStr(g['title']), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
    const SizedBox(height: 8),
    Wrap(
      spacing: 6,
      children: [
        HudChip(icon: Icons.stairs_rounded, text: '${steps.length} langkah', color: color),
        if (gInt(g['duration_min'], 0) > 0) HudChip(icon: Icons.timer_outlined, text: '${gInt(g['duration_min'], 0)} menit', color: GameColors.blue),
        if (gStr(g['level']).isNotEmpty) HudChip(icon: Icons.signal_cellular_alt_rounded, text: gStr(g['level']), color: GameColors.purple),
      ],
    ),
    const SizedBox(height: 14),
    if (gStr(g['intro_md']).isNotEmpty) MdText(gStr(g['intro_md'])),
    if (gStrs(g['tools']).isNotEmpty) ...[
      const SizedBox(height: 16),
      const Text('Alat & bahan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      const SizedBox(height: 6),
      for (final String t in gStrs(g['tools']))
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              const Icon(Icons.check_box_outline_blank_rounded, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(child: Text(t)),
            ],
          ),
        ),
    ],
  ];

  List<Widget> _step(int i) {
    final Map<String, dynamic> st = steps[i];
    final List<String> check = gStrs(st['checklist']);
    final Set<int> ck = _checked.putIfAbsent(i, () => <int>{});
    return [
      Row(
        children: [
          CircleAvatar(
            backgroundColor: color,
            child: Text(
              '${i + 1}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(gStr(st['title'], 'Langkah ${i + 1}'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (gStr(st['image']).isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GameMedia(gStr(st['image']), widget.ctx.pack, fit: BoxFit.contain, emojiSize: 80, radius: BorderRadius.circular(12)),
        ),
      if (gStr(st['video']).isNotEmpty) MediaCard(kind: 'video', url: gStr(st['video']), title: 'Video langkah ${i + 1}', pack: widget.ctx.pack),
      if (gStr(st['body_md'] ?? st['body']).isNotEmpty) MdText(gStr(st['body_md'] ?? st['body'])),
      if (gStr(st['tip']).isNotEmpty) Callout(style: 'tip', md: gStr(st['tip'])),
      if (gStr(st['warning']).isNotEmpty) Callout(style: 'warning', md: gStr(st['warning'])),
      if (check.isNotEmpty) ...[
        const SizedBox(height: 8),
        const Text('Periksa sebelum lanjut', style: TextStyle(fontWeight: FontWeight.w600)),
        for (int k = 0; k < check.length; k++)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: ck.contains(k),
            title: Text(check[k]),
            onChanged: (v) => setState(() => v == true ? ck.add(k) : ck.remove(k)),
          ),
      ],
    ];
  }

  List<Widget> _outro(Map<String, dynamic> g) {
    final List<GameQuestion> qs = GameQuestion.list(g['quiz']);
    return [
      const Center(child: Icon(Icons.emoji_events_rounded, size: 72, color: GameColors.gold)),
      const SizedBox(height: 8),
      const Center(
        child: Text('Tutorial selesai!', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      ),
      const SizedBox(height: 12),
      if (gStr(g['outro_md']).isNotEmpty) MdText(gStr(g['outro_md'])),
      for (final GameQuestion q in qs)
        InlineQuiz(
          q: q,
          pack: widget.ctx.pack,
          color: color,
          onAnswered: (ok) {
            if (ok) _right++;
            recordScore(widget.scores, widget.ctx, gStr(g['id']), _right, qs.length);
          },
        ),
      if (qs.isEmpty)
        Builder(
          builder: (_) {
            if (!scoreDone(widget.scores, gStr(g['id']))) recordScore(widget.scores, widget.ctx, gStr(g['id']), 1, 1);
            return const SizedBox.shrink();
          },
        ),
    ];
  }
}

// ============================================================================
// KUIS & LATIHAN — mode Latihan (pembahasan langsung) & Ujian (bertimer)
// ============================================================================
class QuizSetEngine extends StatefulWidget {
  final AddonEngineContext ctx;
  const QuizSetEngine({super.key, required this.ctx});
  @override
  State<QuizSetEngine> createState() => _QuizSetEngineState();
}

class _QuizSetEngineState extends State<QuizSetEngine> {
  static const Color color = GameColors.purple;
  late final Map<String, dynamic> _scores = Map<String, dynamic>.from(widget.ctx.scores);
  late final List<Map<String, dynamic>> sets = _modules(widget.ctx, 'quiz_set');

  @override
  Widget build(BuildContext context) {
    if (sets.isEmpty) return const GameEmpty('Belum ada kuis di addon ini.');
    final int done = sets.where((q) => scoreDone(_scores, gStr(q['id']))).length;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _header(context, title: widget.ctx.addon.title ?? 'Kuis & Latihan', subtitle: widget.ctx.addon.subtitle ?? '', icon: Icons.quiz_rounded, color: color, progress: done / sets.length, progressText: '$done dari ${sets.length} kuis dikerjakan'),
        for (final Map<String, dynamic> q in sets) _QuizTile(ctx: widget.ctx, scores: _scores, module: q, color: color, onDone: () => setState(() {})),
      ],
    );
  }
}

class _QuizTile extends StatelessWidget {
  final AddonEngineContext ctx;
  final Map<String, dynamic> scores, module;
  final Color color;
  final VoidCallback onDone;
  const _QuizTile({required this.ctx, required this.scores, required this.module, required this.color, required this.onDone});

  @override
  Widget build(BuildContext context) {
    final String id = gStr(module['id']);
    final int n = GameQuestion.list(module['questions']).length;
    final Map? s = scores[id] as Map?;
    final int st = scoreStars(scores, id);
    final int t = gInt(module['time_limit_sec'] ?? module['time_limit'], 0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Material(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        elevation: 0.5,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(gStr(module['title'], 'Kuis'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                  for (int k = 0; k < 3; k++) Icon(k < st ? Icons.star_rounded : Icons.star_outline_rounded, size: 18, color: k < st ? GameColors.gold : Colors.grey.shade400),
                ],
              ),
              const SizedBox(height: 4),
              Text(['$n soal', if (t > 0) 'ujian ${t ~/ 60 > 0 ? '${t ~/ 60} menit' : '$t detik'}', if (s != null) 'nilai terbaik ${gInt(s['best'], 0)}/${gInt(s['total'], n)}'].join(' · '), style: const TextStyle(color: Colors.grey, fontSize: 12.5)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: GameButton(
                      'Latihan',
                      icon: Icons.school_outlined,
                      color: color,
                      outline: true,
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ExamPage(ctx: ctx, scores: scores, module: module, exam: false, color: color),
                          ),
                        );
                        onDone();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GameButton(
                      'Ujian',
                      icon: Icons.assignment_turned_in_outlined,
                      color: color,
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ExamPage(ctx: ctx, scores: scores, module: module, exam: true, color: color),
                          ),
                        );
                        onDone();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ExamPage extends StatefulWidget {
  final AddonEngineContext ctx;
  final Map<String, dynamic> scores, module;
  final bool exam;
  final Color color;
  const ExamPage({super.key, required this.ctx, required this.scores, required this.module, required this.exam, required this.color});
  @override
  State<ExamPage> createState() => _ExamPageState();
}

class _ExamPageState extends State<ExamPage> {
  late final List<GameQuestion> qs = gBool(widget.module['shuffle'], false) ? shuffled(GameQuestion.list(widget.module['questions']), math.Random()) : GameQuestion.list(widget.module['questions']);
  late final List<int?> _ans = List<int?>.filled(qs.length, null);
  late final int limit = widget.exam ? gInt(widget.module['time_limit_sec'] ?? widget.module['time_limit'], 0) : 0;
  late final GameClock _clock = GameClock(limit, _submit);
  int _i = 0;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    if (limit > 0) _clock.start();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  int get _score => [
    for (int i = 0; i < qs.length; i++)
      if (_ans[i] == qs[i].answer) 1,
  ].length;

  void _submit() {
    if (_submitted || !mounted) return;
    _clock.stop();
    setState(() => _submitted = true);
    recordScore(widget.scores, widget.ctx, gStr(widget.module['id']), _score, qs.length);
  }

  Future<void> _confirmSubmit() async {
    final int empty = _ans.where((a) => a == null).length;
    final bool ok = await AddonDialog.confirm(
      context,
      title: 'Kumpulkan jawaban?',
      message: empty > 0 ? 'Masih ada $empty soal yang belum dijawab.' : 'Semua soal sudah dijawab. Siap dinilai?',
      confirmText: 'Kumpulkan',
      cancelText: 'Periksa lagi',
      icon: Icons.assignment_turned_in_rounded,
      color: widget.color,
    );
    if (ok) _submit();
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.color;
    if (qs.isEmpty) return Scaffold(appBar: AppBar(), body: const GameEmpty('Kuis ini belum berisi soal.'));
    final GameQuestion q = qs[_i];
    final bool reveal = _submitted || (!widget.exam && _ans[_i] != null);
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.exam ? 'Ujian' : 'Latihan'} · ${gStr(widget.module['title'], 'Kuis')}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        actions: [
          if (limit > 0 && !_submitted)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: ClockChip(_clock)),
            ),
        ],
      ),
      body: Column(
        children: [
          if (_submitted)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(14),
              decoration: gameBox(col),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [for (int k = 0; k < 3; k++) Icon(k < GameOutcome.starsFor(_score, qs.length) ? Icons.star_rounded : Icons.star_outline_rounded, color: GameColors.gold, size: 32)],
                  ),
                  Text(
                    'Nilai: $_score / ${qs.length}  (${(_score * 100 / qs.length).round()})',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: col),
                  ),
                  const Text('Ketuk nomor soal untuk melihat pembahasan.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              children: [
                for (int k = 0; k < qs.length; k++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _i = k),
                      child: Container(
                        width: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _submitted ? (_ans[k] == qs[k].answer ? GameColors.good : GameColors.bad).withOpacity(0.2) : (_ans[k] != null ? col.withOpacity(0.2) : Colors.transparent),
                          borderRadius: BorderRadius.circular(10),
                          border: k == _i ? Border.all(color: col, width: 2) : null,
                        ),
                        child: Text('${k + 1}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Soal ${_i + 1} dari ${qs.length}',
                      style: TextStyle(color: col, fontWeight: FontWeight.w600, fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    if (q.image != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GameMedia(q.image, widget.ctx.pack, height: 170, radius: BorderRadius.circular(12)),
                      ),
                    MdText(q.q, size: 17),
                    const SizedBox(height: 12),
                    for (int o = 0; o < q.options.length; o++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: reveal && o == q.answer ? GameColors.good.withOpacity(0.15) : (reveal && o == _ans[_i] ? GameColors.bad.withOpacity(0.15) : (_ans[_i] == o ? col.withOpacity(0.14) : Theme.of(context).cardColor)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: _ans[_i] == o || (reveal && o == q.answer) ? BorderSide(color: reveal ? (o == q.answer ? GameColors.good : GameColors.bad) : col, width: 1.5) : BorderSide.none,
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: _submitted || (!widget.exam && _ans[_i] != null) ? null : () => setState(() => _ans[_i] = o),
                            child: Padding(
                              padding: const EdgeInsets.all(13),
                              child: Text('${String.fromCharCode(65 + o)}.  ${q.options[o]}', style: const TextStyle(fontSize: 13)),
                            ),
                          ),
                        ),
                      ),
                    if (reveal && q.explanation.isNotEmpty) Callout(style: 'info', md: q.explanation),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: GameButton('Sebelumnya', icon: Icons.arrow_back_rounded, color: col, outline: true, onTap: _i > 0 ? () => setState(() => _i--) : null),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _i + 1 < qs.length
                        ? GameButton('Berikutnya', icon: Icons.arrow_forward_rounded, color: col, onTap: () => setState(() => _i++))
                        : (_submitted ? GameButton('Selesai', icon: Icons.check_rounded, color: col, onTap: () => Navigator.of(context).pop()) : GameButton('Kumpulkan', icon: Icons.send_rounded, color: col, onTap: _confirmSubmit)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// FLASHCARD — kartu bolak-balik + pengulangan berjarak (kotak Leitner)
// ============================================================================
class FlashcardEngine extends StatefulWidget {
  final AddonEngineContext ctx;
  const FlashcardEngine({super.key, required this.ctx});
  @override
  State<FlashcardEngine> createState() => _FlashcardEngineState();
}

class _FlashcardEngineState extends State<FlashcardEngine> {
  static const Color color = GameColors.teal;
  late final Map<String, dynamic> _scores = Map<String, dynamic>.from(widget.ctx.scores);
  late final List<Map<String, dynamic>> decks = _modules(widget.ctx, 'flashcard_deck');

  @override
  Widget build(BuildContext context) {
    if (decks.isEmpty) return const GameEmpty('Belum ada dek kartu di addon ini.');
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _header(context, title: widget.ctx.addon.title ?? 'Flashcard', subtitle: widget.ctx.addon.subtitle ?? 'Ketuk kartu untuk membalik. Kartu yang belum hafal akan muncul lebih sering.', icon: Icons.style_rounded, color: color),
        for (final Map<String, dynamic> d in decks)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              tileColor: Theme.of(context).cardColor,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              leading: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: color.withOpacity(0.14), borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.style_rounded, color: color),
              ),
              title: Text(gStr(d['title'], 'Dek'), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Builder(
                builder: (_) {
                  final Map? s = _scores[gStr(d['id'])] as Map?;
                  final int n = gMaps(d['cards']).length;
                  return Text(s == null ? '$n kartu' : '$n kartu · ${gInt(s['best'], 0)} sudah hafal');
                },
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _DeckPage(ctx: widget.ctx, scores: _scores, deck: d),
                  ),
                );
                if (mounted) setState(() {});
              },
            ),
          ),
      ],
    );
  }
}

class _DeckPage extends StatefulWidget {
  final AddonEngineContext ctx;
  final Map<String, dynamic> scores, deck;
  const _DeckPage({required this.ctx, required this.scores, required this.deck});
  @override
  State<_DeckPage> createState() => _DeckPageState();
}

class _DeckPageState extends State<_DeckPage> {
  static const Color color = _FlashcardEngineState.color;
  late final List<Map<String, dynamic>> cards = gMaps(widget.deck['cards']);
  late List<int> _box = List<int>.filled(cards.length, 0); // 0 = baru … 3 = hafal
  final List<int> _queue = <int>[];
  int? _cur;
  bool _back = false;
  int _reviewed = 0;
  final math.Random _rnd = math.Random();

  String get _prefKey => 'skulhub_fc_${widget.ctx.addon.id}_${gStr(widget.deck['id'])}';
  int get _known => _box.where((b) => b >= 3).length;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      final String? raw = p.getString(_prefKey);
      if (raw != null) {
        final List<dynamic> l = jsonDecode(raw) as List<dynamic>;
        if (l.length == cards.length) _box = l.map((e) => (e as num).toInt()).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(_refill);
  }

  Future<void> _save() async {
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      await p.setString(_prefKey, jsonEncode(_box));
    } catch (_) {}
    recordScore(widget.scores, widget.ctx, gStr(widget.deck['id']), _known, cards.length);
  }

  void _refill() {
    // kotak rendah muncul lebih sering
    _queue.clear();
    for (int i = 0; i < cards.length; i++) {
      final int rep = 4 - _box[i].clamp(0, 3);
      for (int k = 0; k < rep; k++) {
        _queue.add(i);
      }
    }
    _queue.shuffle(_rnd);
    _cur = _queue.isEmpty ? null : _queue.removeAt(0);
    _back = false;
  }

  void _rate(bool knew) {
    final int? c = _cur;
    if (c == null) return;
    knew ? GameFx.good() : GameFx.tap();
    setState(() {
      _box[c] = knew ? math.min(3, _box[c] + 1) : 0;
      _reviewed++;
      _queue.remove(c);
      if (!knew) _queue.insert(math.min(_queue.length, 3), c); // muncul lagi sebentar lagi
      if (_queue.isEmpty) {
        _cur = null;
      } else {
        _cur = _queue.removeAt(0);
      }
      _back = false;
    });
    unawaited(_save());
  }

  @override
  Widget build(BuildContext context) {
    final int? c = _cur;
    return Scaffold(
      appBar: AppBar(
        title: Text(gStr(widget.deck['title'], 'Flashcard'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            tooltip: 'Ulang dari awal',
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: () => setState(() {
              _box = List<int>.filled(cards.length, 0);
              _reviewed = 0;
              _refill();
              unawaited(_save());
            }),
          ),
        ],
      ),
      body: Column(
        children: [
          GameHud([
            HudChip(icon: Icons.verified_rounded, text: '$_known/${cards.length} hafal', color: GameColors.good),
            HudChip(icon: Icons.repeat_rounded, text: '$_reviewed diulang', color: color),
          ]),
          Expanded(
            child: c == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.celebration_rounded, size: 64, color: GameColors.gold),
                        const SizedBox(height: 8),
                        Text(_known == cards.length ? 'Semua kartu sudah hafal! 🎉' : 'Sesi selesai', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 12),
                        GameButton('Ulangi sesi', icon: Icons.replay_rounded, color: color, onTap: () => setState(_refill)),
                      ],
                    ),
                  )
                : Center(
                    child: GestureDetector(
                      onTap: () => setState(() => _back = !_back),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: _back ? 1 : 0),
                        duration: const Duration(milliseconds: 320),
                        builder: (_, v, __) {
                          final bool showBack = v > 0.5;
                          final Map<String, dynamic> card = cards[c];
                          return Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..setEntry(3, 2, 0.001)
                              ..rotateY(math.pi * v),
                            child: Container(
                              width: math.min(MediaQuery.of(context).size.width - 40, 460),
                              height: 300,
                              padding: const EdgeInsets.all(22),
                              decoration: BoxDecoration(
                                color: showBack ? color.withOpacity(0.12) : Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: color, width: 2),
                                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 8))],
                              ),
                              child: Transform(
                                alignment: Alignment.center,
                                transform: showBack ? Matrix4.rotationY(math.pi) : Matrix4.identity(),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      showBack ? 'JAWABAN' : 'PERTANYAAN',
                                      style: TextStyle(fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w700, color: color),
                                    ),
                                    const SizedBox(height: 10),
                                    if (!showBack && gStr(card['image']).isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: GameMedia(gStr(card['image']), widget.ctx.pack, height: 110, radius: BorderRadius.circular(10)),
                                      ),
                                    Flexible(
                                      child: SingleChildScrollView(
                                        child: Text(
                                          gStr(showBack ? card['back'] : card['front']),
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.3),
                                        ),
                                      ),
                                    ),
                                    if (!showBack && gStr(card['hint']).isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 10),
                                        child: Text('Petunjuk: ${gStr(card['hint'])}', style: const TextStyle(color: Colors.grey)),
                                      ),
                                    if (!showBack)
                                      const Padding(
                                        padding: EdgeInsets.only(top: 14),
                                        child: Text('ketuk untuk membalik', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
          ),
          if (c != null)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: GameButton('Belum hafal', icon: Icons.refresh_rounded, color: GameColors.orange, outline: true, onTap: () => _rate(false)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GameButton('Sudah hafal', icon: Icons.check_rounded, color: GameColors.good, onTap: () => _rate(true)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
