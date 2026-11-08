import 'dart:ui';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/exam_monitor_controller.dart';
import 'action_menu_bottom_sheet.dart';

class StudentMonitorCard extends StatelessWidget {
  final UserModel student;
  final ExamResultModel? liveData;
  final ExamMonitorController controller;
  final String classId;

  const StudentMonitorCard({
    super.key,
    required this.student,
    required this.liveData,
    required this.controller,
    required this.classId,
  });

  /// Menghitung jumlah soal yang benar-benar sudah dijawab secara akurat
  int _computeActualAnsweredCount(ExamResultModel? data, int totalCount) {
    if (data == null) return 0;
    int rawAnswered = data.answeredCount;
    if (totalCount > 0 && rawAnswered > totalCount) {
      rawAnswered = totalCount;
    }
    if (rawAnswered < 0) rawAnswered = 0;
    return rawAnswered;
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final exam = controller.exam.value;
    final int numQ = exam?.numberOfQuestions ?? 0;
    final int lenQ = exam?.questions?.length ?? 0;
    final int fallbackTotal = (numQ > 0 && lenQ > 0) ? (numQ < lenQ ? numQ : lenQ) : (numQ > 0 ? numQ : lenQ);
    final int totalCount = (liveData != null && liveData!.totalQuestionsCount > 0) ? liveData!.totalQuestionsCount : fallbackTotal;
    final int answeredCount = _computeActualAnsweredCount(liveData, totalCount);

    final ExamResultStatus status = liveData?.status ?? ExamResultStatus.pending;
    final bool isPaused = liveData?.isPaused ?? false;
    final bool isFinished = status == ExamResultStatus.submitted || status == ExamResultStatus.auto_submitted || status == ExamResultStatus.suspended;

    Color sColor = const Color(0xFF64748B);
    IconData sIcon = EvaIcons.clockOutline;
    String sText = AppHelper.translate('pending');

    if (isPaused) {
      sColor = const Color(0xFFF59E0B);
      sIcon = EvaIcons.pauseCircleOutline;
      sText = AppHelper.translate('paused_status');
    } else if (status == ExamResultStatus.working) {
      sColor = const Color(0xFF3B82F6);
      sIcon = EvaIcons.edit2Outline;
      sText = AppHelper.translate('working');
    } else if (status == ExamResultStatus.submitted) {
      sColor = const Color(0xFF10B981);
      sIcon = EvaIcons.checkmarkCircle2Outline;
      sText = AppHelper.translate('submitted');
    } else if (status == ExamResultStatus.auto_submitted) {
      sColor = const Color(0xFF0D9488);
      sIcon = EvaIcons.doneAllOutline;
      sText = AppHelper.translate('auto_submit');
    } else if (status == ExamResultStatus.disconnected) {
      sColor = const Color(0xFFEF4444);
      sIcon = EvaIcons.wifiOffOutline;
      sText = AppHelper.translate('disconnected_status');
    } else if (status == ExamResultStatus.suspended) {
      sColor = const Color(0xFFEF4444);
      sIcon = EvaIcons.stopCircleOutline;
      sText = AppHelper.translate('suspended_status');
    }

    // Rasio progress murni 0.0 s/d 1.0 berdasarkan answeredCount / totalCount
    final double progress = totalCount > 0 ? (answeredCount / totalCount).clamp(0.0, 1.0) : 0.0;
    final int progressPercent = (progress * 100).round();

    final int appViolations = liveData?.suspiciousAttempts ?? 0;
    final int aiViolations = liveData?.aiSuspiciousAttempts ?? 0;
    final int totalSuspicious = appViolations + aiViolations;
    final bool showCheatingWarning = ((exam?.enableSuspiciousProtection ?? false) || (exam?.enableAiProctoring ?? false)) && totalSuspicious > 0;
    final bool needsGrading = isFinished && liveData != null && (!liveData!.isGraded || !liveData!.isValidated);
    final bool hasFaceProof = liveData != null && liveData!.faceVerificationUrls.isNotEmpty;

    final String studentName = (student.name != null && student.name!.trim().isNotEmpty) ? student.name! : AppHelper.translate('unknown_student');
    final String initial = studentName.substring(0, 1).toUpperCase();

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withOpacity(0.025),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
        ],
        border: Border.all(
          color: isPaused ? const Color(0xFFF59E0B).withOpacity(0.45) : (showCheatingWarning ? const Color(0xFFEF4444).withOpacity(0.35) : borderColor),
          width: (isPaused || showCheatingWarning) ? 1.3 : 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. AVATAR DENGAN INDIKATOR STATUS
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: sColor.withOpacity(0.10),
                        border: Border.all(color: sColor.withOpacity(0.30), width: 1.5),
                        image: (student.image != null && student.image!.isNotEmpty)
                            ? DecorationImage(
                                image: NetworkImage(student.image!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: (student.image == null || student.image!.isEmpty)
                          ? Text(
                              initial,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: sColor,
                              ),
                            )
                          : null,
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: sColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: cardBg, width: 2),
                        ),
                        child: Icon(sIcon, size: 10, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),

