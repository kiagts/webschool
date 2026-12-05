import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';

import '../controllers/exam_monitor_controller.dart';
import '../views/exam_result_statistic_screen.dart';
import '../views/exam_result_validation_screen.dart';

class ActionMenuBottomSheet {
  static void show(
    BuildContext context,
    UserModel student,
    ExamResultModel liveData,
    ExamMonitorController controller,
    String classId,
  ) {
    final now = controller.trueTimeNowUtc;

    final isFinished = liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted || liveData.status == ExamResultStatus.suspended;
    final isWorking = liveData.status == ExamResultStatus.working;

    bool isScheduleEnded = false;
    final schedule = controller.exam.value?.classSchedules[classId];
    if (schedule != null && now.isAfter(schedule.end.toUtc())) isScheduleEnded = true;

    final isAdmin = controller.isAdmin;
    final canManageAcad = controller.hasAcademicRights(classId);
    final canManageTech = controller.hasTechnicalRights(classId);

    final bool showTech = canManageTech && isWorking;
    final bool showReactivate = (isAdmin && isFinished) || (canManageTech && isFinished && !isScheduleEnded);
    final bool showResetDelete = isAdmin || (canManageTech && !isScheduleEnded);

    final bool needsFaceVerification = controller.exam.value?.needsFaceVerification ?? false;

    final bool isDeviceLocked = liveData.isLogin == true && (liveData.deviceId ?? '').trim().isNotEmpty;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final scaffoldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 480),
      builder: (bottomContext) {
        return Container(
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.of(context).size.height * 0.86,
          ),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: borderColor),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drag Handle & Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
                  child: Column(
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: borderColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 19,
                            backgroundColor: scaffoldBg,
                            backgroundImage: (student.image != null && student.image!.isNotEmpty) ? NetworkImage(student.image!) : null,
                            child: (student.image == null || student.image!.isEmpty)
                                ? Text(
                                    (student.name != null && student.name!.isNotEmpty) ? student.name![0].toUpperCase() : '?',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: textMain,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  student.name ?? AppHelper.translate("unknown_label"),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: textMain,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    _buildRoleBadge(
                                      isAdmin ? AppHelper.translate('admin_or_principal') : (canManageAcad && canManageTech ? AppHelper.translate('subject_teacher_and_technical') : (canManageAcad ? AppHelper.translate('subject_teacher') : AppHelper.translate('proctor_or_supervisor'))),
                                      const Color(0xFF6366F1),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        '• ${AppHelper.translate('answered')} ${liveData.answeredCount}/${liveData.totalQuestionsCount} ${AppHelper.translate('questions_unit')}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: textSub,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(bottomContext),
                            icon: Icon(
                              Remix.close_line,
                              size: 20,
                              color: textSub,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: borderColor),

                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // =====================================
                        // 🔹 INFO & RESET PERANGKAT UJIAN
                        // =====================================
                        if (isDeviceLocked || (liveData.deviceInfo != null && liveData.deviceInfo!.trim().isNotEmpty)) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: scaffoldBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFF3B82F6).withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  EvaIcons.smartphoneOutline,
                                  size: 18,
                                  color: Color(0xFF3B82F6),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppHelper.translate("exam_device"),
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: textSub,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        (liveData.deviceInfo != null && liveData.deviceInfo!.trim().isNotEmpty) ? liveData.deviceInfo!.trim() : AppHelper.translate("unknown_label"),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: textMain,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isDeviceLocked && canManageTech)
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      backgroundColor: const Color(0xFF3B82F6).withOpacity(0.1),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                    ),
                                    onPressed: () {
                                      Navigator.pop(bottomContext);
                                      _confirmAction(
                                        context,
                                        AppHelper.translate("reset_device_session"),
                                        AppHelper.translate("reset_device_session_confirm_desc"),
                                        const Color(0xFF3B82F6),
                                        () => controller.resetStudentDevice(
                                          context,
                                          liveData.id,
                                        ),
                                      );
                                    },
                                    child: Text(
                                      AppHelper.translate("reset_login"),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF3B82F6),
                                      ),
                                    ),
                                  )
                                else if (!isDeviceLocked)
                                  Text(
                                    AppHelper.translate("open_access_status"),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: textSub,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // =====================================
                        // 1. PENGAWASAN & KOMUNIKASI (SEMUA PETUGAS)
                        // =====================================
                        _buildSectionLabel(
                          AppHelper.translate("supervision_and_communication"),
                          textSub,
                        ),
                        if ((liveData.suspiciousAttempts + liveData.aiSuspiciousAttempts) > 0 || liveData.violationLogs.isNotEmpty) ...[
                          _buildActionCard(
                            context,
                            icon: EvaIcons.videoOutline,
                            color: const Color(0xFFEF4444),
                            title: "${AppHelper.translate("violation_log")} (${liveData.violationLogs.length})",
                            subtitle: AppHelper.translate(
                              "view_cheating_photo_evidence",
                            ),
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                            onTap: () {
                              Navigator.pop(bottomContext);
                              _showViolationLogs(context, student, liveData);
                            },
                          ),
                          const SizedBox(height: 8),
                        ],

                        if (needsFaceVerification) ...[
                          _buildActionCard(
                            context,
                            icon: EvaIcons.personDoneOutline,
                            color: Colors.teal,
                            title: "${AppHelper.translate('face_verification')} (${liveData.faceVerificationUrls.length})",
                            subtitle: AppHelper.translate("view_student_initial_face_verification_photos"),
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                            onTap: () {
                              Navigator.pop(bottomContext);
                              _showFaceVerificationLogs(
                                context,
                                student,
                                liveData,
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                        ],

                        _buildActionCard(
                          context,
                          icon: EvaIcons.messageCircleOutline,
                          color: const Color(0xFF3B82F6),
                          title: AppHelper.translate("send_message"),
                          subtitle: AppHelper.translate(
                            "send_message_directly_to_student_screen",
                          ),
                          scaffoldBg: scaffoldBg,
                          borderColor: borderColor,
                          textMain: textMain,
                          textSub: textSub,
                          onTap: () {
                            Navigator.pop(bottomContext);
                            _showDirectMessageDialog(
                              context,
                              liveData,
                              controller,
                            );
                          },
                        ),

                        // =====================================
                        // 2. KONTROL TEKNIS (PROKTOR / PENGAWAS)
                        // =====================================
                        if ((!isFinished && showTech) || showReactivate) ...[
                          const SizedBox(height: 14),
                          _buildSectionLabel(
                            AppHelper.translate("technical_control_proctor_supervisor"),
                            textSub,
                          ),
                        ],
                        if (!isFinished && showTech) ...[
                          _buildActionCard(
                            context,
                            icon: liveData.isPaused ? EvaIcons.playCircleOutline : EvaIcons.pauseCircleOutline,
                            color: const Color(0xFFF59E0B),
                            title: liveData.isPaused ? AppHelper.translate("resume_exam") : AppHelper.translate("pause_exam"),
                            subtitle: liveData.isPaused
                                ? AppHelper.translate("continue_exam_time")
                                : AppHelper.translate(
                                    "pause_student_exam_time",
                                  ),
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                            onTap: () {
                              Navigator.pop(bottomContext);
                              if (liveData.isPaused) {
                                controller.toggleStudentPause(
                                  context,
                                  liveData,
                                );
                              } else {
                                _showPauseDialog(context, liveData, controller);
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          _buildActionCard(
                            context,
                            icon: EvaIcons.checkmarkCircle2Outline,
                            color: const Color(0xFF10B981),
                            title: AppHelper.translate("mark_as_done"),
                            subtitle: AppHelper.translate("submit_exam_manually"),
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                            onTap: () {
                              Navigator.pop(bottomContext);
                              _confirmAction(
                                context,
                                AppHelper.translate("finish_exam"),
                                AppHelper.translate(
                                  "student_will_be_force_submitted_sure",
                                ),
                                const Color(0xFF10B981),
                                () => controller.markExamAsDone(
                                  context,
                                  liveData.id,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          _buildActionCard(
                            context,
                            icon: EvaIcons.stopCircleOutline,
                            color: const Color(0xFFEF4444),
                            title: AppHelper.translate("suspend_exam"),
                            subtitle: AppHelper.translate("force_stop_exam_cheating"),
                            isDestructive: true,
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                            onTap: () {
                              Navigator.pop(bottomContext);
                              _confirmAction(
                                context,
                                AppHelper.translate("suspend_exam"),
                                AppHelper.translate(
                                  "force_stop_due_to_violation",
                                ),
                                const Color(0xFFEF4444),
                                () => controller.suspendStudentExam(
                                  context,
                                  liveData.id,
                                ),
                              );
                            },
                          ),
                        ],

                        if (showReactivate) ...[
                          _buildActionCard(
                            context,
                            icon: EvaIcons.unlockOutline,
                            color: const Color(0xFF10B981),
                            title: AppHelper.translate(
                              "open_access_continue_exam",
                            ),
                            subtitle: AppHelper.translate(
                              "reset_completion_status_without_resetting_time",
                            ),
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                            onTap: () {
                              Navigator.pop(bottomContext);
                              _confirmAction(
                                context,
                                AppHelper.translate("open_access"),
                                AppHelper.translate(
                                  "student_can_continue_exam_with_remaining_time_sure",
                                ),
                                const Color(0xFF10B981),
                                () => controller.reactivateStudentExam(
                                  context,
                                  liveData.id,
                                ),
                              );
                            },
                          ),
                        ],

                        // =====================================
                        // 3. AKADEMIK (GURU MAPEL / ADMIN / PRINCIPAL)
                        // =====================================
                        if (isFinished && canManageAcad) ...[
                          const SizedBox(height: 14),
                          _buildSectionLabel(
                            AppHelper.translate("academic_evaluation_teacher_admin"),
                            textSub,
                          ),
                          _buildActionCard(
                            context,
                            icon: EvaIcons.pieChartOutline,
                            color: const Color(0xFF3B82F6),
                            title: AppHelper.translate("view_statistics"),
                            subtitle: AppHelper.translate("analyze_work_results"),
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                            onTap: () {
                              Navigator.pop(bottomContext);
                              AppRoutes.pushGlobalScreen(
                                child: ExamResultStatisticScreen(
                                  result: liveData,
                                  student: student,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          _buildActionCard(
                            context,
                            icon: EvaIcons.edit2Outline,
                            color: Colors.teal,
                            title: AppHelper.translate("validate_score"),
                            subtitle: AppHelper.translate(
                              "correct_essay_fill_in_questions",
                            ),
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                            onTap: () {
                              Navigator.pop(bottomContext);
                              AppRoutes.pushGlobalScreen(
                                child: ExamResultValidationScreen(
                                  result: liveData,
                                  student: student,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          _buildActionCard(
                            context,
                            icon: EvaIcons.syncOutline,
                            color: const Color(0xFFF59E0B),
                            title: AppHelper.translate("resynchronize_label"),
                            subtitle: AppHelper.translate(
                              "recalculate_score_based_on_new_key",
                            ),
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                            onTap: () {
                              Navigator.pop(bottomContext);
                              controller.resyncStudentScore(
                                context,
                                liveData.id,
                              );
                            },
                          ),
                        ],

                        // =====================================
                        // 4. RESET & DELETE (ADMIN / TEKNIS AKTIF)
                        // =====================================
                        if (showResetDelete) ...[
                          const SizedBox(height: 14),
                          _buildSectionLabel(
                            AppHelper.translate("session_management_and_reset"),
                            textSub,
                          ),
                          _buildActionCard(
                            context,
                            icon: EvaIcons.refreshOutline,
                            color: Colors.purple,
                            title: AppHelper.translate("reset_total_time"),
                            subtitle: AppHelper.translate(
                              "time_will_be_restarted_from_beginning",
                            ),
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                            onTap: () {
                              Navigator.pop(bottomContext);
                              _confirmAction(
                                context,
                                AppHelper.translate("reset_total_exam"),
                                AppHelper.translate(
                                  "student_time_will_be_restarted_from_beginning_safe_answers_sure",
                                ),
                                Colors.purple,
                                () => controller.resetStudentExam(
                                  context,
                                  liveData.id,
                                  classId,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          _buildActionCard(
                            context,
                            icon: EvaIcons.trash2Outline,
                            color: const Color(0xFFEF4444),
                            title: AppHelper.translate("delete_exam"),
                            subtitle: AppHelper.translate(
                              "delete_exam_history_permanently",
                            ),
                            isDestructive: true,
                            scaffoldBg: scaffoldBg,
                            borderColor: borderColor,
                            textMain: textMain,
                            textSub: textSub,
                            onTap: () {
                              Navigator.pop(bottomContext);
                              _confirmAction(
                                context,
                                AppHelper.translate("permanent_delete"),
                                AppHelper.translate(
                                  "data_cannot_be_restored_continue",
                                ),
                                const Color(0xFFEF4444),
                                () => controller.deleteStudentExam(
                                  context,
                                  liveData.id,
                                  classId,
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // WIDGET HELPERS
  // ==========================================

  static Widget _buildRoleBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  static Widget _buildSectionLabel(String text, Color textSub) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, left: 2),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: textSub,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  static Widget _buildActionCard(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color scaffoldBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
    bool isDestructive = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: scaffoldBg.withOpacity(0.6),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isDestructive ? const Color(0xFFEF4444) : textMain,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: textSub,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                EvaIcons.arrowIosForwardOutline,
                color: textSub.withOpacity(0.6),
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // DIALOG ACTIONS (Constrained for Desktop)
  // ==========================================

  static void _confirmAction(
    BuildContext context,
    String title,
    String msg,
    Color color,
    VoidCallback onConfirm,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        constraints: const BoxConstraints(maxWidth: 420),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
        backgroundColor: cardBg,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      EvaIcons.alertCircleOutline,
                      color: color,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: textMain,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                msg,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: textSub,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      AppHelper.translate("cancel_id"),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: textSub,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: color,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      onConfirm();
                    },
                    child: Text(
                      AppHelper.translate("yes_continue"),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _showPauseDialog(
    BuildContext context,
    ExamResultModel liveData,
    ExamMonitorController controller,
  ) {
    final txtCtrl = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final scaffoldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        constraints: const BoxConstraints(maxWidth: 420),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
        backgroundColor: cardBg,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("pause_exam"),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: textMain,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: txtCtrl,
                style: TextStyle(fontSize: 12.5, color: textMain),
                decoration: InputDecoration(
                  hintText: AppHelper.translate("pause_reason_hint"),
                  hintStyle: TextStyle(fontSize: 12.5, color: textSub),
                  filled: true,
                  fillColor: scaffoldBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: borderColor),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      AppHelper.translate("cancel_id"),
                      style: TextStyle(color: textSub, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      controller.toggleStudentPause(
                        context,
                        liveData,
                        pauseMessage: txtCtrl.text,
                      );
                    },
                    child: Text(
                      AppHelper.translate("pause_label"),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _showDirectMessageDialog(
    BuildContext context,
    ExamResultModel liveData,
    ExamMonitorController controller,
  ) {
    final String existingText = liveData.proctorMessage.contains(']: ') ? liveData.proctorMessage.split(']: ').last : liveData.proctorMessage;
    final txtCtrl = TextEditingController(text: existingText);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final scaffoldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        constraints: const BoxConstraints(maxWidth: 430),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
        backgroundColor: cardBg,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("send_message_to_student"),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: textMain,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: txtCtrl,
                maxLines: 3,
                style: TextStyle(fontSize: 12.5, color: textMain),
                decoration: InputDecoration(
                  hintText: AppHelper.translate("write_message_hint"),
                  hintStyle: TextStyle(fontSize: 12.5, color: textSub),
                  filled: true,
                  fillColor: scaffoldBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: borderColor),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      controller.sendStudentMessage(context, liveData.id, '');
                    },
                    child: Text(
                      AppHelper.translate("delete_message"),
                      style: const TextStyle(
                        color: Color(0xFFEF4444),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          AppHelper.translate("cancel_id"),
                          style: TextStyle(
                            color: textSub,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF3B82F6),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          controller.sendStudentMessage(
                            context,
                            liveData.id,
                            txtCtrl.text,
                          );
                        },
                        child: Text(
                          AppHelper.translate("send_id"),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _showViolationLogs(
    BuildContext context,
    UserModel student,
    ExamResultModel liveData,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final scaffoldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border.all(color: borderColor),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withOpacity(0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        EvaIcons.videoOutline,
                        color: Color(0xFFEF4444),
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate("violation_log"),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          Text(
                            student.name ?? AppHelper.translate("unknown_student"),
                            style: TextStyle(color: textSub, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(
                        Remix.close_line,
                        size: 20,
                        color: textSub,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: borderColor),
              Expanded(
                child: liveData.violationLogs.isEmpty
                    ? Center(
                        child: Text(
                          AppHelper.translate("no_violation_records"),
                          style: TextStyle(color: textSub, fontSize: 12.5),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(20),
                        itemCount: liveData.violationLogs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (ctx, idx) {
                          final log = liveData.violationLogs[idx];
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: scaffoldBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEF4444).withOpacity(0.10),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        log.type,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFFEF4444),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      DateFormat('HH:mm:ss').format(AppService.toSchoolTime(log.timestamp.toDate())),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: textSub,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  log.message,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: textMain,
                                  ),
                                ),
                                if (log.photoUrl != null && log.photoUrl!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: PhotoViewerImage(
                                        placeholder: (p0, p1) => const LoadingAnimationWidget(),
                                        imageUrl: log.photoUrl!,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _showFaceVerificationLogs(
    BuildContext context,
    UserModel student,
    ExamResultModel liveData,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final scaffoldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border.all(color: borderColor),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: Colors.teal.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        EvaIcons.personDoneOutline,
                        color: Colors.teal,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate("face_verification_log"),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          Text(
                            student.name ?? AppHelper.translate("unknown_student"),
                            style: TextStyle(color: textSub, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(
                        Remix.close_line,
                        size: 20,
                        color: textSub,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: borderColor),
              Expanded(
                child: liveData.faceVerificationUrls.isEmpty
                    ? Center(
                        child: Text(
                          AppHelper.translate("student_has_not_verified_face"),
                          style: TextStyle(color: textSub, fontSize: 12.5),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(20),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          childAspectRatio: 0.78,
                        ),
                        itemCount: liveData.faceVerificationUrls.length,
                        itemBuilder: (ctx, idx) {
                          final String url = liveData.faceVerificationUrls[idx];
                          return Container(
                            decoration: BoxDecoration(
                              color: scaffoldBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.teal.withOpacity(0.10),
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(11),
                                    ),
                                  ),
                                  child: Text(
                                    "${AppHelper.translate('verification_number')} #${idx + 1}",
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.teal,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: const BorderRadius.vertical(
                                      bottom: Radius.circular(11),
                                    ),
                                    child: PhotoViewerImage(
                                      placeholder: (p0, p1) => const LoadingAnimationWidget(),
                                      imageUrl: url,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
