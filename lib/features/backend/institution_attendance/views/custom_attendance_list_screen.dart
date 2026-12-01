import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../../../../models/institution_attendance/custom_attendance_session_model.dart';
import '../controllers/custom_attendance_controller.dart';
import 'barcode_attendance_screen.dart';
import 'custom_attendance_form_screen.dart';
import 'custom_attendance_report_screen.dart';
import 'dynamic_qr_attendance_screen.dart';

class CustomAttendanceListScreen extends StatefulWidget {
  const CustomAttendanceListScreen({super.key});

  @override
  State<CustomAttendanceListScreen> createState() => _CustomAttendanceListScreenState();
}

class _CustomAttendanceListScreenState extends State<CustomAttendanceListScreen> {
  late CustomAttendanceController controller;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _subtleBorder => _isDark ? Colors.white.withOpacity(0.06) : Theme.of(context).dividerColor.withOpacity(0.06);

  String? get _currentUserId => Get.isRegistered<UserController>() ? Get.find<UserController>().userData.value?.id : null;

  String? get _currentUserRole => Get.isRegistered<UserController>() ? Get.find<UserController>().userData.value?.role : null;

  @override
  void initState() {
    super.initState();
    controller = Get.put(CustomAttendanceController(context: context));
  }

  @override
  void dispose() {
    Get.delete<CustomAttendanceController>();
    super.dispose();
  }

