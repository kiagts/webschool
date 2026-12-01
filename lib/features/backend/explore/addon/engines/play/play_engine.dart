// ============================================================================
// ENGINE ADDON: PINTU TUNGGAL  (engine id: "play")
// Satu engine untuk semua materi bermain: membaca format baru (content +
// games + skin) maupun paket lama english_vocab / edu_games lewat adapter
// PlayPack. Setiap game dijalankan oleh "runner" sesuai jenis templatenya:
//   • widget    → 22 game ringan (TTS, cari kata, kuis, ular tangga, …)
//   • vocab     → komponen lab Bahasa Inggris (kartu, kuis dengar, hujan gambar…)
//   • adventure → peta petualangan
//   • flame     → arcade (pembaruan berikutnya → "segera hadir")
// Aset bertanda "lazy" diunduh per game saat pertama dibuka (AddonAssets).
// Skor: kunci = id game (vocab_set: "<idGame>:<mode>", sama dengan paket lama).
// ============================================================================

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:skulhub/models/marketplace/addon/play_format.dart';

import '../../services/addon_assets.dart';
import '../../widgets/addon_notify.dart';
import '../engine_api.dart';
import '../games/adventure.dart';
import '../games/edu_games_engine.dart';
import '../games/game_kit.dart';
import '../labs/wb/modules/whiteboard/widgets/english_emoji.dart';
import '../labs/wb/modules/whiteboard/widgets/english_fx.dart';
import '../labs/wb/modules/whiteboard/widgets/english_games_pane.dart';
import '../labs/wb/modules/whiteboard/widgets/english_vocab_pane.dart';
import '../labs/wb/utils/english/english_lab_data.dart';
import 'arcade/arcade_screen.dart' deferred as arcade; // Flame dimuat hanya saat arcade dibuka
import 'multi/multi_hub_screen.dart' deferred as multi; // Realtime Database dimuat hanya saat Main Bersama dibuka
import 'play_music.dart';

class PlayEngine extends StatefulWidget {
  final AddonEngineContext ctx;
  const PlayEngine({super.key, required this.ctx});
  @override
  State<PlayEngine> createState() => _PlayEngineState();
}

class _PlayEngineState extends State<PlayEngine> {
  late final PlayPack _pp = PlayPack.from(widget.ctx.pack);
  late final ValueNotifier<Map<String, dynamic>> _scores = ValueNotifier<Map<String, dynamic>>(Map<String, dynamic>.from(widget.ctx.scores));
  final ValueNotifier<(String, double)?> _loading = ValueNotifier<(String, double)?>(null);
  final ValueNotifier<int> _assetTick = ValueNotifier<int>(0);

  AddonPack get _pack => widget.ctx.pack;
  bool _musicOn = false;
  Color get _accent => _pp.skin.accent != null ? Color(_pp.skin.accent!) : EnFx.sky;

