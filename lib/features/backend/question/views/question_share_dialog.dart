import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/quill_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/question_share_controller.dart';

/// Futuristic Live 6-Digit Share Folder Dialogs
/// - StatefulWidget: Get.put on initState, Get.delete on dispose (auto-cleanup Firestore)
/// - Zero setState: Pure Obx + AnimatedBuilder + AnimatedSwitcher
class QuestionShareDialog {
  static const Color _primarySoft = Color(0xFF4F46E5); // Indigo
  static const Color _cyanAccent = Color(0xFF06B6D4); // Cyan neon
  static const Color _successSoft = Color(0xFF10B981); // Emerald
  static const Color _dangerSoft = Color(0xFFF43F5E); // Rose
  static const Color _warningSoft = Color(0xFFF59E0B); // Amber
  static const Color _infoSoft = Color(0xFF3B82F6); // Blue

  /// Membuka halaman dialog futuristik Pengirim untuk membagikan 1 folder beserta seluruh soal di dalamnya.
  static Future<void> showShareFolderDialog(
    BuildContext context, {
    required QuestionGroupModel folder,
  }) async {
    final dbRefs = Get.find<FirestoreReferences>();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: LoadingAnimationWidget()),
    );

    try {
      final snap = await dbRefs.questionRef.where('group_id', isEqualTo: folder.id).get();
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (snap.docs.isEmpty) {
        if (context.mounted) {
          AppSnackbar.error(context, 'Folder "${folder.title ?? ''}" belum memiliki soal untuk dibagikan.');
        }
        return;
      }

      final questions = snap.docs.map((d) => QuestionModel.fromFirestore(d)).toList();
      final sample = _extractShortPreview(questions.first);
      final user = Get.find<UserController>().userData.value;
      if (user == null || user.id!.isEmpty) {
        if (context.mounted) AppSnackbar.error(context, 'Sesi pengguna tidak ditemukan.');
        return;
      }

      if (!context.mounted) return;
      await _showFuturisticDialog(
        context,
        child: _SendQuestionDialogBody(
          senderId: user.id ?? 'xxx',
          senderName: user.name ?? 'Guru',
          shareType: 'folder',
          sourceFolderId: folder.id,
          sourceFolderTitle: folder.title ?? 'Folder Bersama',
          questionIds: questions.map((q) => q.id).toList(),
          samplePreview: sample,
        ),
      );
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        AppSnackbar.error(context, 'Gagal menyiapkan folder untuk dibagikan: $e');
      }
    }
  }

  /// Membuka halaman dialog futuristik Penerima untuk memasukkan kode 6-digit dan mengonfirmasi secara live.
  static Future<void> showReceiveDialog(
    BuildContext context, {
    required QuestionGroupModel? currentActiveGroup,
    required Future<void> Function() onReceivedSuccess,
  }) async {
    await _showFuturisticDialog(
      context,
      child: _ReceiveQuestionDialogBody(
        currentActiveGroup: currentActiveGroup,
        onReceivedSuccess: onReceivedSuccess,
      ),
    );
  }

  static Future<void> _showFuturisticDialog(
    BuildContext context, {
    required Widget child,
  }) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'QuestionShareDialog',
      barrierColor: Colors.black.withOpacity(0.55),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) => Center(
        child: Material(
          color: Colors.transparent,
          child: child,
        ),
      ),
      transitionBuilder: (_, animation, __, dialogChild) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6 * curved.value, sigmaY: 6 * curved.value),
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
              child: dialogChild,
            ),
          ),
        );
      },
    );
  }

  static String _extractShortPreview(QuestionModel q) {
    final content = q.questionContent;
    if (content == null || content.isEmpty) return '';
    for (final item in content) {
      if (item is Map && (item['type'] == 'text' || item['type'] == 'markdown')) {
        final raw = (item['data'] ?? '').toString();
        final cleaned = QuillHelper.deltaStringToMarkdown(raw).replaceAll(RegExp(r'\s+'), ' ').trim();
        if (cleaned.isNotEmpty) {
          return cleaned.length > 110 ? '${cleaned.substring(0, 110)}...' : cleaned;
        }
      }
    }
    return '';
  }
}

