import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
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

  const StudentMonitorCard({super.key, required this.student, required this.liveData, required this.controller, required this.classId});

  @override
  Widget build(BuildContext context) {
    final exam = controller.exam.value;
    final int numQ = exam?.numberOfQuestions ?? 0;
    final int lenQ = exam?.questions?.length ?? 0;
    final int totalCount = liveData != null && liveData!.totalQuestionsCount > 0 ? liveData!.totalQuestionsCount : ((numQ > 0 && lenQ > 0) ? (numQ < lenQ ? numQ : lenQ) : (numQ > 0 ? numQ : lenQ));
    final int answeredCount = liveData?.answeredCount ?? 0;

    ExamResultStatus status = liveData?.status ?? ExamResultStatus.pending;
    bool isPaused = liveData?.isPaused ?? false;
    bool isFinished = status == ExamResultStatus.submitted || status == ExamResultStatus.auto_submitted || status == ExamResultStatus.suspended;

    Color sColor = Colors.grey.shade500;
    IconData sIcon = EvaIcons.clockOutline;
    String sText = 'Pending';

    if (isPaused) {
      sColor = const Color(0xFFF59E0B);
      sIcon = EvaIcons.pauseCircleOutline;
      sText = 'Paused';
    } else {
      if (status == ExamResultStatus.working) {
        sColor = const Color(0xFF3B82F6);
        sIcon = EvaIcons.edit2Outline;
        sText = 'Working';
      } else if (status == ExamResultStatus.submitted) {
        sColor = const Color(0xFF10B981);
        sIcon = EvaIcons.checkmarkCircle2Outline;
        sText = 'Submitted';
      } else if (status == ExamResultStatus.auto_submitted) {
        sColor = Colors.teal;
        sIcon = EvaIcons.doneAllOutline;
        sText = AppHelper.translate("auto_submit");
      } else if (status == ExamResultStatus.disconnected) {
        sColor = const Color(0xFFEF4444);
        sIcon = EvaIcons.wifiOffOutline;
        sText = 'Disconnected';
      } else if (status == ExamResultStatus.suspended) {
        sColor = const Color(0xFFEF4444);
        sIcon = EvaIcons.stopCircleOutline;
        sText = 'Suspended';
      }
    }

    double progress = totalCount > 0 ? (answeredCount / totalCount).clamp(0.0, 1.0) : 0.0;
    int totalSuspicious = (liveData?.suspiciousAttempts ?? 0) + (liveData?.aiSuspiciousAttempts ?? 0);
    bool showCheatingWarning = (exam?.enableSuspiciousProtection ?? false) && totalSuspicious > 0;
    bool needsGrading = isFinished && liveData != null && (!liveData!.isGraded || !liveData!.isValidated);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 15, offset: const Offset(0, 4))],
        border: Border.all(color: isPaused ? const Color(0xFFF59E0B).withOpacity(0.3) : Theme.of(context).dividerColor.withOpacity(0.04)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: sColor.withOpacity(0.08),
                  radius: 20,
                  child: Icon(sIcon, color: sColor, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              student.name ?? 'Unknown',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                            icon: Icon(EvaIcons.moreHorizontalOutline, color: Theme.of(context).disabledColor, size: 18),
                            onPressed: () {
                              if (liveData == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(AppHelper.translate("participant_not_started_exam"), style: TextStyle(fontWeight: FontWeight.w500)),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                                return;
                              }
                              ActionMenuBottomSheet.show(context, student, liveData!, controller, classId);
                            },
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: sColor.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                            child: Text(
                              sText,
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: sColor),
                            ),
                          ),
                          if (isFinished && liveData != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: liveData!.passingStatus == ExamPassingStatus.passed ? const Color(0xFF10B981).withOpacity(0.08) : const Color(0xFFEF4444).withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                              child: Text(
                                liveData!.markPercentage.toStringAsFixed(1),
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: liveData!.passingStatus == ExamPassingStatus.passed ? const Color(0xFF10B981) : const Color(0xFFEF4444)),
                              ),
                            ),
                          if (needsGrading)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: const Color(0xFFF59E0B).withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                              child: Text(
                                AppHelper.translate("waiting_for_validation"),
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFF59E0B)),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppHelper.translate("progress_label"),
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
                          ),
                          RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: '$answeredCount',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: sColor),
                                ),
                                TextSpan(
                                  text: '/$totalCount',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 4,
                        width: double.infinity,
                        decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(2)),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 500),
                            width: MediaQuery.of(context).size.width * progress,
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: sColor),
                          ),
                        ),
                      ),
                      if (showCheatingWarning)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: const Color(0xFFEF4444).withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(EvaIcons.alertTriangleOutline, size: 12, color: Color(0xFFEF4444)),
                                const SizedBox(width: 4),
                                Text(
                                  "Indikasi Kecurangan: $totalSuspicious",
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFEF4444)),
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
          if (liveData?.proctorMessage != null && liveData!.proctorMessage.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withOpacity(0.04),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                border: const Border(top: BorderSide(color: Color(0x14F59E0B))),
              ),
              child: Row(
                children: [
                  const Icon(EvaIcons.messageCircleOutline, size: 14, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      liveData!.proctorMessage,
                      style: const TextStyle(fontSize: 11, color: Color(0xFFF59E0B), fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
