import 'dart:ui';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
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

  int _computeActualAnsweredCount(ExamResultModel? data, int totalCount) {
    if (data == null) return 0;
    int rawAnswered = data.answeredCount;
    if (totalCount > 0 && rawAnswered > totalCount) {
      rawAnswered = totalCount;
    }
    if (rawAnswered < 0) rawAnswered = 0;
    return rawAnswered;
  }

  void _openActionSheet(BuildContext context) {
    if (liveData == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppHelper.translate("participant_not_started_exam"),
            style: const TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 12,
            ),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    ActionMenuBottomSheet.show(
      context,
      student,
      liveData!,
      controller,
      classId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    final Color cardBg = AppTheme.cardBg(context);
    final Color subtleBg = AppTheme.subtleBg(context);
    final Color borderColor = AppTheme.borderColor(context);
    final Color textMain = AppTheme.textMain(context);
    final Color textSub = AppTheme.textSub(context);

    final exam = controller.exam.value;
    final int numQ = exam?.numberOfQuestions ?? 0;
    final int lenQ = exam?.questions?.length ?? 0;
    final int fallbackTotal = (numQ > 0 && lenQ > 0) ? (numQ < lenQ ? numQ : lenQ) : (numQ > 0 ? numQ : lenQ);
    final int totalCount = (liveData != null && liveData!.totalQuestionsCount > 0) ? liveData!.totalQuestionsCount : fallbackTotal;
    final int answeredCount = _computeActualAnsweredCount(liveData, totalCount);

    final ExamResultStatus status = liveData?.status ?? ExamResultStatus.pending;
    final bool isPaused = liveData?.isPaused ?? false;
    final bool isFinished = status == ExamResultStatus.submitted || status == ExamResultStatus.auto_submitted || status == ExamResultStatus.suspended;

    AppStatusTone tone = AppStatusTone.neutral;
    String sText = AppHelper.translate('pending');

    if (isPaused) {
      tone = AppStatusTone.warning;
      sText = AppHelper.translate('paused_status');
    } else if (status == ExamResultStatus.working) {
      tone = AppStatusTone.info;
      sText = AppHelper.translate('working');
    } else if (status == ExamResultStatus.submitted) {
      tone = AppStatusTone.success;
      sText = AppHelper.translate('submitted');
    } else if (status == ExamResultStatus.auto_submitted) {
      tone = AppStatusTone.success;
      sText = AppHelper.translate('auto_submit');
    } else if (status == ExamResultStatus.disconnected) {
      tone = AppStatusTone.danger;
      sText = AppHelper.translate('disconnected_status');
    } else if (status == ExamResultStatus.suspended) {
      tone = AppStatusTone.danger;
      sText = AppHelper.translate('suspended_status');
    }

    final statusBadge = AppTheme.softBadge(context, tone);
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

    final dangerBadge = AppTheme.softBadge(context, AppStatusTone.danger);
    final warnBadge = AppTheme.softBadge(context, AppStatusTone.warning);

    final Color accentColor = showCheatingWarning ? AppTheme.dangerColor : (isPaused ? AppTheme.warningColor : statusBadge.dot);
    final Color effectiveBorder = showCheatingWarning ? dangerBadge.border : (isPaused ? warnBadge.border : (tone == AppStatusTone.neutral ? borderColor : statusBadge.border.withOpacity(0.75)));

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth >= 680;

        final Widget avatarWidget = Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accentColor.withOpacity(isDark ? 0.18 : 0.10),
            border: Border.all(
              color: accentColor.withOpacity(isDark ? 0.35 : 0.24),
              width: 0.9,
            ),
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
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: tone == AppStatusTone.neutral ? textMain : statusBadge.text,
                  ),
                )
              : null,
        );

        final Widget statusPill = Container(
          padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2.5),
          decoration: BoxDecoration(
            color: statusBadge.bg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: statusBadge.border, width: 0.6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 4.5,
                height: 4.5,
                decoration: BoxDecoration(
                  color: statusBadge.dot,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                sText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: statusBadge.text,
                ),
              ),
            ],
          ),
        );

        final Widget progressSection = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$answeredCount/$totalCount',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: textMain,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  '$progressPercent%',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: statusBadge.text,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0),
                valueColor: AlwaysStoppedAnimation<Color>(statusBadge.dot),
              ),
            ),
          ],
        );

        final List<Widget> metaBadges = [
          if (isFinished && liveData != null)
            _buildSoftChip(
              context,
              label: '${liveData!.markPercentage.toStringAsFixed(1)}% • ${liveData!.passingStatus == ExamPassingStatus.passed ? AppHelper.translate("passed_badge") : AppHelper.translate("failed_badge")}',
              tone: liveData!.passingStatus == ExamPassingStatus.passed ? AppStatusTone.success : AppStatusTone.danger,
              icon: liveData!.passingStatus == ExamPassingStatus.passed ? Remix.checkbox_circle_line : Remix.close_circle_line,
            ),
          if (needsGrading)
            _buildSoftChip(
              context,
              label: AppHelper.translate("waiting_for_validation"),
              tone: AppStatusTone.warning,
              icon: Remix.time_line,
            ),
          if (hasFaceProof)
            _buildSoftChip(
              context,
              label: AppHelper.translate("face_verified_badge"),
              tone: AppStatusTone.info,
              icon: Remix.shield_user_line,
            ),
          if (liveData != null && liveData!.isLogin && (liveData!.deviceInfo ?? '').trim().isNotEmpty)
            _buildSoftChip(
              context,
              label: liveData!.deviceInfo!.trim(),
              tone: AppStatusTone.info,
              icon: EvaIcons.smartphoneOutline,
            ),
          if (showCheatingWarning)
            _buildSoftChip(
              context,
              label: AppHelper.translate(
                "cheating_indication_count",
                args: [totalSuspicious.toString()],
              ),
              tone: AppStatusTone.danger,
              icon: EvaIcons.alertTriangleOutline,
            ),
        ];

        final Widget actionBtn = Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: subtleBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor, width: 0.7),
          ),
          child: Icon(
            EvaIcons.moreHorizontalOutline,
            color: textSub,
            size: 16,
          ),
        );

        return Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: effectiveBorder, width: 0.8),
            gradient: LinearGradient(
              colors: [
                accentColor.withOpacity(isDark ? 0.08 : 0.032),
                Colors.transparent,
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            boxShadow: [
              BoxShadow(
                color: accentColor.withOpacity(isDark ? 0.06 : 0.035),
                blurRadius: 10,
                spreadRadius: -3,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12.2),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _openActionSheet(context),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isWide ? 16 : 13,
                        vertical: isWide ? 12 : 11,
                      ),
                      child: isWide
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    avatarWidget,
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 4,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            studentName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                              color: textMain,
                                              height: 1.2,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Row(
                                            children: [
                                              if (student.regId != null && student.regId!.isNotEmpty) ...[
                                                Text(
                                                  student.regId!,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    color: textSub,
                                                    fontFeatures: const [FontFeature.tabularFigures()],
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                              ],
                                              statusPill,
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      flex: 3,
                                      child: progressSection,
                                    ),
                                    const SizedBox(width: 14),
                                    actionBtn,
                                  ],
                                ),
                                if (metaBadges.isNotEmpty) ...[
                                  const SizedBox(height: 9),
                                  Padding(
                                    padding: const EdgeInsets.only(left: 50),
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: metaBadges,
                                    ),
                                  ),
                                ],
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    avatarWidget,
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            studentName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 12.5,
                                              color: textMain,
                                              height: 1.2,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Wrap(
                                            spacing: 5,
                                            runSpacing: 3,
                                            crossAxisAlignment: WrapCrossAlignment.center,
                                            children: [
                                              if (student.regId != null && student.regId!.isNotEmpty)
                                                Text(
                                                  student.regId!,
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: textSub,
                                                    fontFeatures: const [FontFeature.tabularFigures()],
                                                  ),
                                                ),
                                              statusPill,
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    actionBtn,
                                  ],
                                ),
                                const SizedBox(height: 10),
                                progressSection,
                                if (metaBadges.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 5,
                                    runSpacing: 5,
                                    children: metaBadges,
                                  ),
                                ],
                              ],
                            ),
                    ),
                    if (liveData?.proctorMessage != null && liveData!.proctorMessage.isNotEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: warnBadge.bg,
                          border: Border(
                            top: BorderSide(
                              color: warnBadge.border,
                              width: 0.6,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              EvaIcons.messageCircleOutline,
                              size: 13,
                              color: warnBadge.text,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                liveData!.proctorMessage,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: warnBadge.text,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSoftChip(
    BuildContext context, {
    required String label,
    required AppStatusTone tone,
    required IconData icon,
  }) {
    final style = AppTheme.softBadge(context, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: style.border, width: 0.6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: style.text),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: style.text,
            ),
          ),
        ],
      ),
    );
  }
}
