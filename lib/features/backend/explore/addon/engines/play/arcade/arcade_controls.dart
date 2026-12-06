// ============================================================================
// TOMBOL KONTROL LAYAR — seperti gamepad, tampil di semua perangkat.
// Tiap tombol memuat label tombol keyboard (A, D, W, S, spasi) dan menyala
// saat disentuh ATAU saat tombol keyboard yang sama ditekan.
//   lanes      ◀ A  …………………………  ▶ D          (lari 2D, keranjang)
//   lanesJump  ◀ A  ▶ D  ……………………  ⤒ spasi     (lari 3D, platformer)
//   dpad       salib ▲ ◀ ▼ ▶                        (labirin)
//   stick      joystick ◎  ……………  ✋ E  ⤒ spasi      (jelajah 3D)
// ============================================================================

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'arcade_fx.dart';

enum PadKind { none, lanes, lanesJump, dpad, stick }

class ArcadePad extends StatelessWidget {
  const ArcadePad({super.key, required this.kind, required this.pressed, required this.onDown, required this.onUp, this.compact = false, this.onStick});

  final PadKind kind;

  /// Id tombol yang sedang ditekan: left, right, up, down, jump.
  final ValueListenable<Set<String>> pressed;
  final ValueChanged<String> onDown, onUp;

  /// Layar pendek (HP mendatar): tombol sedikit lebih kecil.
  final bool compact;

  /// Joystick (PadKind.stick): vektor −1..1, y negatif = ke atas layar (maju).
  final ValueChanged<Offset>? onStick;

  static PadKind kindOf(String template) => switch (template) {
    'runner3d' || 'platformer' => PadKind.lanesJump,
    'runner' || 'catcher' => PadKind.lanes,
    'maze' => PadKind.dpad,
    'explorer3d' => PadKind.stick,
    _ => PadKind.none,
  };

  @override
  Widget build(BuildContext context) {
    final double s = compact ? 54 : 62;
    Widget key(String id, IconData icon, String k) => _PadBtn(id: id, icon: icon, keyLabel: k, size: s, pressed: pressed, onDown: onDown, onUp: onUp);
    final Widget left = key('left', Icons.chevron_left_rounded, 'A');
    final Widget right = key('right', Icons.chevron_right_rounded, 'D');
    switch (kind) {
      case PadKind.none:
        return const SizedBox.shrink();
      case PadKind.lanes:
        return Row(children: [left, const Spacer(), right]);
      case PadKind.lanesJump:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            left,
            const SizedBox(width: 10),
            right,
            const Spacer(),
            _PadBtn(id: 'jump', icon: Icons.keyboard_double_arrow_up_rounded, keyLabel: 'spasi', size: s * 1.3, round: true, pressed: pressed, onDown: onDown, onUp: onUp),
          ],
        );
      case PadKind.stick:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _Joystick(size: compact ? 116 : 132, onChanged: onStick ?? (_) {}),
            const SizedBox(width: 10),
            // pusatkan kamera ke belakang karakter
            _PadBtn(id: 'cam', icon: Icons.videocam_rounded, keyLabel: 'Q', size: s * 0.78, pressed: pressed, onDown: onDown, onUp: onUp),
            const Spacer(),
            Padding(
              padding: EdgeInsets.only(bottom: s * 0.55),
              child: _PadBtn(id: 'use', icon: Icons.back_hand_rounded, keyLabel: 'E', size: s * 1.05, pressed: pressed, onDown: onDown, onUp: onUp),
            ),
            const SizedBox(width: 10),
            _PadBtn(id: 'jump', icon: Icons.keyboard_double_arrow_up_rounded, keyLabel: 'spasi', size: s * 1.3, round: true, pressed: pressed, onDown: onDown, onUp: onUp),
          ],
        );
      case PadKind.dpad:
        final double g = s * 0.12;
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              key('up', Icons.keyboard_arrow_up_rounded, 'W'),
              SizedBox(height: g),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  left,
                  SizedBox(width: s + g * 2),
                  right,
                ],
              ),
              SizedBox(height: g),
              key('down', Icons.keyboard_arrow_down_rounded, 'S'),
            ],
          ),
        );
    }
  }
}