  @override
  void initState() {
    super.initState();
    EnPictures.bytesOf = (p) => _pack.asset(p);
    EnEmojiPack.ensure();
    // kulit (latar/sampul) dimuat diam-diam
    if (_pp.skinAssets.isNotEmpty) {
      AddonAssets.instance.prepare(_pack, _pp.skinAssets).then((_) {
        if (!mounted) return;
        _assetTick.value++;
        _musicOn = true;
        PlayMusic.instance.start(_pack, _pp.skin.music);
      });
    }
    final String? first = widget.ctx.initialItem;
    if (first != null && _pp.game(first) != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(_pp.game(first)!);
      });
    }
  }

  @override
  void dispose() {
    if (_musicOn) PlayMusic.instance.release();
    EnPictures.bytesOf = null;
    EnPictures.reset();
    _scores.dispose();
    _loading.dispose();
    _assetTick.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ skor
  void _report(String key, int score, int total) {
    final Map<String, dynamic> m = Map<String, dynamic>.from(_scores.value);
    final Map prev = m[key] as Map? ?? const {};
    final int best = gInt(prev['best'], -1);
    m[key] = {'best': score > best ? score : best, 'total': total, 'last': score, 'played': gInt(prev['played'], 0) + 1};
    _scores.value = m;
    widget.ctx.onScore(key, score, total);
  }

  /// Bintang terbaik sebuah game (-1 = belum dimainkan).
  int _stars(PlayGame g) {
    int best = -1;
    _scores.value.forEach((k, v) {
      if ((k == g.id || k.startsWith('${g.id}:')) && v is Map) {
        final int s = GameOutcome.starsFor(gInt(v['best'], 0), gInt(v['total'], 1));
        if (s > best) best = s;
      }
    });
    return best;
  }

  bool _locked(PlayGame g) {
    final String? r = g.requires;
    if (r == null) return false;
    final PlayGame? need = _pp.game(r);
    return need != null && _stars(need) < 1;
  }

  // ------------------------------------------------------------------ buka game
  Future<void> _open(PlayGame g) async {
    final PlayTemplate? t = g.def;
    if (t == null) {
      AddonNotify.info(context, 'Jenis permainan ini belum didukung aplikasi versi ini. Coba perbarui aplikasi.');
      return;
    }
    if (!t.available) {
      AddonNotify.info(context, '"${t.label}" segera hadir di pembaruan aplikasi berikutnya.', title: 'Segera hadir');
      return;
    }
    if (_locked(g)) {
      AddonNotify.info(context, 'Selesaikan "${_pp.game(g.requires!)?.title ?? g.requires}" dulu untuk membuka permainan ini.', title: 'Masih terkunci');
      return;
    }
    if (_loading.value != null) return;
    HapticFeedback.selectionClick();

    // aset game ini (termasuk game lain yang dipanggil petualangan)
    final Set<String> need = <String>{..._pp.assetsFor(g)};
    if (t.kind == PlayKind.adventure) {
      for (final Map<String, dynamic> l in gMaps(g.data['levels'])) {
        final String ref = gStr((l['challenge'] as Map?)?['ref']);
        final PlayGame? rg = ref.isEmpty ? null : _pp.game(ref);
        if (rg != null) need.addAll(_pp.assetsFor(rg));
      }
    }
    if (AddonAssets.instance.missingCount(_pack, need) > 0) {
      _loading.value = (g.title, 0);
      final List<String> failed = await AddonAssets.instance.prepare(_pack, need, onProgress: (p) => _loading.value = (g.title, p));
      _loading.value = null;
      _assetTick.value++;
      if (!mounted) return;
      if (failed.isNotEmpty) {
        AddonNotify.warning(context, '${failed.length} gambar/suara belum bisa diunduh. Periksa internet — permainan tetap dibuka.');
      }
    }
    if (!mounted) return;
    switch (t.kind) {
      case PlayKind.widget:
        final GameDef? def = EduGames.of(t.id);
        if (def == null) return;
        await GamePlayPage.open(context, def: def, data: _pp.resolve(g), pack: _pack, title: g.title, onOutcome: (o) => _report(g.id, o.score, o.total));
      case PlayKind.vocab:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => _VocabRunner(game: g, theme: _themeOf(g), onScore: _report),
          ),
        );
      case PlayKind.adventure:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AdventurePage(
              advId: g.id,
              data: _pp.resolve(g),
              pack: _pack,
              color: _accent,
              scores: _scores.value,
              onScore: _report,
              modules: {for (final PlayGame x in _pp.games) x.id: _pp.resolve(x)},
              defOf: (type) => type == 'adventure' ? null : EduGames.of(type),
            ),
          ),
        );
        _scores.value = Map<String, dynamic>.from(_scores.value);
      case PlayKind.flame:
        _loading.value = (g.title, 0);
        try {
          await arcade.loadLibrary();
        } catch (_) {
          _loading.value = null;
          if (mounted) AddonNotify.error(context, 'Permainan gagal dimuat. Periksa internet lalu coba lagi.');
          return;
        }
        _loading.value = null;
        if (!mounted) return;
        await arcade.ArcadeScreen.open(context, template: t.id, title: g.title, data: _pp.resolve(g), pack: _pack, accent: _accent, onFinish: (s, n) => _report(g.id, s, n));
    }
  }

  Future<void> _openMulti() async {
    try {
      await multi.loadLibrary();
    } catch (_) {
      if (mounted) AddonNotify.error(context, 'Fitur Main Bersama gagal dimuat. Periksa internet lalu coba lagi.');
      return;
    }
    if (mounted) await multi.MultiHubScreen.openForPack(context, _pp);
  }

  EnTheme _themeOf(PlayGame g) {
    final Map<String, dynamic> d = _pp.resolve(g);
    final Map<String, dynamic>? meta = _pp.themes[gStr(d['theme'])];
    final List<EnWord> words = [
      for (final Map<String, dynamic> w in gMaps(d['words']))
        if (gStr(w['word']).isNotEmpty) EnWord(gStr(w['word']), gStr(w['pos']), gStr(w['ipa']), gStr(w['meaning']), gStr(w['example']), gStr(w['emoji']), image: gStr(w['image']).isEmpty ? null : gStr(w['image'])),
    ];
    return EnTheme(g.id, gStr(meta?['title'], g.title), gStr(meta?['title_id']), gStr(meta?['emoji'] ?? g.cover, '📚'), words, games: gStrs(d['games']));
  }

  // ------------------------------------------------------------------ tampilan
  @override
  Widget build(BuildContext context) {
    final List<PlayGame> games = _pp.visibleGames;
    if (games.isEmpty) return const GameEmpty('Addon ini belum berisi permainan.');
    final List<String> groups = <String>[];
    for (final PlayGame g in games) {
      final String k = g.group ?? '';
      if (!groups.contains(k)) groups.add(k);
    }
    return Container(
      color: EnFx.bg,
      child: Stack(
        children: [
          ListenableBuilder(
            listenable: Listenable.merge([_scores, _assetTick]),
            builder: (_, __) => CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _hero(games)),
                for (final String grp in groups) ...[
                  if (groups.length > 1 || grp.isNotEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                      sliver: SliverToBoxAdapter(child: Text(grp.isEmpty ? 'Permainan' : grp, style: EnFx.h(14))),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                    sliver: SliverGrid(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 230, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 172),
                      delegate: SliverChildListDelegate([
                        for (final PlayGame g in games)
                          if ((g.group ?? '') == grp) _card(g),
                      ]),
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 28)),
              ],
            ),
          ),
          ValueListenableBuilder<(String, double)?>(
            valueListenable: _loading,
            builder: (_, l, __) => l == null ? const SizedBox.shrink() : _loadingOverlay(l.$1, l.$2),
          ),
        ],
      ),
    );
  }

  Widget _hero(List<PlayGame> games) {
    final List<PlayGame> scored = games.where((g) => g.def?.available ?? false).toList();
    final int earned = scored.fold<int>(0, (s, g) => s + (_stars(g) < 0 ? 0 : _stars(g)));
    final int possible = scored.length * 3;
    final int played = scored.where((g) => _stars(g) >= 0).length;
    final String? bg = _pp.skin.cover ?? _pp.skin.background;
    final bool hasBg = bg != null && (_pack.isReady(bg) || bg.startsWith('http'));
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: 128,
          color: _accent.withOpacity(EnFx.dark ? 0.16 : 0.12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasBg) Opacity(opacity: 0.35, child: GameMedia(bg, _pack, fit: BoxFit.cover)),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(_pack.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: EnFx.h(18)),
                        ),
                        const PlayMuteButton(size: 36),
                      ],
                    ),
                    // Lebar HP siswa beragam (≈320–430 dp): teks lencana dipendekkan & diperkecil
                    // bila perlu, tombol jadi ikon saja di layar yang sangat sempit.
                    LayoutBuilder(
                      builder: (_, box) {
                        final double w = box.maxWidth;
                        final bool longText = w >= 370;
                        final bool labeled = w >= 270;
                        return Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      EnFxPill('$earned/$possible', icon: Icons.star_rounded, color: const Color(0xFFF59E0B)),
                                      const SizedBox(width: 6),
                                      EnFxPill(longText ? '$played/${scored.length} dimainkan' : '$played/${scored.length}', icon: Icons.sports_esports_rounded),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (labeled) EnFxButton('Main Bersama', icon: Icons.groups_rounded, primary: true, height: 36, onTap: _openMulti) else _MultiIconButton(onTap: _openMulti),
                          ],
                        );
                      },
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(minHeight: 5, value: possible == 0 ? 0 : earned / possible, backgroundColor: EnFx.line, color: _accent),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(PlayGame g) {
    final PlayTemplate? t = g.def;
    final bool soon = t == null || !t.available;
    final bool locked = !soon && _locked(g);
    final int stars = _stars(g);
    final List<String> assets = soon ? const [] : _pp.assetsFor(g);
    final int missing = AddonAssets.instance.missingCount(_pack, assets);
    final int bytes = AddonAssets.instance.missingBytes(_pack, assets);
    final Color c = _colorOf(t);
    return Opacity(
      opacity: soon || locked ? 0.62 : 1,
      child: Material(
        color: EnFx.surface,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(g),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  color: c.withOpacity(EnFx.dark ? 0.14 : 0.10),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(child: _coverOf(g, t, c)),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: soon
                            ? EnFxPill('Segera', icon: Icons.schedule_rounded)
                            : locked
                            ? EnFxPill('Terkunci', icon: Icons.lock_rounded)
                            : missing > 0
                            ? EnFxPill(bytes > 0 ? _size(bytes) : 'Unduh', icon: Icons.download_rounded)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      g.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: EnFx.ink),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(t?.label ?? g.template, maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.t(11)),
                        ),
                        if (!soon)
                          for (int i = 0; i < 3; i++) Icon(Icons.star_rounded, size: 14, color: i < stars ? const Color(0xFFF59E0B) : EnFx.line),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _coverOf(PlayGame g, PlayTemplate? t, Color c) {
    final String? cover = g.cover;
    if (cover != null && GameMedia.isPicture(cover) && (_pack.isReady(cover) || cover.startsWith('http'))) {
      return GameMedia(cover, _pack, fit: BoxFit.cover);
    }
    if (cover != null && !GameMedia.isPicture(cover)) return EnEmoji(cover, size: 46);
    return Icon(_iconOf(t), size: 38, color: c);
  }

  static Color _colorOf(PlayTemplate? t) => switch (t?.category) {
    PlayFormat.catVocab => EnFx.sky,
    PlayFormat.catWord => const Color(0xFFF59E0B),
    PlayFormat.catConcept => EnFx.teal,
    PlayFormat.catArcade => const Color(0xFFF43F5E),
    PlayFormat.catBoard => const Color(0xFFEC4899),
    PlayFormat.catAdventure => const Color(0xFF34D399),
    _ => EnFx.sky,
  };

  static IconData _iconOf(PlayTemplate? t) {
    if (t == null) return Icons.extension_rounded;
    final GameDef? d = t.kind == PlayKind.widget || t.kind == PlayKind.adventure ? EduGames.of(t.id) : null;
    if (d != null) return d.icon;
    return switch (t.id) {
      'vocab_set' => Icons.auto_stories_rounded,
      'cards' => Icons.style_rounded,
      'listen_quiz' => Icons.hearing_rounded,
      'picture_quiz' => Icons.image_search_rounded,
      'spell' => Icons.keyboard_rounded,
      'falling_pictures' => Icons.water_drop_rounded,
      'guess_picture' => Icons.blur_on_rounded,
      'memory_match' => Icons.grid_view_rounded,
      'runner' => Icons.directions_run_rounded,
      'shooter' => Icons.gps_fixed_rounded,
      'catcher' => Icons.shopping_basket_rounded,
      'maze' => Icons.route_rounded,
      'balloon_pop' => Icons.bubble_chart_rounded,
      'platformer' => Icons.terrain_rounded,
      _ => Icons.sports_esports_rounded,
    };
  }

  static String _size(int b) => b >= 1024 * 1024 ? '${(b / 1024 / 1024).toStringAsFixed(1)} MB' : '${(b / 1024).ceil()} KB';

  Widget _loadingOverlay(String title, double p) {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withOpacity(0.35),
        child: Center(
          child: Container(
            width: 280,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            decoration: BoxDecoration(color: EnFx.sheet, borderRadius: BorderRadius.circular(20)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_download_rounded, size: 30, color: _accent),
                const SizedBox(height: 10),
                Text('Menyiapkan "$title"', textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: EnFx.h(14)),
                const SizedBox(height: 4),
                Text('Gambar & suara diunduh sekali, berikutnya bisa tanpa internet.', textAlign: TextAlign.center, style: EnFx.t(11.5)),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(minHeight: 6, value: p <= 0 ? null : p, backgroundColor: EnFx.line, color: _accent),
                ),
                const SizedBox(height: 6),
                Text('${(p * 100).round()}%', style: EnFx.t(11)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// RUNNER KOSAKATA — komponen lab Bahasa Inggris, layar penuh
// ============================================================================
class _VocabRunner extends StatelessWidget {
  final PlayGame game;
  final EnTheme theme;
  final void Function(String key, int score, int total) onScore;
  const _VocabRunner({required this.game, required this.theme, required this.onScore});

  @override
  Widget build(BuildContext context) {
    void back() => Navigator.of(context).maybePop();
    final String t = game.def?.id ?? game.template;
    final Widget body = switch (t) {
      'falling_pictures' => EnFxStage(
        title: game.title,
        onBack: back,
        body: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: EnRainGame(theme: theme, mode: gInt(game.rules['mode'], 0), onScore: (s, n) => onScore(game.id, s, n)),
        ),
      ),
      'guess_picture' => EnFxStage(
        title: game.title,
        onBack: back,
        body: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: EnGuessGame(theme: theme, onScore: (s, n) => onScore(game.id, s, n)),
        ),
      ),
      'memory_match' => EnFxStage(
        title: game.title,
        onBack: back,
        body: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: EnMemoryGame(theme: theme, onScore: (s, n) => onScore(game.id, s, n)),
        ),
      ),
      'vocab_set' => EnVocabPane(title: game.title, themes: [theme], includeGames: true, onBack: back, onScore: (_, mode, s, n) => onScore('${game.id}:$mode', s, n)),
      _ => EnVocabPane(title: game.title, themes: [theme], onlyModes: [t], onBack: back, onScore: (_, __, s, n) => onScore(game.id, s, n)),
    };
    return Scaffold(
      backgroundColor: EnFx.bg,
      body: SafeArea(child: body),
    );
  }
}

/// Tombol "Main Bersama" versi ikon untuk layar sempit (warna utama tetap).
class _MultiIconButton extends StatelessWidget {
  final VoidCallback onTap;
  const _MultiIconButton({required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Main Bersama',
      child: Material(
        color: EnFx.sky,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(width: 36, height: 36, child: Icon(Icons.groups_rounded, size: 19, color: EnFx.onGrad)),
        ),
      ),
    );
  }
}
