// ============================================================================
// LAB BAHASA INGGRIS — PENGUBAH SINGULAR ⇄ PLURAL BEBAS
// Ketik kata/frasa benda APA SAJA → bentuk jamak (atau tunggal), aturan dalam
// Bahasa Indonesia, bentuk alternatif, cara baca akhiran, countable/uncountable,
// posesif, penghitung bergambar, contoh kalimat bersuara, dan mode banyak kata.
// Hanya area hasil yang dibangun ulang saat mengetik (ValueListenableBuilder).
// ============================================================================

import 'package:flutter/material.dart';

import '../../../theme/board_theme.dart';
import '../../../utils/english/english_lab_data.dart';
import '../../../utils/english/english_morph.dart';
import '../../../utils/english/english_voice.dart';
import 'english_lab_common.dart';

class PluralFreeTool extends StatefulWidget {
  final EnToBoard toBoard;
  const PluralFreeTool({super.key, required this.toBoard});
  @override
  State<PluralFreeTool> createState() => _PluralFreeToolState();
}

class _PluralFreeToolState extends State<PluralFreeTool> {
  final TextEditingController _ctrl = TextEditingController(text: 'mother-in-law');
  final ValueNotifier<int> _count = ValueNotifier<int>(3);
  bool _toSingular = false;
  bool _proper = false;

  static const List<String> _samples = [
    'child', 'knife', 'potato', 'cactus', 'mouse', 'quiz', 'sheep', 'information', 'scissors', 'analysis', 'phenomenon', 'stomach',
    'mother-in-law', 'passer-by', 'cup of tea', 'woman doctor', 'attorney general', 'CD', 'spoonful', 'policewoman', 'bureau', 'coffee',
  ];
  static const List<String> _samplesPl = ['children', 'knives', 'potatoes', 'cacti', 'mice', 'quizzes', 'babies', 'movies', 'leaves', 'analyses', 'criteria', 'mothers-in-law', 'passers-by', 'cups of tea', 'buses', 'houses', 'heroes', 'wolves'];

  static Map<String, String>? _emojiMap;
  static String? emojiFor(String word) {
    final Map<String, String> m = _emojiMap ??= () {
      final Map<String, String> out = <String, String>{};
      for (final EnTheme t in EnglishLabData.allThemes) {
        for (final EnWord w in t.words) {
          out[w.word.toLowerCase()] = w.emoji;
        }
      }
      out.addAll(const {
        'box': '📦', 'bus': '🚌', 'watch': '⌚', 'knife': '🔪', 'leaf': '🍃', 'wolf': '🐺', 'child': '🧒', 'person': '🧑', 'man': '👨', 'woman': '👩', 'foot': '🦶',
        'tooth': '🦷', 'mouse': '🐭', 'goose': '🪿', 'sheep': '🐑', 'fish': '🐟', 'deer': '🦌', 'cactus': '🌵', 'key': '🔑', 'toy': '🧸', 'baby': '👶', 'photo': '📷',
        'quiz': '📝', 'scissors': '✂️', 'glasses': '👓', 'jeans': '👖', 'shorts': '🩳', 'trousers': '👖', 'water': '💧', 'rice': '🍚', 'milk': '🥛', 'bread': '🍞',
        'coffee': '☕', 'tea': '🍵', 'honey': '🍯', 'cheese': '🧀', 'sugar': '🍬', 'money': '💰', 'information': 'ℹ️', 'advice': '💡', 'furniture': '🛋️', 'luggage': '🧳',
        'news': '📰', 'music': '🎵', 'cd': '💿', 'tv': '📺', 'atm': '🏧', 'dice': '🎲', 'die': '🎲', 'ox': '🐂', 'wife': '👰', 'thief': '🦹', 'hero': '🦸', 'potato': '🥔',
        'tomato': '🍅', 'volcano': '🌋', 'mosquito': '🦟', 'octopus': '🐙', 'virus': '🦠', 'bacterium': '🦠', 'fungus': '🍄', 'church': '⛪', 'dish': '🍽️', 'city': '🏙️',
        'party': '🎉', 'family': '👪', 'lady': '👩', 'shelf': '🗄️', 'loaf': '🍞', 'half': '🌓', 'calf': '🐄', 'life': '🌱', 'roof': '🏠', 'chief': '🧑‍✈️', 'chef': '🧑‍🍳',
        'cliff': '🏔️', 'giraffe': '🦒', 'zoo': '🦁', 'kangaroo': '🦘', 'piano': '🎹', 'radio': '📻', 'video': '📹', 'policeman': '👮', 'policewoman': '👮‍♀️', 'fireman': '🧑‍🚒',
        'snowman': '⛄', 'spoonful': '🥄', 'cup': '☕', 'glass': '🥛', 'bottle': '🍾', 'pair': '👟', 'computer': '💻', 'phone': '📱', 'house': '🏠', 'star': '⭐', 'moon': '🌙',
      });
      return out;
    }();
    return m[word.toLowerCase()];
  }