  void _showClassroomBottomSheet(List<String> classIds) {
    final theme = Theme.of(context);
    final sortedClassIds = List<String>.from(classIds)
      ..sort((a, b) {
        final nameA = controller.classMap[a] ?? '${AppHelper.translate("class_prefix")} $a';
        final nameB = controller.classMap[b] ?? '${AppHelper.translate("class_prefix")} $b';
        return nameA.compareTo(nameB);
      });

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).padding.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.55,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppHelper.translate("target_class_list"),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Remix.close_line, size: 18),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Divider(color: _subtleBorder, height: 12),
                if (sortedClassIds.isEmpty)
                  Text(
                    AppHelper.translate("no_specific_class_selected"),
                    style: TextStyle(fontSize: 12, color: theme.hintColor),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      itemCount: sortedClassIds.length,
                      separatorBuilder: (_, __) => Divider(color: _subtleBorder, height: 1),
                      itemBuilder: (context, index) {
                        final id = sortedClassIds[index];
                        final className = controller.classMap[id] ?? '${AppHelper.translate("class_prefix")} $id';

                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Remix.community_line,
                                size: 15,
                                color: theme.primaryColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  className,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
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
      },
    );
  }

  void _showOfficersBottomSheet(CustomAttendanceSessionModel event) {
    final theme = Theme.of(context);
    final names = event.assignedOfficerNames;

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).padding.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.5,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Guru Pembimbing / Petugas: ${event.title}",
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Remix.close_line, size: 18),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Divider(color: _subtleBorder, height: 12),
                if (names.isEmpty)
                  Text(
                    "Semua Guru / Staf dapat mengelola absensi kegiatan ini.",
                    style: TextStyle(fontSize: 12, color: theme.hintColor),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: names.length,
                      separatorBuilder: (_, __) => Divider(color: _subtleBorder, height: 1),
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Remix.user_star_line,
                                size: 15,
                                color: theme.primaryColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  names[index],
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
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
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: theme.colorScheme.onSurface,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          AppHelper.translate("event_attendance_caps"),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        actions: [
          if (isDesktop)
            Padding(
              padding: const EdgeInsets.only(right: 16.0, top: 8, bottom: 8),
              child: DynamicButton(
                onTap: () async {
                  final result = await AppRoutes.pushGlobalScreen(
                    child: const CustomAttendanceFormScreen(),
                  );
                  if (result == true) controller.fetchEvents();
                },
                backgroundColor: theme.primaryColor,
                borderRadius: BorderRadius.circular(10),
                builder: (_) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      const Icon(Remix.add_line, color: Colors.white, size: 15),
                      const SizedBox(width: 5),
                      Text(
                        AppHelper.translate("add_event"),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: !isDesktop
          ? SizedBox(
              height: 44,
              child: FloatingActionButton.extended(
                onPressed: () async {
                  final result = await AppRoutes.pushGlobalScreen(
                    child: const CustomAttendanceFormScreen(),
                  );
                  if (result == true) controller.fetchEvents();
                },
                backgroundColor: theme.primaryColor,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                icon: const Icon(Remix.add_line, color: Colors.white, size: 16),
                label: Text(
                  AppHelper.translate("add_event"),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ),
            )
          : null,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: kSpacing,
              vertical: 10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Filter Kategori Kegiatan ─────────────────────────────────
                Obx(() {
                  final cat = controller.selectedCategoryFilter.value;
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildFilterChip(
                          id: 'all',
                          label: AppHelper.translate("all"),
                          isSelected: cat == 'all',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterChip(
                          id: 'prayer',
                          label: AppHelper.translate("prayer_worship"),
                          isSelected: cat == 'prayer',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterChip(
                          id: 'routine',
                          label: AppHelper.translate("daily_habit_routine"),
                          isSelected: cat == 'routine',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterChip(
                          id: 'extracurricular',
                          label: AppHelper.translate("extracurricular_club"),
                          isSelected: cat == 'extracurricular',
                        ),
                        const SizedBox(width: 6),
                        _buildFilterChip(
                          id: 'event',
                          label: AppHelper.translate("special_event_seminar"),
                          isSelected: cat == 'event',
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 12),

                // ── Daftar Sesi Kegiatan ─────────────────────────────────────
                Expanded(
                  child: Obx(() {
                    if (controller.firstLoading.value) {
                      return const Center(child: LoadingAnimationWidget());
                    }
                    final list = controller.filteredItems;
                    if (list.isEmpty) {
                      return Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _subtleBorder),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Remix.calendar_todo_line,
                              size: 32,
                              color: theme.hintColor.withOpacity(0.35),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              AppHelper.translate("no_special_event_created"),
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.hintColor,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 80),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        return _buildEventCard(list[index], theme);
                      },
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String id,
    required String label,
    required bool isSelected,
  }) {
    final theme = Theme.of(context);
    final activeColor = theme.primaryColor;

    return InkWell(
      onTap: () => controller.selectedCategoryFilter.value = id,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withOpacity(0.1) : theme.cardColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? activeColor.withOpacity(0.3) : _subtleBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? activeColor : theme.hintColor,
          ),
        ),
      ),
    );
  }

  Widget _buildEventCard(CustomAttendanceSessionModel event, ThemeData theme) {
    final isSelectedGroups = event.targetParticipants == 'selected_groups';
    final classCount = event.targetGroupIds?.length ?? 0;

    Color accentColor = const Color(0xFF6366F1);
    IconData categoryIcon = Remix.calendar_event_line;
    if (event.category == 'prayer') {
      accentColor = const Color(0xFF10B981);
      categoryIcon = Remix.sparkling_line;
    } else if (event.category == 'routine') {
      accentColor = const Color(0xFF3B82F6);
      categoryIcon = Remix.sun_line;
    } else if (event.category == 'extracurricular') {
      accentColor = const Color(0xFF8B5CF6);
      categoryIcon = Remix.medal_line;
    }

    final scheduleLabel = event.formattedScheduleLabel;
    final bool canActAsOfficer = event.canUserActAsOfficer(
      _currentUserId,
      _currentUserRole,
    );

    final String officerLabel = event.assignedOfficerNames.isEmpty ? "Semua Guru" : (event.assignedOfficerNames.length == 1 ? event.assignedOfficerNames.first : "${event.assignedOfficerNames.first} +${event.assignedOfficerNames.length - 1}");

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(categoryIcon, color: accentColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            event.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (event.isClosed)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE11D48).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              AppHelper.translate("close_caps"),
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFE11D48),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          event.isRecurring ? Remix.repeat_line : (event.isDateRange ? Remix.calendar_2_line : Remix.calendar_event_line),
                          size: 12,
                          color: accentColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            scheduleLabel,
                            style: TextStyle(
                              fontSize: 11,
                              color: accentColor,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildMetaBadge(
                          icon: Remix.time_line,
                          label: '${event.startTime} - ${event.endTime}',
                          theme: theme,
                        ),
                        _buildMetaBadge(
                          icon: event.requireCheckOut ? Remix.arrow_left_right_line : Remix.checkbox_circle_line,
                          label: event.requireCheckOut ? AppHelper.translate("in_and_out_scan") : AppHelper.translate("single_check_in_only"),
                          theme: theme,
                        ),
                        InkWell(
                          onTap: () => _showOfficersBottomSheet(event),
                          borderRadius: BorderRadius.circular(5),
                          child: _buildMetaBadge(
                            icon: Remix.user_star_line,
                            label: "Pembimbing: $officerLabel",
                            theme: theme,
                          ),
                        ),
                        if (isSelectedGroups)
                          InkWell(
                            onTap: () => _showClassroomBottomSheet(
                              event.targetGroupIds ?? [],
                            ),
                            borderRadius: BorderRadius.circular(5),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: theme.primaryColor.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '$classCount ${AppHelper.translate("classes_label")}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: theme.primaryColor,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  Icon(
                                    Remix.external_link_line,
                                    size: 10,
                                    color: theme.primaryColor,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  Remix.more_2_line,
                  size: 18,
                  color: theme.hintColor,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                color: theme.cardColor,
                onSelected: (val) async {
                  if (val == 'view') {
                    await AppRoutes.pushGlobalScreen(
                      child: CustomAttendanceReportScreen(session: event),
                    );
                    controller.fetchEvents();
                  } else if (val == 'edit') {
                    final result = await AppRoutes.pushGlobalScreen(
                      child: CustomAttendanceFormScreen(existingSession: event),
                    );
                    if (result == true) controller.fetchEvents();
                  } else if (val == 'delete') {
                    AppDialog.show(
                      context: context,
                      title: AppHelper.translate("delete_event_title"),
                      content: AppHelper.translate(
                        "confirm_delete_event_attendance",
                      ),
                      confirmText: AppHelper.translate("delete_id"),
                      onConfirm: () => controller.deleteEvent(event.id),
                    );
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'view',
                    child: Row(
                      children: [
                        const Icon(Remix.bar_chart_box_line, size: 15),
                        const SizedBox(width: 10),
                        Text(
                          AppHelper.translate("view_records"),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        const Icon(
                          Remix.edit_line,
                          size: 15,
                          color: Colors.blue,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          AppHelper.translate("edit"),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        const Icon(
                          Remix.delete_bin_line,
                          size: 15,
                          color: Color(0xFFE11D48),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          AppHelper.translate("delete_id"),
                          style: const TextStyle(
                            color: Color(0xFFE11D48),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          // ── Tombol Aksi Cepat (Laporan, Guru Scan Siswa, Tampilkan QR) ──────
          const SizedBox(height: 11),
          Divider(height: 1, color: _subtleBorder),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _buildQuickActionButton(
                  label: AppHelper.translate("view_records"),
                  icon: Remix.bar_chart_box_line,
                  color: const Color(0xFF0EA5E9),
                  onTap: () => AppRoutes.pushGlobalScreen(
                    child: CustomAttendanceReportScreen(session: event),
                  ),
                ),
              ),
              if (!event.isClosed && event.allowsTeacherScan && canActAsOfficer) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: _buildQuickActionButton(
                    label: AppHelper.translate("teacher_scans_student_btn"),
                    icon: Remix.qr_scan_2_line,
                    color: accentColor,
                    onTap: () => AppRoutes.pushGlobalScreen(
                      child: BarcodeAttendanceScreen(
                        eventId: event.id,
                        eventTitle: event.title,
                      ),
                    ),
                  ),
                ),
              ],
              if (!event.isClosed && event.allowsStudentScan && canActAsOfficer) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: _buildQuickActionButton(
                    label: AppHelper.translate("show_qr_for_student_btn"),
                    icon: Remix.qr_code_line,
                    color: theme.primaryColor,
                    onTap: () => AppRoutes.pushGlobalScreen(
                      child: DynamicQrAttendanceScreen(
                        sessionId: event.id,
                        sessionTitle: event.title,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetaBadge({
    required IconData icon,
    required String label,
    required ThemeData theme,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: _subtleBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: theme.hintColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: theme.hintColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13.5, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
