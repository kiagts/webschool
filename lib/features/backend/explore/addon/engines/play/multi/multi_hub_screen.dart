// ============================================================================
// MAIN BERSAMA — pilih mode, pilih soal, buat ruang · Gabung dengan PIN
//   MultiHubScreen   dibuka dari hub engine "play" (soal dari paket itu)
//   MultiJoinScreen  ketik PIN 6 angka
//   MultiJoinButton  tombol siap pakai untuk Explore / beranda (tanpa paket)
// Ruang bersifat umum: siapa pun yang login boleh membuat & bergabung.
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/addon/play_format.dart';

import '../../../widgets/addon_notify.dart';
import '../../labs/wb/modules/whiteboard/widgets/english_fx.dart';
import 'duel_local_screen.dart';
import 'multi_live_screens.dart';
import 'multi_questions.dart';
import 'multi_room.dart';
import 'multi_widgets.dart';

/// Identitas pemain dari akun yang login (null = belum login).
MultiMe? multiMe() {
  if (!Get.isRegistered<UserController>()) return null;
  final dynamic u = Get.find<UserController>().userData.value;
  if (u == null || u.id == null) return null;
  final String name = '${u.name ?? ''}'.trim();
  return MultiMe('${u.id}', name.isEmpty ? 'Pemain' : name, u.image as String?);
}

/// Cetak galat lengkap (dengan tumpukan pemanggilan) ke Console/debug —
/// pesan di layar sengaja singkat untuk siswa.
void _log(String what, Object e, StackTrace st) {
  FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st, library: 'Main Bersama', context: ErrorDescription(what)));
}

String _friendly(Object e) {
  final String s = '$e';
  if (s.contains('permission-denied') || s.contains('PERMISSION_DENIED')) return 'Akses ruang ditolak. Pastikan Realtime Database sudah aktif dan aturannya sudah dipasang.';
  if (s.contains('network') || s.contains('offline') || s.contains('Unavailable')) return 'Tidak ada koneksi internet.';
  return s.replaceFirst('Bad state: ', '');
}

// ============================================================================
// HUB
// ============================================================================
class MultiHubScreen extends StatefulWidget {
  final String packTitle;
  final List<MultiSource> sources;
  const MultiHubScreen({super.key, required this.packTitle, required this.sources});

  static Future<void> open(BuildContext context, {required String packTitle, required List<MultiSource> sources}) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MultiHubScreen(packTitle: packTitle, sources: sources),
    ),
  );

  /// Dipanggil dari hub engine "play": soal diambil dari semua game paket.
  static Future<void> openForPack(BuildContext context, PlayPack pp) => open(context, packTitle: pp.pack.title, sources: MultiQuestions.fromPack(pp));

  @override
  State<MultiHubScreen> createState() => _MultiHubScreenState();
}

