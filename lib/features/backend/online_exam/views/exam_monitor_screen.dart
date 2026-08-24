import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';

import '../components/monitor_stats_board.dart';
import '../components/student_monitor_card.dart';
import '../components/token_dialog.dart';
import '../controllers/exam_monitor_controller.dart';

class ExamMonitorScreen extends StatefulWidget {
  final String examId;
  const ExamMonitorScreen({super.key, required this.examId});

  @override
  State<ExamMonitorScreen> createState() => _ExamMonitorScreenState();
}

class _ExamMonitorScreenState extends State<ExamMonitorScreen> {
  late ExamMonitorController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ExamMonitorController(examId: widget.examId));
  }

  @override
  void dispose() {
    Get.delete<ExamMonitorController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value) return const Scaffold(body: Center(child: LoadingAnimationWidget()));
      if (controller.errorMessage.value.isNotEmpty) return _buildErrorState(context, controller.errorMessage.value);

      final exam = controller.exam.value!;

      return DefaultTabController(
        length: controller.monitoredClasses.length,
        child: Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: _buildModernAppBar(context, exam),
          body: TabBarView(
            physics: const NeverScrollableScrollPhysics(),
            children: controller.monitoredClasses.map((c) => _ClassMonitorTab(classId: c.id ?? '', controller: controller)).toList(),
          ),
        ),
      );
    });
  }

  PreferredSizeWidget _buildModernAppBar(BuildContext context, OnlineExamModel exam) {
    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(AppHelper.translate("live_monitor"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              const SizedBox(width: 8),
              _buildLiveIndicator(),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            exam.title,
            style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
          ),
        ],
      ),
      elevation: 0,
      backgroundColor: Theme.of(context).cardColor,
      actions: [
        // 1. TOMBOL SHOW TOKEN
        IconButton(
          icon: const Icon(Icons.key, size: 20),
          tooltip: AppHelper.translate("show_exam_token"),
          onPressed: () => TokenDialog.show(context, exam, controller),
        ),

        // 2. TOMBOL MORE / POPUP MENU (Export, Resync, Info Staff)
        Builder(
          builder: (builderContext) {
            return PopupMenuButton<String>(
              icon: const Icon(EvaIcons.moreVerticalOutline, size: 20),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              color: Theme.of(context).cardColor,
              elevation: 4,
              offset: const Offset(0, 40),
              onSelected: (val) {
                final tabController = DefaultTabController.maybeOf(context);
                final activeClassId = controller.monitoredClasses.isNotEmpty ? controller.monitoredClasses[tabController?.index ?? 0].id ?? '' : '';

                if (val == 'export') {
                  _showExportDialog(context, activeClassId);
                } else if (val == 'resync') {
                  _showBulkResyncConfirmation(context, activeClassId);
                } else if (val == 'staff_info') {
                  _showClassStaffInfo(context, controller, activeClassId);
                }
              },
              itemBuilder: (ctx) {
                final tabController = DefaultTabController.maybeOf(context);
                final activeClassId = controller.monitoredClasses.isNotEmpty ? controller.monitoredClasses[tabController?.index ?? 0].id ?? '' : '';

                return [
                  PopupMenuItem(
                    value: 'staff_info',
                    height: 40,
                    child: Row(
                      children: [
                        const Icon(EvaIcons.peopleOutline, size: 16, color: Color(0xFF8B5CF6)),
                        const SizedBox(width: 10),
                        Text(AppHelper.translate("class_staff_info"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  PopupMenuDivider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                  PopupMenuItem(
                    value: 'export',
                    height: 40,
                    child: Row(
                      children: [
                        Icon(EvaIcons.downloadOutline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                        const SizedBox(width: 10),
                        Text(AppHelper.translate("export_excel_report"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),

                  // TAMPILKAN RESYNC JIKA PUNYA HAK AKADEMIK DI KELAS AKTIF TERSEBUT
                  if (controller.hasAcademicRights(activeClassId)) ...[
                    PopupMenuDivider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                    PopupMenuItem(
                      value: 'resync',
                      height: 40,
                      child: Row(
                        children: [
                          const Icon(EvaIcons.syncOutline, size: 16, color: Color(0xFFF59E0B)),
                          const SizedBox(width: 10),
                          Text(
                            AppHelper.translate("resync_class_scores"),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFF59E0B)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ];
              },
            );
          },
        ),
        const SizedBox(width: 8),
      ],
      bottom: controller.monitoredClasses.length > 1
          ? TabBar(
              isScrollable: true,
              dividerColor: Colors.transparent,
              tabAlignment: TabAlignment.start,
              indicatorSize: TabBarIndicatorSize.label,
              indicatorWeight: 2.5,
              indicatorColor: Theme.of(context).primaryColor,
              labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              unselectedLabelColor: Theme.of(context).disabledColor,
              tabs: controller.monitoredClasses.map((c) => Tab(text: c.name)).toList(),
            )
          : PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
            ),
    );
  }

  Widget _buildLiveIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: const Color(0xFFEF4444).withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle),
          ).animate(onPlay: (c) => c.repeat(reverse: true)).fade(duration: 800.ms),
          const SizedBox(width: 6),
          Text(
            AppHelper.translate("live"),
            style: const TextStyle(color: Color(0xFFEF4444), fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String msg) {
    return Scaffold(
      appBar: AppBar(elevation: 0, backgroundColor: Colors.transparent),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.alertCircleOutline, size: 48, color: const Color(0xFFEF4444).withOpacity(0.5)),
            const SizedBox(height: 16),
            Text(
              msg,
              style: const TextStyle(color: Color(0xFFEF4444), fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  void _showExportDialog(BuildContext context, String activeClassId) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppHelper.translate("export_to_excel"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              const SizedBox(height: 12),
              Text(AppHelper.translate("select_export_scope"), style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      AppHelper.translate("cancel"),
                      style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      elevation: 0,
                      backgroundColor: Theme.of(context).primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      controller.exportToExcel(context, specificClassId: activeClassId);
                    },
                    child: Text(AppHelper.translate("active_class"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  ),
                  if (controller.monitoredClasses.length > 1) ...[
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        elevation: 0,
                        backgroundColor: Colors.green.shade600,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        controller.exportToExcel(context, exportAll: true);
                      },
                      child: Text(AppHelper.translate("all_classes"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showBulkResyncConfirmation(BuildContext parentContext, String classId) {
    showDialog(
      context: parentContext,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(parentContext).cardColor,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: const Color(0xFFF59E0B).withOpacity(0.1), shape: BoxShape.circle),
                      child: const Icon(EvaIcons.syncOutline, color: Color(0xFFF59E0B), size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(AppHelper.translate("resync_class_scores"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(AppHelper.translate("resync_confirmation_desc"), style: TextStyle(height: 1.5, fontSize: 13, color: Theme.of(parentContext).colorScheme.onSurface.withOpacity(0.8))),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text(
                        AppHelper.translate("cancel"),
                        style: TextStyle(fontWeight: FontWeight.w600, color: Theme.of(parentContext).disabledColor),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        Navigator.pop(dialogContext);
                        controller.bulkResyncClassScores(parentContext, classId);
                      },
                      child: Text(AppHelper.translate("resync_now"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- BOTTOM SHEET: INFO PETUGAS KELAS (BATCH FETCHING) ---
  void _showClassStaffInfo(BuildContext context, ExamMonitorController controller, String classId) {
    final exam = controller.exam.value;
    if (exam == null) return;

    final teacherIds = exam.classTeachers[classId] ?? [];
    final proctorIds = exam.classProctors[classId] ?? [];
    final pengawasIds = exam.classPengawas[classId] ?? [];

    // Gabungkan semua ID untuk dipanggil dalam SATU KALI request ke Firebase
    final List<String> allStaffIds = {...teacherIds, ...proctorIds, ...pengawasIds}.toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8), // Batas tinggi maksimal 80%
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 36,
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
                      decoration: BoxDecoration(color: const Color(0xFF8B5CF6).withOpacity(0.08), shape: BoxShape.circle),
                      child: const Icon(EvaIcons.peopleOutline, color: Color(0xFF8B5CF6), size: 20),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(AppHelper.translate("class_staff_info"), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                          Text(AppHelper.translate("staff_list_in_class"), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Gunakan FutureBuilder di level atas untuk melakukan Batch Fetching
              Flexible(
                child: FutureBuilder<List<UserModel>>(
                  future: UserService.getUserByListId(allStaffIds),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const SizedBox(
                        height: 200,
                        child: LoadingAnimationWidget(height: 25),
                      );
                    }

                    // Buat Hash Map agar pencarian nama instan tanpa loop
                    final staffList = snapshot.data ?? [];
                    final Map<String, UserModel> staffMap = {
                      for (var staff in staffList)
                        if (staff.id != null) staff.id!: staff,
                    };

                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildStaffGroupList(AppHelper.translate("subject_teacher"), teacherIds, EvaIcons.bookOpenOutline, const Color(0xFF3B82F6), context, staffMap),
                          const SizedBox(height: 16),
                          _buildStaffGroupList(AppHelper.translate("technical_proctor"), proctorIds, EvaIcons.monitorOutline, const Color(0xFFF59E0B), context, staffMap),
                          const SizedBox(height: 16),
                          _buildStaffGroupList(AppHelper.translate("room_supervisor"), pengawasIds, EvaIcons.eyeOutline, const Color(0xFF8B5CF6), context, staffMap),
                          const SizedBox(height: 20),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStaffGroupList(String title, List<String> ids, IconData icon, Color color, BuildContext context, Map<String, UserModel> staffMap) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: color),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
              child: Text(
                ids.length.toString(),
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (ids.isEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 24, bottom: 8),
            child: Text(
              AppHelper.translate("no_staff_assigned"),
              style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontStyle: FontStyle.italic),
            ),
          )
        else
          // Render nama langsung dari Map yang sudah di-fetch dalam satu tembakan
          ...ids.map((id) {
            final name = staffMap[id]?.name ?? AppHelper.translate("unknown_staff", args: [id]);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 24),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(color: Theme.of(context).disabledColor.withOpacity(0.5), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _ClassMonitorTab extends StatelessWidget {
  final String classId;
  final ExamMonitorController controller;

  const _ClassMonitorTab({required this.classId, required this.controller});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<UserModel>>(
      future: controller.getStudentsForClass(classId),
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting) return const Center(child: LoadingAnimationWidget());
        final students = userSnapshot.data ?? [];
        if (students.isEmpty) return _buildEmptyState(context);

        return StreamBuilder<List<ExamResultModel>>(
          stream: controller.streamClassExamResults(classId),
          builder: (context, resultSnapshot) {
            final liveResults = resultSnapshot.data ?? [];
            final resultByStudentMap = {for (var result in liveResults) result.studentId: result};

            int total = students.length;
            int submitted = 0, working = 0, pending = 0, issues = 0;

            for (var student in students) {
              final liveData = resultByStudentMap[student.id];
              if (liveData == null) {
                pending++;
              } else if (liveData.isPaused || liveData.status == ExamResultStatus.paused || liveData.status == ExamResultStatus.disconnected || liveData.status == ExamResultStatus.suspended) {
                issues++;
              } else if (liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted) {
                submitted++;
              } else if (liveData.status == ExamResultStatus.working) {
                working++;
              } else {
                pending++;
              }
            }

            return Obx(() {
              final activeFilter = controller.selectedFilter.value;
              final filteredStudents = students.where((student) {
                final liveData = resultByStudentMap[student.id];
                if (activeFilter == 'Total') return true;
                if (activeFilter == 'Working') return liveData != null && liveData.status == ExamResultStatus.working && !liveData.isPaused;
                if (activeFilter == 'Submitted') return liveData != null && (liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted);
                if (activeFilter == 'Pending') return liveData == null || liveData.status == ExamResultStatus.pending;
                if (activeFilter == 'Issues') return liveData != null && (liveData.isPaused || liveData.status == ExamResultStatus.paused || liveData.status == ExamResultStatus.disconnected || liveData.status == ExamResultStatus.suspended);
                return true;
              }).toList();

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                          child: MonitorStatsBoard(
                            activeFilter: activeFilter,
                            total: total,
                            submitted: submitted,
                            working: working,
                            pending: pending,
                            issues: issues,
                            onFilterChanged: controller.setFilter,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        sliver: filteredStudents.isEmpty
                            ? SliverToBoxAdapter(
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(40),
                                    child: Text(AppHelper.translate("empty_data"), style: TextStyle(color: Theme.of(context).disabledColor)),
                                  ),
                                ),
                              )
                            : SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: StudentMonitorCard(student: filteredStudents[index], liveData: resultByStudentMap[filteredStudents[index].id], controller: controller, classId: classId),
                                  ),
                                  childCount: filteredStudents.length,
                                ),
                              ),
                      ),
                      const SliverPadding(padding: EdgeInsets.only(bottom: 40)),
                    ],
                  ),
                ),
              );
            });
          },
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(EvaIcons.peopleOutline, size: 42, color: Theme.of(context).disabledColor.withOpacity(0.5)),
          const SizedBox(height: 12),
          Text(
            AppHelper.translate("no_students_in_class"),
            style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