class _PadBtn extends StatelessWidget {
  const _PadBtn({required this.id, required this.icon, required this.keyLabel, required this.size, required this.pressed, required this.onDown, required this.onUp, this.round = false});
  final String id, keyLabel;
  final IconData icon;
  final double size;
  final bool round;
  final ValueListenable<Set<String>> pressed;
  final ValueChanged<String> onDown, onUp;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$id ($keyLabel)',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) {
          HapticFeedback.selectionClick();
          onDown(id);
        },
        onPointerUp: (_) => onUp(id),
        onPointerCancel: (_) => onUp(id),
        child: ValueListenableBuilder<Set<String>>(
          valueListenable: pressed,
          builder: (_, set, __) {
            final bool on = set.contains(id);
            final double d = round ? size : size * 0.92;
            // tombol bulat "timbul": bayangan bawah padat, turun 2 px saat ditekan
            return AnimatedContainer(
              duration: const Duration(milliseconds: 80),
              width: d,
              height: d,
              transform: Matrix4.translationValues(0, on ? 2 : 0, 0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: on || round ? Fx.primaryGrad : Fx.secondaryGrad,
                border: Border.all(color: const Color(0x99FFFFFF)),
                boxShadow: [
                  BoxShadow(color: on || round ? Fx.periEdge : const Color(0xFFD5D9EE), offset: Offset(0, on ? 1 : 3)),
                  BoxShadow(color: on || round ? const Color(0x52646EDC) : const Color(0x33465A78), blurRadius: on ? 8 : 18, offset: Offset(0, on ? 3 : 8)),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: d * (round ? 0.34 : 0.4), color: on || round ? Fx.periInk : Fx.ink),
                  Text(
                    keyLabel,
                    style: Fx.mono(round ? 10.5 : 10.5, c: on || round ? Fx.periInk : Fx.periText, w: FontWeight.w400),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Joystick bulat timbul: geser kenop di dalam alas.
class _Joystick extends StatefulWidget {
  const _Joystick({required this.size, required this.onChanged});
  final double size;
  final ValueChanged<Offset> onChanged;
  @override
  State<_Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<_Joystick> {
  final ValueNotifier<Offset> _knob = ValueNotifier<Offset>(Offset.zero);

  @override
  void dispose() {
    _knob.dispose();
    super.dispose();
  }

  void _set(Offset local) {
    final double r = widget.size / 2;
    Offset v = (local - Offset(r, r)) / (r * 0.62);
    if (v.distance > 1) v = v / v.distance;
    _knob.value = v;
    widget.onChanged(v);
  }

  void _release() {
    _knob.value = Offset.zero;
    widget.onChanged(Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    final double d = widget.size, k = d * 0.42;
    return Semantics(
      label: 'joystick',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _set(e.localPosition),
        onPointerMove: (e) => _set(e.localPosition),
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(center: Alignment(0, -0.2), colors: [Color(0xE6FFFFFF), Color(0xCCE6E9F8)]),
            border: Border.all(color: const Color(0x99FFFFFF)),
            boxShadow: const [
              BoxShadow(color: Color(0x1A465A78), blurRadius: 3, offset: Offset(0, 1)),
              BoxShadow(color: Color(0x29465A78), blurRadius: 18, offset: Offset(0, 8)),
            ],
          ),
          child: ValueListenableBuilder<Offset>(
            valueListenable: _knob,
            builder: (_, v, __) {
              final bool on = v != Offset.zero;
              final double travel = (d - k) / 2 * 0.86;
              return Stack(
                alignment: Alignment.center,
                children: [
                  // penanda arah tipis
                  for (int i = 0; i < 4; i++)
                    Transform.rotate(
                      angle: i * math.pi / 2,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: EdgeInsets.only(top: d * 0.06),
                          child: Icon(Icons.keyboard_arrow_up_rounded, size: d * 0.14, color: const Color(0xFFB3BAE0)),
                        ),
                      ),
                    ),
                  Transform.translate(
                    offset: v * travel,
                    child: Container(
                      width: k,
                      height: k,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: on ? Fx.primaryGrad : Fx.secondaryGrad,
                        border: Border.all(color: const Color(0x99FFFFFF)),
                        boxShadow: [
                          BoxShadow(color: on ? Fx.periEdge : const Color(0xFFD5D9EE), offset: const Offset(0, 3)),
                          BoxShadow(color: on ? const Color(0x52646EDC) : const Color(0x33465A78), blurRadius: 14, offset: const Offset(0, 7)),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