class _MultiHubScreenState extends State<MultiHubScreen> {
  final ValueNotifier<bool> _busy = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _busy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool has = widget.sources.isNotEmpty;
    return MultiScaffold(
      title: 'Main Bersama',
      onBack: () => Navigator.of(context).maybePop(),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
            children: [
              _joinCard(context),
              const SizedBox(height: 18),
              EnFxLabel('Buat ruang', trailing: widget.packTitle),
              if (!has)
                EnFxPanel(child: Text('Paket ini belum punya soal yang bisa dimainkan bersama (butuh soal pilihan ganda, kata, pasangan, atau benar–salah).', style: EnFx.t(13)))
              else ...[
                _mode(Icons.bolt_rounded, 'Kuis Langsung', 'Sampai ${MultiRoom.maxPlayers} pemain · tampilkan di proyektor · benar + cepat = skor tinggi', const Color(0xFFF97316), () => _setup(MultiMode.live)),
                _mode(Icons.local_fire_department_rounded, 'Bertahan Hidup', 'Sampai ${MultiRoom.maxPlayers} pemain · salah atau telat = tersingkir · yang bertahan terakhir menang', const Color(0xFFE11D48), () => _setup(MultiMode.survival)),
                _mode(Icons.people_alt_rounded, 'Duel Satu Layar', '2 pemain di satu HP/tablet · tanpa internet · cepat-cepatan menjawab', const Color(0xFF14B8A6), () => _setup(null)),
              ],
              const SizedBox(height: 10),
              Text('Ruang terbuka untuk umum: siapa pun yang tahu PIN bisa bergabung. Tuan rumah bisa mengunci ruang dan mengeluarkan pemain.', style: EnFx.t(11.5)),
            ],
          ),
          ValueListenableBuilder<bool>(
            valueListenable: _busy,
            builder: (_, b, __) => b
                ? const ColoredBox(
                    color: Color(0x55000000),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _joinCard(BuildContext context) => Material(
    color: EnFx.selFill,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => MultiJoinScreen.open(context),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.dialpad_rounded, size: 30, color: EnFx.orange),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Punya PIN? Gabung sekarang', style: EnFx.h(15)),
                  Text('Masukkan 6 angka dari layar tuan rumah', style: EnFx.t(12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: EnFx.sub),
          ],
        ),
      ),
    ),
  );

  Widget _mode(IconData icon, String title, String sub, Color c, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: EnFx.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: c.withOpacity(0.16), borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: c),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: EnFx.h(15)),
                    const SizedBox(height: 2),
                    Text(sub, style: EnFx.t(12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// [mode] null = Duel Satu Layar.
  Future<void> _setup(MultiMode? mode) async {
    final _SetupResult? s = await showModalBottomSheet<_SetupResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EnFx.sheet,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _SetupSheet(sources: widget.sources, duel: mode == null),
    );
    if (s == null || !mounted) return;
    final List<MultiQuestion> qs = (List<MultiQuestion>.from(s.source.questions)..shuffle()).take(s.count).toList();
    if (mode == null) {
      await DuelLocalScreen.open(context, title: s.source.title, questions: qs, count: qs.length, seconds: s.seconds);
      return;
    }
    final MultiMe? me = multiMe();
    if (me == null) {
      AddonNotify.warning(context, 'Masuk ke akun dulu untuk membuat ruang.');
      return;
    }
    _busy.value = true;
    try {
      final MultiRoom room = await MultiRoom.create(me: me, mode: mode, title: s.source.title, questions: qs, qTime: s.seconds);
      if (!mounted) {
        room.dispose();
        return;
      }
      _busy.value = false;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MultiHostScreen(room: room)));
    } catch (e, st) {
      _log('Ruang gagal dibuat', e, st);
      if (mounted) AddonNotify.error(context, _friendly(e), title: 'Ruang gagal dibuat');
    } finally {
      if (mounted) _busy.value = false;
    }
  }
}

class _SetupResult {
  final MultiSource source;
  final int count, seconds;
  const _SetupResult(this.source, this.count, this.seconds);
}

class _SetupSheet extends StatefulWidget {
  final List<MultiSource> sources;
  final bool duel;
  const _SetupSheet({required this.sources, required this.duel});
  @override
  State<_SetupSheet> createState() => _SetupSheetState();
}

class _SetupSheetState extends State<_SetupSheet> {
  final ValueNotifier<int> _src = ValueNotifier<int>(0);
  late final ValueNotifier<int> _count = ValueNotifier<int>(widget.duel ? 10 : 15);
  late final ValueNotifier<int> _sec = ValueNotifier<int>(widget.duel ? 15 : 20);

  @override
  void dispose() {
    _src.dispose();
    _count.dispose();
    _sec.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
          child: ListenableBuilder(
            listenable: Listenable.merge([_src, _count, _sec]),
            builder: (_, __) {
              final MultiSource src = widget.sources[_src.value.clamp(0, widget.sources.length - 1)];
              final int maxQ = src.questions.length;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: EnFx.line, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(widget.duel ? 'Atur duel' : 'Atur ruang', style: EnFx.h(17)),
                  const SizedBox(height: 12),
                  EnFxLabel('Soal dari'),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 160),
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (int i = 0; i < widget.sources.length; i++) EnFxChip('${widget.sources[i].title} · ${widget.sources[i].questions.length}', selected: i == _src.value, onTap: () => _src.value = i),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  EnFxLabel('Jumlah soal', trailing: 'tersedia $maxQ'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final int n in [5, 10, 15, 20, 30])
                        if (n <= maxQ || n == 5) EnFxChip('${n > maxQ ? maxQ : n}', selected: _count.value == n, onTap: () => _count.value = n),
                    ],
                  ),
                  const SizedBox(height: 12),
                  EnFxLabel('Waktu per soal'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final int s in [10, 15, 20, 30]) EnFxChip('$s detik', selected: _sec.value == s, onTap: () => _sec.value = s),
                    ],
                  ),
                  const SizedBox(height: 18),
                  EnFxButton(widget.duel ? 'Mulai duel' : 'Buat ruang', icon: widget.duel ? Icons.play_arrow_rounded : Icons.add_rounded, primary: true, expand: true, height: 50, onTap: () => Navigator.of(context).pop(_SetupResult(src, _count.value.clamp(1, maxQ), _sec.value))),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// GABUNG DENGAN PIN
