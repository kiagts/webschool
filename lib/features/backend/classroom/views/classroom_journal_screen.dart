import 'dart:math' as math;

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/classroom/classroom_journal_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/classroom_journal_controller.dart';

class ClassroomJournalScreen extends StatefulWidget {
  final ClassroomModel classroom;

  const ClassroomJournalScreen({super.key, required this.classroom});

  @override
  State<ClassroomJournalScreen> createState() => _ClassroomJournalScreenState();
}

class _ClassroomJournalScreenState extends State<ClassroomJournalScreen> {
  late ClassroomJournalController controller;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(ClassroomJournalController(classroom: widget.classroom));
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    if (Get.isRegistered<ClassroomJournalController>()) {
      Get.delete<ClassroomJournalController>();
    }
    super.dispose();
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _dividerColor => _isDark ? Colors.white.withOpacity(0.06) : const Color(0xFFE2E8F0).withOpacity(0.85);
  Color get _subtleText => Theme.of(context).colorScheme.onSurface.withOpacity(0.52);
  Color get _primaryColor => Theme.of(context).primaryColor;
  Color get _cardColor => Theme.of(context).cardColor;
  Color get _surfaceBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);

  Widget _buildCleanLabel(String text, {bool isRequired = false}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface.withOpacity(0.8),
          ),
          children: [
            if (isRequired)
              const TextSpan(
                text: ' *',
                style: TextStyle(
                  color: Color(0xFFF43F5E),
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool useCompactMobile = ResponsiveBuilder.isMobile(context) || screenWidth < 640;

    return Scaffold(
      backgroundColor: _surfaceBg,
      appBar: _buildAppBar(
        context,
        useCompactMobile: useCompactMobile,
      ),
      body: Obx(() {
        final bool hasAccess = controller.canCurrentUserWriteJournal;
        if (!hasAccess) {
          return _buildRestrictedJournalAccessView(context);
        }
        if (controller.isLoadingHub.value) {
          return const Center(child: LoadingAnimationWidget());
        }
        return RefreshIndicator(
          color: _primaryColor,
          onRefresh: () => controller.loadJournalHubData(
            dateOverride: controller.selectedDate.value,
            forceRefresh: true,
          ),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1020),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    isDesktop ? 24 : (useCompactMobile ? 12 : 16),
                    12,
                    isDesktop ? 24 : (useCompactMobile ? 12 : 16),
                    36,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTopControlAndTabStrip(
                        isDesktop: isDesktop,
                        useCompactMobile: useCompactMobile,
                      ),
                      const SizedBox(height: 12),
                      Obx(() {
                        final tab = controller.activeHubTab.value;
                        if (tab == 1) {
                          return _buildGateAndPermissionMonitorTab(
                            useCompactMobile: useCompactMobile,
                          );
                        }
                        if (tab == 2) {
                          return _buildClassAuditLogsTab();
                        }
                        return _buildJournalPeriodsTab(
                          isDesktop: isDesktop,
                          useCompactMobile: useCompactMobile,
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildRestrictedJournalAccessView(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _dividerColor),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Remix.lock_2_line,
                    size: 24,
                    color: Color(0xFFD97706),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  AppHelper.translate('journal_access_restricted_title'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AppHelper.translate('journal_access_restricted_desc'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: _subtleText,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  AppBar _buildAppBar(
    BuildContext context, {
    required bool useCompactMobile,
  }) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: CircleAvatar(
          backgroundColor: _cardColor,
          child: IconButton(
            icon: Icon(
              EvaIcons.arrowBackOutline,
              color: Theme.of(context).colorScheme.onSurface,
              size: 18,
            ),
            onPressed: () => AppRoutes.goBack(context: context),
          ),
        ),
      ),
      title: Obx(() {
        final String actorName = controller.currentUser?.name ?? '-';
        final String roleBadge = controller.currentActorClassRoleLabel;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${AppHelper.translate("class_journal")} • ${widget.classroom.name ?? ""}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: useCompactMobile ? 14 : 15,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            Text(
              '$actorName ($roleBadge)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: _subtleText,
              ),
            ),
          ],
        );
      }),
      actions: [
        Obx(() {
          final bool canCreateNow = controller.canCurrentUserWriteJournal && controller.canCreateJournalOnSelectedDate;
          if (!canCreateNow) return const SizedBox.shrink();
          return Padding(
            padding: EdgeInsets.only(right: useCompactMobile ? 12 : 16),
            child: Tooltip(
              message: AppHelper.translate('add_journal_entry'),
              child: InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () => _openJournalEntryFormModal(),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: useCompactMobile ? 10 : 13,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Remix.add_circle_line,
                        size: 16,
                        color: Colors.white,
                      ),
                      if (!useCompactMobile) ...[
                        const SizedBox(width: 5),
                        Text(
                          AppHelper.translate('add_journal_entry'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildTopControlAndTabStrip({
    required bool isDesktop,
    required bool useCompactMobile,
  }) {
    final theme = Theme.of(context);

    return Obx(() {
      final dt = controller.selectedDate.value;
      final permCount = controller.permittedStudentsToday.length;
      final noTapCount = controller.noTapStudentsToday.length;
      final logCount = controller.allAuditLogsOnSelectedDate.length;
      final journalCount = controller.journalsOnSelectedDate.length;
      final hasSuspicious = controller.journalsOnSelectedDate.any((j) => j.hasSuspiciousAudit);

      return Container(
        padding: EdgeInsets.all(useCompactMobile ? 10 : 12),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: _primaryColor.withOpacity(_isDark ? 0.25 : 0.16), width: 0.8),
          gradient: LinearGradient(
            colors: [
              _primaryColor.withOpacity(_isDark ? 0.11 : 0.045),
              Colors.transparent,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Flexible(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: dt,
                        firstDate: DateTime.now().subtract(const Duration(days: 365)),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                      );
                      if (picked != null) {
                        controller.loadJournalHubData(dateOverride: picked);
                      }
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: useCompactMobile ? 10 : 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _surfaceBg,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: _dividerColor),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Remix.calendar_event_line,
                            size: 15,
                            color: _primaryColor,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              DateFormat(
                                useCompactMobile ? 'EEE, dd MMM yyyy' : 'EEEE, dd MMM yyyy',
                              ).format(dt),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: useCompactMobile ? 11.5 : 12,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Tooltip(
                  message: AppHelper.translate('refresh'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => controller.loadJournalHubData(dateOverride: dt, forceRefresh: true),
                    child: Container(
                      padding: const EdgeInsets.all(7.5),
                      decoration: BoxDecoration(
                        color: _surfaceBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _dividerColor),
                      ),
                      child: Icon(
                        Remix.refresh_line,
                        size: 16,
                        color: _primaryColor,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                if (noTapCount > 0 || permCount > 0)
                  Tooltip(
                    message: '$permCount ${AppHelper.translate("permission")} • $noTapCount ${AppHelper.translate("no_tap_badge")}',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => controller.activeHubTab.value = 1,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: useCompactMobile ? 8 : 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF43F5E).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFF43F5E).withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Remix.radar_line,
                              size: 13.5,
                              color: Color(0xFFF43F5E),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              useCompactMobile ? 'I:$permCount • BT:$noTapCount' : '$permCount ${AppHelper.translate("permission")} • $noTapCount ${AppHelper.translate("no_tap_badge")}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFF43F5E),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: _surfaceBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildHubTabButton(
                      index: 0,
                      icon: Remix.book_read_line,
                      label: '${AppHelper.translate("journal_per_period_tab")} ($journalCount)',
                      useCompactMobile: useCompactMobile,
                    ),
                  ),
                  Expanded(
                    child: _buildHubTabButton(
                      index: 1,
                      icon: Remix.user_search_line,
                      label: '${AppHelper.translate("gate_and_permission_tab")} (${permCount + noTapCount})',
                      useCompactMobile: useCompactMobile,
                    ),
                  ),
                  Expanded(
                    child: _buildHubTabButton(
                      index: 2,
                      icon: hasSuspicious ? Remix.alarm_warning_line : Remix.shield_check_line,
                      label: '${AppHelper.translate("audit_log_short")} ($logCount)',
                      alertColor: hasSuspicious ? const Color(0xFFF43F5E) : null,
                      useCompactMobile: useCompactMobile,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildHubTabButton({
    required int index,
    required IconData icon,
    required String label,
    required bool useCompactMobile,
    Color? alertColor,
  }) {
    final bool isSelected = controller.activeHubTab.value == index;
    final Color activeColor = alertColor ?? _primaryColor;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => controller.activeHubTab.value = index,
      child: Container(
        padding: EdgeInsets.symmetric(
          vertical: useCompactMobile ? 7 : 8,
          horizontal: useCompactMobile ? 4 : 8,
        ),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withOpacity(_isDark ? 0.20 : 0.11) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? activeColor.withOpacity(0.32) : Colors.transparent,
            width: 0.7,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: useCompactMobile ? 13 : 14,
              color: isSelected ? activeColor : (alertColor ?? _subtleText),
            ),
            SizedBox(width: useCompactMobile ? 4 : 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: useCompactMobile ? 10.5 : 11.5,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? activeColor : (alertColor ?? _subtleText),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 1: DAFTAR JURNAL PER JAM MATA PELAJARAN (DIURUTKAN BERDASARKAN SLOTS)
  // ===========================================================================
  Widget _buildJournalPeriodsTab({
    required bool isDesktop,
    required bool useCompactMobile,
  }) {
    final theme = Theme.of(context);

    return Obx(() {
      final subjects = controller.subjectsForSelectedDate;
      final journals = controller.journalsOnSelectedDate;
      final bool canCreateNow = controller.canCreateJournalOnSelectedDate;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!canCreateNow && controller.canCurrentUserWriteJournal && !controller.isCurrentUserAdminOrHomeroom)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withOpacity(0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Remix.lock_2_line,
                    size: 15,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppHelper.translate('same_day_edit_delete_only_notice'),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFFD97706),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (journals.isNotEmpty || subjects.isNotEmpty) ...[
            _buildDailyJournalStatsGraph(
              journals: journals,
              subjectsCount: subjects.length,
              useCompactMobile: useCompactMobile,
            ),
            const SizedBox(height: 12),
          ],

          if (canCreateNow && subjects.isNotEmpty) ...[
            Text(
              AppHelper.translate('fill_new_subject_period_journal'),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface.withOpacity(0.75),
              ),
            ),
            const SizedBox(height: 7),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: subjects.map((subj) {
                  final tName = controller.subjectTeacherNameMap[subj.id] ?? '';
                  final daySlots = controller.getScheduledSlotNumbersForSubjectOnSelectedDay(subj.id);
                  final bool allFilled = controller.areAllScheduledSlotsFilledForSubject(subj.id);

                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: allFilled ? null : () => _openJournalEntryFormModal(subject: subj),
                      child: Opacity(
                        opacity: allFilled ? 0.55 : 1.0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7.5,
                          ),
                          decoration: BoxDecoration(
                            color: _cardColor,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: allFilled ? const Color(0xFF10B981).withOpacity(0.35) : (daySlots.isNotEmpty ? _primaryColor.withOpacity(0.35) : _dividerColor),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: (allFilled ? const Color(0xFF10B981) : _primaryColor).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Icon(
                                  allFilled ? Remix.check_line : Remix.add_line,
                                  size: 14,
                                  color: allFilled ? const Color(0xFF10B981) : _primaryColor,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        subj.name ?? '-',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                      if (daySlots.isNotEmpty) ...[
                                        const SizedBox(width: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: (allFilled ? const Color(0xFF10B981) : _primaryColor).withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            'Jam ${daySlots.join(", ")}',
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w600,
                                              color: allFilled ? const Color(0xFF10B981) : _primaryColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (tName.isNotEmpty)
                                    Text(
                                      tName,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: _subtleText,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
          ],

          if (journals.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: _cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _dividerColor),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.book_2_line,
                        size: 38,
                        color: _subtleText.withOpacity(0.45),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        AppHelper.translate('no_journal_recorded_on_date'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: _subtleText),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: journals.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final j = journals[idx];
                final sortedSlots = j.slotNumbers.toSet().toList()..sort();
                final tBadge = _teacherPresenceBadge(j.teacherPresenceStatus);
                final String updatedTimeStr = DateFormat('HH:mm').format(
                  DateTime.fromMillisecondsSinceEpoch(j.updatedAtMs),
                );
                final bool canModifyThisJournal = controller.canEditOrDeleteJournal(j);

                final Widget statsBadgesWrap = Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    _buildMiniStatBadge(
                      'H: ${j.presentCount}',
                      const Color(0xFF10B981),
                    ),
                    _buildMiniStatBadge(
                      'S: ${j.sickCount}',
                      const Color(0xFFF59E0B),
                    ),
                    _buildMiniStatBadge(
                      'I: ${j.permissionCount}',
                      const Color(0xFF3B82F6),
                    ),
                    _buildMiniStatBadge(
                      'A: ${j.absentCount}',
                      const Color(0xFFF43F5E),
                    ),
                  ],
                );

                return RepaintBoundary(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _showJournalDetailSheet(j),
                      child: Container(
                        padding: EdgeInsets.all(useCompactMobile ? 13 : 15),
                        decoration: BoxDecoration(
                          color: _cardColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: j.hasSuspiciousAudit ? const Color(0xFFF43F5E).withOpacity(0.45) : _primaryColor.withOpacity(_isDark ? 0.22 : 0.15),
                            width: 0.8,
                          ),
                          gradient: LinearGradient(
                            colors: [
                              (j.hasSuspiciousAudit ? const Color(0xFFF43F5E) : _primaryColor).withOpacity(_isDark ? 0.08 : 0.03),
                              Colors.transparent,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8.5,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _primaryColor.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'Jam ${sortedSlots.join(", ")}',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: _primaryColor,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8.5,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: tBadge.color.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              tBadge.icon,
                                              size: 12,
                                              color: tBadge.color,
                                            ),
                                            const SizedBox(width: 4),
                                            Flexible(
                                              child: Text(
                                                tBadge.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: tBadge.color,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (j.hasSuspiciousAudit)
                                        InkWell(
                                          borderRadius: BorderRadius.circular(6),
                                          onTap: () => _showSingleJournalAuditSheet(j),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF43F5E).withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Remix.alarm_warning_line,
                                                  size: 12,
                                                  color: Color(0xFFF43F5E),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  AppHelper.translate('audit_warning_badge'),
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFFF43F5E),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Tooltip(
                                  message: AppHelper.translate('anti_sabotage_audit_log_title'),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(7),
                                    onTap: () => _showSingleJournalAuditSheet(j),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 3,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Remix.history_line,
                                            size: 13.5,
                                            color: _subtleText,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            useCompactMobile ? '${j.auditLogs.length}' : '${j.auditLogs.length} Log',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: _subtleText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        j.subjectName.isNotEmpty ? j.subjectName : AppHelper.translate('subject'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${AppHelper.translate("teacher")}: ${j.teacherName.isNotEmpty ? j.teacherName : "-"}${j.substituteTeacherName.isNotEmpty ? " (${j.substituteTeacherName})" : ""}${j.teacherArrivalTime.isNotEmpty ? " • ${j.teacherArrivalTime}" : ""}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: _subtleText,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        j.lessonTopic,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                      if (j.teacherJournalNote.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          j.teacherJournalNote,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: theme.colorScheme.onSurface.withOpacity(0.7),
                                          ),
                                        ),
                                      ],
                                      if (useCompactMobile) ...[
                                        const SizedBox(height: 8),
                                        statsBadgesWrap,
                                      ],
                                    ],
                                  ),
                                ),
                                if (!useCompactMobile) ...[
                                  const SizedBox(width: 12),
                                  statsBadgesWrap,
                                ],
                              ],
                            ),
                            const SizedBox(height: 10),
                            Divider(height: 1, color: _dividerColor),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${AppHelper.translate("recorded_by")}: ${j.lastEditedByName.isNotEmpty ? j.lastEditedByName : j.createdByName} (${j.lastEditedByClassRole.isNotEmpty ? j.lastEditedByClassRole : j.createdByClassRole}) • $updatedTimeStr',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _subtleText,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (canModifyThisJournal)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Tooltip(
                                        message: AppHelper.translate('edit_journal_and_attendance'),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () => _openJournalEntryFormModal(
                                            existingJournal: j,
                                          ),
                                          child: Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: useCompactMobile ? 8.5 : 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _primaryColor.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Remix.edit_2_line,
                                                  size: 13.5,
                                                  color: _primaryColor,
                                                ),
                                                if (!useCompactMobile) ...[
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    AppHelper.translate('edit_journal_and_attendance'),
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: _primaryColor,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Tooltip(
                                        message: AppHelper.translate('delete'),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () => _confirmDeleteJournalDialog(j),
                                          child: Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: useCompactMobile ? 8.5 : 9,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF43F5E).withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Remix.delete_bin_line,
                                                  size: 13.5,
                                                  color: Color(0xFFF43F5E),
                                                ),
                                                if (!useCompactMobile) ...[
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    AppHelper.translate('delete'),
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: Color(0xFFF43F5E),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                else if (controller.canCurrentUserWriteJournal)
                                  Tooltip(
                                    message: AppHelper.translate('locked_past_journal'),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Remix.lock_2_line,
                                          size: 13,
                                          color: _subtleText,
                                        ),
                                        if (!useCompactMobile) ...[
                                          const SizedBox(width: 4),
                                          Text(
                                            AppHelper.translate('locked_past_journal'),
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              color: _subtleText,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      );
    });
  }

  void _confirmDeleteJournalDialog(ClassroomJournalModel journal) {
    final sortedSlots = journal.slotNumbers.toSet().toList()..sort();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardColor,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFFF43F5E).withOpacity(0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(
                Remix.delete_bin_line,
                color: Color(0xFFF43F5E),
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                AppHelper.translate('delete_journal_title'),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          '${AppHelper.translate("delete_journal_confirm_desc")}\n\n• ${journal.subjectName} (Jam ${sortedSlots.join(", ")})\n• ${journal.dateStr}',
          style: const TextStyle(fontSize: 12.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('cancel')),
          ),
          Obx(
            () => DynamicButton(
              isLoading: controller.isDeletingJournal.value,
              onTap: () async {
                final ok = await controller.deleteJournalEntry(journal, context);
                if (ok && ctx.mounted) {
                  Navigator.pop(ctx);
                }
              },
              backgroundColor: const Color(0xFFF43F5E),
              borderRadius: BorderRadius.circular(9),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
              builder: (_) => Text(
                AppHelper.translate('delete'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStatBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildDailyJournalStatsGraph({
    required List<ClassroomJournalModel> journals,
    required int subjectsCount,
    required bool useCompactMobile,
  }) {
    final theme = Theme.of(context);
    int sumPresent = 0;
    int sumSick = 0;
    int sumPerm = 0;
    int sumAbsent = 0;

    int teacherOnTime = 0;
    int teacherLate = 0;
    int teacherSub = 0;
    int teacherTaskOnly = 0;
    int teacherAbsent = 0;

    for (final j in journals) {
      sumPresent += j.presentCount;
      sumSick += j.sickCount;
      sumPerm += j.permissionCount;
      sumAbsent += j.absentCount;

      switch (j.teacherPresenceStatus) {
        case 'late':
          teacherLate++;
          break;
        case 'substitute':
          teacherSub++;
          break;
        case 'assignment_only':
          teacherTaskOnly++;
          break;
        case 'absent_no_info':
          teacherAbsent++;
          break;
        default:
          teacherOnTime++;
          break;
      }
    }

    final int totalStudentChecks = sumPresent + sumSick + sumPerm + sumAbsent;
    final int avgAttendPct = totalStudentChecks > 0 ? ((sumPresent / totalStudentChecks) * 100).round() : 0;
    final int totalJournals = journals.length;
    final int scheduledRef = subjectsCount > totalJournals ? subjectsCount : totalJournals;

    const Color emerald = Color(0xFF10B981);
    const Color amber = Color(0xFFF59E0B);
    const Color sky = Color(0xFF3B82F6);
    const Color rose = Color(0xFFF43F5E);
    const Color violet = Color(0xFF8B5CF6);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(useCompactMobile ? 13 : 15),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _dividerColor, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Title + Coverage & Attendance Rate Pills
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _primaryColor.withOpacity(_isDark ? 0.18 : 0.09),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Remix.bar_chart_box_line,
                  size: 16,
                  color: _primaryColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('daily_journal_stats'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      '${AppHelper.translate("journal_coverage")}: $totalJournals${scheduledRef > 0 ? "/$scheduledRef" : ""}',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: _subtleText,
                      ),
                    ),
                  ],
                ),
              ),
              if (totalStudentChecks > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: emerald.withOpacity(_isDark ? 0.18 : 0.10),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: emerald.withOpacity(0.28), width: 0.7),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$avgAttendPct%',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: emerald,
                        ),
                      ),
                      if (!useCompactMobile) ...[
                        const SizedBox(width: 4),
                        Text(
                          AppHelper.translate('student_attendance_avg'),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: emerald,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 11),

          // Visual Multi-Segment Attendance Bar (Hadir / Sakit / Izin / Alpha)
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 7,
              child: totalStudentChecks == 0
                  ? Container(color: _dividerColor)
                  : Row(
                      children: [
                        if (sumPresent > 0)
                          Expanded(
                            flex: sumPresent,
                            child: Container(color: emerald),
                          ),
                        if (sumSick > 0)
                          Expanded(
                            flex: sumSick,
                            child: Container(color: amber),
                          ),
                        if (sumPerm > 0)
                          Expanded(
                            flex: sumPerm,
                            child: Container(color: sky),
                          ),
                        if (sumAbsent > 0)
                          Expanded(
                            flex: sumAbsent,
                            child: Container(color: rose),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 9),

          // Attendance & Teacher Presence Summary Wrap
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildMiniStatBadge('H: $sumPresent', emerald),
              _buildMiniStatBadge('S: $sumSick', amber),
              _buildMiniStatBadge('I: $sumPerm', sky),
              _buildMiniStatBadge('A: $sumAbsent', rose),
              if (totalJournals > 0) ...[
                Container(width: 1, height: 14, color: _dividerColor),
                if (teacherOnTime > 0) _buildMiniStatBadge('${AppHelper.translate("teacher_present_on_time")}: $teacherOnTime', emerald),
                if (teacherLate > 0) _buildMiniStatBadge('${AppHelper.translate("teacher_present_late")}: $teacherLate', amber),
                if (teacherSub > 0) _buildMiniStatBadge('${AppHelper.translate("teacher_substitute")}: $teacherSub', sky),
                if (teacherTaskOnly > 0) _buildMiniStatBadge('${AppHelper.translate("teacher_assignment_only")}: $teacherTaskOnly', violet),
                if (teacherAbsent > 0) _buildMiniStatBadge('${AppHelper.translate("teacher_absent_no_info")}: $teacherAbsent', rose),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // MODAL DETAIL JURNAL & DAFTAR ABSENSI SISWA (ZERO setState)
  // ===========================================================================
  void _showJournalDetailSheet(ClassroomJournalModel j) {
    final theme = Theme.of(context);
    final sortedSlots = j.slotNumbers.toSet().toList()..sort();
    final tBadge = _teacherPresenceBadge(j.teacherPresenceStatus);
    final String updatedTimeStr = DateFormat('dd MMM yyyy, HH:mm').format(
      DateTime.fromMillisecondsSinceEpoch(j.updatedAtMs),
    );

    final students = controller.listStudents.toList();
    final int nonPresentTotal = j.sickCount + j.permissionCount + j.absentCount;
    final ValueNotifier<String> filterNotifier = ValueNotifier<String>(
      nonPresentTotal > 0 ? 'attention' : 'all',
    );
    final ValueNotifier<String> queryNotifier = ValueNotifier<String>('');

    const Color emerald = Color(0xFF10B981);
    const Color amber = Color(0xFFF59E0B);
    const Color sky = Color(0xFF3B82F6);
    const Color rose = Color(0xFFF43F5E);

    ({String label, Color color, IconData icon}) statusMeta(String st) {
      switch (st.toLowerCase()) {
        case 'sick':
          return (label: AppHelper.translate('sick'), color: amber, icon: Remix.heart_pulse_line);
        case 'permission':
          return (label: AppHelper.translate('permission'), color: sky, icon: Remix.file_paper_2_line);
        case 'absent':
        case 'alpha':
          return (label: AppHelper.translate('absent'), color: rose, icon: Remix.close_circle_line);
        default:
          return (label: AppHelper.translate('present'), color: emerald, icon: Remix.checkbox_circle_line);
      }
    }

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.82,
          minChildSize: 0.5,
          maxChildSize: 0.94,
          expand: false,
          builder: (_, scrollCtrl) {
            final int totalChecks = j.presentCount + j.sickCount + j.permissionCount + j.absentCount;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Container(
                  decoration: BoxDecoration(
                    color: _cardColor,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                    border: Border.all(color: _dividerColor, width: 0.9),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 10),
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: _dividerColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      // Header
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 14, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: _primaryColor.withOpacity(0.10),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'Jam ${sortedSlots.join(", ")}',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: _primaryColor,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: tBadge.color.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(tBadge.icon, size: 11.5, color: tBadge.color),
                                            const SizedBox(width: 4),
                                            Text(
                                              tBadge.label,
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                                color: tBadge.color,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    j.subjectName.isNotEmpty ? j.subjectName : AppHelper.translate('subject'),
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${AppHelper.translate("teacher")}: ${j.teacherName.isNotEmpty ? j.teacherName : "-"}${j.substituteTeacherName.isNotEmpty ? " (${j.substituteTeacherName})" : ""} • $updatedTimeStr',
                                    style: TextStyle(fontSize: 11, color: _subtleText),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(sheetCtx),
                              icon: Icon(Remix.close_line, size: 19, color: _subtleText),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: _dividerColor),

                      // Topic + Note + Attendance Bar
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (j.lessonTopic.isNotEmpty || j.teacherJournalNote.isNotEmpty) ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: _surfaceBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: _dividerColor, width: 0.8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (j.lessonTopic.isNotEmpty)
                                      Text(
                                        j.lessonTopic,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    if (j.teacherJournalNote.isNotEmpty) ...[
                                      if (j.lessonTopic.isNotEmpty) const SizedBox(height: 4),
                                      Text(
                                        j.teacherJournalNote,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: _subtleText,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: SizedBox(
                                height: 6.5,
                                child: totalChecks == 0
                                    ? Container(color: _dividerColor)
                                    : Row(
                                        children: [
                                          if (j.presentCount > 0)
                                            Expanded(
                                              flex: j.presentCount,
                                              child: Container(color: emerald),
                                            ),
                                          if (j.sickCount > 0)
                                            Expanded(
                                              flex: j.sickCount,
                                              child: Container(color: amber),
                                            ),
                                          if (j.permissionCount > 0)
                                            Expanded(
                                              flex: j.permissionCount,
                                              child: Container(color: sky),
                                            ),
                                          if (j.absentCount > 0)
                                            Expanded(
                                              flex: j.absentCount,
                                              child: Container(color: rose),
                                            ),
                                        ],
                                      ),
                              ),
                            ),
                            const SizedBox(height: 10),

                            // Filter Pills
                            ValueListenableBuilder<String>(
                              valueListenable: filterNotifier,
                              builder: (_, activeFilter, __) {
                                Widget chip(String key, String label, Color color) {
                                  final sel = activeFilter == key;
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () => filterNotifier.value = key,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                                      decoration: BoxDecoration(
                                        color: sel ? color.withOpacity(_isDark ? 0.22 : 0.12) : _surfaceBg,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: sel ? color.withOpacity(0.45) : _dividerColor,
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Text(
                                        label,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                                          color: sel ? color : _subtleText,
                                        ),
                                      ),
                                    ),
                                  );
                                }

                                return SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      chip('attention', 'S/I/A ($nonPresentTotal)', rose),
                                      const SizedBox(width: 6),
                                      chip('all', '${AppHelper.translate("all")} (${students.length})', _primaryColor),
                                      const SizedBox(width: 6),
                                      chip('present', 'Hadir (${j.presentCount})', emerald),
                                    ],
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 36,
                              child: TextField(
                                onChanged: (v) => queryNotifier.value = v.trim().toLowerCase(),
                                style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                                decoration: InputDecoration(
                                  hintText: AppHelper.translate('search_student'),
                                  hintStyle: TextStyle(fontSize: 11.5, color: _subtleText),
                                  prefixIcon: Icon(Remix.search_line, size: 15, color: _subtleText),
                                  filled: true,
                                  fillColor: _surfaceBg,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(9),
                                    borderSide: BorderSide(color: _dividerColor, width: 0.8),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(9),
                                    borderSide: BorderSide(color: _dividerColor, width: 0.8),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Student Attendance List
                      Expanded(
                        child: ValueListenableBuilder<String>(
                          valueListenable: filterNotifier,
                          builder: (_, activeFilter, __) {
                            return ValueListenableBuilder<String>(
                              valueListenable: queryNotifier,
                              builder: (_, q, __) {
                                final rows = students.where((s) {
                                  final sid = s.id ?? '';
                                  final saved = j.attendanceData[sid];
                                  final st = (saved?['status'] ?? 'present').toLowerCase();
                                  if (activeFilter == 'attention' && st == 'present') return false;
                                  if (activeFilter == 'present' && st != 'present') return false;
                                  if (q.isNotEmpty) {
                                    final name = (s.name ?? '').toLowerCase();
                                    final reg = (s.regId ?? '').toLowerCase();
                                    if (!name.contains(q) && !reg.contains(q)) return false;
                                  }
                                  return true;
                                }).toList();

                                if (rows.isEmpty) {
                                  return Center(
                                    child: Text(
                                      AppHelper.translate('empty_data'),
                                      style: TextStyle(fontSize: 12, color: _subtleText),
                                    ),
                                  );
                                }

                                return ListView.separated(
                                  controller: scrollCtrl,
                                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                                  itemCount: rows.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 7),
                                  itemBuilder: (_, idx) {
                                    final s = rows[idx];
                                    final sid = s.id ?? '';
                                    final saved = j.attendanceData[sid];
                                    final st = (saved?['status'] ?? 'present').toLowerCase();
                                    final note = (saved?['note'] ?? '').trim();
                                    final meta = statusMeta(st);

                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                                      decoration: BoxDecoration(
                                        color: _surfaceBg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: st == 'present' ? _dividerColor : meta.color.withOpacity(0.28),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          ImageWidget(
                                            width: 32,
                                            height: 32,
                                            borderRadius: 16,
                                            imageUrl: s.image,
                                            initial: AppHelper.getInitials(s.name),
                                            bgColor: meta.color.withOpacity(0.12),
                                            initialFontSize: 11,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  s.name ?? '-',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: theme.colorScheme.onSurface,
                                                  ),
                                                ),
                                                if (note.isNotEmpty)
                                                  Text(
                                                    note,
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(fontSize: 10.5, color: _subtleText),
                                                  )
                                                else if ((s.regId ?? '').isNotEmpty)
                                                  Text(
                                                    s.regId!,
                                                    style: TextStyle(fontSize: 10.5, color: _subtleText),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                            decoration: BoxDecoration(
                                              color: meta.color.withOpacity(_isDark ? 0.18 : 0.10),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: meta.color.withOpacity(0.30), width: 0.7),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(meta.icon, size: 11.5, color: meta.color),
                                                const SizedBox(width: 4),
                                                Text(
                                                  meta.label,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: meta.color,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      filterNotifier.dispose();
      queryNotifier.dispose();
    });
  }

  ({String label, IconData icon, Color color}) _teacherPresenceBadge(
    String status,
  ) {
    switch (status) {
      case 'late':
        return (
          label: AppHelper.translate('teacher_present_late'),
          icon: Remix.time_line,
          color: const Color(0xFFF59E0B),
        );
      case 'substitute':
        return (
          label: AppHelper.translate('teacher_substitute'),
          icon: Remix.user_shared_line,
          color: const Color(0xFF3B82F6),
        );
      case 'assignment_only':
        return (
          label: AppHelper.translate('teacher_assignment_only'),
          icon: Remix.task_line,
          color: const Color(0xFF8B5CF6),
        );
      case 'absent_no_info':
        return (
          label: AppHelper.translate('teacher_absent_no_info'),
          icon: Remix.close_circle_line,
          color: const Color(0xFFF43F5E),
        );
      default:
        return (
          label: AppHelper.translate('teacher_present_on_time'),
          icon: Remix.checkbox_circle_line,
          color: const Color(0xFF10B981),
        );
    }
  }

  // ===========================================================================
  // TAB 2: MONITOR SIAPA YANG IZIN HARI ITU & SIAPA YANG BELUM TAP MASUK GERBANG
  // ===========================================================================
  Widget _buildGateAndPermissionMonitorTab({
    required bool useCompactMobile,
  }) {
    final theme = Theme.of(context);

    return Obx(() {
      final permittedList = controller.permittedStudentsToday;
      final noTapList = controller.noTapStudentsToday;
      final tappedList = controller.tappedInStudentsToday;

      if (controller.isLoadingGateMonitor.value && permittedList.isEmpty && noTapList.isEmpty && tappedList.isEmpty) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: LoadingAnimationWidget()),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _buildMonitorKpiCard(
                  label: AppHelper.translate('tapped_in_gate'),
                  count: tappedList.length,
                  color: const Color(0xFF10B981),
                  icon: Remix.checkbox_circle_line,
                  useCompactMobile: useCompactMobile,
                ),
              ),
              SizedBox(width: useCompactMobile ? 7 : 10),
              Expanded(
                child: _buildMonitorKpiCard(
                  label: AppHelper.translate('permitted_or_sick_today'),
                  count: permittedList.length,
                  color: const Color(0xFF3B82F6),
                  icon: Remix.mail_check_line,
                  useCompactMobile: useCompactMobile,
                ),
              ),
              SizedBox(width: useCompactMobile ? 7 : 10),
              Expanded(
                child: _buildMonitorKpiCard(
                  label: AppHelper.translate('not_tapped_in_gate'),
                  count: noTapList.length,
                  color: const Color(0xFFF43F5E),
                  icon: Remix.error_warning_line,
                  useCompactMobile: useCompactMobile,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 1. Daftar Siswa Izin / Sakit Hari Ini
          Text(
            '${AppHelper.translate("permitted_or_sick_today")} (${permittedList.length})',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          if (permittedList.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _dividerColor),
              ),
              child: Text(
                AppHelper.translate('no_students_on_permission_today'),
                style: TextStyle(fontSize: 12, color: _subtleText),
              ),
            )
          else
            ...permittedList.map((item) {
              final bool isSick = item.status == 'sick';
              final Color badgeColor = isSick ? const Color(0xFFF59E0B) : const Color(0xFF3B82F6);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _dividerColor),
                ),
                child: Row(
                  children: [
                    ImageWidget(
                      width: 32,
                      height: 32,
                      borderRadius: 8,
                      imageUrl: item.student.image,
                      initial: AppHelper.getInitials(item.student.name),
                      bgColor: badgeColor.withOpacity(0.12),
                      initialFontSize: 11,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.student.name ?? '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            '${item.scopeLabel} • ${item.reason} (${item.issuer})',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: _subtleText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        AppHelper.translate(item.status),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: badgeColor,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),

          const SizedBox(height: 16),

          // 2. Daftar Siswa Belum Tap Masuk Gerbang Hari Ini
          Text(
            '${AppHelper.translate("not_tapped_in_gate")} (${noTapList.length})',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          if (noTapList.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _dividerColor),
              ),
              child: Text(
                AppHelper.translate('all_students_tapped_or_permitted'),
                style: TextStyle(fontSize: 12, color: _subtleText),
              ),
            )
          else
            ...noTapList.map((item) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _dividerColor),
                ),
                child: Row(
                  children: [
                    ImageWidget(
                      width: 32,
                      height: 32,
                      borderRadius: 8,
                      imageUrl: item.student.image,
                      initial: AppHelper.getInitials(item.student.name),
                      bgColor: const Color(0xFFF43F5E).withOpacity(0.12),
                      initialFontSize: 11,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.student.name ?? '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            item.gateInfo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFFF43F5E),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF43F5E).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        AppHelper.translate('no_tap_badge'),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFF43F5E),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 12),
        ],
      );
    });
  }

  Widget _buildMonitorKpiCard({
    required String label,
    required int count,
    required Color color,
    required IconData icon,
    required bool useCompactMobile,
  }) {
    final theme = Theme.of(context);
    if (useCompactMobile) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Icon(icon, size: 14, color: color),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    '$count',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface.withOpacity(0.75),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: theme.colorScheme.onSurface.withOpacity(0.75),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 3: LOG AUDIT ANTI-SABOTASE SELURUH AKTIVITAS PETUGAS HARI INI
  // ===========================================================================
  Widget _buildClassAuditLogsTab() {
    return Obx(() {
      final allLogs = controller.allAuditLogsOnSelectedDate;
      if (allLogs.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Center(
            child: Text(
              AppHelper.translate('no_audit_logs_yet'),
              style: TextStyle(fontSize: 12.5, color: _subtleText),
            ),
          ),
        );
      }

      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: allLogs.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, idx) {
          final item = allLogs[idx];
          final sortedSlots = item.journal.slotNumbers.toSet().toList()..sort();
          final deletedSuffix = item.journal.isDeleted ? ' • [${AppHelper.translate("deleted_badge")}]' : '';
          return _buildAuditLogCard(
            log: item.log,
            subjectPrefix: '${item.journal.subjectName} (Jam ${sortedSlots.join(", ")})$deletedSuffix',
          );
        },
      );
    });
  }

  Widget _buildAuditLogCard({
    required ClassroomJournalAuditLogEntry log,
    String? subjectPrefix,
  }) {
    final theme = Theme.of(context);
    final dtStr = log.timestampMs > 0
        ? DateFormat('dd MMM yyyy • HH:mm:ss').format(
            DateTime.fromMillisecondsSinceEpoch(log.timestampMs),
          )
        : '-';
    final bool isCreate = log.actionType == 'create';
    final bool isDelete = log.actionType == 'delete';
    final Color actionColor = isDelete ? const Color(0xFFF43F5E) : (isCreate ? const Color(0xFF10B981) : const Color(0xFF3B82F6));
    final String actionLabel = isDelete ? 'DELETE' : (isCreate ? 'CREATE' : 'UPDATE');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (log.hasSuspiciousActivity || isDelete) ? const Color(0xFFF43F5E).withOpacity(0.45) : _dividerColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: actionColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        actionLabel,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: actionColor,
                        ),
                      ),
                    ),
                    if (subjectPrefix != null && subjectPrefix.isNotEmpty)
                      Text(
                        subjectPrefix,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _primaryColor,
                        ),
                      ),
                    if (log.hasSuspiciousActivity)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF43F5E).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          AppHelper.translate('suspicious_override_flag'),
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFF43F5E),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                dtStr,
                style: TextStyle(fontSize: 10.5, color: _subtleText),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${log.actorName} (${log.actorClassRole.isNotEmpty ? log.actorClassRole : log.actorRole})',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            log.summary,
            style: TextStyle(
              fontSize: 11.5,
              color: theme.colorScheme.onSurface.withOpacity(0.75),
            ),
          ),
          if (log.changes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _surfaceBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: _dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: log.changes.map((c) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          c.isSuspicious ? Remix.error_warning_fill : Remix.arrow_right_s_line,
                          size: 13.5,
                          color: c.isSuspicious ? const Color(0xFFF43F5E) : _primaryColor,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            c.changeType == 'delete_journal'
                                ? 'Status Jurnal: ${c.fromValue} → ${c.toValue}${c.suspiciousReason.isNotEmpty ? " — ⚠️ ${c.suspiciousReason}" : ""}'
                                : (c.changeType == 'teacher_presence'
                                      ? 'Status Guru: ${c.fromValue} → ${c.toValue}${c.suspiciousReason.isNotEmpty ? " (${c.suspiciousReason})" : ""}'
                                      : '${c.studentName.isNotEmpty ? c.studentName : "Siswa"}: ${AppHelper.translate(c.fromValue)} → ${AppHelper.translate(c.toValue)}${c.toNote.isNotEmpty ? " [Catatan: ${c.toNote}]" : ""}${c.suspiciousReason.isNotEmpty ? " — ⚠️ ${c.suspiciousReason}" : ""}'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: c.isSuspicious ? FontWeight.w600 : FontWeight.w400,
                              color: c.isSuspicious ? const Color(0xFFF43F5E) : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showSingleJournalAuditSheet(ClassroomJournalModel journal) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 680),
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.78,
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('anti_sabotage_audit_log_title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${journal.subjectName} • Jam ${journal.slotNumbers.toSet().join(", ")}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: _subtleText),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Remix.close_line, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: journal.auditLogs.isEmpty
                    ? Center(
                        child: Text(
                          AppHelper.translate('no_audit_logs_yet'),
                          style: TextStyle(fontSize: 12, color: _subtleText),
                        ),
                      )
                    : ListView.separated(
                        itemCount: journal.auditLogs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) {
                          final reversedIdx = journal.auditLogs.length - 1 - idx;
                          return _buildAuditLogCard(
                            log: journal.auditLogs[reversedIdx],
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

  // ===========================================================================
  // MODAL PENGISIAN / EDIT JURNAL KELAS PER JAM PELAJARAN
  // (TEROPTIMASI VIRTUALIZED SLIVERLIST: BUKA INSTAN TANPA FREEZE, 0 SETSTATE)
  // ===========================================================================
  void _openJournalEntryFormModal({
    SubjectModel? subject,
    ClassroomJournalModel? existingJournal,
  }) {
    if (!controller.canCurrentUserWriteJournal) return;
    if (existingJournal != null && !controller.canEditOrDeleteJournal(existingJournal)) {
      return;
    }

    _searchCtrl.clear();
    controller.prepareJournalForm(
      subject: subject,
      existingJournal: existingJournal,
    );

    final teacherStatusOptions = [
      (
        key: 'present',
        label: AppHelper.translate('teacher_present_on_time'),
        icon: Remix.checkbox_circle_line,
        color: const Color(0xFF10B981),
      ),
      (
        key: 'late',
        label: AppHelper.translate('teacher_present_late'),
        icon: Remix.time_line,
        color: const Color(0xFFF59E0B),
      ),
      (
        key: 'substitute',
        label: AppHelper.translate('teacher_substitute'),
        icon: Remix.user_shared_line,
        color: const Color(0xFF3B82F6),
      ),
      (
        key: 'assignment_only',
        label: AppHelper.translate('teacher_assignment_only'),
        icon: Remix.task_line,
        color: const Color(0xFF8B5CF6),
      ),
      (
        key: 'absent_no_info',
        label: AppHelper.translate('teacher_absent_no_info'),
        icon: Remix.close_circle_line,
        color: const Color(0xFFF43F5E),
      ),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 920),
      builder: (ctx) {
        final theme = Theme.of(context);
        final double modalWidth = MediaQuery.of(ctx).size.width;
        final bool isNarrowModal = modalWidth < 560;
        final DateTime modalDate = existingJournal?.dateTime.toDate() ?? controller.selectedDate.value;
        final double pad = isNarrowModal ? 12.0 : 16.0;

        return Container(
          height: MediaQuery.of(context).size.height * 0.92,
          decoration: BoxDecoration(
            color: _surfaceBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            children: [
              // Top Bar Modal (Responsif untuk Mobile & Desktop)
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isNarrowModal ? 12 : 18,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: _cardColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                  border: Border(bottom: BorderSide(color: _dividerColor)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Remix.close_line, size: 19),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            existingJournal == null ? AppHelper.translate('add_journal_entry') : AppHelper.translate('edit_journal_and_attendance'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: isNarrowModal ? 13.5 : 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Row(
                            children: [
                              if (existingJournal != null) ...[
                                const Icon(
                                  Remix.lock_2_line,
                                  size: 11.5,
                                  color: Color(0xFFF59E0B),
                                ),
                                const SizedBox(width: 4),
                              ],
                              Flexible(
                                child: Text(
                                  '${DateFormat(isNarrowModal ? "EEE, dd MMM yyyy" : "EEEE, dd MMM yyyy").format(modalDate)}${existingJournal != null ? " (${AppHelper.translate("date_locked_on_edit")})" : ""} • ${controller.currentUser?.name ?? "-"}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: _subtleText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (existingJournal != null && controller.canEditOrDeleteJournal(existingJournal)) ...[
                      IconButton(
                        tooltip: AppHelper.translate('delete'),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          _confirmDeleteJournalDialog(existingJournal);
                        },
                        icon: const Icon(
                          Remix.delete_bin_line,
                          size: 18,
                          color: Color(0xFFF43F5E),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Obx(
                      () => DynamicButton(
                        isLoading: controller.isSavingJournal.value,
                        onTap: () async {
                          final ok = await controller.saveJournalEntry(ctx);
                          if (ok && ctx.mounted) {
                            Navigator.pop(ctx);
                          }
                        },
                        backgroundColor: _primaryColor,
                        borderRadius: BorderRadius.circular(9),
                        padding: EdgeInsets.symmetric(
                          horizontal: isNarrowModal ? 11 : 14,
                          vertical: 8,
                        ),
                        builder: (_) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Remix.save_line,
                              size: 15,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              AppHelper.translate('save'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Body Modal: CustomScrollView + SliverList (Lazy Virtualization agar buka modal instan tanpa freeze)
              Expanded(
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  cacheExtent: 350,
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(pad, pad, pad, 10),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Kartu Pilih Mapel, Slot Jam, & Kehadiran Guru (Granular Obx)
                            Container(
                              padding: EdgeInsets.all(isNarrowModal ? 13 : 16),
                              decoration: BoxDecoration(
                                color: _cardColor,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: _dividerColor),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildCleanLabel(
                                    AppHelper.translate('subject'),
                                    isRequired: true,
                                  ),
                                  Obx(() {
                                    final curSubj = controller.selectedSubject.value;
                                    final orderedSubjects = controller.subjectsForSelectedDate;
                                    return DropdownButtonFormField<SubjectModel>(
                                      value: curSubj != null && orderedSubjects.any((s) => s.id == curSubj.id) ? orderedSubjects.firstWhere((s) => s.id == curSubj.id) : null,
                                      isExpanded: true,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: AppHelper.translate('subject'),
                                        hintStyle: TextStyle(
                                          fontSize: 12,
                                          color: _subtleText,
                                        ),
                                        isDense: true,
                                        filled: true,
                                        fillColor: _surfaceBg,
                                        contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 13,
                                          vertical: 12,
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          borderSide: BorderSide(color: _dividerColor),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          borderSide: BorderSide(color: _dividerColor),
                                        ),
                                      ),
                                      items: orderedSubjects.map((s) {
                                        final tName = controller.subjectTeacherNameMap[s.id] ?? '';
                                        final daySlots = controller.getScheduledSlotNumbersForSubjectOnDate(
                                          s.id,
                                          dateOverride: modalDate,
                                        );
                                        final slotTag = daySlots.isNotEmpty ? ' • Jam ${daySlots.join(", ")}' : '';
                                        return DropdownMenuItem<SubjectModel>(
                                          value: s,
                                          child: Text(
                                            '${s.name ?? "-"}$slotTag${tName.isNotEmpty ? " ($tName)" : ""}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        );
                                      }).toList(),
                                      onChanged: (val) {
                                        if (val != null) {
                                          controller.selectFormSubject(val);
                                        }
                                      },
                                    );
                                  }),
                                  const SizedBox(height: 14),

                                  // Pilih Slot Jam Pelajaran (Granular Obx)
                                  Obx(() {
                                    final availableSlots = controller.availableSlotsForSelectedSubject;
                                    final selectedSlots = controller.selectedSlotNumbers;

                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: _buildCleanLabel(
                                                AppHelper.translate('select_lesson_periods'),
                                                isRequired: true,
                                              ),
                                            ),
                                            if (availableSlots.where((s) => s['isAvailable'] == true).length > 1)
                                              InkWell(
                                                borderRadius: BorderRadius.circular(5),
                                                onTap: controller.selectAllAvailableFormSlots,
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                    vertical: 2,
                                                  ),
                                                  child: Text(
                                                    AppHelper.translate('select_all_periods'),
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: _primaryColor,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        if (availableSlots.isEmpty)
                                          Text(
                                            AppHelper.translate('no_slot_available'),
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: Colors.orange,
                                            ),
                                          )
                                        else
                                          Wrap(
                                            spacing: 7,
                                            runSpacing: 7,
                                            children: availableSlots.map((slot) {
                                              final int slotNum = slot['slotNumber'] as int;
                                              final timeRange = slot['timeRange'];
                                              final bool isAvail = slot['isAvailable'] as bool? ?? true;
                                              final String usedByOther = slot['usedByOtherSubject'] as String? ?? '';
                                              final bool isSel = isAvail && selectedSlots.contains(slotNum);

                                              return InkWell(
                                                borderRadius: BorderRadius.circular(9),
                                                onTap: () => controller.toggleFormSlot(
                                                  slotNum,
                                                  isAvail,
                                                  context: ctx,
                                                ),
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 11,
                                                    vertical: 7.5,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: !isAvail ? const Color(0xFFF43F5E).withOpacity(0.06) : (isSel ? _primaryColor.withOpacity(0.1) : _surfaceBg),
                                                    borderRadius: BorderRadius.circular(9),
                                                    border: Border.all(
                                                      color: !isAvail ? const Color(0xFFF43F5E).withOpacity(0.3) : (isSel ? _primaryColor : _dividerColor),
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        !isAvail ? Remix.lock_2_line : (isSel ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line),
                                                        size: 13.5,
                                                        color: !isAvail ? const Color(0xFFF43F5E) : (isSel ? _primaryColor : _subtleText),
                                                      ),
                                                      const SizedBox(width: 5),
                                                      Flexible(
                                                        child: Text(
                                                          !isAvail ? 'Jam $slotNum (${timeRange.format(context)}) • ${AppHelper.translate("slot_already_used_short")}${usedByOther.isNotEmpty ? ": $usedByOther" : ""}' : 'Jam $slotNum (${timeRange.format(context)})',
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: TextStyle(
                                                            fontSize: 11,
                                                            fontWeight: isSel ? FontWeight.w600 : FontWeight.w400,
                                                            color: !isAvail ? const Color(0xFFF43F5E) : (isSel ? _primaryColor : theme.colorScheme.onSurface),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                      ],
                                    );
                                  }),
                                  const SizedBox(height: 14),

                                  // Status Kehadiran Guru (Granular Obx)
                                  _buildCleanLabel(
                                    AppHelper.translate('teacher_presence_journal_title'),
                                  ),
                                  Obx(() {
                                    final curTeacherSt = controller.teacherPresenceStatus.value;
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                          spacing: 7,
                                          runSpacing: 7,
                                          children: teacherStatusOptions.map((opt) {
                                            final bool isSel = curTeacherSt == opt.key;
                                            return InkWell(
                                              borderRadius: BorderRadius.circular(8),
                                              onTap: () => controller.teacherPresenceStatus.value = opt.key,
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 6.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isSel ? opt.color.withOpacity(0.1) : _surfaceBg,
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: isSel ? opt.color : _dividerColor,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      opt.icon,
                                                      size: 13.5,
                                                      color: isSel ? opt.color : _subtleText,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Text(
                                                      opt.label,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                                                        color: isSel ? opt.color : theme.colorScheme.onSurface,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                        if (curTeacherSt == 'substitute' || curTeacherSt == 'late') ...[
                                          const SizedBox(height: 12),
                                          if (isNarrowModal && curTeacherSt == 'substitute') ...[
                                            _buildCleanLabel(
                                              AppHelper.translate('teacher_substitute'),
                                            ),
                                            _buildFormTextField(
                                              ctrl: controller.substituteTeacherNameTX,
                                              hintText: AppHelper.translate(
                                                'substitute_teacher_name_hint',
                                              ),
                                              icon: Remix.user_follow_line,
                                            ),
                                            const SizedBox(height: 10),
                                            _buildCleanLabel(
                                              AppHelper.translate(
                                                'teacher_arrival_time_hint',
                                              ),
                                            ),
                                            _buildFormTextField(
                                              ctrl: controller.teacherArrivalTimeTX,
                                              hintText: AppHelper.translate(
                                                'teacher_arrival_time_hint',
                                              ),
                                              icon: Remix.time_line,
                                            ),
                                          ] else
                                            Row(
                                              children: [
                                                if (curTeacherSt == 'substitute') ...[
                                                  Expanded(
                                                    flex: 6,
                                                    child: _buildFormTextField(
                                                      ctrl: controller.substituteTeacherNameTX,
                                                      hintText: AppHelper.translate(
                                                        'substitute_teacher_name_hint',
                                                      ),
                                                      icon: Remix.user_follow_line,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                ],
                                                Expanded(
                                                  flex: 4,
                                                  child: _buildFormTextField(
                                                    ctrl: controller.teacherArrivalTimeTX,
                                                    hintText: AppHelper.translate(
                                                      'teacher_arrival_time_hint',
                                                    ),
                                                    icon: Remix.time_line,
                                                  ),
                                                ),
                                              ],
                                            ),
                                        ],
                                      ],
                                    );
                                  }),
                                  const SizedBox(height: 12),
                                  _buildCleanLabel(
                                    AppHelper.translate('lesson_topic'),
                                  ),
                                  _buildFormTextField(
                                    ctrl: controller.lessonTopicTX,
                                    hintText: AppHelper.translate('enter_title'),
                                    icon: Remix.file_text_line,
                                  ),
                                  const SizedBox(height: 10),
                                  _buildCleanLabel(
                                    AppHelper.translate('attendance_note'),
                                  ),
                                  _buildFormTextField(
                                    ctrl: controller.teacherJournalNoteTX,
                                    hintText: AppHelper.translate(
                                      'teacher_journal_note_hint',
                                    ),
                                    icon: Remix.sticky_note_line,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),

                            // 2. Ringkasan Kehadiran & Tandai Semua (ValueListenableBuilder O(1))
                            _buildFormSummaryAndBulkCard(),
                            const SizedBox(height: 12),

                            // 3. Pencarian Siswa & Filter
                            _buildFormFilterHeader(),
                          ],
                        ),
                      ),
                    ),

                    // 4. Daftar Kehadiran Siswa Per Jam (Lazy Virtualized SliverList + Per-Student ValueListenableBuilder)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(pad, 0, pad, 28),
                      sliver: _buildFormStudentsSliverList(
                        ctx,
                        isNarrowModal: isNarrowModal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFormTextField({
    required TextEditingController ctrl,
    required String hintText,
    required IconData icon,
  }) {
    final theme = Theme.of(context);
    return TextField(
      controller: ctrl,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: theme.colorScheme.onSurface,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(fontSize: 11.5, color: _subtleText),
        prefixIcon: Icon(icon, size: 15, color: _subtleText),
        isDense: true,
        filled: true,
        fillColor: _surfaceBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 11.5,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: _dividerColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: _dividerColor),
        ),
      ),
    );
  }

  Widget _buildFormSummaryAndBulkCard() {
    final theme = Theme.of(context);
    return ValueListenableBuilder<Map<String, int>>(
      valueListenable: controller.formStatsVN,
      builder: (_, stats, __) {
        final int p = stats['present'] ?? 0;
        final int s = stats['sick'] ?? 0;
        final int perm = stats['permission'] ?? 0;
        final int a = stats['absent'] ?? 0;
        final int total = controller.listStudents.length;
        final int rate = total > 0 ? ((p / total) * 100).round() : 0;

        return Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _dividerColor),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 46,
                height: 46,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(46, 46),
                      painter: _JournalAttendanceRingPainter(
                        present: p,
                        sick: s,
                        perm: perm,
                        absent: a,
                        isDark: _isDark,
                      ),
                    ),
                    Text(
                      '$rate%',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('mark_all_students'),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: _subtleText,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _buildBulkStatusBtn(
                          'present',
                          '${AppHelper.translate("present")} ($p)',
                          const Color(0xFF10B981),
                        ),
                        _buildBulkStatusBtn(
                          'sick',
                          '${AppHelper.translate("sick")} ($s)',
                          const Color(0xFFF59E0B),
                        ),
                        _buildBulkStatusBtn(
                          'permission',
                          '${AppHelper.translate("permission")} ($perm)',
                          const Color(0xFF3B82F6),
                        ),
                        _buildBulkStatusBtn(
                          'absent',
                          '${AppHelper.translate("absent")} ($a)',
                          const Color(0xFFF43F5E),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBulkStatusBtn(String statusKey, String label, Color color) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: () {
        controller.bulkStatus.value = statusKey;
        controller.changeFormStatusAll(statusKey, context);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: color.withOpacity(0.35)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    );
  }

  Widget _buildFormFilterHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _searchCtrl,
          onChanged: controller.setStudentSearchQuery,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          decoration: InputDecoration(
            hintText: AppHelper.translate('search_student_or_permission_hint'),
            hintStyle: TextStyle(fontSize: 11.5, color: _subtleText),
            prefixIcon: Icon(Remix.search_line, size: 15, color: _subtleText),
            isDense: true,
            filled: true,
            fillColor: _cardColor,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: _dividerColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: _dividerColor),
            ),
          ),
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<Map<String, int>>(
          valueListenable: controller.formStatsVN,
          builder: (_, stats, __) {
            final int noTap = stats['no_tap'] ?? 0;
            final int warn = stats['warning'] ?? 0;
            return Obx(() {
              final String activeFilter = controller.studentStatusFilter.value;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildFilterChip(
                      'all',
                      '${AppHelper.translate("all")} (${controller.listStudents.length})',
                      activeFilter == 'all',
                    ),
                    if (noTap > 0) ...[
                      const SizedBox(width: 6),
                      _buildFilterChip(
                        'no_tap',
                        '${AppHelper.translate("no_tap_badge")} ($noTap)',
                        activeFilter == 'no_tap',
                        color: const Color(0xFFF43F5E),
                      ),
                    ],
                    if (warn > 0) ...[
                      const SizedBox(width: 6),
                      _buildFilterChip(
                        'warning',
                        '${AppHelper.translate("permission")} ($warn)',
                        activeFilter == 'warning',
                        color: const Color(0xFF3B82F6),
                      ),
                    ],
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      'present',
                      '${AppHelper.translate("present")} (${stats["present"] ?? 0})',
                      activeFilter == 'present',
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      'sick',
                      '${AppHelper.translate("sick")} (${stats["sick"] ?? 0})',
                      activeFilter == 'sick',
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      'permission',
                      '${AppHelper.translate("permission")} (${stats["permission"] ?? 0})',
                      activeFilter == 'permission',
                    ),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                      'absent',
                      '${AppHelper.translate("absent")} (${stats["absent"] ?? 0})',
                      activeFilter == 'absent',
                    ),
                  ],
                ),
              );
            });
          },
        ),
      ],
    );
  }

  Widget _buildFilterChip(
    String key,
    String label,
    bool isSelected, {
    Color? color,
  }) {
    final c = color ?? _primaryColor;
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: () {
        controller.setStudentSearchQuery(_searchCtrl.text);
        controller.setStudentStatusFilter(key);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? c.withOpacity(0.12) : _cardColor,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: isSelected ? c : _dividerColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? c : _subtleText,
          ),
        ),
      ),
    );
  }

  // Lazy Virtualized SliverList: hanya me-render baris siswa yang tampak di layar + 1 ValueNotifier per siswa (0 lag)
  Widget _buildFormStudentsSliverList(
    BuildContext modalCtx, {
    required bool isNarrowModal,
  }) {
    return Obx(() {
      final students = controller.filteredFormStudents;
      if (students.isEmpty) {
        return SliverToBoxAdapter(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _dividerColor),
            ),
            child: Center(
              child: Text(
                AppHelper.translate('no_matching_records'),
                style: TextStyle(fontSize: 12, color: _subtleText),
              ),
            ),
          ),
        );
      }

      final int totalCount = students.length;

      return SliverList.builder(
        addAutomaticKeepAlives: false,
        addRepaintBoundaries: true,
        itemCount: totalCount,
        itemBuilder: (_, idx) {
          final student = students[idx];
          final sid = student.id ?? '';
          final bool isFirst = idx == 0;
          final bool isLast = idx == totalCount - 1;

          return RepaintBoundary(
            key: ValueKey('journal_student_row_$sid'),
            child: Container(
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.vertical(
                  top: isFirst ? const Radius.circular(14) : Radius.zero,
                  bottom: isLast ? const Radius.circular(14) : Radius.zero,
                ),
                border: Border(
                  top: isFirst ? BorderSide(color: _dividerColor) : BorderSide.none,
                  left: BorderSide(color: _dividerColor),
                  right: BorderSide(color: _dividerColor),
                  bottom: BorderSide(color: _dividerColor),
                ),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: isNarrowModal ? 11 : 14,
                vertical: 10,
              ),
              child: ValueListenableBuilder<Map<String, String>>(
                valueListenable: controller.getStudentRowNotifier(sid),
                builder: (_, attData, __) {
                  final String curStatus = attData['status'] ?? 'present';
                  final String gateStatus = attData['gate_status'] ?? 'not_set';
                  final String gateTime = attData['gate_check_in_time'] ?? '';
                  final String warnReason = attData['warning_reason'] ?? '';
                  final String note = (attData['note'] ?? '').trim();
                  final bool hasNote = note.isNotEmpty;
                  final bool hasFormalPerm = attData['has_formal_permission'] == 'true';

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ImageWidget(
                            width: 30,
                            height: 30,
                            borderRadius: 8,
                            imageUrl: student.image,
                            initial: AppHelper.getInitials(student.name),
                            bgColor: _surfaceBg,
                            initialFontSize: 10.5,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        student.name ?? '-',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(context).colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    if (gateStatus == 'tapped_in')
                                      _buildGatePill(
                                        gateTime.isNotEmpty ? 'Tap $gateTime' : 'Tap',
                                        const Color(0xFF10B981),
                                      )
                                    else if (gateStatus == 'no_tap' && !hasFormalPerm)
                                      _buildGatePill(
                                        AppHelper.translate('no_tap_badge'),
                                        const Color(0xFFF43F5E),
                                      )
                                    else if (hasFormalPerm)
                                      _buildGatePill(
                                        AppHelper.translate('official_permission_badge'),
                                        const Color(0xFF3B82F6),
                                      ),
                                  ],
                                ),
                                if (warnReason.isNotEmpty || hasNote)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2.5),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(4),
                                      onTap: () => _showEditStudentNoteDialog(student),
                                      child: Text(
                                        [
                                          if (warnReason.isNotEmpty) warnReason,
                                          if (hasNote && note != warnReason) '${AppHelper.translate("note")}: $note',
                                        ].join(' • '),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontStyle: FontStyle.italic,
                                          color: hasNote ? _primaryColor : (gateStatus == 'no_tap' ? const Color(0xFFF43F5E) : const Color(0xFF3B82F6)),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Tooltip(
                            message: AppHelper.translate('note'),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(7),
                              onTap: () => _showEditStudentNoteDialog(student),
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: isNarrowModal ? 7.5 : 8,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: hasNote ? _primaryColor.withOpacity(0.1) : _surfaceBg,
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                    color: hasNote ? _primaryColor.withOpacity(0.4) : _dividerColor,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      hasNote ? Remix.chat_3_fill : Remix.chat_3_line,
                                      size: 13.5,
                                      color: hasNote ? _primaryColor : _subtleText,
                                    ),
                                    if (!isNarrowModal) ...[
                                      const SizedBox(width: 4),
                                      Text(
                                        AppHelper.translate('note'),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: hasNote ? FontWeight.w600 : FontWeight.w400,
                                          color: hasNote ? _primaryColor : _subtleText,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildStudentStatusBtn(
                            sid,
                            'present',
                            AppHelper.translate('present'),
                            curStatus == 'present',
                            const Color(0xFF10B981),
                            modalCtx,
                          ),
                          const SizedBox(width: 5),
                          _buildStudentStatusBtn(
                            sid,
                            'sick',
                            AppHelper.translate('sick'),
                            curStatus == 'sick',
                            const Color(0xFFF59E0B),
                            modalCtx,
                          ),
                          const SizedBox(width: 5),
                          _buildStudentStatusBtn(
                            sid,
                            'permission',
                            AppHelper.translate('permission'),
                            curStatus == 'permission',
                            const Color(0xFF3B82F6),
                            modalCtx,
                          ),
                          const SizedBox(width: 5),
                          _buildStudentStatusBtn(
                            sid,
                            'absent',
                            AppHelper.translate('absent'),
                            curStatus == 'absent',
                            const Color(0xFFF43F5E),
                            modalCtx,
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      );
    });
  }

  // Dialog Catatan Kehadiran Siswa pada Jurnal Kelas
  void _showEditStudentNoteDialog(UserModel student) {
    final String sid = student.id ?? '';
    if (sid.isEmpty) return;
    final String currentNote = controller.studentAttendanceStatus[sid]?['note'] ?? '';
    controller.singleStudentNoteTX.text = currentNote;

    final quickNoteTemplates = [
      AppHelper.translate('student_note_uks'),
      AppHelper.translate('student_note_late_in'),
      AppHelper.translate('student_note_dispensation'),
      AppHelper.translate('student_note_early_leave'),
    ];

    showDialog(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(context);
        return AlertDialog(
          backgroundColor: _cardColor,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              Icon(Remix.chat_3_line, size: 17, color: _primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${AppHelper.translate("student_note_title")} • ${student.name ?? "-"}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: quickNoteTemplates.map((tpl) {
                    return InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => controller.singleStudentNoteTX.text = tpl,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _surfaceBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: _dividerColor),
                        ),
                        child: Text(
                          '+ $tpl',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: controller.singleStudentNoteTX,
                  maxLines: 3,
                  autofocus: true,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: theme.colorScheme.onSurface,
                  ),
                  decoration: InputDecoration(
                    hintText: AppHelper.translate('student_note_hint'),
                    hintStyle: TextStyle(fontSize: 11.5, color: _subtleText),
                    filled: true,
                    fillColor: _surfaceBg,
                    contentPadding: const EdgeInsets.all(12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: BorderSide(color: _dividerColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: BorderSide(color: _dividerColor),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (currentNote.isNotEmpty)
              TextButton(
                onPressed: () {
                  controller.updateStudentNote(sid, '');
                  Navigator.pop(ctx);
                },
                child: Text(
                  AppHelper.translate('clear'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.redAccent,
                  ),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                AppHelper.translate('cancel'),
                style: const TextStyle(fontSize: 12),
              ),
            ),
            DynamicButton(
              onTap: () {
                controller.updateStudentNote(
                  sid,
                  controller.singleStudentNoteTX.text,
                );
                Navigator.pop(ctx);
              },
              backgroundColor: _primaryColor,
              borderRadius: BorderRadius.circular(8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              builder: (_) => Text(
                AppHelper.translate('save'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildGatePill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildStudentStatusBtn(
    String studentId,
    String statusKey,
    String label,
    bool isSelected,
    Color color,
    BuildContext modalCtx,
  ) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: () => controller.changeStudentStatus(studentId, statusKey, modalCtx),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.12) : _surfaceBg,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: isSelected ? color : _dividerColor,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? color : _subtleText,
            ),
          ),
        ),
      ),
    );
  }
}

class _JournalAttendanceRingPainter extends CustomPainter {
  final int present;
  final int sick;
  final int perm;
  final int absent;
  final bool isDark;

  _JournalAttendanceRingPainter({
    required this.present,
    required this.sick,
    required this.perm,
    required this.absent,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 6) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..color = isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06);

    canvas.drawCircle(center, radius, bgPaint);

    final total = present + sick + perm + absent;
    if (total <= 0) return;

    double startAngle = -math.pi / 2;
    void drawSeg(int count, Color color) {
      if (count <= 0) return;
      final sweep = (count / total) * 2 * math.pi;
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.butt
        ..color = color;
      canvas.drawArc(rect, startAngle, sweep, false, p);
      startAngle += sweep;
    }

    drawSeg(present, const Color(0xFF10B981));
    drawSeg(sick, const Color(0xFFF59E0B));
    drawSeg(perm, const Color(0xFF3B82F6));
    drawSeg(absent, const Color(0xFFF43F5E));
  }

  @override
  bool shouldRepaint(covariant _JournalAttendanceRingPainter oldDelegate) {
    return oldDelegate.present != present || oldDelegate.sick != sick || oldDelegate.perm != perm || oldDelegate.absent != absent;
  }
}
