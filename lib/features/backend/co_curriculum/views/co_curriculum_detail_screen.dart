import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/features/backend/co_curriculum/views/co_curriculum_settings_screen.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_extended_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/co_curriculum_certificate_pdf_builder.dart';
import '../controllers/co_curriculum_detail_controller.dart';

class CoCurriculumDetailScreen extends StatefulWidget {
  final String coCurriculumId;

  const CoCurriculumDetailScreen({
    super.key,
    required this.coCurriculumId,
  });

  @override
  State<CoCurriculumDetailScreen> createState() => _CoCurriculumDetailScreenState();
}

class _CoCurriculumDetailScreenState extends State<CoCurriculumDetailScreen> {
  late final CoCurriculumDetailController controller;

  static const Color _blueAccent = Color(0xFF5B8DEF);
  static const Color _emeraldAccent = Color(0xFF10B981);
  static const Color _amberAccent = Color(0xFFF59E0B);
  static const Color _roseAccent = Color(0xFFEF4444);
  static const Color _violetAccent = Color(0xFF8B5CF6);
  static const Color _tealAccent = Color(0xFF14B8A6);
  static const Color _slateAccent = Color(0xFF64748B);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CoCurriculumDetailController(coCurriculumId: widget.coCurriculumId),
      tag: widget.coCurriculumId,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<CoCurriculumDetailController>(tag: widget.coCurriculumId)) {
        Get.delete<CoCurriculumDetailController>(tag: widget.coCurriculumId);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final double hPad = isDesktop ? 24 : 12;
    final double bottomClearance = MediaQuery.of(context).padding.bottom + (isMobile ? 96 : 36);

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg(context),
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg(context),
        elevation: 0,
        scrolledUnderElevation: 0.5,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Remix.arrow_left_s_line, size: 22, color: AppTheme.textMain(context)),
        ),
        title: Obx(() {
          final cc = controller.coCurriculum.value;
          return Text(
            cc?.name ?? AppHelper.translate('co_curriculum'),
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
          );
        }),
        actions: [
          Obx(() {
            if (controller.isLoading.value || !controller.canManage || controller.coCurriculum.value == null) {
              return const SizedBox.shrink();
            }
            return IconButton(
              tooltip: AppHelper.translate('settings'),
              icon: Icon(Remix.settings_3_line, size: 19, color: AppTheme.textMain(context)),
              onPressed: () async {
                await AppRoutes.pushGlobalScreen(
                  child: CoCurriculumSettingsScreen(coCurriculum: controller.coCurriculum.value!),
                );
                controller.fetchDetailData();
              },
            );
          }),
          IconButton(
            tooltip: AppHelper.translate('refresh'),
            icon: Icon(Remix.refresh_line, size: 18, color: AppTheme.textSub(context)),
            onPressed: controller.fetchDetailData,
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }
        if (controller.coCurriculum.value == null) {
          return Center(
            child: Text(AppHelper.translate('data_not_found'), style: TextStyle(fontSize: 12.5, color: AppTheme.textSub(context))),
          );
        }
        if (!controller.hasViewAccess) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.lock_2_line, size: 36, color: _roseAccent.withOpacity(0.8)),
                  const SizedBox(height: 10),
                  Text(
                    AppHelper.translate('access_denied'),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: controller.fetchDetailData,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            padding: EdgeInsets.fromLTRB(hPad, 14, hPad, bottomClearance),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildProgramHeaderCard(context, isMobile: isMobile),
                    const SizedBox(height: 12),
                    _buildDetailTabStrip(context),
                    const SizedBox(height: 12),
                    _buildActiveTabBody(context, isDesktop: isDesktop, isMobile: isMobile),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // ===========================================================================
  // 1. PROGRAM HEADER CARD
  // ===========================================================================
  Widget _buildProgramHeaderCard(BuildContext context, {required bool isMobile}) {
    final cc = controller.coCurriculum.value!;
    final myCert = controller.myValidCertificate;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppHelper.getBgImageColor(cc.id),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    AppHelper.getInitials(cc.name),
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cc.name,
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppTheme.textMain(context)),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        _buildBadge(cc.category, _blueAccent),
                        _buildBadge(
                          cc.isActive ? AppHelper.translate('active') : AppHelper.translate('inactive'),
                          cc.isActive ? _emeraldAccent : _slateAccent,
                        ),
                        if (cc.schedule?.isNotEmpty == true) _buildBadge(cc.schedule!, _tealAccent),
                        if (cc.location?.isNotEmpty == true) _buildBadge(cc.location!, _slateAccent),
                      ],
                    ),
                    if (controller.supervisors.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          ImageWidget(
                            imageUrl: controller.supervisors.first.image,
                            width: 18,
                            height: 18,
                            borderRadius: 18,
                            bgColor: AppHelper.getBgImageColor(controller.supervisors.first.id),
                            initialFontSize: 8,
                            initial: AppHelper.getInitials(controller.supervisors.first.name),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${AppHelper.translate("cc_mentor_label")}: ${controller.supervisors.map((s) => s.name ?? "").where((n) => n.isNotEmpty).join(", ")}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: AppTheme.textSub(context)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          // Banner khusus siswa jika sertifikat kelulusan resmi sudah diterbitkan!
          if (myCert != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _emeraldAccent.withOpacity(0.09),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _emeraldAccent.withOpacity(0.32)),
              ),
              child: Row(
                children: [
                  const Icon(Remix.ri_verified_badge_line, size: 18, color: _emeraldAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('cc_your_cert_ready'),
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _emeraldAccent),
                        ),
                        Text(
                          '${myCert.certificateNumber} • ${myCert.predicate} • ${controller.formatDateMs(myCert.issueDateMs)}',
                          style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Obx(
                    () => _buildCompactBtn(
                      context,
                      icon: Remix.download_2_line,
                      label: controller.isGeneratingPdf.value ? 'PDF...' : AppHelper.translate('cc_download_pdf'),
                      filledColor: _emeraldAccent,
                      onTap: controller.isGeneratingPdf.value ? null : () => controller.downloadCertificatePdf(context, myCert),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // 2. 5 CLEAN HORIZONTAL PILL TABS
  // ===========================================================================
  Widget _buildDetailTabStrip(BuildContext context) {
    final tabs = [
      (idx: 0, icon: Remix.dashboard_line, label: AppHelper.translate('overview')),
      (idx: 1, icon: Remix.book_open_line, label: '${AppHelper.translate("cc_tab_steps")} (${controller.steps.length})'),
      (idx: 2, icon: Remix.calendar_check_line, label: AppHelper.translate('cc_tab_step_attendance')),
      (idx: 3, icon: Remix.medal_line, label: '${AppHelper.translate("cc_tab_certificates")} (${controller.certificates.where((c) => c.isValid).length})'),
      (idx: 4, icon: Remix.group_line, label: '${AppHelper.translate("cc_tab_members")} (${controller.members.length})'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: tabs.map((t) {
          final isSel = controller.activeTab.value == t.idx;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () => controller.activeTab.value = t.idx,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7.5),
                decoration: BoxDecoration(
                  color: isSel ? _blueAccent : AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: isSel ? _blueAccent : AppTheme.borderColor(context), width: 0.85),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(t.icon, size: 13.5, color: isSel ? Colors.white : AppTheme.textSub(context)),
                    const SizedBox(width: 6),
                    Text(
                      t.label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                        color: isSel ? Colors.white : AppTheme.textMain(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildActiveTabBody(BuildContext context, {required bool isDesktop, required bool isMobile}) {
    switch (controller.activeTab.value) {
      case 1:
        return _buildStepsTab(context);
      case 2:
        return _buildPerStepAttendanceTab(context, isMobile: isMobile);
      case 3:
        return _buildCertificatesAndTemplateTab(context, isDesktop: isDesktop, isMobile: isMobile);
      case 4:
        return _buildMembersTab(context);
      default:
        return _buildOverviewTab(context, isMobile: isMobile);
    }
  }

  // ===========================================================================
  // TAB 0: OVERVIEW & PROGRESS RINGKASAN
  // ===========================================================================
  Widget _buildOverviewTab(BuildContext context, {required bool isMobile}) {
    final totalSteps = controller.steps.length;
    final doneSteps = controller.completedStepsCount.value;
    final validCerts = controller.certificates.where((c) => c.isValid).length;
    final myProg = controller.myProgressSummary;

    final kpis = [
      _buildKpiCard(context, title: AppHelper.translate('cc_tab_members'), value: '${controller.members.length}', subtitle: AppHelper.translate('active'), icon: Remix.group_line, accent: _blueAccent),
      _buildKpiCard(context, title: AppHelper.translate('cc_tab_steps'), value: '$doneSteps/$totalSteps', subtitle: AppHelper.translate('cc_completed_steps'), icon: Remix.book_open_line, accent: _amberAccent),
      _buildKpiCard(context, title: AppHelper.translate('attendance_rate'), value: '${controller.overallAttendancePct.value}%', subtitle: AppHelper.translate('cc_overall_avg'), icon: Remix.calendar_check_line, accent: _emeraldAccent),
      _buildKpiCard(context, title: AppHelper.translate('cc_tab_certificates'), value: '$validCerts', subtitle: AppHelper.translate('cc_cert_valid'), icon: Remix.shield_check_line, accent: _violetAccent),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isMobile) ...[
          Row(
            children: [
              Expanded(child: kpis[0]),
              const SizedBox(width: 8),
              Expanded(child: kpis[1]),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: kpis[2]),
              const SizedBox(width: 8),
              Expanded(child: kpis[3]),
            ],
          ),
        ] else
          Row(
            children: [
              for (int i = 0; i < kpis.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: kpis[i]),
              ],
            ],
          ),
        if (myProg != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.cardBg(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('cc_my_progress'),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${AppHelper.translate("cc_attendance_short")}: ${myProg.attendanceRatePct}% (${myProg.attendedSteps}/$totalSteps ${AppHelper.translate("cc_steps_short")})',
                        style: TextStyle(fontSize: 11.5, color: AppTheme.textMain(context)),
                      ),
                    ),
                    _buildBadge(
                      myProg.attendanceRatePct >= controller.minAttendanceEligibility.value ? AppHelper.translate('cc_eligible_cert') : AppHelper.translate('cc_in_progress'),
                      myProg.attendanceRatePct >= controller.minAttendanceEligibility.value ? _emeraldAccent : _amberAccent,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: (myProg.attendanceRatePct / 100.0).clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: AppTheme.subtleBg(context),
                    valueColor: const AlwaysStoppedAnimation<Color>(_emeraldAccent),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ===========================================================================
  // TAB 1: STEP MATERI / SILABUS (CURRICULUM MODULES)
  // ===========================================================================
  Widget _buildStepsTab(BuildContext context) {
    final stepsList = controller.steps;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (controller.canManage)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildCompactBtn(
                  context,
                  icon: Remix.add_line,
                  label: AppHelper.translate('cc_add_step'),
                  filledColor: _blueAccent,
                  onTap: () => _showStepFormDialog(context),
                ),
              ],
            ),
          ),
        if (stepsList.isEmpty)
          _buildEmptyStateCard(context, icon: Remix.book_open_line, text: AppHelper.translate('cc_empty_steps'))
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: stepsList.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final st = stepsList[idx];
              final stepAtts = controller.attendanceRecords.where((a) => a.stepId == st.id).toList();
              final presentCnt = stepAtts.where((a) => a.isAttended).length;

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: st.isCompleted ? _emeraldAccent.withOpacity(0.35) : AppTheme.borderColor(context),
                    width: 0.85,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: (st.isCompleted ? _emeraldAccent : _blueAccent).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Text(
                              '${st.orderIndex}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: st.isCompleted ? _emeraldAccent : _blueAccent,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                st.title,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 5,
                                runSpacing: 4,
                                children: [
                                  _buildBadge(
                                    st.isCompleted ? AppHelper.translate('cc_step_done') : AppHelper.translate('cc_step_upcoming'),
                                    st.isCompleted ? _emeraldAccent : _amberAccent,
                                  ),
                                  _buildBadge('${st.durationMinutes} min', _slateAccent),
                                  if (st.scheduledDateMs > 0) _buildBadge(controller.formatDateMs(st.scheduledDateMs), _blueAccent),
                                  if (stepAtts.isNotEmpty) _buildBadge('${AppHelper.translate("present")}: $presentCnt/${stepAtts.length}', _tealAccent),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (st.description.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Text(st.description, style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(context))),
                    ],
                    if (st.learningOutcome.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        '${AppHelper.translate("cc_learning_outcome")}: ${st.learningOutcome}',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.textMain(context)),
                      ),
                    ],
                    if (controller.canManage) ...[
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildSmallChipAction(
                            context,
                            icon: Remix.calendar_check_line,
                            label: '${AppHelper.translate("cc_take_attendance_btn")} (${controller.sessionsCountForStep(st.id)})',
                            color: _blueAccent,
                            onTap: () => _showNewSessionDialog(context, preselectedStepId: st.id),
                          ),
                          _buildSmallChipAction(
                            context,
                            icon: st.isCompleted ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                            label: st.isCompleted ? AppHelper.translate('cc_step_done') : AppHelper.translate('cc_mark_step_done'),
                            color: _emeraldAccent,
                            onTap: () => controller.toggleStepCompleted(context, st),
                          ),
                          _buildSmallChipAction(
                            context,
                            icon: Remix.edit_line,
                            label: AppHelper.translate('edit'),
                            color: _slateAccent,
                            onTap: () => _showStepFormDialog(context, existing: st),
                          ),
                          _buildSmallChipAction(
                            context,
                            icon: Remix.delete_bin_6_line,
                            label: AppHelper.translate('delete'),
                            color: _roseAccent,
                            onTap: () => controller.deleteStep(context, st),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  // ===========================================================================
  // TAB 2: KEHADIRAN PER-MATERI (MODELED ON SUBJECT ATTENDANCE FORM)
  // ===========================================================================
  Widget _buildPerStepAttendanceTab(BuildContext context, {required bool isMobile}) {
    final sessions = controller.attendanceSessions;
    final selectedSid = controller.selectedSessionId.value;
    final linkedStepId = controller.selectedAttendanceStepId.value;
    final linkedStep = linkedStepId.isNotEmpty ? controller.steps.firstWhereOrNull((s) => s.id == linkedStepId) : null;

    final allDrafts = controller.draftAttendanceMap.values.toList();
    final draftList = (controller.canManage ? allDrafts : allDrafts.where((e) => e.studentId == controller.currentUserId).toList())..sort((a, b) => a.studentName.toLowerCase().compareTo(b.studentName.toLowerCase()));

    final int pCnt = draftList.where((e) => e.status == 'present').length;
    final int lCnt = draftList.where((e) => e.status == 'late').length;
    final int eCnt = draftList.where((e) => e.status == 'excused' || e.status == 'sick').length;
    final int aCnt = draftList.where((e) => e.status == 'absent').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Multi-Session Attendance Selector + Optional Link to Step Materi
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          controller.selectedSessionTitle.value.isNotEmpty ? controller.selectedSessionTitle.value : AppHelper.translate('cc_select_session_attendance'),
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          children: [
                            _buildBadge(controller.formatDateMs(controller.selectedSessionDateMs.value), _blueAccent),
                            _buildBadge(
                              linkedStep != null ? 'Step ${linkedStep.orderIndex}: ${linkedStep.title}' : AppHelper.translate('cc_general_session'),
                              linkedStep != null ? _violetAccent : _tealAccent,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (controller.canManage)
                    _buildCompactBtn(
                      context,
                      icon: Remix.add_line,
                      label: AppHelper.translate('cc_new_session_btn'),
                      accent: _blueAccent,
                      onTap: () => _showNewSessionDialog(context),
                    ),
                ],
              ),
              if (sessions.isNotEmpty) ...[
                const SizedBox(height: 9),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: sessions.map((ses) {
                      final sel = ses.sessionId == selectedSid;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _buildSelectablePill(
                          context,
                          label: '${controller.formatDateMs(ses.sessionDateMs)} • ${ses.sessionTitle}',
                          selected: sel,
                          onTap: () => controller.selectAttendanceSession(ses.sessionId),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildBadge('${AppHelper.translate("present")}: $pCnt', _emeraldAccent),
                  _buildBadge('${AppHelper.translate("late")}: $lCnt', _amberAccent),
                  _buildBadge('${AppHelper.translate("excused")}: $eCnt', _blueAccent),
                  _buildBadge('${AppHelper.translate("absent")}: $aCnt', _roseAccent),
                  if (controller.canManage) ...[
                    const SizedBox(width: 4),
                    _buildSmallChipAction(
                      context,
                      icon: Remix.check_double_line,
                      label: AppHelper.translate('cc_mark_all_present'),
                      color: _emeraldAccent,
                      onTap: controller.markAllPresentForCurrentStep,
                    ),
                    Obx(
                      () => _buildCompactBtn(
                        context,
                        icon: Remix.save_line,
                        label: controller.isSaving.value ? '...' : AppHelper.translate('cc_save_attendance'),
                        filledColor: _blueAccent,
                        onTap: controller.isSaving.value ? null : () => controller.saveStepAttendance(context),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (draftList.isEmpty)
          _buildEmptyStateCard(context, icon: Remix.group_line, text: AppHelper.translate('cc_empty_members'))
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: draftList.length,
            separatorBuilder: (_, __) => const SizedBox(height: 7),
            itemBuilder: (context, idx) {
              final rec = draftList[idx];
              final statusOpts = [
                (code: 'present', short: 'H', color: _emeraldAccent),
                (code: 'late', short: 'T', color: _amberAccent),
                (code: 'excused', short: 'I', color: _blueAccent),
                (code: 'sick', short: 'S', color: _violetAccent),
                (code: 'absent', short: 'A', color: _roseAccent),
              ];

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rec.studentName,
                                style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
                              ),
                              Text(
                                '${rec.studentClass.isNotEmpty ? rec.studentClass : "-"}${rec.score > 0 ? " • ${AppHelper.translate("score")}: ${rec.score}" : ""}${rec.notes.isNotEmpty ? " • ${rec.notes}" : ""}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
                              ),
                            ],
                          ),
                        ),
                        if (controller.canManage)
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                            tooltip: AppHelper.translate('cc_score_note_btn'),
                            icon: Icon(Remix.edit_2_line, size: 15, color: AppTheme.textSub(context)),
                            onPressed: () => _showScoreNoteDialog(context, rec),
                          ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: statusOpts.map((opt) {
                        final sel = rec.status == opt.code;
                        return InkWell(
                          borderRadius: BorderRadius.circular(7),
                          onTap: controller.canManage ? () => controller.setStudentAttendanceStatus(rec.studentId, opt.code) : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                            decoration: BoxDecoration(
                              color: sel ? opt.color : AppTheme.subtleBg(context),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(color: sel ? opt.color : AppTheme.borderColor(context), width: 0.8),
                            ),
                            child: Text(
                              opt.short,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: sel ? Colors.white : AppTheme.textSub(context),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  // ===========================================================================
  // TAB 3: SERTIFIKAT KELULUSAN TERPERCAYA & EDITOR TEMPLATE (LIKE ID CARD GENERATOR)
  // ===========================================================================
  Widget _buildCertificatesAndTemplateTab(BuildContext context, {required bool isDesktop, required bool isMobile}) {
    if (!controller.canManage) {
      // Tampilan khusus siswa: langsung lihat & download sertifikat kelulusan miliknya
      final myCerts = controller.certificates.where((c) => c.studentId == controller.currentUserId).toList();
      if (myCerts.isEmpty) {
        return _buildEmptyStateCard(context, icon: Remix.medal_line, text: AppHelper.translate('cc_student_no_cert_yet'));
      }
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: myCerts.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, idx) => _buildIssuedCertCard(context, myCerts[idx]),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sub-Tab Switcher: Terbitkan & Daftar | Editor Template
        Row(
          children: [
            _buildSelectablePill(
              context,
              label: AppHelper.translate('cc_cert_subtab_issue'),
              selected: controller.certSubTab.value == 0,
              onTap: () => controller.certSubTab.value = 0,
            ),
            const SizedBox(width: 6),
            _buildSelectablePill(
              context,
              label: AppHelper.translate('cc_cert_subtab_template'),
              selected: controller.certSubTab.value == 1,
              onTap: () => controller.certSubTab.value = 1,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (controller.certSubTab.value == 1) _buildCertificateTemplateEditor(context, isDesktop: isDesktop) else _buildCertificateIssuancePanel(context),
      ],
    );
  }

  Widget _buildCertificateIssuancePanel(BuildContext context) {
    final bool useCustom = controller.useCustomIssueDate.value;
    final String customDateStr = DateFormat('dd MMM yyyy').format(controller.customIssueDate.value);
    final summaries = controller.memberSummaries;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Pengaturan Tanggal Terbit (Auto saat Generate vs Custom Date) & Batch Issue
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.cardBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('cc_cert_issue_settings'),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildSelectablePill(
                    context,
                    label: AppHelper.translate('cc_date_auto_now'),
                    selected: !useCustom,
                    onTap: () => controller.useCustomIssueDate.value = false,
                  ),
                  _buildSelectablePill(
                    context,
                    label: '${AppHelper.translate("cc_date_custom")}: $customDateStr',
                    selected: useCustom,
                    onTap: () async {
                      controller.useCustomIssueDate.value = true;
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: controller.customIssueDate.value,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) controller.customIssueDate.value = picked;
                    },
                  ),
                  Obx(
                    () => _buildCompactBtn(
                      context,
                      icon: Remix.ri_verified_badge_line,
                      label: controller.isSaving.value ? '...' : AppHelper.translate('cc_issue_all_eligible'),
                      filledColor: _emeraldAccent,
                      onTap: controller.isSaving.value ? null : () => controller.issueBatchEligibleCertificates(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('${AppHelper.translate("cc_min_attendance")}: ', style: TextStyle(fontSize: 11, color: AppTheme.textSub(context))),
                  for (final pct in [60, 75, 80, 90])
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: _buildSelectablePill(
                        context,
                        label: '$pct%',
                        selected: controller.minAttendanceEligibility.value == pct,
                        onTap: () => controller.minAttendanceEligibility.value = pct,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          AppHelper.translate('cc_student_eligibility_list'),
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
        ),
        const SizedBox(height: 8),
        if (summaries.isEmpty)
          _buildEmptyStateCard(context, icon: Remix.group_line, text: AppHelper.translate('cc_empty_members'))
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: summaries.length,
            separatorBuilder: (_, __) => const SizedBox(height: 7),
            itemBuilder: (context, idx) {
              final s = summaries[idx];
              final cert = s.validCertificate;
              final eligible = s.attendanceRatePct >= controller.minAttendanceEligibility.value;

              return Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.member.userName ?? '-',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
                              ),
                              Text(
                                '${s.member.userClass ?? "-"} • ${AppHelper.translate("cc_attendance_short")}: ${s.attendanceRatePct}% (${s.attendedSteps}/${controller.steps.length} ${AppHelper.translate("cc_steps_short")})',
                                style: TextStyle(fontSize: 10.8, color: AppTheme.textSub(context)),
                              ),
                            ],
                          ),
                        ),
                        _buildBadge(
                          cert != null ? cert.certificateNumber : (eligible ? AppHelper.translate('cc_eligible_cert') : AppHelper.translate('cc_not_yet_eligible')),
                          cert != null ? _violetAccent : (eligible ? _emeraldAccent : _slateAccent),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (cert == null)
                          _buildSmallChipAction(
                            context,
                            icon: Remix.medal_line,
                            label: AppHelper.translate('cc_generate_cert_btn'),
                            color: _blueAccent,
                            onTap: () => controller.issueCertificateForMember(context: context, summary: s),
                          )
                        else ...[
                          _buildSmallChipAction(
                            context,
                            icon: Remix.download_2_line,
                            label: AppHelper.translate('cc_download_pdf'),
                            color: _emeraldAccent,
                            onTap: () => controller.downloadCertificatePdf(context, cert),
                          ),
                          _buildSmallChipAction(
                            context,
                            icon: Remix.close_circle_line,
                            label: AppHelper.translate('cc_revoke_cert_btn'),
                            color: _roseAccent,
                            onTap: () => controller.revokeCertificate(context, cert, 'Revoked by mentor'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildIssuedCertCard(BuildContext context, CoCurriculumCertificateModel cert) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              _buildBadge(cert.certificateNumber, _blueAccent),
              _buildBadge(cert.verificationCode, _violetAccent),
              _buildBadge(cert.predicate, _amberAccent),
              _buildBadge(
                cert.isValid ? AppHelper.translate('cc_cert_valid') : AppHelper.translate('cc_cert_revoked_badge'),
                cert.isValid ? _emeraldAccent : _roseAccent,
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            cert.coCurriculumName,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
          ),
          Text(
            '${AppHelper.translate("cc_issued_date")}: ${controller.formatDateMs(cert.issueDateMs)} • Hash: ${cert.integrityHash}',
            style: TextStyle(fontSize: 10.8, color: AppTheme.textSub(context)),
          ),
          if (cert.isValid) ...[
            const SizedBox(height: 8),
            Obx(
              () => _buildCompactBtn(
                context,
                icon: Remix.download_2_line,
                label: controller.isGeneratingPdf.value ? 'PDF...' : AppHelper.translate('cc_download_pdf'),
                filledColor: _emeraldAccent,
                onTap: controller.isGeneratingPdf.value ? null : () => controller.downloadCertificatePdf(context, cert),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // VISUAL CERTIFICATE TEMPLATE EDITOR (MODELED ON ID CARD GENERATOR)
  // ===========================================================================
  Widget _buildCertificateTemplateEditor(BuildContext context, {required bool isDesktop}) {
    final tpl = controller.template.value;
    final selEl = tpl.elementByKey(controller.selectedElementKey.value);

    final previewCard = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AppHelper.translate('cc_live_cert_preview'),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
                ),
              ),
              Obx(
                () => _buildSmallChipAction(
                  context,
                  icon: Remix.ri_file_pdf_2_line,
                  label: controller.isGeneratingPdf.value ? 'PDF...' : AppHelper.translate('cc_test_pdf_btn'),
                  color: _roseAccent,
                  onTap: controller.isGeneratingPdf.value ? null : () => controller.downloadSampleTemplatePdf(context),
                ),
              ),
              const SizedBox(width: 6),
              Obx(
                () => _buildCompactBtn(
                  context,
                  icon: Remix.save_line,
                  label: controller.isSaving.value ? '...' : AppHelper.translate('save'),
                  filledColor: _blueAccent,
                  onTap: controller.isSaving.value ? null : () => controller.saveCertificateTemplate(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AspectRatio(
            aspectRatio: 841.89 / 595.28,
            child: _buildLiveCertificateCanvas(context, tpl),
          ),
        ],
      ),
    );

    final presets = [
      (key: 'royal_gold', label: 'Royal Gold', color: const Color(0xFFC89B3C)),
      (key: 'modern_navy', label: 'Modern Navy', color: const Color(0xFF3B82F6)),
      (key: 'emerald_crest', label: 'Emerald Crest', color: const Color(0xFF10B981)),
      (key: 'classic_ivory', label: 'Classic Ivory', color: const Color(0xFFA16207)),
    ];

    final borders = [
      (key: 'double_gold', label: 'Double Frame'),
      (key: 'modern_accent', label: 'Modern Sidebar'),
      (key: 'classic_frame', label: 'Classic Header'),
      (key: 'minimal_clean', label: 'Minimal Line'),
    ];

    final controlsCard = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('cc_template_presets'),
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: presets.map((pr) {
              final sel = tpl.presetKey == pr.key;
              return _buildSelectablePill(
                context,
                label: pr.label,
                selected: sel,
                onTap: () => controller.applyTemplatePreset(pr.key),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Text(
            AppHelper.translate('cc_border_style'),
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: borders.map((b) {
              return _buildSelectablePill(
                context,
                label: b.label,
                selected: tpl.borderStyle == b.key,
                onTap: () => controller.updateTemplateMeta(borderStyle: b.key),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildCompactBtn(
                context,
                icon: Remix.edit_box_line,
                label: AppHelper.translate('cc_edit_cert_texts'),
                accent: _blueAccent,
                onTap: () => _showEditTemplateTextsDialog(context),
              ),
              _buildCompactBtn(
                context,
                icon: Remix.text,
                label: AppHelper.translate('cc_add_custom_text_btn'),
                accent: _violetAccent,
                onTap: () => _showCustomTextElementDialog(context),
              ),
              _buildCompactBtn(
                context,
                icon: Remix.image_add_line,
                label: AppHelper.translate('cc_add_image_btn'),
                accent: _tealAccent,
                onTap: () => _showCustomImageElementDialog(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppTheme.borderColor(context)),
          const SizedBox(height: 10),
          Text(
            AppHelper.translate('cc_element_inspector'),
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: tpl.elements.map((el) {
              return _buildSelectablePill(
                context,
                label: el.label,
                selected: controller.selectedElementKey.value == el.key,
                onTap: () => controller.selectedElementKey.value = el.key,
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          _buildElementSlider(
            context,
            label: 'X (${(selEl.x * 100).round()}%)',
            value: selEl.x,
            min: 0.10,
            max: 0.90,
            onChanged: (v) => controller.updateSelectedElement(x: v),
          ),
          _buildElementSlider(
            context,
            label: 'Y (${(selEl.y * 100).round()}%)',
            value: selEl.y,
            min: 0.08,
            max: 0.92,
            onChanged: (v) => controller.updateSelectedElement(y: v),
          ),
          if (selEl.isImageElement) ...[
            _buildElementSlider(
              context,
              label: '${AppHelper.translate("cc_width")} (${selEl.width.toStringAsFixed(0)})',
              value: selEl.width,
              min: 20,
              max: 240,
              onChanged: (v) => controller.updateSelectedElement(width: v),
            ),
            _buildElementSlider(
              context,
              label: '${AppHelper.translate("cc_height")} (${selEl.height.toStringAsFixed(0)})',
              value: selEl.height,
              min: 20,
              max: 240,
              onChanged: (v) => controller.updateSelectedElement(height: v),
            ),
          ] else
            _buildElementSlider(
              context,
              label: '${AppHelper.translate("font_size")} (${selEl.fontSize.toStringAsFixed(0)})',
              value: selEl.fontSize,
              min: 8,
              max: selEl.key == 'qr_verify' ? 88 : 42,
              onChanged: (v) => controller.updateSelectedElement(fontSize: v),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildSelectablePill(
                context,
                label: selEl.isBold ? 'Bold: ON' : 'Bold: OFF',
                selected: selEl.isBold,
                onTap: () => controller.updateSelectedElement(isBold: !selEl.isBold),
              ),
              _buildSelectablePill(
                context,
                label: selEl.isVisible ? AppHelper.translate('visible') : AppHelper.translate('hidden'),
                selected: selEl.isVisible,
                onTap: () => controller.updateSelectedElement(isVisible: !selEl.isVisible),
              ),
              _buildSelectablePill(
                context,
                label: '${AppHelper.translate("cc_school_logo_toggle")}: ${tpl.showSchoolLogo ? "ON" : "OFF"}',
                selected: tpl.showSchoolLogo,
                onTap: () => controller.updateTemplateMeta(showSchoolLogo: !tpl.showSchoolLogo),
              ),
              _buildSelectablePill(
                context,
                label: 'QR: ${tpl.showQrVerification ? "ON" : "OFF"}',
                selected: tpl.showQrVerification,
                onTap: () => controller.updateTemplateMeta(showQrVerification: !tpl.showQrVerification),
              ),
              for (final al in ['left', 'center', 'right'])
                _buildSelectablePill(
                  context,
                  label: al.toUpperCase(),
                  selected: selEl.textAlign == al,
                  onTap: () => controller.updateSelectedElement(textAlign: al),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final hex in ['#1B365D', '#0F172A', '#C89B3C', '#064E3B', '#B91C1C', '#475569'])
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => controller.updateSelectedElement(colorHex: hex),
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: _parseHex(hex, _blueAccent),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selEl.colorHex.toUpperCase() == hex ? _blueAccent : Colors.white,
                        width: selEl.colorHex.toUpperCase() == hex ? 2.2 : 1,
                      ),
                    ),
                  ),
                ),
              if (selEl.isCustom) ...[
                _buildSmallChipAction(
                  context,
                  icon: Remix.edit_line,
                  label: AppHelper.translate('edit'),
                  color: _blueAccent,
                  onTap: () => _showCustomTextElementDialog(context, existing: selEl),
                ),
                _buildSmallChipAction(
                  context,
                  icon: Remix.delete_bin_6_line,
                  label: AppHelper.translate('delete'),
                  color: _roseAccent,
                  onTap: () => controller.deleteCustomElement(selEl.key),
                ),
              ],
              if (selEl.isCustomImage)
                _buildSmallChipAction(
                  context,
                  icon: Remix.delete_bin_6_line,
                  label: AppHelper.translate('delete'),
                  color: _roseAccent,
                  onTap: () => controller.deleteCustomElement(selEl.key),
                ),
            ],
          ),
        ],
      ),
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 6, child: previewCard),
          const SizedBox(width: 12),
          Expanded(flex: 4, child: controlsCard),
        ],
      );
    }
    return Column(children: [previewCard, const SizedBox(height: 10), controlsCard]);
  }

  Widget _buildElementSlider(
    BuildContext context, {
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(label, style: TextStyle(fontSize: 10.8, color: AppTheme.textSub(context))),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(trackHeight: 2.5, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6)),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              activeColor: _blueAccent,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Color _parseHex(String hex, Color fallback) {
    var h = hex.trim().replaceAll('#', '');
    if (h.length == 6) h = 'FF$h';
    final v = int.tryParse(h, radix: 16);
    return v != null ? Color(v) : fallback;
  }

  Widget _buildLiveCertificateCanvas(BuildContext context, CoCurriculumCertificateTemplateModel tpl) {
    final bg = _parseHex(tpl.bgColorHex, const Color(0xFFFFFDF8));
    final primary = _parseHex(tpl.primaryColorHex, const Color(0xFF1B365D));
    final accent = _parseHex(tpl.accentColorHex, const Color(0xFFC89B3C));
    final schoolName = controller.settingController.schoolSetting.value?.name ?? 'SKULHUB ACADEMY';
    final progName = controller.coCurriculum.value?.name ?? 'Co-Curriculum Program';
    final dateStr = DateFormat('dd MMMM yyyy').format(
      controller.useCustomIssueDate.value ? controller.customIssueDate.value : DateTime.now(),
    );

    return LayoutBuilder(
      builder: (ctx, box) {
        final double w = box.maxWidth;
        final double h = box.maxHeight;
        final double scale = w / 841.89;

        Widget placeEl(String key, Widget child) {
          final el = tpl.elementByKey(key);
          if (!el.isVisible) return const SizedBox.shrink();
          final bool isSelected = controller.selectedElementKey.value == key;
          return Positioned(
            left: (el.x * w - (w * 0.42)).clamp(8.0, w - 40.0),
            top: (el.y * h - 12).clamp(4.0, h - 24.0),
            width: w * 0.84,
            child: GestureDetector(
              onTap: () => controller.selectedElementKey.value = key,
              child: Container(
                decoration: isSelected
                    ? BoxDecoration(
                        border: Border.all(color: _blueAccent.withOpacity(0.75), width: 1),
                        borderRadius: BorderRadius.circular(3),
                      )
                    : null,
                child: child,
              ),
            ),
          );
        }

        final qrEl = tpl.elementByKey('qr_verify');
        final qrPx = (qrEl.fontSize * scale).clamp(24.0, 72.0);
        final qrMatrix = CoCurriculumQrEncoder.encode('SKULHUB-CERT|PREVIEW|VER-SAMPLE01');

        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: primary, width: tpl.borderStyle == 'double_gold' ? 2.5 : 1.2),
          ),
          child: Stack(
            children: [
              if (tpl.borderStyle == 'double_gold')
                Positioned.fill(
                  child: Container(
                    margin: const EdgeInsets.all(6),
                    decoration: BoxDecoration(border: Border.all(color: accent, width: 1)),
                  ),
                ),
              if (tpl.borderStyle == 'modern_accent') ...[
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 14 * scale + 6,
                  child: Container(color: primary),
                ),
                Positioned(
                  left: 14 * scale + 6,
                  top: 0,
                  bottom: 0,
                  width: 3,
                  child: Container(color: accent),
                ),
              ],
              if (tpl.borderStyle == 'classic_frame') Positioned(left: 8, right: 8, top: 8, height: 5, child: Container(color: accent)),

              placeEl(
                'school_name',
                Text(
                  schoolName.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: (tpl.elementByKey('school_name').fontSize * scale).clamp(6.0, 20.0), fontWeight: FontWeight.w700, color: primary),
                ),
              ),
              placeEl(
                'cert_title',
                Text(
                  tpl.headerTitle.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: (tpl.elementByKey('cert_title').fontSize * scale).clamp(9.0, 28.0), fontWeight: FontWeight.w700, color: primary),
                ),
              ),
              placeEl(
                'cert_number',
                Text(
                  'NO: CERT-CC-${DateTime.now().year}-0001  |  VERIFY: VER-SAMPLE01',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: (tpl.elementByKey('cert_number').fontSize * scale).clamp(5.0, 12.0), fontWeight: FontWeight.w600, color: accent),
                ),
              ),
              placeEl(
                'cert_subtitle',
                Text(
                  tpl.subtitleText.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: (tpl.elementByKey('cert_subtitle').fontSize * scale).clamp(5.0, 12.0), color: _slateAccent),
                ),
              ),
              placeEl(
                'student_name',
                Text(
                  'Ahmad Fadhil Pratama',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: (tpl.elementByKey('student_name').fontSize * scale).clamp(9.0, 26.0), fontWeight: FontWeight.w700, color: primary),
                ),
              ),
              placeEl(
                'program_name',
                Text(
                  '$progName  •  XI IPA 1',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: (tpl.elementByKey('program_name').fontSize * scale).clamp(6.0, 16.0), fontWeight: FontWeight.w600, color: accent),
                ),
              ),
              placeEl(
                'body_text',
                Text(
                  tpl.bodyTemplate
                      .replaceAll('{program_name}', progName)
                      .replaceAll('{category}', controller.coCurriculum.value?.category ?? 'Club')
                      .replaceAll('{attendance_rate}', '96')
                      .replaceAll('{completed_steps}', '${controller.steps.length}')
                      .replaceAll('{total_steps}', '${controller.steps.length}')
                      .replaceAll('{predicate}', 'With Distinction'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: (tpl.elementByKey('body_text').fontSize * scale).clamp(5.5, 13.0), color: const Color(0xFF334155)),
                ),
              ),
              placeEl(
                'issue_date',
                Text(
                  'Issued on $dateStr',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: (tpl.elementByKey('issue_date').fontSize * scale).clamp(5.5, 12.0), color: _slateAccent),
                ),
              ),
              // Left & Right Signers
              Positioned(
                left: tpl.elementByKey('signer_left').x * w - 55,
                top: tpl.elementByKey('signer_left').y * h - 10,
                width: 110,
                child: Column(
                  children: [
                    Container(height: 0.7, width: 70, color: primary),
                    const SizedBox(height: 2),
                    Text(
                      tpl.signerLeftName,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: (9.5 * scale).clamp(5.5, 11.0), fontWeight: FontWeight.w700, color: primary),
                    ),
                    Text(
                      tpl.signerLeftTitle,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: (7.5 * scale).clamp(4.5, 9.0), color: _slateAccent),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: tpl.elementByKey('signer_right').x * w - 55,
                top: tpl.elementByKey('signer_right').y * h - 10,
                width: 110,
                child: Column(
                  children: [
                    Container(height: 0.7, width: 70, color: primary),
                    const SizedBox(height: 2),
                    Text(
                      tpl.signerRightName,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: (9.5 * scale).clamp(5.5, 11.0), fontWeight: FontWeight.w700, color: primary),
                    ),
                    Text(
                      tpl.signerRightTitle,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: (7.5 * scale).clamp(4.5, 9.0), color: _slateAccent),
                    ),
                  ],
                ),
              ),
              // Render Custom Text Elements live on A4 Preview Canvas
              for (final cel in tpl.elements.where((e) => e.isCustom && e.isVisible && e.customText.trim().isNotEmpty))
                placeEl(
                  cel.key,
                  Text(
                    cel.customText
                        .replaceAll('{student_name}', 'Ahmad Fadhil Pratama')
                        .replaceAll('{student_class}', 'XI IPA 1')
                        .replaceAll('{student_id_number}', '2026001')
                        .replaceAll('{program_name}', progName)
                        .replaceAll('{category}', controller.coCurriculum.value?.category ?? 'Club')
                        .replaceAll('{school_name}', schoolName)
                        .replaceAll('{attendance_rate}', '96')
                        .replaceAll('{completed_steps}', '${controller.steps.length}')
                        .replaceAll('{total_steps}', '${controller.steps.length}')
                        .replaceAll('{predicate}', 'With Distinction')
                        .replaceAll('{issue_date}', dateStr)
                        .replaceAll('{cert_number}', 'CERT-CC-${DateTime.now().year}-0001')
                        .replaceAll('{verification_code}', 'VER-SAMPLE01'),
                    textAlign: cel.textAlign == 'left' ? TextAlign.left : (cel.textAlign == 'right' ? TextAlign.right : TextAlign.center),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: (cel.fontSize * scale).clamp(5.5, 26.0),
                      fontWeight: cel.isBold ? FontWeight.w700 : FontWeight.w400,
                      color: _parseHex(cel.colorHex, primary),
                    ),
                  ),
                ),
              // Render School Logo on live A4 Preview Canvas
              if (tpl.showSchoolLogo && tpl.elementByKey('school_logo').isVisible)
                _buildPositionedCanvasImage(
                  el: tpl.elementByKey('school_logo'),
                  imageSource: controller.settingController.schoolSetting.value?.logo ?? tpl.elementByKey('school_logo').imageUrl,
                  canvasW: w,
                  canvasH: h,
                  scale: scale,
                  fallbackIcon: Remix.school_line,
                ),
              // Render ALL Custom Images (TTD, Stempel, Logo Klub, Mitra)
              for (final iel in tpl.elements.where((e) => e.isCustomImage && e.isVisible && e.imageUrl.trim().isNotEmpty))
                _buildPositionedCanvasImage(
                  el: iel,
                  imageSource: iel.imageUrl,
                  canvasW: w,
                  canvasH: h,
                  scale: scale,
                  fallbackIcon: Remix.image_line,
                ),
              if (tpl.showQrVerification && qrEl.isVisible)
                Positioned(
                  left: qrEl.x * w - qrPx / 2,
                  top: qrEl.y * h - qrPx / 2,
                  width: qrPx,
                  height: qrPx,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    color: Colors.white,
                    child: CustomPaint(painter: _DetailCertQrPainter(qrMatrix)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // TAB 4: ANGGOTA (MEMBERS ROSTER)
  // ===========================================================================
  Widget _buildMembersTab(BuildContext context) {
    final list = controller.memberSummaries;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (controller.canManage && controller.coCurriculum.value != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildCompactBtn(
              context,
              icon: Remix.user_add_line,
              label: AppHelper.translate('cc_manage_members_btn'),
              accent: _blueAccent,
              onTap: () async {
                await AppRoutes.pushGlobalScreen(
                  child: CoCurriculumSettingsScreen(coCurriculum: controller.coCurriculum.value!),
                );
                controller.fetchDetailData();
              },
            ),
          ),
        if (list.isEmpty)
          _buildEmptyStateCard(context, icon: Remix.group_line, text: AppHelper.translate('cc_empty_members'))
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 7),
            itemBuilder: (context, idx) {
              final s = list[idx];
              final m = s.member;
              return Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
                ),
                child: Row(
                  children: [
                    ImageWidget(
                      imageUrl: m.userImage,
                      width: 34,
                      height: 34,
                      borderRadius: 17,
                      bgColor: AppHelper.getBgImageColor(m.userId),
                      initialFontSize: 12,
                      initial: AppHelper.getInitials(m.userName),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.userName ?? '-',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textMain(context)),
                          ),
                          Text(
                            '${m.userClass ?? "-"} • ${(m.role ?? "member").toUpperCase()}',
                            style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
                          ),
                        ],
                      ),
                    ),
                    _buildBadge('${s.attendanceRatePct}%', s.attendanceRatePct >= 75 ? _emeraldAccent : _amberAccent),
                    if (s.validCertificate != null) ...[
                      const SizedBox(width: 5),
                      const Icon(Remix.ri_verified_badge_fill, size: 16, color: _violetAccent),
                    ],
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  // ===========================================================================
  // DIALOGS: STEP FORM, SCORE/NOTE, TEMPLATE TEXT EDITOR
  // ===========================================================================
  void _showStepFormDialog(BuildContext context, {CoCurriculumStepModel? existing}) {
    final titleTX = TextEditingController(text: existing?.title ?? '');
    final descTX = TextEditingController(text: existing?.description ?? '');
    final outcomeTX = TextEditingController(text: existing?.learningOutcome ?? '');
    final urlTX = TextEditingController(text: existing?.materialUrl ?? '');
    final durTX = TextEditingController(text: '${existing?.durationMinutes ?? 90}');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          existing == null ? AppHelper.translate('cc_add_step') : AppHelper.translate('cc_edit_step'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleTX,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, '${AppHelper.translate("cc_step_title")} *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descTX,
                  maxLines: 2,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, AppHelper.translate('description')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: outcomeTX,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, AppHelper.translate('cc_learning_outcome')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: urlTX,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, AppHelper.translate('cc_material_url')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: durTX,
                  keyboardType: TextInputType.number,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, AppHelper.translate('cc_duration_minutes')),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('cancel'), style: const TextStyle(fontSize: 11.5)),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.save_line,
            label: AppHelper.translate('save'),
            filledColor: _blueAccent,
            onTap: () async {
              final ok = await controller.saveStep(
                context: ctx,
                existing: existing,
                title: titleTX.text,
                description: descTX.text,
                learningOutcome: outcomeTX.text,
                materialUrl: urlTX.text,
                durationMinutes: int.tryParse(durTX.text.trim()) ?? 90,
                isCompleted: existing?.isCompleted ?? false,
              );
              if (ok && ctx.mounted) Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  void _showScoreNoteDialog(BuildContext context, CoCurriculumStepAttendanceModel rec) {
    final scoreTX = TextEditingController(text: rec.score > 0 ? '${rec.score}' : '');
    final noteTX = TextEditingController(text: rec.notes);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(rec.studentName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: scoreTX,
                keyboardType: TextInputType.number,
                style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                decoration: _fieldDeco(ctx, '${AppHelper.translate("score")} (0 - 100)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: noteTX,
                maxLines: 2,
                style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                decoration: _fieldDeco(ctx, AppHelper.translate('notes')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('cancel'), style: const TextStyle(fontSize: 11.5)),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.check_line,
            label: AppHelper.translate('save'),
            filledColor: _blueAccent,
            onTap: () {
              controller.setStudentAttendanceScoreAndNote(
                rec.studentId,
                score: int.tryParse(scoreTX.text.trim()) ?? 0,
                notes: noteTX.text,
              );
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  void _showEditTemplateTextsDialog(BuildContext context) {
    final tpl = controller.template.value;
    final headerTX = TextEditingController(text: tpl.headerTitle);
    final subTX = TextEditingController(text: tpl.subtitleText);
    final bodyTX = TextEditingController(text: tpl.bodyTemplate);
    final sigLNameTX = TextEditingController(text: tpl.signerLeftName);
    final sigLTitleTX = TextEditingController(text: tpl.signerLeftTitle);
    final sigRNameTX = TextEditingController(text: tpl.signerRightName);
    final sigRTitleTX = TextEditingController(text: tpl.signerRightTitle);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(AppHelper.translate('cc_edit_cert_texts'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: headerTX,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, AppHelper.translate('cc_cert_header_title')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: subTX,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, AppHelper.translate('cc_cert_subtitle_text')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: bodyTX,
                  maxLines: 3,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, AppHelper.translate('cc_cert_body_template')),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: sigLNameTX,
                        style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                        decoration: _fieldDeco(ctx, AppHelper.translate('cc_signer_left_name')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: sigLTitleTX,
                        style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                        decoration: _fieldDeco(ctx, AppHelper.translate('cc_signer_left_title')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: sigRNameTX,
                        style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                        decoration: _fieldDeco(ctx, AppHelper.translate('cc_signer_right_name')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: sigRTitleTX,
                        style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                        decoration: _fieldDeco(ctx, AppHelper.translate('cc_signer_right_title')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('cancel'), style: const TextStyle(fontSize: 11.5)),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.check_line,
            label: AppHelper.translate('save'),
            filledColor: _blueAccent,
            onTap: () {
              controller.updateTemplateMeta(
                headerTitle: headerTX.text.trim(),
                subtitleText: subTX.text.trim(),
                bodyTemplate: bodyTX.text.trim(),
                signerLeftName: sigLNameTX.text.trim(),
                signerLeftTitle: sigLTitleTX.text.trim(),
                signerRightName: sigRNameTX.text.trim(),
                signerRightTitle: sigRTitleTX.text.trim(),
              );
              Navigator.pop(ctx);
              AppSnackbar.success(context, AppHelper.translate('cc_template_updated_preview'));
            },
          ),
        ],
      ),
    );
  }

  void _showNewSessionDialog(BuildContext context, {String preselectedStepId = ''}) {
    final linkedStep = preselectedStepId.isNotEmpty ? controller.steps.firstWhereOrNull((s) => s.id == preselectedStepId) : null;
    final defaultTitle = linkedStep != null ? '${linkedStep.title} #${controller.sessionsCountForStep(preselectedStepId) + 1}' : '${AppHelper.translate("cc_general_session")} #${controller.attendanceSessions.length + 1}';

    final titleTX = TextEditingController(text: defaultTitle);
    final stepVN = ValueNotifier<String>(preselectedStepId);
    final dateVN = ValueNotifier<DateTime>(DateTime.now());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(AppHelper.translate('cc_new_session_title'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titleTX,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, '${AppHelper.translate("cc_session_title_label")} *'),
                ),
                const SizedBox(height: 10),
                ValueListenableBuilder<String>(
                  valueListenable: stepVN,
                  builder: (_, val, __) => DropdownButtonFormField<String>(
                    value: val,
                    isDense: true,
                    style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                    decoration: _fieldDeco(ctx, AppHelper.translate('cc_optional_link_step')),
                    items: [
                      DropdownMenuItem(value: '', child: Text(AppHelper.translate('cc_no_step_general'))),
                      for (final st in controller.steps)
                        DropdownMenuItem(
                          value: st.id,
                          child: Text('Step ${st.orderIndex}: ${st.title}', overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) stepVN.value = v;
                    },
                  ),
                ),
                const SizedBox(height: 10),
                ValueListenableBuilder<DateTime>(
                  valueListenable: dateVN,
                  builder: (_, dt, __) => _buildCompactBtn(
                    ctx,
                    icon: Remix.calendar_2_line,
                    label: '${AppHelper.translate("cc_session_date")}: ${DateFormat("dd MMM yyyy").format(dt)}',
                    accent: _blueAccent,
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: dt,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) dateVN.value = picked;
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('cancel'), style: const TextStyle(fontSize: 11.5)),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.check_line,
            label: AppHelper.translate('cc_start_session_btn'),
            filledColor: _blueAccent,
            onTap: () {
              controller.startNewAttendanceSession(
                title: titleTX.text,
                date: dateVN.value,
                stepId: stepVN.value,
              );
              controller.activeTab.value = 2;
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  void _showCustomTextElementDialog(BuildContext context, {CertificateElementConfig? existing}) {
    final labelTX = TextEditingController(text: existing?.label ?? '');
    final textTX = TextEditingController(text: existing?.customText ?? '');
    final placeholders = [
      '{student_name}',
      '{student_class}',
      '{student_id_number}',
      '{program_name}',
      '{predicate}',
      '{attendance_rate}%',
      '{issue_date}',
      '{cert_number}',
    ];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          existing == null ? AppHelper.translate('cc_add_custom_text_btn') : AppHelper.translate('cc_edit_custom_text_title'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: labelTX,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, AppHelper.translate('cc_custom_text_label')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: textTX,
                  maxLines: 3,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, '${AppHelper.translate("cc_custom_text_content")} *'),
                ),
                const SizedBox(height: 8),
                Text(AppHelper.translate('cc_insert_placeholder'), style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(ctx))),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: placeholders.map((ph) {
                    return InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () {
                        final cur = textTX.text;
                        textTX.text = cur.isEmpty ? ph : '$cur $ph';
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: _violetAccent.withOpacity(0.09),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          ph,
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _violetAccent),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('cancel'), style: const TextStyle(fontSize: 11.5)),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.check_line,
            label: AppHelper.translate('save'),
            filledColor: _violetAccent,
            onTap: () {
              if (textTX.text.trim().isEmpty) {
                AppSnackbar.error(ctx, AppHelper.translate('fill_required_field'));
                return;
              }
              if (existing == null) {
                controller.addCustomTextElement(label: labelTX.text, customText: textTX.text);
              } else {
                controller.updateSelectedElement(label: labelTX.text.trim(), customText: textTX.text.trim());
              }
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPositionedCanvasImage({
    required CertificateElementConfig el,
    required String imageSource,
    required double canvasW,
    required double canvasH,
    required double scale,
    required IconData fallbackIcon,
  }) {
    final double bw = (el.width * scale).clamp(16.0, canvasW * 0.45);
    final double bh = (el.height * scale).clamp(16.0, canvasH * 0.45);
    final bool isSelected = controller.selectedElementKey.value == el.key;

    Widget imgWidget;
    final clean = imageSource.trim();
    if (clean.startsWith('data:image')) {
      try {
        final commaIdx = clean.indexOf(',');
        final bytes = base64Decode(clean.substring(commaIdx + 1));
        imgWidget = Image.memory(bytes, fit: BoxFit.contain);
      } catch (_) {
        imgWidget = Icon(fallbackIcon, size: bw * 0.6, color: _slateAccent);
      }
    } else if (clean.startsWith('http://') || clean.startsWith('https://')) {
      imgWidget = Image.network(
        clean,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(fallbackIcon, size: bw * 0.6, color: _slateAccent),
      );
    } else {
      imgWidget = Icon(fallbackIcon, size: bw * 0.6, color: _slateAccent.withOpacity(0.6));
    }

    return Positioned(
      left: (el.x * canvasW - bw / 2).clamp(4.0, canvasW - bw - 4.0),
      top: (el.y * canvasH - bh / 2).clamp(4.0, canvasH - bh - 4.0),
      width: bw,
      height: bh,
      child: GestureDetector(
        onTap: () => controller.selectedElementKey.value = el.key,
        child: Container(
          decoration: isSelected
              ? BoxDecoration(
                  border: Border.all(color: _blueAccent.withOpacity(0.8), width: 1.1),
                  borderRadius: BorderRadius.circular(4),
                )
              : null,
          child: imgWidget,
        ),
      ),
    );
  }

  void _showCustomImageElementDialog(BuildContext context) {
    final labelTX = TextEditingController();
    final urlTX = TextEditingController();
    final previewSrcVN = ValueNotifier<String>('');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(AppHelper.translate('cc_add_image_title'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: labelTX,
                  style: TextStyle(fontSize: 12, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, AppHelper.translate('cc_image_label')),
                ),
                const SizedBox(height: 10),
                _buildCompactBtn(
                  ctx,
                  icon: Remix.upload_2_line,
                  label: AppHelper.translate('cc_pick_image_device'),
                  filledColor: _tealAccent,
                  onTap: () async {
                    final dataUrl = await controller.pickImageAsDataUrl(ctx);
                    if (dataUrl != null) {
                      urlTX.text = dataUrl;
                      previewSrcVN.value = dataUrl;
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urlTX,
                  onChanged: (v) => previewSrcVN.value = v.trim(),
                  style: TextStyle(fontSize: 11.5, color: AppTheme.textMain(ctx)),
                  decoration: _fieldDeco(ctx, AppHelper.translate('cc_image_url_or_upload')),
                ),
                const SizedBox(height: 10),
                ValueListenableBuilder<String>(
                  valueListenable: previewSrcVN,
                  builder: (_, src, __) {
                    if (src.isEmpty) return const SizedBox.shrink();
                    Widget preview;
                    if (src.startsWith('data:image')) {
                      try {
                        preview = Image.memory(base64Decode(src.substring(src.indexOf(',') + 1)), height: 80, fit: BoxFit.contain);
                      } catch (_) {
                        preview = const SizedBox.shrink();
                      }
                    } else if (src.startsWith('http://') || src.startsWith('https://')) {
                      preview = Image.network(src, height: 80, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink());
                    } else {
                      preview = const SizedBox.shrink();
                    }
                    return Center(
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.subtleBg(ctx),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.borderColor(ctx)),
                        ),
                        child: preview,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('cancel'), style: const TextStyle(fontSize: 11.5)),
          ),
          _buildCompactBtn(
            ctx,
            icon: Remix.check_line,
            label: AppHelper.translate('save'),
            filledColor: _blueAccent,
            onTap: () {
              if (urlTX.text.trim().isEmpty) {
                AppSnackbar.error(ctx, AppHelper.translate('fill_required_field'));
                return;
              }
              controller.addCustomImageElement(
                label: labelTX.text.trim().isNotEmpty ? labelTX.text.trim() : 'Image',
                imageUrl: urlTX.text.trim(),
              );
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // COMPACT HELPERS
  // ===========================================================================
  InputDecoration _fieldDeco(BuildContext context, String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(fontSize: 11.5, color: AppTheme.textSub(context)),
      isDense: true,
      filled: true,
      fillColor: AppTheme.subtleBg(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: AppTheme.borderColor(context), width: 0.85),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: AppTheme.borderColor(context), width: 0.85),
      ),
    );
  }

  Widget _buildKpiCard(BuildContext context, {required String title, required String value, required String subtitle, required IconData icon, required Color accent}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5.5),
                decoration: BoxDecoration(color: accent.withOpacity(0.11), borderRadius: BorderRadius.circular(7)),
                child: Icon(icon, size: 14, color: accent),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.textSub(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.textMain(context)),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: AppTheme.textSub(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectablePill(BuildContext context, {required String label, required bool selected, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? _blueAccent.withOpacity(0.12) : AppTheme.subtleBg(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? _blueAccent.withOpacity(0.5) : AppTheme.borderColor(context), width: 0.85),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? _blueAccent : AppTheme.textSub(context)),
        ),
      ),
    );
  }

  Widget _buildCompactBtn(BuildContext context, {required IconData icon, required String label, Color? accent, Color? filledColor, VoidCallback? onTap}) {
    final bool isFilled = filledColor != null;
    final Color fg = isFilled ? Colors.white : (accent ?? AppTheme.textMain(context));
    final Color bg = isFilled ? filledColor : (accent?.withOpacity(0.09) ?? AppTheme.cardBg(context));
    final Color bd = isFilled ? filledColor : (accent?.withOpacity(0.32) ?? AppTheme.borderColor(context));
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: bd, width: 0.85),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: fg),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSmallChipAction(BuildContext context, {required IconData icon, required String label, required Color color, VoidCallback? onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.09),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: color.withOpacity(0.28), width: 0.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
      decoration: BoxDecoration(color: color.withOpacity(0.11), borderRadius: BorderRadius.circular(6)),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  Widget _buildEmptyStateCard(BuildContext context, {required IconData icon, required String text}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context), width: 0.85),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: AppTheme.textSub(context).withOpacity(0.55)),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: AppTheme.textSub(context)),
          ),
        ],
      ),
    );
  }
}

class _DetailCertQrPainter extends CustomPainter {
  final List<List<bool>> matrix;
  const _DetailCertQrPainter(this.matrix);

  @override
  void paint(Canvas canvas, Size size) {
    final int n = matrix.length;
    if (n == 0) return;
    final double cell = size.width / n;
    final paint = Paint()..color = Colors.black;
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        if (matrix[r][c]) {
          canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell + 0.2, cell + 0.2), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DetailCertQrPainter oldDelegate) => oldDelegate.matrix != matrix;
}
