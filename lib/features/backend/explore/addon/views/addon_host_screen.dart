import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import '../engines/engine_api.dart';
import '../engines/engine_registry.dart';
import '../services/addon_audio.dart';
import '../services/addon_manager.dart';
import '../widgets/addon_card.dart';

/// Layar penuh tempat engine addon berjalan.
/// 1) cek akses (Premium / masa tenggang offline)  2) baca paket dari perangkat
/// 3) muat kode engine (deferred)                   4) jalankan engine
class AddonHostScreen extends StatefulWidget {
  final AddonModel addon;

  /// Materi yang langsung dibuka (mis. dari blok "lab" di E-Course).
  final String? initialItem;
  const AddonHostScreen({super.key, required this.addon, this.initialItem});

  @override
  State<AddonHostScreen> createState() => _AddonHostScreenState();
}

class _AddonHostScreenState extends State<AddonHostScreen> {
  final AddonManager _mgr = AddonManager.to;
  // tanpa setState: "Coba lagi" cukup mengganti Future di notifier ini
  late final ValueNotifier<Future<AddonEngineContext>> _future = ValueNotifier<Future<AddonEngineContext>>(_prepare());

  @override
  void dispose() {
    _future.dispose();
    super.dispose();
  }

  Future<AddonEngineContext> _prepare() async {
    final AddonModel a = widget.addon;
    if (!await _mgr.canOpenInstalled(a)) {
      throw AddonException(AddonManager.accessMessage(_mgr.accessFor(a)));
    }
    final AddonEngineInfo? engine = AddonEngineRegistry.of(a.engine);
    if (engine == null || !engine.available) throw AddonException(AddonManager.accessMessage(AddonAccess.unavailable));
    final List<Object> r = await Future.wait<Object>([_mgr.loadForOpen(a), engine.load().then((_) => true), _mgr.loadScores(a.id!)]);
    final AddonPack pack = r[0] as AddonPack;
    final Map<String, dynamic> scores = r[2] as Map<String, dynamic>;
    if (pack.engineMinVersion > engine.version) throw AddonException(AddonManager.accessMessage(AddonAccess.needAppUpdate));
    _mgr.markOpened(a.id!);
    return AddonEngineContext(addon: a, pack: pack, scores: scores, onScore: (m, s, t) => _mgr.saveScore(a, m, s, t), openAddon: _openAddon, initialItem: widget.initialItem);
  }

  /// Buka addon lain (blok "lab" di E-Course) — lab bawaan langsung terbuka di materi [item].
  Future<void> _openAddon(BuildContext context, String addonId, {String? item}) async {
    try {
      final DocumentSnapshot d = await Get.find<FirestoreReferences>().addonRef.doc(addonId).get();
      if (!d.exists) throw AddonException('Addon "$addonId" tidak ditemukan.');
      final AddonModel other = AddonModel.fromFirestore(d);
      if (!_mgr.isReady(other)) throw AddonException('Pasang "${other.title ?? addonId}" terlebih dahulu dari menu Explore.');
      if (!await _mgr.canOpenInstalled(other)) throw AddonException(AddonManager.accessMessage(_mgr.accessFor(other)));
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AddonHostScreen(addon: other, initialItem: item),
        ),
      );
    } catch (e) {
      if (context.mounted) AddonNotify.warning(context, e is AddonException ? e.message : '$e', title: 'Belum bisa dibuka');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AddonModel a = widget.addon;
    final AddonUi ui = AddonUi.of(context);
    final Color sc = AddonSubjectStyle.color(a.subject);
    final String ver = a.isBuiltin && !_mgr.isInstalled(a.id) ? 'bawaan' : 'v${_mgr.installed[a.id]?.version ?? a.version ?? '1.0.0'}';
    return Scaffold(
      backgroundColor: ui.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // header lembut
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
              child: Row(
                children: [
                  AddonCircleButton(icon: Remix.arrow_left_s_line, onTap: () => Navigator.of(context).maybePop(), tooltip: 'Kembali'),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(color: ui.soft(sc, 0.16), borderRadius: BorderRadius.circular(12)),
                    child: Icon(AddonSubjectStyle.typeIcon(a), size: 16, color: ui.onSoft(sc)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.title ?? 'Addon',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ui.text),
                        ),
                        Text(
                          '${AddonKind.short(a.type)} · ${a.subjectLabel} · $ver',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: ui.sub),
                        ),
                      ],
                    ),
                  ),
                  // pengaturan suara global (musik, efek, bacaan) — berlaku di semua materi
                  AddonAudioButton(size: 40, color: ui.sub),
                ],
              ),
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: ValueListenableBuilder<Future<AddonEngineContext>>(
                  valueListenable: _future,
                  builder: (_, fut, __) => FutureBuilder<AddonEngineContext>(
                    future: fut,
                    builder: (ctx, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(color: ui.soft(sc, 0.14), shape: BoxShape.circle),
                                child: SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: sc)),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Menyiapkan ${AddonKind.short(a.type).toLowerCase()}…',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: ui.sub),
                              ),
                            ],
                          ),
                        );
                      }
                      if (snap.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: Container(
                                padding: const EdgeInsets.all(22),
                                decoration: ui.card(radius: 26),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(color: ui.soft(AddonUi.gold, 0.16), shape: BoxShape.circle),
                                      child: Icon(Remix.lock_line, size: 30, color: ui.onSoft(AddonUi.gold)),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      '${snap.error}',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 13, height: 1.5, color: ui.text),
                                    ),
                                    const SizedBox(height: 16),
                                    AddonPrimaryButton(text: 'Coba lagi', icon: Icons.refresh_rounded, color: sc, height: 44, onTap: () => _future.value = _prepare()),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }
                      final AddonEngineContext c = snap.data!;
                      return AddonSoftTheme(accent: sc, child: AddonEngineRegistry.of(a.engine)!.build(c));
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