  static const Map<String, String> _ruleShort = {
    'regular': '+s', 'es': '+es', 'ies': 'y → ies', 'ys': 'vokal + y → +s', 'ves': 'f/fe → ves', 'fs': 'f/fe → +s', 'oes': 'o → oes', 'os': 'o → os', 'men': 'man → men',
    'irregular': 'Tak beraturan', 'same': 'Bentuk sama', 'latin': 'Latin / Yunani', 'foreign': 'Serapan asing', 'uncountable': 'Uncountable', 'tantum': 'Selalu jamak',
    'zzes': 'z → zzes', 'compound': 'Kata majemuk', 'acronym': 'Singkatan', 'number': 'Angka', 'letter': 'Huruf', 'proper': 'Nama diri', 'ful': '-ful', 'notnoun': 'Bukan kata benda',
    'pronoun': 'Kata ganti',
  };

  @override
  void dispose() {
    _ctrl.dispose();
    _count.dispose();
    super.dispose();
  }

  List<String> _items(String text) => text.split(RegExp(r'[,;\n]+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return ListView(padding: const EdgeInsets.fromLTRB(0, 0, 0, 20), children: [
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment<bool>(value: false, label: Text('Tunggal → Jamak'), icon: Icon(Icons.arrow_forward_rounded)),
            ButtonSegment<bool>(value: true, label: Text('Jamak → Tunggal'), icon: Icon(Icons.arrow_back_rounded)),
          ],
          selected: {_toSingular},
          onSelectionChanged: (s) => setState(() => _toSingular = s.first),
        ),
        if (!_toSingular)
          FilterChip(
            label: const Text('Nama diri (the Kennedys)'),
            selected: _proper,
            onSelected: (v) => setState(() => _proper = v),
          ),
      ]),
      const SizedBox(height: 10),
      TextField(
        controller: _ctrl,
        minLines: 1,
        maxLines: 4,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        decoration: InputDecoration(
          labelText: _toSingular ? 'Ketik kata benda jamak apa saja' : 'Ketik kata / frasa benda apa saja',
          helperText: 'Boleh frasa (cup of tea, red apple, mother-in-law). Pisahkan dengan koma atau baris baru untuk banyak kata sekaligus.',
          border: const OutlineInputBorder(),
          prefixIcon: const Icon(Icons.edit_rounded),
          suffixIcon: IconButton(tooltip: 'Hapus', icon: const Icon(Icons.clear_rounded), onPressed: _ctrl.clear),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final String w in _toSingular ? _samplesPl : _samples) ActionChip(label: Text(w), onPressed: () => _ctrl.text = w),
      ]),
      const SizedBox(height: 12),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: _ctrl,
        builder: (ctx, v, _) {
          final List<String> items = _items(v.text);
          if (items.isEmpty) return Padding(padding: const EdgeInsets.all(20), child: Text('Ketik sebuah kata benda…', style: TextStyle(color: t.textSecondary)));
          if (items.length > 1) return _toSingular ? _batchSingular(t, items) : _batchPlural(t, items);
          return _toSingular ? _singleSingular(t, items.first) : _singlePlural(t, items.first);
        },
      ),
    ]);
  }

  // ---------------------------------------------------------------- satu kata
  Widget _singlePlural(BoardTheme t, String text) {
    final EnPluralResult r = EnglishPlural.pluralize(text, proper: _proper);
    final String? emoji = emojiFor(r.head);
    final bool notNoun = r.ruleId == 'notnoun';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (r.looksPlural)
        _banner(t, Icons.info_outline_rounded, const Color(0xFFF59E0B), 'Kata yang kamu tulis sudah berbentuk jamak. Bentuk tunggalnya: “${r.singular}”.'),
      if (notNoun) _banner(t, Icons.warning_amber_rounded, const Color(0xFFEF4444), r.explanation),
      EnCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (emoji != null) Padding(padding: const EdgeInsets.only(right: 10), child: Text(emoji, style: const TextStyle(fontSize: 46))),
            Expanded(
              child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 4, children: [
                _bigWord(t, r.singular, 'SINGULAR'),
                const Icon(Icons.arrow_forward_rounded, size: 28, color: kEnAccent),
                _bigWord(t, r.plural, 'PLURAL', highlightFrom: r.singular),
              ]),
            ),
            Column(children: [
              EnSpeak(r.countable && r.changes ? 'one ${r.singular}, two ${r.plural}' : '${r.singular}. ${r.plural}', size: 28),
              EnSpeak(r.plural, size: 20, speed: 0.3),
            ]),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            _badge(r.countabilityLabel, _countColor(r.countability)),
            _badge('Aturan: ${_ruleShort[r.ruleId] ?? r.ruleId}', kEnAccent),
            if (r.endingSound != '—') _badge('Akhiran dibaca ${r.endingSound}', const Color(0xFF0EA5E9)),
            _badge(r.known ? 'Ada di kamus pengecualian' : 'Memakai aturan ejaan umum', r.known ? const Color(0xFF22C55E) : const Color(0xFF64748B)),
          ]),
          if (r.alternatives.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('Juga benar:', style: TextStyle(fontWeight: FontWeight.w700, color: t.textSecondary)),
              for (final String a in r.alternatives)
                ActionChip(avatar: const Icon(Icons.volume_up_rounded, size: 16, color: kEnAccent), label: Text(a), onPressed: () => EnglishVoice.instance.speak(a)),
            ]),
          ],
          const Divider(height: 18),
          Text(r.explanation, style: TextStyle(color: t.textPrimary, height: 1.45)),
          if (r.note.isNotEmpty && !notNoun) ...[
            const SizedBox(height: 4),
            Text('Catatan: ${r.note}', style: TextStyle(color: t.textSecondary, fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: 6),
          Text(EnglishPlural.rules[r.ruleId] ?? '', style: TextStyle(fontSize: 12, color: t.textSecondary)),
        ]),
      ),
      if (!notNoun && r.ruleId != 'pronoun') ...[
        const SizedBox(height: 10),
        _forms(t, r),
        const SizedBox(height: 10),
        _counter(t, r, emoji),
        const SizedBox(height: 10),
        _examples(t, r),
      ],
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerLeft,
        child: ProButton.outlined(
          onPressed: () => widget.toBoard('${emoji ?? '📘'} ${r.singular} → ${r.plural}${r.alternatives.isEmpty ? '' : '  (juga: ${r.alternatives.join(', ')})'}\n${r.countabilityLabel} · ${_ruleShort[r.ruleId] ?? ''}\n${r.explanation}\n${r.examples.take(3).join('\n')}'),
          icon: const Icon(Icons.copy_rounded),
          label: const Text('Salin'),
        ),
      ),
    ]);
  }

  Widget _singleSingular(BoardTheme t, String text) {
    final EnSingularResult r = EnglishPlural.singularize(text);
    final String last = r.singular.split(RegExp(r'[ -]')).first;
    final String? emoji = emojiFor(r.singular) ?? emojiFor(last);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!r.wasPlural) _banner(t, Icons.info_outline_rounded, const Color(0xFFF59E0B), 'Kata ini tampaknya sudah tunggal atau tidak dikenali sebagai jamak.'),
      EnCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (emoji != null) Padding(padding: const EdgeInsets.only(right: 10), child: Text(emoji, style: const TextStyle(fontSize: 46))),
            Expanded(
              child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 4, children: [
                _bigWord(t, r.input.trim(), 'PLURAL'),
                const Icon(Icons.arrow_forward_rounded, size: 28, color: kEnAccent),
                _bigWord(t, r.singular, 'SINGULAR'),
              ]),
            ),
            EnSpeak('${r.input.trim()}. ${r.singular}', size: 28),
          ]),
          if (r.alternatives.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Bisa juga: ${r.alternatives.join(', ')}', style: TextStyle(fontWeight: FontWeight.w700, color: t.textSecondary)),
          ],
          const Divider(height: 18),
          Text(r.explanation, style: TextStyle(color: t.textPrimary, height: 1.45)),
        ]),
      ),
    ]);
  }

  // ---------------------------------------------------------------- banyak kata
  Widget _batchPlural(BoardTheme t, List<String> items) {
    final List<EnPluralResult> rs = [for (final String s in items.take(60)) EnglishPlural.pluralize(s, proper: _proper)];
    return EnCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('${rs.length} kata', style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary)),
          const Spacer(),
          TextButton.icon(onPressed: () => EnglishVoice.instance.speak(rs.map((r) => '${r.singular}, ${r.plural}.').join(' ')), icon: const Icon(Icons.volume_up_rounded), label: const Text('Bacakan semua')),
          TextButton.icon(
            onPressed: () => widget.toBoard('Singular → Plural\n${rs.map((r) => '• ${r.singular} → ${r.plural}${r.alternatives.isEmpty ? '' : ' / ${r.alternatives.first}'}  (${_ruleShort[r.ruleId] ?? ''})').join('\n')}'),
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Salin tabel'),
          ),
        ]),
        const Divider(height: 10),
        _row(t, const ['Singular', 'Plural', 'Aturan', 'Jenis'], header: true),
        for (final EnPluralResult r in rs)
          _row(t, [
            '${emojiFor(r.head) ?? ''} ${r.singular}'.trim(),
            r.plural + (r.alternatives.isEmpty ? '' : '  / ${r.alternatives.join(' / ')}'),
            _ruleShort[r.ruleId] ?? r.ruleId,
            r.looksPlural ? 'sudah jamak' : r.countabilityLabel.split(' (').first,
          ], speak: '${r.singular}, ${r.plural}'),
      ]),
    );
  }

  Widget _batchSingular(BoardTheme t, List<String> items) {
    final List<EnSingularResult> rs = [for (final String s in items.take(60)) EnglishPlural.singularize(s)];
    return EnCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('${rs.length} kata', style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary)),
          const Spacer(),
          TextButton.icon(
            onPressed: () => widget.toBoard('Plural → Singular\n${rs.map((r) => '• ${r.input.trim()} → ${r.singular}').join('\n')}'),
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Salin tabel'),
          ),
        ]),
        const Divider(height: 10),
        _row(t, const ['Plural', 'Singular', 'Keterangan', ''], header: true),
        for (final EnSingularResult r in rs) _row(t, [r.input.trim(), r.singular + (r.alternatives.isEmpty ? '' : ' / ${r.alternatives.join(' / ')}'), r.wasPlural ? '✓' : 'sudah tunggal?', ''], speak: '${r.input}, ${r.singular}'),
      ]),
    );
  }

  Widget _row(BoardTheme t, List<String> c, {bool header = false, String? speak}) {
    final TextStyle st = TextStyle(fontWeight: header ? FontWeight.w700 : FontWeight.w600, fontSize: header ? 12 : 14, color: header ? t.textSecondary : t.textPrimary);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(flex: 3, child: Text(c[0], style: st)),
        Expanded(flex: 4, child: Text(c[1], style: header ? st : st.copyWith(color: kEnAccent, fontWeight: FontWeight.w700))),
        Expanded(flex: 3, child: Text(c[2], style: st.copyWith(fontSize: 12))),
        Expanded(flex: 3, child: Text(c[3], style: st.copyWith(fontSize: 11.5, color: t.textSecondary))),
        SizedBox(width: 36, child: speak == null ? null : EnSpeak(speak, size: 18)),
      ]),
    );
  }

  // ---------------------------------------------------------------- bagian
  Widget _forms(BoardTheme t, EnPluralResult r) {
    final String s = r.singular, p = r.plural;
    final List<List<String>> rows = [
      if (r.countability == EnCountability.countable || r.countability == EnCountability.both || r.countability == EnCountability.same) ...[
        ['Dengan a / an', '${EnglishPlural.article(s)} $s'],
        ['Penunjuk', 'this $s → these $p · that $s → those $p'],
        ['To be', 'The $s is … → The $p are …'],
        ['Posesif', '${r.possessiveSingular} (milik satu) · ${r.possessivePlural} (milik banyak)'],
        ['Kata tanya', 'How many $p …?'],
      ] else if (r.countability == EnCountability.uncountable) ...[
        ['Penentu', 'some $s · much $s · a lot of $s · a little $s'],
        ['To be', 'The $s is … (selalu tunggal)'],
        ['Kata tanya', 'How much $s …?'],
        ['Menghitung', '${EnglishPlural.article(r.unit ?? 'piece')} ${r.unit ?? 'piece'} of $s → two ${EnglishPlural.pluralize(r.unit ?? 'piece').plural} of $s'],
      ] else ...[
        ['To be', 'The $p are … (selalu jamak)'],
        ['Penunjuk', 'these $p · those $p'],
        if (r.unit == 'pair') ['Menghitung', 'a pair of $p → two pairs of $p'],
      ],
    ];
    return EnCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Bentuk & pemakaian', style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary)),
        const SizedBox(height: 6),
        for (final List<String> row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 120, child: Text(row[0], style: TextStyle(color: t.textSecondary, fontWeight: FontWeight.w700))),
              Expanded(child: Text(row[1], style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w600))),
              EnSpeak(row[1].replaceAll('→', ',').replaceAll('·', ',').replaceAll('…', '').replaceAll(RegExp(r'\(.*?\)'), ''), size: 17),
            ]),
          ),
      ]),
    );
  }

  Widget _counter(BoardTheme t, EnPluralResult r, String? emoji) {
    return EnCard(
      child: ValueListenableBuilder<int>(
        valueListenable: _count,
        builder: (ctx, n, _) {
          final String phrase = _countPhrase(r, n);
          final bool single = n == 1 || (n == 0 && r.countability == EnCountability.uncountable);
          final String sentence = 'There ${single ? 'is' : 'are'} $phrase.';
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('Hitung', style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary)),
              Expanded(child: Slider(value: n.toDouble(), min: 0, max: 10, divisions: 10, label: '$n', onChanged: (v) => _count.value = v.round())),
              Text('$n', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: t.textPrimary)),
            ]),
            SizedBox(
              height: 64,
              child: n == 0
                  ? Center(child: Text('(tidak ada)', style: TextStyle(color: t.textSecondary)))
                  : ListView(scrollDirection: Axis.horizontal, children: [
                      for (int i = 0; i < n; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: emoji != null
                              ? Text(emoji, style: const TextStyle(fontSize: 40))
                              : Chip(label: Text(r.head), visualDensity: VisualDensity.compact),
                        ),
                    ]),
            ),
            Row(children: [
              Expanded(child: Text(sentence, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: t.textPrimary))),
              EnSpeak(sentence, size: 24),
            ]),
          ]);
        },
      ),
    );
  }

  static String _countPhrase(EnPluralResult r, int n) {
    final String s = r.singular, p = r.plural;
    switch (r.countability) {
      case EnCountability.uncountable:
        final String u = r.unit ?? 'piece';
        if (n == 0) return 'no $s';
        return n == 1 ? '${EnglishPlural.article(u)} $u of $s' : '${EnglishMorph.numberWord(n)} ${EnglishPlural.pluralize(u).plural} of $s';
      case EnCountability.pluralOnly:
        if (r.unit == 'pair') return n == 0 ? 'no $p' : (n == 1 ? 'a pair of $p' : '${EnglishMorph.numberWord(n)} pairs of $p');
        return n == 0 ? 'no $p' : 'some $p';
      case EnCountability.same:
      case EnCountability.countable:
      case EnCountability.both:
        if (n == 0) return 'no $p';
        if (n == 1) return '${EnglishPlural.article(s)} $s';
        return '${EnglishMorph.numberWord(n)} $p';
    }
  }

  Widget _examples(BoardTheme t, EnPluralResult r) {
    return EnCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Contoh kalimat', style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary)),
        const SizedBox(height: 4),
        for (final String e in r.examples)
          Row(children: [
            Expanded(child: Text(e, style: TextStyle(fontSize: 15, color: t.textPrimary))),
            EnSpeak(e, size: 18),
          ]),
      ]),
    );
  }

  // ---------------------------------------------------------------- kecil
  Widget _bigWord(BoardTheme t, String w, String label, {String? highlightFrom}) {
    final TextStyle base = TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: t.textPrimary);
    Widget word = Text(w, style: base);
    if (highlightFrom != null && w != highlightFrom) {
      // warnai bagian yang berubah
      final String a = highlightFrom.toLowerCase(), b = w.toLowerCase();
      int i = 0;
      while (i < a.length && i < b.length && a[i] == b[i]) {
        i++;
      }
      word = Text.rich(TextSpan(children: [
        TextSpan(text: w.substring(0, i)),
        TextSpan(text: w.substring(i), style: const TextStyle(color: Color(0xFFF59E0B))),
      ]), style: base);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: TextStyle(fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w600, color: t.textSecondary)),
      word,
    ]);
  }

  Widget _badge(String s, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: c.withOpacity(0.14), borderRadius: BorderRadius.circular(20), border: Border.all(color: c.withOpacity(0.5))),
        child: Text(s, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c)),
      );

  Widget _banner(BoardTheme t, IconData icon, Color c, String s) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: c.withOpacity(0.12), borderRadius: BorderRadius.circular(12), border: Border.all(color: c.withOpacity(0.5))),
        child: Row(children: [Icon(icon, color: c), const SizedBox(width: 8), Expanded(child: Text(s, style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w600)))]),
      );

  static Color _countColor(EnCountability c) => const {
        EnCountability.countable: Color(0xFF22C55E),
        EnCountability.uncountable: Color(0xFF0EA5E9),
        EnCountability.both: Color(0xFF8B5CF6),
        EnCountability.pluralOnly: Color(0xFFF97316),
        EnCountability.same: Color(0xFF64748B),
      }[c]!;
}