                // 2. DETAIL SISWA, BADGE STATUS, & PROGRESS BAR AKURAT
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  studentName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: textMain,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (student.regId != null && student.regId!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    AppHelper.translate('id', args: [student.regId!]),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: textSub,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                if (liveData == null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        AppHelper.translate("participant_not_started_exam"),
                                        style: const TextStyle(fontWeight: FontWeight.w500),
                                      ),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                  return;
                                }
                                ActionMenuBottomSheet.show(context, student, liveData!, controller, classId);
                              },
                              child: Container(
                                width: 32,
                                height: 32,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.white.withOpacity(0.04) : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: borderColor),
                                ),
                                child: Icon(
                                  EvaIcons.moreHorizontalOutline,
                                  color: textSub,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // BADGES ROW
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildBadge(
                            label: sText,
                            color: sColor,
                            icon: sIcon,
                          ),
                          if (isFinished && liveData != null)
                            _buildBadge(
                              label: '${liveData!.markPercentage.toStringAsFixed(1)}% • ${liveData!.passingStatus == ExamPassingStatus.passed ? AppHelper.translate("passed_badge") : AppHelper.translate("failed_badge")}',
                              color: liveData!.passingStatus == ExamPassingStatus.passed ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                              icon: liveData!.passingStatus == ExamPassingStatus.passed ? Remix.checkbox_circle_line : Remix.close_circle_line,
                            ),
                          if (needsGrading)
                            _buildBadge(
                              label: AppHelper.translate("waiting_for_validation"),
                              color: const Color(0xFFF59E0B),
                              icon: Remix.time_line,
                            ),
                          if (hasFaceProof)
                            _buildBadge(
                              label: AppHelper.translate("face_verified_badge"),
                              color: const Color(0xFF6366F1),
                              icon: Remix.shield_user_line,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // 3. PROGRESS PENGERJAAN (MENGGUNAKAN LAYOUTBUILDER AGAR 100% AKURAT)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withOpacity(0.025) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark ? Colors.white.withOpacity(0.05) : const Color(0xFFE2E8F0).withOpacity(0.7),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(Remix.list_check_2, size: 12, color: textSub),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    AppHelper.translate("progress_label"),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: textSub,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      AppHelper.translate(
                                        "questions_progress_fraction",
                                        args: [answeredCount.toString(), totalCount.toString()],
                                      ),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: textMain,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: sColor.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        '$progressPercent%',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: sColor,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            // PERBAIKAN BUG: Menggunakan LayoutBuilder (constraints.maxWidth * progress),
                            // bukan MediaQuery.of(context).size.width * progress!
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final double trackWidth = constraints.maxWidth;
                                final double fillWidth = (trackWidth * progress).clamp(0.0, trackWidth);

                                return Container(
                                  height: 6,
                                  width: trackWidth,
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  alignment: Alignment.centerLeft,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 380),
                                    curve: Curves.easeOutCubic,
                                    height: 6,
                                    width: fillWidth,
                                    decoration: BoxDecoration(
                                      color: sColor,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      // 4. INDIKASI KECURANGAN (APP SWITCH + AI PROCTORING)
                      if (showCheatingWarning)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.25)),
                            ),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      EvaIcons.alertTriangleOutline,
                                      size: 13,
                                      color: Color(0xFFEF4444),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      AppHelper.translate(
                                        "cheating_indication_count",
                                        args: [totalSuspicious.toString()],
                                      ),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFEF4444),
                                      ),
                                    ),
                                  ],
                                ),
                                if (appViolations > 0)
                                  Text(
                                    '• ${AppHelper.translate("app_switch_short", args: [appViolations.toString()])}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFFEF4444).withOpacity(0.85),
                                    ),
                                  ),
                                if (aiViolations > 0)
                                  Text(
                                    '• ${AppHelper.translate("ai_camera_short", args: [aiViolations.toString()])}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFFEF4444).withOpacity(0.85),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 5. PESAN PENGAWAS (JIKA ADA)
          if (liveData?.proctorMessage != null && liveData!.proctorMessage.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withOpacity(0.06),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                border: Border(
                  top: BorderSide(color: const Color(0xFFF59E0B).withOpacity(0.18)),
                ),
              ),
              child: Row(
                children: [
                  const Icon(EvaIcons.messageCircleOutline, size: 14, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      liveData!.proctorMessage,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFFF59E0B),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBadge({
    required String label,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