// =============================================================================
// FUTURISTIC RADAR PULSE BEACON (Pure AnimatedBuilder, Zero setState)
// =============================================================================

class _FuturisticRadarBeacon extends StatelessWidget {
  final AnimationController pulseCtrl;
  final Color accentColor;
  final IconData icon;
  final bool isActive;

  const _FuturisticRadarBeacon({
    required this.pulseCtrl,
    required this.accentColor,
    required this.icon,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (isActive)
            AnimatedBuilder(
              animation: pulseCtrl,
              builder: (_, __) {
                return Stack(
                  alignment: Alignment.center,
                  children: List.generate(3, (i) {
                    final progress = (pulseCtrl.value + (i / 3)) % 1.0;
                    final scale = 0.52 + (progress * 0.68);
                    final opacity = (1.0 - progress).clamp(0.0, 1.0) * 0.45;
                    return Transform.scale(
                      scale: scale,
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accentColor.withOpacity(opacity),
                            width: 1.8,
                          ),
                          color: accentColor.withOpacity(opacity * 0.14),
                        ),
                      ),
                    );
                  }),
                );
              },
            ),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accentColor,
                  Color.lerp(accentColor, QuestionShareDialog._cyanAccent, 0.35) ?? accentColor,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: accentColor.withOpacity(0.38),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// SENDER FUTURISTIC LIVE DIALOG (StatefulWidget: Get.put on init, Get.delete on dispose)
// =============================================================================

class _SendQuestionDialogBody extends StatefulWidget {
  final String senderId;
  final String senderName;
  final String shareType;
  final String? sourceFolderId;
  final String? sourceFolderTitle;
  final List<String> questionIds;
  final String? samplePreview;

  const _SendQuestionDialogBody({
    required this.senderId,
    required this.senderName,
    required this.shareType,
    this.sourceFolderId,
    this.sourceFolderTitle,
    required this.questionIds,
    this.samplePreview,
  });

  @override
  State<_SendQuestionDialogBody> createState() => _SendQuestionDialogBodyState();
}