// ============================================================================
class MultiJoinScreen extends StatefulWidget {
  final int? pin;
  const MultiJoinScreen({super.key, this.pin});

  static Future<void> open(BuildContext context, {int? pin}) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MultiJoinScreen(pin: pin)));

  @override
  State<MultiJoinScreen> createState() => _MultiJoinScreenState();
}

class _MultiJoinScreenState extends State<MultiJoinScreen> {
  late final TextEditingController _pin = TextEditingController(text: widget.pin?.toString() ?? '');
  final ValueNotifier<bool> _busy = ValueNotifier<bool>(false);
  final ValueNotifier<String?> _err = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _pin.dispose();
    _busy.dispose();
    _err.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final int? pin = int.tryParse(_pin.text.replaceAll(' ', ''));
    if (pin == null || _pin.text.replaceAll(' ', '').length != 6) {
      _err.value = 'PIN terdiri dari 6 angka.';
      return;
    }
    final MultiMe? me = multiMe();
    if (me == null) {
      _err.value = 'Masuk ke akun dulu untuk bergabung.';
      return;
    }
    _busy.value = true;
    _err.value = null;
    try {
      final MultiJoin j = await MultiRoom.join(me: me, pin: pin);
      if (!mounted) {
        j.room?.dispose();
        return;
      }
      if (j.room == null) {
        _err.value = j.error;
        return;
      }
      final MultiRoom room = j.room!;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => room.isHost ? MultiHostScreen(room: room) : MultiPlayerScreen(room: room),
        ),
      );
    } catch (e, st) {
      _log('Gagal bergabung', e, st);
      if (mounted) _err.value = _friendly(e);
    } finally {
      if (mounted) _busy.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiScaffold(
      title: 'Gabung dengan PIN',
      onBack: () => Navigator.of(context).maybePop(),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.groups_rounded, size: 52, color: EnFx.orange),
                const SizedBox(height: 10),
                Text('Masukkan PIN ruang', textAlign: TextAlign.center, style: EnFx.h(19)),
                const SizedBox(height: 4),
                Text('PIN 6 angka tampil di layar tuan rumah', textAlign: TextAlign.center, style: EnFx.t(13)),
                const SizedBox(height: 18),
                TextField(
                  controller: _pin,
                  autofocus: widget.pin == null,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onSubmitted: (_) => _join(),
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 10, color: EnFx.ink),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: '000000',
                    hintStyle: TextStyle(color: EnFx.line, letterSpacing: 10),
                    filled: true,
                    fillColor: EnFx.surface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                  ),
                ),
                ValueListenableBuilder<String?>(
                  valueListenable: _err,
                  builder: (_, e, __) => e == null
                      ? const SizedBox(height: 14)
                      : Padding(
                          padding: const EdgeInsets.only(top: 10, bottom: 4),
                          child: Text(
                            e,
                            textAlign: TextAlign.center,
                            style: EnFx.t(13, color: EnFx.bad, w: FontWeight.w600),
                          ),
                        ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: _busy,
                  builder: (_, b, __) => EnFxButton(b ? 'Menghubungkan…' : 'Gabung', icon: Icons.login_rounded, primary: true, expand: true, height: 52, onTap: b ? null : _join),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tombol "Gabung dengan PIN" siap pakai — taruh di Explore / beranda.
/// Contoh: `const MultiJoinButton()`
class MultiJoinButton extends StatelessWidget {
  final bool compact;
  const MultiJoinButton({super.key, this.compact = false});
  @override
  Widget build(BuildContext context) {
    if (compact) {
      return EnFxButton('Gabung PIN', icon: Icons.dialpad_rounded, onTap: () => MultiJoinScreen.open(context));
    }
    return Material(
      color: EnFx.selFill,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => MultiJoinScreen.open(context),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.groups_rounded, size: 28, color: EnFx.orange),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Main Bersama', style: EnFx.h(14.5)),
                    Text('Gabung kuis langsung dengan PIN', style: EnFx.t(12)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: EnFx.sub),
            ],
          ),
        ),
      ),
    );
  }
}
