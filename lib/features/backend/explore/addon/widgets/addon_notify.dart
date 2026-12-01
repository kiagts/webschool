// ============================================================================
// NOTIFIKASI & DIALOG MODERN — pengganti Get.snackbar / Get.dialog / SnackBar.
// Tidak bergantung pada GetX navigator: memakai Overlay & Navigator dari
// [BuildContext] sehingga aman dipakai bersama go_router.
//
//   AddonNotify.success(context, 'Addon terpasang', title: 'Berhasil');
//   AddonNotify.error(context, 'Gagal membuka tautan');
//   final ok = await AddonDialog.confirm(context, title: 'Hapus?', message: '…', destructive: true);
//   await AddonDialog.alert(context, title: 'Info', message: '…');
// ============================================================================

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'addon_ui.dart';

enum AddonNotifyType { success, error, warning, info }

extension on AddonNotifyType {
  Color get color => switch (this) {
        AddonNotifyType.success => AddonUi.green,
        AddonNotifyType.error => AddonUi.rose,
        AddonNotifyType.warning => AddonUi.gold,
        AddonNotifyType.info => AddonUi.indigo,
      };
  IconData get icon => switch (this) {
        AddonNotifyType.success => Icons.check_circle_rounded,
        AddonNotifyType.error => Icons.error_rounded,
        AddonNotifyType.warning => Icons.warning_amber_rounded,
        AddonNotifyType.info => Icons.info_rounded,
      };
}

// ============================================================================ NOTIFIKASI
class AddonNotify {
  AddonNotify._();
  static OverlayEntry? _entry;
  static GlobalKey<_ToastState>? _key;

  static void success(BuildContext? context, String message, {String? title}) => show(context, message, title: title, type: AddonNotifyType.success);
  static void error(BuildContext? context, String message, {String? title}) => show(context, message, title: title, type: AddonNotifyType.error, duration: const Duration(seconds: 4));
  static void warning(BuildContext? context, String message, {String? title}) => show(context, message, title: title, type: AddonNotifyType.warning);
  static void info(BuildContext? context, String message, {String? title}) => show(context, message, title: title, type: AddonNotifyType.info);

  /// Kartu notifikasi melayang di atas semua halaman (juga di atas sheet/dialog).
  /// HP: di atas tengah · layar lebar: pojok kanan atas. Geser / ketuk untuk menutup.
  static void show(
    BuildContext? context,
    String message, {
    String? title,
    AddonNotifyType type = AddonNotifyType.info,
    IconData? icon,
    Duration duration = const Duration(milliseconds: 3200),
  }) {
    if (context == null || !context.mounted) {
      debugPrint('[notify] ${title ?? ''} $message');
      return;
    }
    final OverlayState? ov = Overlay.maybeOf(context, rootOverlay: true);
    if (ov == null) return;
    final ThemeData theme = Theme.of(context);
    _removeNow();
    final GlobalKey<_ToastState> key = GlobalKey<_ToastState>();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => Theme(
        data: theme,
        child: _Toast(
          key: key,
          title: title,
          message: message,
          color: type.color,
          icon: icon ?? type.icon,
          duration: duration,
          onGone: () {
            if (_entry == entry) {
              entry.remove();
              _entry = null;
              _key = null;
            }
          },
        ),
      ),
    );
    _entry = entry;
    _key = key;
    ov.insert(entry);
  }

  /// Tutup notifikasi yang sedang tampil (dengan animasi).
  static void hide() => _key?.currentState?.dismiss();

  static void _removeNow() {
    _entry?.remove();
    _entry = null;
    _key = null;
  }
}

