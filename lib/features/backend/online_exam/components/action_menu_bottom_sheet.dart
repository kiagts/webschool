import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/exam_monitor_controller.dart';
import '../views/exam_result_statistic_screen.dart';
import '../views/exam_result_validation_screen.dart';

class ActionMenuBottomSheet {
  static void show(BuildContext context, UserModel student, ExamResultModel liveData, ExamMonitorController controller, String classId) {
    final now = DateTime.now();

    final isFinished = liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted || liveData.status == ExamResultStatus.suspended;
    final isWorking = liveData.status == ExamResultStatus.working;

    bool isScheduleEnded = false;
    final schedule = controller.exam.value?.classSchedules[classId];
    if (schedule != null && now.isAfter(schedule.end)) isScheduleEnded = true;

    final isAdmin = controller.isAdmin;
    final canManageAcad = controller.hasAcademicRights(classId);
    final canManageTech = controller.hasTechnicalRights(classId);

    final bool showTech = canManageTech && isWorking;
    final bool showReactivate = (isAdmin && isFinished) || (canManageTech && isFinished && !isScheduleEnded);
    final bool showResetDelete = isAdmin || (canManageTech && !isScheduleEnded);

    // 🔹 Cek apakah ujian membutuhkan verifikasi wajah dari controller
    final bool needsFaceVerification = controller.exam.value?.needsFaceVerification ?? false;

    // 🔹 Cek apakah device sedang terkunci pada sesi tertentu
    final bool isDeviceLocked = liveData.isLogin == true && liveData.deviceId != null;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (bottomContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                Text(
                  AppHelper.translate("manage_exam"),
                  style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontWeight: FontWeight.bold, letterSpacing: 1.0),
                ),
                const SizedBox(height: 4),
                Text(
                  student.name ?? AppHelper.translate("unknown_label"),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 24),

                // =====================================
                // 🔹 MENU BARU: INFO & RESET PERANGKAT
                // =====================================
                if (liveData.deviceInfo != null && liveData.deviceInfo!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(EvaIcons.smartphoneOutline, size: 20, color: Colors.blue),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Perangkat Ujian",
                                style: TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.w600),
                              ),
                              Text(liveData.deviceInfo!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                        if (isDeviceLocked && canManageTech)
                          TextButton(
                            style: TextButton.styleFrom(
                              backgroundColor: Colors.blue.withOpacity(0.1),
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () {
                              Navigator.pop(bottomContext);
                              _confirmAction(
                                context,
                                "Reset Sesi Perangkat",
                                "Apakah Anda yakin ingin melepas kaitan perangkat ini? Siswa akan diizinkan masuk kembali menggunakan perangkat yang berbeda.",
                                Colors.blue,
                                () => controller.resetStudentDevice(context, liveData.id), // Pastikan method ini ada di controller Anda
                              );
                            },
                            child: const Text("Reset Login", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          )
                        else if (!isDeviceLocked)
                          const Text("Akses Terbuka", style: TextStyle(fontSize: 10, color: Colors.grey)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                // 1. SEMUA BISA: KIRIM PESAN & LIHAT LOG
                if ((liveData.suspiciousAttempts + liveData.aiSuspiciousAttempts) > 0 || liveData.violationLogs.isNotEmpty) ...[
                  _buildActionCard(
                    context,
                    icon: EvaIcons.videoOutline,
                    color: const Color(0xFFEF4444),
                    title: "${AppHelper.translate("violation_log")} (${liveData.violationLogs.length})",
                    subtitle: AppHelper.translate("view_cheating_photo_evidence"),
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _showViolationLogs(context, student, liveData);
                    },
                  ),
                  const SizedBox(height: 10),
                ],

                // 🔹 MENU BARU: LIHAT BUKTI VERIFIKASI WAJAH
                if (needsFaceVerification) ...[
                  _buildActionCard(
                    context,
                    icon: EvaIcons.personDoneOutline,
                    color: Colors.teal,
                    title: "Verifikasi Wajah (${liveData.faceVerificationUrls.length})",
                    subtitle: "Lihat foto histori wajah siswa saat memulai ujian",
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _showFaceVerificationLogs(context, student, liveData);
                    },
                  ),
                  const SizedBox(height: 10),
                ],

                _buildActionCard(
                  context,
                  icon: EvaIcons.messageCircleOutline,
                  color: const Color(0xFF3B82F6),
                  title: AppHelper.translate("send_message"),
                  subtitle: AppHelper.translate("send_message_directly_to_student_screen"),
                  onTap: () {
                    Navigator.pop(bottomContext);
                    _showDirectMessageDialog(context, liveData, controller);
                  },
                ),
                const SizedBox(height: 10),

                // 2. TECHNICAL (PROCTOR/PENGAWAS): PAUSE, DONE, SUSPEND
                if (!isFinished && showTech) ...[
                  _buildActionCard(
                    context,
                    icon: liveData.isPaused ? EvaIcons.playCircleOutline : EvaIcons.pauseCircleOutline,
                    color: const Color(0xFFF59E0B),
                    title: liveData.isPaused ? AppHelper.translate("resume_exam") : AppHelper.translate("pause_exam"),
                    subtitle: liveData.isPaused ? AppHelper.translate("continue_exam_time") : AppHelper.translate("pause_student_exam_time"),
                    onTap: () {
                      Navigator.pop(bottomContext);
                      if (liveData.isPaused) {
                        controller.toggleStudentPause(context, liveData);
                      } else {
                        _showPauseDialog(context, liveData, controller);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildActionCard(
                    context,
                    icon: EvaIcons.checkmarkCircle2Outline,
                    color: const Color(0xFF10B981),
                    title: AppHelper.translate("mark_as_done"),
                    subtitle: AppHelper.translate("submit_exam_manually"),
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, AppHelper.translate("finish_exam"), AppHelper.translate("student_will_be_force_submitted_sure"), const Color(0xFF10B981), () => controller.markExamAsDone(context, liveData.id));
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildActionCard(
                    context,
                    icon: EvaIcons.stopCircleOutline,
                    color: const Color(0xFFEF4444),
                    title: AppHelper.translate("suspend_exam"),
                    subtitle: AppHelper.translate("force_stop_exam_cheating"),
                    isDestructive: true,
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, AppHelper.translate("suspend_exam"), AppHelper.translate("force_stop_due_to_violation"), const Color(0xFFEF4444), () => controller.suspendStudentExam(context, liveData.id));
                    },
                  ),
                ],

                // 3. TECHNICAL & ADMIN: BUKA AKSES (RESET STATUS TANPA RESET WAKTU)
                if (showReactivate) ...[
                  _buildActionCard(
                    context,
                    icon: EvaIcons.unlockOutline,
                    color: const Color(0xFF10B981),
                    title: AppHelper.translate("open_access_continue_exam"),
                    subtitle: AppHelper.translate("reset_completion_status_without_resetting_time"),
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, AppHelper.translate("open_access"), AppHelper.translate("student_can_continue_exam_with_remaining_time_sure"), const Color(0xFF10B981), () => controller.reactivateStudentExam(context, liveData.id));
                    },
                  ),
                  const SizedBox(height: 10),
                ],

                // 4. ACADEMIC (TEACHER/ADMIN): STATS, VALIDATE, RESYNC
                if (isFinished && canManageAcad) ...[
                  _buildActionCard(
                    context,
                    icon: EvaIcons.pieChartOutline,
                    color: const Color(0xFF3B82F6),
                    title: AppHelper.translate("view_statistics"),
                    subtitle: AppHelper.translate("analyze_work_results"),
                    onTap: () {
                      Navigator.pop(bottomContext);
                      AppRoutes.pushGlobalScreen(
                        child: ExamResultStatisticScreen(result: liveData, student: student),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildActionCard(
                    context,
                    icon: EvaIcons.edit2Outline,
                    color: Colors.teal,
                    title: AppHelper.translate("validate_score"),
                    subtitle: AppHelper.translate("correct_essay_fill_in_questions"),
                    onTap: () {
                      Navigator.pop(bottomContext);
                      AppRoutes.pushGlobalScreen(
                        child: ExamResultValidationScreen(result: liveData, student: student),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildActionCard(
                    context,
                    icon: EvaIcons.syncOutline,
                    color: const Color(0xFFF59E0B),
                    title: AppHelper.translate("resynchronize_label"),
                    subtitle: AppHelper.translate("recalculate_score_based_on_new_key"),
                    onTap: () {
                      Navigator.pop(bottomContext);
                      controller.resyncStudentScore(context, liveData.id);
                    },
                  ),
                ],

                // 5. RESET & DELETE (ADMIN ATAU TECH JIKA BELUM BERAKHIR)
                if (showResetDelete) ...[
                  const SizedBox(height: 10),
                  _buildActionCard(
                    context,
                    icon: EvaIcons.refreshOutline,
                    color: Colors.purple,
                    title: AppHelper.translate("reset_total_time"),
                    subtitle: AppHelper.translate("time_will_be_restarted_from_beginning"),
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, AppHelper.translate("reset_total_exam"), AppHelper.translate("student_time_will_be_restarted_from_beginning_safe_answers_sure"), Colors.purple, () => controller.resetStudentExam(context, liveData.id, classId));
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildActionCard(
                    context,
                    icon: EvaIcons.trash2Outline,
                    color: const Color(0xFFEF4444),
                    title: AppHelper.translate("delete_exam"),
                    subtitle: AppHelper.translate("delete_exam_history_permanently"),
                    isDestructive: true,
                    onTap: () {
                      Navigator.pop(bottomContext);
                      _confirmAction(context, AppHelper.translate("permanent_delete"), AppHelper.translate("data_cannot_be_restored_continue"), const Color(0xFFEF4444), () => controller.deleteStudentExam(context, liveData.id, classId));
                    },
                  ),
                ],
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

  static Widget _buildActionCard(BuildContext context, {required IconData icon, required Color color, required String title, required String subtitle, required VoidCallback onTap, bool isDestructive = false}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: color.withOpacity(0.08), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isDestructive ? const Color(0xFFEF4444) : Theme.of(context).colorScheme.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              Icon(EvaIcons.arrowIosForwardOutline, color: Theme.of(context).disabledColor.withOpacity(0.3), size: 18),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // DIALOG ACTIONS (Pause, Message, Confirm, Log)
  // ==========================================

  static void _confirmAction(BuildContext context, String title, String msg, Color color, VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        constraints: const BoxConstraints(maxWidth: 500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Text(msg, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8))),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      AppHelper.translate("cancel_id"),
                      style: TextStyle(fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: color,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      onConfirm();
                    },
                    child: Text(AppHelper.translate("yes_continue"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _showPauseDialog(BuildContext context, ExamResultModel liveData, ExamMonitorController controller) {
    final txtCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        constraints: const BoxConstraints(maxWidth: 500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppHelper.translate("pause_exam"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              TextField(
                controller: txtCtrl,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: AppHelper.translate("pause_reason_hint"),
                  hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
                  filled: true,
                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(AppHelper.translate("cancel_id"), style: TextStyle(color: Theme.of(context).disabledColor)),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      controller.toggleStudentPause(context, liveData, pauseMessage: txtCtrl.text);
                    },
                    child: Text(AppHelper.translate("pause_label"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _showDirectMessageDialog(BuildContext context, ExamResultModel liveData, ExamMonitorController controller) {
    String existingText = liveData.proctorMessage.contains(']: ') ? liveData.proctorMessage.split(']: ').last : liveData.proctorMessage;
    final txtCtrl = TextEditingController(text: existingText);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        constraints: const BoxConstraints(maxWidth: 500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppHelper.translate("send_message_to_student"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              TextField(
                controller: txtCtrl,
                maxLines: 3,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: AppHelper.translate("write_message_hint"),
                  hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
                  filled: true,
                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 24),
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
                      style: const TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          AppHelper.translate("cancel_id"),
                          style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600, fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF3B82F6),
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          controller.sendStudentMessage(context, liveData.id, txtCtrl.text);
                        },
                        child: Text(AppHelper.translate("send_id"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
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

  static void _showViolationLogs(BuildContext context, UserModel student, ExamResultModel liveData) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFFEF4444).withOpacity(0.08), shape: BoxShape.circle),
                    child: const Icon(EvaIcons.videoOutline, color: Color(0xFFEF4444), size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(AppHelper.translate("violation_log"), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        Text(student.name ?? AppHelper.translate("unknown_student"), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: liveData.violationLogs.isEmpty
                  ? Center(
                      child: Text(AppHelper.translate("no_violation_records"), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13)),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(20),
                      itemCount: liveData.violationLogs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (ctx, idx) {
                        final log = liveData.violationLogs[idx];
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.08)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(color: const Color(0xFFEF4444).withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                                    child: Text(
                                      log.type,
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFEF4444)),
                                    ),
                                  ),
                                  Text(
                                    DateFormat('HH:mm:ss').format(log.timestamp.toDate()),
                                    style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(log.message, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                              if (log.photoUrl != null && log.photoUrl!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: PhotoViewerImage(placeholder: (p0, p1) => const LoadingAnimationWidget(), imageUrl: log.photoUrl!, fit: BoxFit.cover),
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
    );
  }

  // 🔹 MENAMPILKAN LOG FOTO VERIFIKASI WAJAH
  static void _showFaceVerificationLogs(BuildContext context, UserModel student, ExamResultModel liveData) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.teal.withOpacity(0.08), shape: BoxShape.circle),
                    child: const Icon(EvaIcons.personDoneOutline, color: Colors.teal, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Log Verifikasi Wajah", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        Text(student.name ?? AppHelper.translate("unknown_student"), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: liveData.faceVerificationUrls.isEmpty
                  ? Center(
                      child: Text("Siswa belum melakukan verifikasi wajah.", style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13)),
                    )
                  : GridView.builder(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(20),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 0.75,
                      ),
                      itemCount: liveData.faceVerificationUrls.length,
                      itemBuilder: (ctx, idx) {
                        final String url = liveData.faceVerificationUrls[idx];
                        return Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.teal.withOpacity(0.1)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.teal.withOpacity(0.1),
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                                ),
                                child: Text(
                                  "Verifikasi #${idx + 1}",
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.teal),
                                ),
                              ),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(11)),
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
    );
  }
}
