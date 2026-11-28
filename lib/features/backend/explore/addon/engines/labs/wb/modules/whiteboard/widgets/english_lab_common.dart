// ============================================================================
// LAB BAHASA INGGRIS — komponen kecil bersama (dipakai semua bagian lab)
// ============================================================================

import 'package:flutter/material.dart';

import '../../../theme/board_theme.dart';
import '../../../utils/english/english_voice.dart';

const Color kEnAccent = Color(0xFF6366F1);

/// Fungsi untuk menaruh teks ke papan (menutup lab).
typedef EnToBoard = void Function(String text);

class EnSpeak extends StatelessWidget {
  final String text;
  final double size;
  final double? speed;
  const EnSpeak(this.text, {this.size = 20, this.speed});
  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Dengarkan',
      visualDensity: VisualDensity.compact,
      iconSize: size,
      icon: const Icon(Icons.volume_up_rounded, color: kEnAccent),
      onPressed: () => EnglishVoice.instance.speak(text, speed: speed),
    );
  }
}

class EnCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;
  const EnCard({super.key, required this.child, this.color, this.padding = const EdgeInsets.all(12)});
  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (t.isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.035)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.surfaceBorder),
      ),
      child: child,
    );
  }
}

class EnScoreBadge extends StatelessWidget {
  final int right, total;
  const EnScoreBadge(this.right, this.total);
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: const Color(0xFF22C55E).withOpacity(0.16), borderRadius: BorderRadius.circular(20)),
      child: Text('Skor $right / $total', style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF22C55E))),
    );
  }
}

class EnOption extends StatelessWidget {
  final String label;
  final bool? state; // null = belum dijawab; true = benar; false = salah dipilih
  final bool reveal; // tampilkan sebagai jawaban benar
  final VoidCallback? onTap;
  final double fontSize;
  const EnOption(this.label, {this.state, this.reveal = false, this.onTap, this.fontSize = 13.5});
  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    Color bg = t.isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04);
    Color bd = t.surfaceBorder;
    if (state == true || reveal) {
      bg = const Color(0xFF22C55E).withOpacity(0.18);
      bd = const Color(0xFF22C55E);
    } else if (state == false) {
      bg = const Color(0xFFEF4444).withOpacity(0.16);
      bd = const Color(0xFFEF4444);
    }
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: bd)),
          child: Text(label, style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600, color: t.textPrimary)),
        ),
      ),
    );
  }
}