class _Toast extends StatefulWidget {
  final String? title;
  final String message;
  final Color color;
  final IconData icon;
  final Duration duration;
  final VoidCallback onGone;
  const _Toast({super.key, this.title, required this.message, required this.color, required this.icon, required this.duration, required this.onGone});
  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 380), reverseDuration: const Duration(milliseconds: 220));
  late final AnimationController _life = AnimationController(vsync: this, duration: widget.duration);
  final ValueNotifier<Offset> _drag = ValueNotifier<Offset>(Offset.zero);
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _in.forward();
    _life.forward().whenComplete(() {
      if (_life.status == AnimationStatus.completed) dismiss();
    });
  }

  Future<void> dismiss() async {
    if (_leaving || !mounted) return;
    _leaving = true;
    _life.stop();
    await _in.reverse();
    widget.onGone();
  }

  @override
  void dispose() {
    _in.dispose();
    _life.dispose();
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    final MediaQueryData mq = MediaQuery.of(context);
    final bool wide = mq.size.width >= 760;
    final double top = mq.padding.top + 12;
    final Widget card = Material(
      color: Colors.transparent,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            decoration: BoxDecoration(
              color: u.surface.withOpacity(u.dark ? 0.86 : 0.92),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: u.line),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(u.dark ? 0.35 : 0.08), blurRadius: 18, offset: const Offset(0, 6))],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [Color.lerp(widget.color, Colors.white, 0.15)!, widget.color], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      boxShadow: [BoxShadow(color: widget.color.withOpacity(0.40), blurRadius: 12, offset: const Offset(0, 4))],
                    ),
                    child: Icon(widget.icon, color: Colors.white, size: 19),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      if ((widget.title ?? '').isNotEmpty) Text(widget.title!, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: u.text)),
                      Text(widget.message, maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.35, color: (widget.title ?? '').isNotEmpty ? u.sub : u.text, fontWeight: (widget.title ?? '').isNotEmpty ? FontWeight.w400 : FontWeight.w600)),
                    ]),
                  ),
                  IconButton(visualDensity: VisualDensity.compact, splashRadius: 18, icon: Icon(Icons.close_rounded, size: 18, color: u.faint), onPressed: dismiss),
                ]),
              ),
              // sisa waktu tampil
              AnimatedBuilder(
                animation: _life,
                builder: (_, __) => Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: (1 - _life.value).clamp(0.0, 1.0),
                    child: Container(height: 3, decoration: BoxDecoration(color: widget.color.withOpacity(0.55), borderRadius: BorderRadius.circular(3))),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );

    final Widget animated = AnimatedBuilder(
      animation: Listenable.merge([_in, _drag]),
      builder: (_, child) {
        final double t = Curves.easeOutBack.transform(_in.value.clamp(0.0, 1.0));
        final double fade = Curves.easeOut.transform(_in.value);
        return Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(_drag.value.dx, -40 * (1 - t) + _drag.value.dy), child: Transform.scale(scale: 0.92 + 0.08 * t, child: child)),
        );
      },
      child: GestureDetector(
        onTap: dismiss,
        onPanStart: (_) => _life.stop(),
        onPanUpdate: (d) => _drag.value = Offset(_drag.value.dx + d.delta.dx, (_drag.value.dy + d.delta.dy).clamp(-200.0, 20.0)),
        onPanEnd: (d) {
          if (_drag.value.dy < -30 || _drag.value.dx.abs() > 90 || d.velocity.pixelsPerSecond.distance > 700) {
            dismiss();
          } else {
            _drag.value = Offset.zero;
            _life.forward();
          }
        },
        child: card,
      ),
    );

    return Positioned(
      top: top,
      left: wide ? null : 12,
      right: wide ? 20 : 12,
      width: wide ? 400 : null,
      child: SafeArea(top: false, bottom: false, child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: animated))),
    );
  }
}

// ============================================================================ DIALOG
class AddonDialogAction<T> {
  final String text;
  final T? value;
  final IconData? icon;
  final bool primary;
  final Color? color;

  /// Dipanggil setelah dialog tertutup (mis. buka halaman langganan).
  final VoidCallback? onTap;
  const AddonDialogAction(this.text, {this.value, this.icon, this.primary = false, this.color, this.onTap});
}

class AddonDialog {
  AddonDialog._();