class _SendQuestionDialogBodyState extends State<_SendQuestionDialogBody> with SingleTickerProviderStateMixin {
  late final String _controllerTag;
  late final QuestionShareSenderController controller;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _controllerTag = 'share_sender_${DateTime.now().microsecondsSinceEpoch}';
    controller = Get.put(
      QuestionShareSenderController(
        senderId: widget.senderId,
        senderName: widget.senderName,
        shareType: widget.shareType,
        sourceFolderId: widget.sourceFolderId,
        sourceFolderTitle: widget.sourceFolderTitle,
        questionIds: widget.questionIds,
        samplePreview: widget.samplePreview,
      ),
      tag: _controllerTag,
    );
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    if (Get.isRegistered<QuestionShareSenderController>(tag: _controllerTag)) {
      Get.delete<QuestionShareSenderController>(tag: _controllerTag, force: true);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final panelBg = isDark ? const Color(0xFF1E293B).withOpacity(0.75) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? Colors.white.withOpacity(0.10) : const Color(0xFFE2E8F0);
    final textPrimary = Theme.of(context).colorScheme.onSurface;
    final textSecondary = textPrimary.withOpacity(0.58);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 430),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        decoration: BoxDecoration(
          color: surfaceBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: QuestionShareDialog._primarySoft.withOpacity(isDark ? 0.35 : 0.22),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: QuestionShareDialog._primarySoft.withOpacity(isDark ? 0.22 : 0.12),
              blurRadius: 34,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top futuristic gradient strip
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [
                            QuestionShareDialog._primarySoft.withOpacity(0.24),
                            QuestionShareDialog._cyanAccent.withOpacity(0.10),
                          ]
                        : [
                            QuestionShareDialog._primarySoft.withOpacity(0.08),
                            QuestionShareDialog._cyanAccent.withOpacity(0.05),
                          ],
                  ),
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8.5),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [QuestionShareDialog._primarySoft, QuestionShareDialog._cyanAccent],
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Remix.broadcast_line, size: 17, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Live Folder Beam',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${widget.sourceFolderTitle ?? 'Folder'} • ${widget.questionIds.length} soal',
                            style: TextStyle(fontSize: 11.5, color: textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () async {
                        await controller.cleanupSessionDoc();
                        if (context.mounted) Navigator.pop(context);
                      },
                      icon: Icon(Remix.close_line, size: 18, color: textSecondary),
                    ),
                  ],
                ),
              ),

              // Body
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Obx(() {
                  if (controller.isCreating.value) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 34),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(width: 30, height: 30, child: LoadingAnimationWidget()),
                          SizedBox(height: 14),
                          Text('Mengenkripsi & membuat kode live...', style: TextStyle(fontSize: 12)),
                        ],
                      ),
                    );
                  }

                  if (controller.errorText.value != null) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        controller.errorText.value!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: QuestionShareDialog._dangerSoft, fontSize: 12),
                      ),
                    );
                  }

                  final currentSession = controller.session.value;
                  final status = currentSession?.status ?? 'waiting';
                  final bool isDone = status == 'completed';
                  final bool isRejected = status == 'rejected';
                  final bool isBackgroundClosed = controller.closedByBackground.value;
                  final bool isExpired = isBackgroundClosed || status == 'expired' || (controller.isExpired.value && !isDone && !isRejected);
                  final bool isLiveActive = !isDone && !isRejected && !isExpired;

                  final Color accent = isDone
                      ? QuestionShareDialog._successSoft
                      : (isRejected || isExpired)
                      ? QuestionShareDialog._dangerSoft
                      : (status == 'accepted' ? QuestionShareDialog._warningSoft : QuestionShareDialog._primarySoft);

                  final IconData beaconIcon = isDone
                      ? Remix.check_double_line
                      : (isRejected || isExpired)
                      ? Remix.close_line
                      : (status == 'previewing' ? Remix.user_received_2_line : Remix.radar_line);

                  final String codeStr = controller.activeCode.value ?? '------';

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _FuturisticRadarBeacon(
                        pulseCtrl: _pulseCtrl,
                        accentColor: accent,
                        icon: beaconIcon,
                        isActive: isLiveActive,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isLiveActive ? 'Berikan 6 digit kode berikut ke penerima' : (isDone ? 'Transfer Selesai' : 'Sesi Berakhir'),
                        style: TextStyle(fontSize: 11.5, color: textSecondary),
                      ),
                      const SizedBox(height: 12),

                      // 6 Individual Neon Digit Tiles
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(6, (idx) {
                          final char = idx < codeStr.length ? codeStr[idx] : '-';
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (idx == 3) const SizedBox(width: 10),
                              Container(
                                width: 42,
                                height: 50,
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: panelBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isLiveActive ? accent.withOpacity(0.45) : borderColor,
                                    width: 1.3,
                                  ),
                                  boxShadow: isLiveActive
                                      ? [
                                          BoxShadow(
                                            color: accent.withOpacity(0.10),
                                            blurRadius: 8,
                                            offset: const Offset(0, 3),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Text(
                                  char,
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: isLiveActive ? accent : textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),

                      const SizedBox(height: 14),

                      // Live Countdown Bar + Copy Pill (Only this Obx rebuilds every second!)
                      Obx(() {
                        final int sec = controller.secondsLeft.value;
                        final int total = QuestionShareSenderController.sessionTtl.inSeconds;
                        final double ratio = (sec / total).clamp(0.0, 1.0);
                        final bool expiredNow = controller.closedByBackground.value || (sec <= 0 && !isDone && !isRejected);

                        return Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: isDone ? 1.0 : (expiredNow ? 0.0 : ratio),
                                minHeight: 4.5,
                                backgroundColor: borderColor,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  isDone ? QuestionShareDialog._successSoft : (sec < 45 ? QuestionShareDialog._dangerSoft : QuestionShareDialog._cyanAccent),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: panelBg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Remix.time_line,
                                        size: 12.5,
                                        color: expiredNow ? QuestionShareDialog._dangerSoft : QuestionShareDialog._warningSoft,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        isDone ? 'Terkirim' : (expiredNow ? 'Tidak Aktif' : 'Berlaku ${controller.formattedTimer}'),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: expiredNow ? QuestionShareDialog._dangerSoft : textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isLiveActive && controller.activeCode.value != null) ...[
                                  const SizedBox(width: 8),
                                  InkWell(
                                    onTap: () {
                                      final code = controller.activeCode.value;
                                      if (code == null) return;
                                      Clipboard.setData(ClipboardData(text: code));
                                      AppSnackbar.success(context, 'Kode $code disalin.');
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            QuestionShareDialog._primarySoft.withOpacity(0.14),
                                            QuestionShareDialog._cyanAccent.withOpacity(0.14),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: QuestionShareDialog._primarySoft.withOpacity(0.35),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Remix.file_copy_line, size: 12, color: QuestionShareDialog._primarySoft),
                                          SizedBox(width: 5),
                                          Text(
                                            'Salin Kode',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: QuestionShareDialog._primarySoft,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        );
                      }),

                      const SizedBox(height: 14),

                      // Animated Live Status Banner
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: _buildStatusPill(
                          key: ValueKey('${isBackgroundClosed}_${isExpired}_$status'),
                          status: isBackgroundClosed ? 'background_closed' : (isExpired ? 'expired' : status),
                          receiverName: currentSession?.receiverName,
                          textPrimary: textPrimary,
                        ),
                      ),

                      const SizedBox(height: 10),
                      Text(
                        'Sesi otomatis terhapus dari server saat jendela ditutup atau aplikasi tidak aktif.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 10, color: textSecondary),
                      ),
                      const SizedBox(height: 16),

                      // Action Footer
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (isExpired || isRejected)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: OutlinedButton.icon(
                                onPressed: controller.createSession,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: QuestionShareDialog._primarySoft,
                                  side: BorderSide(color: QuestionShareDialog._primarySoft.withOpacity(0.4)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Remix.refresh_line, size: 14),
                                label: const Text('Kode Baru', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ElevatedButton(
                            onPressed: () async {
                              await controller.cleanupSessionDoc();
                              if (context.mounted) Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDone ? QuestionShareDialog._successSoft : panelBg,
                              foregroundColor: isDone ? Colors.white : textPrimary,
                              elevation: 0,
                              side: isDone ? null : BorderSide(color: borderColor),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: Text(
                              isDone
                                  ? 'Selesai'
                                  : (status == 'previewing' || status == 'accepted')
                                  ? 'Batalkan'
                                  : 'Tutup',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPill({
    required Key key,
    required String status,
    String? receiverName,
    required Color textPrimary,
  }) {
    Color color = QuestionShareDialog._infoSoft;
    IconData icon = Remix.radar_line;
    String message = 'Menunggu penerima memasukkan kode...';
    bool showSpinner = true;

    switch (status) {
      case 'previewing':
        color = QuestionShareDialog._cyanAccent;
        icon = Remix.user_received_2_line;
        message = '${receiverName ?? 'Penerima'} terhubung & meninjau folder...';
        showSpinner = true;
        break;
      case 'accepted':
        color = QuestionShareDialog._warningSoft;
        icon = Remix.loader_4_line;
        message = '${receiverName ?? 'Penerima'} menyetujui — menyalin soal...';
        showSpinner = true;
        break;
      case 'completed':
        color = QuestionShareDialog._successSoft;
        icon = Remix.checkbox_circle_fill;
        message = 'Berhasil diterima oleh ${receiverName ?? 'Penerima'}!';
        showSpinner = false;
        break;
      case 'rejected':
        color = QuestionShareDialog._dangerSoft;
        icon = Remix.close_circle_fill;
        message = 'Ditolak oleh ${receiverName ?? 'Penerima'}.';
        showSpinner = false;
        break;
      case 'background_closed':
        color = QuestionShareDialog._dangerSoft;
        icon = Remix.close_circle_fill;
        message = 'Sesi dihapus otomatis karena aplikasi tidak aktif.';
        showSpinner = false;
        break;
      case 'expired':
        color = QuestionShareDialog._dangerSoft;
        icon = Remix.time_line;
        message = 'Kode kedaluwarsa dan telah dihapus.';
        showSpinner = false;
        break;
    }

    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.38)),
      ),
      child: Row(
        children: [
          if (showSpinner)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          else
            Icon(icon, size: 16, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// RECEIVER FUTURISTIC LIVE DIALOG (StatefulWidget: Get.put on init, Get.delete on dispose)
// =============================================================================

class _ReceiveQuestionDialogBody extends StatefulWidget {
  final QuestionGroupModel? currentActiveGroup;
  final Future<void> Function() onReceivedSuccess;

  const _ReceiveQuestionDialogBody({
    required this.currentActiveGroup,
    required this.onReceivedSuccess,
  });

  @override
  State<_ReceiveQuestionDialogBody> createState() => _ReceiveQuestionDialogBodyState();
}

class _ReceiveQuestionDialogBodyState extends State<_ReceiveQuestionDialogBody> with SingleTickerProviderStateMixin {
  late final String _controllerTag;
  late final QuestionShareReceiverController controller;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _controllerTag = 'share_receiver_${DateTime.now().microsecondsSinceEpoch}';
    controller = Get.put(
      QuestionShareReceiverController(
        currentActiveGroup: widget.currentActiveGroup,
        onReceivedSuccess: widget.onReceivedSuccess,
      ),
      tag: _controllerTag,
    );
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    if (Get.isRegistered<QuestionShareReceiverController>(tag: _controllerTag)) {
      Get.delete<QuestionShareReceiverController>(tag: _controllerTag, force: true);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final panelBg = isDark ? const Color(0xFF1E293B).withOpacity(0.75) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? Colors.white.withOpacity(0.10) : const Color(0xFFE2E8F0);
    final textPrimary = Theme.of(context).colorScheme.onSurface;
    final textSecondary = textPrimary.withOpacity(0.58);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 430),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        decoration: BoxDecoration(
          color: surfaceBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: QuestionShareDialog._successSoft.withOpacity(isDark ? 0.35 : 0.24),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: QuestionShareDialog._successSoft.withOpacity(isDark ? 0.18 : 0.10),
              blurRadius: 32,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top futuristic header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [
                            QuestionShareDialog._successSoft.withOpacity(0.22),
                            QuestionShareDialog._cyanAccent.withOpacity(0.10),
                          ]
                        : [
                            QuestionShareDialog._successSoft.withOpacity(0.09),
                            QuestionShareDialog._cyanAccent.withOpacity(0.05),
                          ],
                  ),
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8.5),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [QuestionShareDialog._successSoft, QuestionShareDialog._cyanAccent],
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Remix.download_2_line, size: 17, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Terima Folder Live',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Masukkan kode 6 digit dari pengirim',
                            style: TextStyle(fontSize: 11.5, color: textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Remix.close_line, size: 18, color: textSecondary),
                    ),
                  ],
                ),
              ),

              // Body with smooth AnimatedSwitcher between Code Input and Live Preview
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Obx(() {
                  final session = controller.connectedSession.value;
                  final error = controller.errorText.value;
                  final checking = controller.isChecking.value;
                  final accepting = controller.isAccepting.value;

                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: session == null
                        ? Column(
                            key: const ValueKey('code_entry'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _FuturisticRadarBeacon(
                                pulseCtrl: _pulseCtrl,
                                accentColor: QuestionShareDialog._successSoft,
                                icon: Remix.key_2_line,
                                isActive: checking,
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: controller.codeCtrl,
                                      autofocus: true,
                                      keyboardType: TextInputType.number,
                                      maxLength: 6,
                                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 8,
                                        color: textPrimary,
                                      ),
                                      decoration: InputDecoration(
                                        counterText: '',
                                        hintText: '000000',
                                        hintStyle: TextStyle(
                                          letterSpacing: 8,
                                          color: textSecondary.withOpacity(0.35),
                                        ),
                                        filled: true,
                                        fillColor: panelBg,
                                        contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(14),
                                          borderSide: BorderSide(color: borderColor),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(14),
                                          borderSide: BorderSide(color: borderColor),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(14),
                                          borderSide: const BorderSide(
                                            color: QuestionShareDialog._successSoft,
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                      onSubmitted: (_) => controller.connectWithCode(),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  InkWell(
                                    onTap: () async {
                                      final data = await Clipboard.getData(Clipboard.kTextPlain);
                                      final digits = (data?.text ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                                      if (digits.isNotEmpty) {
                                        controller.codeCtrl.text = digits.length > 6 ? digits.substring(0, 6) : digits;
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      height: 52,
                                      width: 48,
                                      decoration: BoxDecoration(
                                        color: panelBg,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: const Icon(
                                        Remix.clipboard_line,
                                        size: 19,
                                        color: QuestionShareDialog._primarySoft,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (error != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  error,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 11.5, color: QuestionShareDialog._dangerSoft),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                decoration: BoxDecoration(
                                  color: QuestionShareDialog._successSoft.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Remix.shield_check_line,
                                      size: 14,
                                      color: QuestionShareDialog._successSoft,
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        'Anti-spam: folder hanya masuk setelah Anda meninjau & menekan Terima.',
                                        style: TextStyle(fontSize: 10.5, color: textSecondary),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: checking ? null : () => Navigator.pop(context),
                                    child: Text('Batal', style: TextStyle(fontSize: 12, color: textSecondary)),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton.icon(
                                    onPressed: checking ? null : controller.connectWithCode,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: QuestionShareDialog._primarySoft,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    icon: checking
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                          )
                                        : const Icon(Remix.link_m, size: 15),
                                    label: const Text('Hubungkan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  ),
                                ],
                              ),
                            ],
                          )
                        : Column(
                            key: const ValueKey('preview_confirm'),
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: panelBg,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: QuestionShareDialog._cyanAccent.withOpacity(0.35),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: QuestionShareDialog._warningSoft.withOpacity(0.14),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Icon(
                                            Remix.folder_2_fill,
                                            size: 16,
                                            color: QuestionShareDialog._warningSoft,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                session.sourceFolderTitle ?? 'Folder Bersama',
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: textPrimary,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                'Dari ${session.senderName} • ${session.questionCount} soal',
                                                style: TextStyle(fontSize: 11, color: textSecondary),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (session.samplePreview != null && session.samplePreview!.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Divider(height: 1, color: borderColor),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Cuplikan soal pertama:',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        session.samplePreview!,
                                        style: TextStyle(fontSize: 11.5, color: textPrimary, height: 1.4),
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Obx(
                                () => CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  activeColor: QuestionShareDialog._primarySoft,
                                  value: controller.createNewFolderFromSender.value,
                                  onChanged: accepting ? null : (v) => controller.createNewFolderFromSender.value = v ?? true,
                                  title: Text(
                                    'Buat folder "${session.sourceFolderTitle ?? 'Folder Baru'}" di lokasi aktif',
                                    style: TextStyle(fontSize: 11.5, color: textPrimary),
                                  ),
                                ),
                              ),
                              Text(
                                'Lokasi simpan: ${controller.currentActiveGroup?.title ?? 'Direktori Utama (Root)'}',
                                style: TextStyle(fontSize: 11, color: textSecondary),
                              ),
                              if (error != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  error,
                                  style: const TextStyle(fontSize: 11.5, color: QuestionShareDialog._dangerSoft),
                                ),
                              ],
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton(
                                    onPressed: accepting ? null : () => controller.rejectSession(context),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: QuestionShareDialog._dangerSoft,
                                      side: BorderSide(color: QuestionShareDialog._dangerSoft.withOpacity(0.4)),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    child: const Text('Tolak', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton.icon(
                                    onPressed: (session.status == 'previewing' && !session.isExpired && !accepting) ? () => controller.acceptAndCopyQuestions(context) : null,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: QuestionShareDialog._successSoft,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    icon: accepting
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                          )
                                        : const Icon(Remix.checkbox_circle_line, size: 15),
                                    label: const Text(
                                      'Terima & Simpan',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