  /// Dialog umum: ikon bulat, judul, pesan / konten bebas, tombol aksi.
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    String? message,
    Widget? content,
    IconData icon = Icons.info_rounded,
    Color color = AddonUi.indigo,
    List<AddonDialogAction<T>> actions = const [],
    bool dismissible = true,
    double maxWidth = 420,
  }) async {
    AddonNotify.hide();
    VoidCallback? after;
    final T? r = await showGeneralDialog<T>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: dismissible,
      barrierLabel: 'Tutup',
      barrierColor: Colors.black.withOpacity(0.45),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (dctx, __, ___) => _DialogCard<T>(
        title: title,
        message: message,
        content: content,
        icon: icon,
        color: color,
        maxWidth: maxWidth,
        actions: actions.isEmpty ? <AddonDialogAction<T>>[AddonDialogAction<T>('Tutup', primary: true, color: color)] : actions,
        onAction: (a) {
          after = a.onTap;
          Navigator.of(dctx).pop(a.value);
        },
      ),
      transitionBuilder: (_, a, __, child) {
        final double t = Curves.easeOutBack.transform(a.value.clamp(0.0, 1.0));
        return BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 6 * a.value, sigmaY: 6 * a.value),
          child: Opacity(opacity: Curves.easeOut.transform(a.value).clamp(0.0, 1.0), child: Transform.scale(scale: 0.9 + 0.1 * t, child: child)),
        );
      },
    );
    after?.call();
    return r;
  }

  /// Konfirmasi Ya/Tidak → `true` bila disetujui.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    String? message,
    String confirmText = 'Ya',
    String cancelText = 'Batal',
    IconData? icon,
    Color? color,
    bool destructive = false,
  }) async {
    final Color c = color ?? (destructive ? AddonUi.rose : AddonUi.indigo);
    final bool? r = await show<bool>(
      context,
      title: title,
      message: message,
      icon: icon ?? (destructive ? Icons.delete_outline_rounded : Icons.help_rounded),
      color: c,
      actions: [AddonDialogAction<bool>(cancelText, value: false), AddonDialogAction<bool>(confirmText, value: true, primary: true, color: c)],
    );
    return r ?? false;
  }

  /// Pemberitahuan dengan satu tombol.
  static Future<void> alert(BuildContext context, {required String title, String? message, String buttonText = 'Mengerti', IconData icon = Icons.info_rounded, Color color = AddonUi.indigo}) =>
      show<void>(context, title: title, message: message, icon: icon, color: color, actions: [AddonDialogAction<void>(buttonText, primary: true, color: color)]);
}

class _DialogCard<T> extends StatelessWidget {
  final String title;
  final String? message;
  final Widget? content;
  final IconData icon;
  final Color color;
  final double maxWidth;
  final List<AddonDialogAction<T>> actions;
  final void Function(AddonDialogAction<T>) onAction;
  const _DialogCard({required this.title, this.message, this.content, required this.icon, required this.color, required this.maxWidth, required this.actions, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    final MediaQueryData mq = MediaQuery.of(context);
    final Widget buttons = LayoutBuilder(builder: (_, c) {
      final bool stack = actions.length > 2 || c.maxWidth < 300 || actions.any((a) => a.text.length > 18);
      final List<Widget> b = [
        for (final AddonDialogAction<T> a in (stack ? actions.reversed : actions))
          a.primary
              ? AddonPrimaryButton(text: a.text, icon: a.icon ?? Icons.check_rounded, color: a.color ?? color, height: 44, onTap: () => onAction(a))
              : _ghost(u, a, () => onAction(a)),
      ];
      if (stack) return Column(children: [for (final Widget w in b) Padding(padding: const EdgeInsets.only(top: 8), child: SizedBox(width: double.infinity, child: w))]);
      return Row(children: [
        for (int i = 0; i < b.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: b[i])],
      ]);
    });

    return SafeArea(
      child: Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + mq.viewInsets.bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: mq.size.height * 0.86),
            child: Material(
              color: u.surface,
              borderRadius: BorderRadius.circular(30),
              clipBehavior: Clip.antiAlias,
              elevation: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.center, colors: [u.soft(color, u.dark ? 0.16 : 0.10), u.surface]),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [Color.lerp(color, Colors.white, 0.18)!, color], begin: Alignment.topLeft, end: Alignment.bottomRight),
                        boxShadow: [BoxShadow(color: color.withOpacity(0.40), blurRadius: 22, offset: const Offset(0, 8))],
                      ),
                      child: Icon(icon, color: Colors.white, size: 26),
                    ),
                    const SizedBox(height: 16),
                    Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: u.text, height: 1.25)),
                    if ((message ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(message!, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.5, color: u.sub)),
                    ],
                    if (content != null) ...[const SizedBox(height: 14), Flexible(child: content!)],
                    const SizedBox(height: 20),
                    buttons,
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ghost(AddonUi u, AddonDialogAction<T> a, VoidCallback onTap) => Material(
        color: u.surface2,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (a.icon != null) ...[Icon(a.icon, size: 17, color: a.color ?? u.sub), const SizedBox(width: 6)],
                Flexible(child: Text(a.text, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: a.color ?? u.text))),
              ]),
            ),
          ),
        ),
      );
}
