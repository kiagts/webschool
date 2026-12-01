import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_permission_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/permission/student_menstruation_cycle_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/custom_attendance_permission_form_controller.dart';
import 'custom_attendance_permission_list_screen.dart';

/// Layar Form Input & Edit Perizinan Khusus Custom Attendance
/// (`CustomAttendancePermissionFormScreen`).
///
/// Fokus 100% pada pembuatan & edit izin (daftar perizinan & statistik kini berada di
/// `CustomAttendancePermissionListScreen` agar tidak mengganggu tampilan form).
/// - Memilih **Status Kehadiran**: `present` (Hadir), `permission` (Izin), `sick` (Sakit), `absent` (Absen)
/// - Memilih **Alasan / Kategori Alasan**: `menstruation` (Izin Haid), `dispensation` (Dispensasi),
///   `permission` (Izin Kegiatan), `sick` (Sakit), `other` (Lainnya) beserta teks keterangan alasan
/// - Memilih siswa dari seluruh siswa aktif lintas kelas + Scan Barcode Kartu Siswa.
class CustomAttendancePermissionFormScreen extends StatefulWidget {
  final CustomAttendanceSessionModel? initialSession;
  final String? initialClassId;
  final DateTime? initialDate;
  final String? preselectedStudentId;
  final CustomAttendancePermissionModel? existingPermission;
  final bool openedFromListScreen;

  const CustomAttendancePermissionFormScreen({
    super.key,
    this.initialSession,
    this.initialClassId,
    this.initialDate,
    this.preselectedStudentId,
    this.existingPermission,
    this.openedFromListScreen = false,
  });

  @override
  State<CustomAttendancePermissionFormScreen> createState() => _CustomAttendancePermissionFormScreenState();
}

class _CustomAttendancePermissionFormScreenState extends State<CustomAttendancePermissionFormScreen> {
  late final CustomAttendancePermissionFormController controller;
  late final String _controllerTag;
  bool _hasPopped = false;
  bool _isNavigating = false;

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _colorPresent = const Color(0xFF10B981);
  final Color _colorPerm = const Color(0xFF3B82F6);
  final Color _colorSick = const Color(0xFFF59E0B);
  final Color _colorAbsent = const Color(0xFFF43F5E);
  final Color _colorMenstruation = const Color(0xFFEC4899);
  final Color _colorDispensation = const Color(0xFF8B5CF6);
  final Color _colorEmerald = const Color(0xFF10B981);

  @override
  void initState() {
    super.initState();
    _controllerTag = 'custom_perm_form_${DateTime.now().microsecondsSinceEpoch}_$hashCode';
    controller = Get.put(
      CustomAttendancePermissionFormController(
        context: context,
        initialSession: widget.initialSession,
        initialClassId: widget.initialClassId,
        initialDate: widget.initialDate,
        preselectedStudentId: widget.preselectedStudentId,
        existingPermission: widget.existingPermission,
      ),
      tag: _controllerTag,
    );
  }

  void _safePop([bool result = false]) {
    if (_hasPopped || !mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    if (Navigator.of(context).canPop()) {
      _hasPopped = true;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(result);
    }
  }

  @override
  void dispose() {
    final tag = _controllerTag;
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<CustomAttendancePermissionFormController>(tag: tag)) {
        Get.delete<CustomAttendancePermissionFormController>(
          tag: tag,
          force: true,
        );
      }
    });
  }

  Future<void> _pickDate({required bool isEndDate}) async {
    final initial = isEndDate ? controller.endDate.value : controller.startDate.value;
    final firstDate = isEndDate ? controller.startDate.value : DateTime.now().subtract(const Duration(days: 60));

    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : initial,
      firstDate: firstDate,
      lastDate: DateTime.now().add(const Duration(days: 120)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      if (isEndDate) {
        controller.setEndDate(picked);
      } else {
        controller.setStartDate(picked);
      }
    }
  }

  Future<void> _openPermissionListPage() async {
    if (_isNavigating || _hasPopped || !mounted) return;
    // Jika form ini dibuka dari halaman Daftar Izin, cukup kembali (pop) ke halaman Daftar Izin
    // yang sudah ada agar tidak terjadi duplicate push.
    if (widget.openedFromListScreen) {
      _safePop(false);
      return;
    }
    _isNavigating = true;
    try {
      await AppRoutes.pushGlobalScreen<bool>(
        child: CustomAttendancePermissionListScreen(
          initialSession: controller.selectedSession.value,
          initialClassId: controller.selectedClass.value?.id,
          initialDate: controller.startDate.value,
          openedFromFormScreen: true,
        ),
      );
      if (mounted) {
        await controller.fetchPermissionsForCurrentSessionAndClass();
      }
    } finally {
      _isNavigating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final bool isEdit = widget.existingPermission != null;

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardBg = Theme.of(context).cardColor;
    final Color scaffoldBg = isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
    final Color inputBg = isDark ? Colors.white.withOpacity(0.035) : const Color(0xFFF8FAFC);
    final Color borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0);
    final Color textMain = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color textSub = isDark ? Colors.white60 : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 20),
          onPressed: () => _safePop(false),
        ),
        title: Obx(() {
          final isPrayer = controller.isPrayerOrMenstruationEnabled;
          return Text(
            isEdit
                ? AppHelper.translate('edit_activity_permission_title')
                : (isPrayer
                      ? AppHelper.translate(
                          'activity_and_menstruation_permission_form_title',
                        )
                      : AppHelper.translate(
                          'custom_activity_permission_form_title',
                        )),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: textMain,
            ),
          );
        }),
        actions: [
          if (!isEdit)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: InkWell(
                  onTap: _openPermissionListPage,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 9 : 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Remix.file_list_3_line,
                          size: 14,
                          color: _primarySoft,
                        ),
                        const SizedBox(width: 5),
                        Obx(
                          () => Text(
                            isMobile ? "${AppHelper.translate('student_permission_list')} (${controller.sessionPermissions.length})" : "${AppHelper.translate('view_permission_list_and_stats_btn')} (${controller.sessionPermissions.length})",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _primarySoft,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const Center(child: LoadingAnimationWidget());
                }

                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.all(isDesktop ? 28 : 16).copyWith(
                    bottom: MediaQuery.of(context).padding.bottom + 36,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── 1. Pilih Sesi Kegiatan Custom Attendance & Filter Kelas Opsional ──
                      _buildSessionAndClassSection(
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textMain: textMain,
                        textSub: textSub,
                      ),
                      const SizedBox(height: 18),
                      Divider(color: borderColor, height: 1),
                      const SizedBox(height: 18),

                      // ── 2. Pilih Status Kehadiran (Hadir, Izin, Sakit, Absen) ─────────────
                      _buildAttendanceStatusSelector(
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textMain: textMain,
                        textSub: textSub,
                      ),
                      const SizedBox(height: 16),

                      // ── 3. Pilih Kategori Alasan & Teks Alasan (Termasuk Menstruasi) ───────
                      _buildReasonCategoryAndNoteSection(
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textMain: textMain,
                        textSub: textSub,
                      ),
                      const SizedBox(height: 18),

                      // ── 4. Durasi & Rentang Tanggal Izin ──────────────────────────────────
                      _buildDurationAndDateSection(
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textMain: textMain,
                        textSub: textSub,
                      ),
                      const SizedBox(height: 18),

                      // ── 5. Pilih Siswa (Semua Siswa Aktif + Scan Barcode ID Siswa) ─────────
                      _buildStudentSelectorSection(
                        cardBg: cardBg,
                        inputBg: inputBg,
                        borderColor: borderColor,
                        textMain: textMain,
                        textSub: textSub,
                        isEdit: isEdit,
                      ),
                      const SizedBox(height: 22),

                      // ── 6. Tombol Simpan Perizinan ────────────────────────────────────────
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: Obx(() {
                          final isHaid = controller.selectedPermissionType.value == 'menstruation';
                          final btnColor = isHaid ? _colorMenstruation : _primarySoft;
                          final count = controller.selectedStudentIds.length;

                          return DynamicButton(
                            onTap: controller.isSaving.value
                                ? null
                                : () async {
                                    final ok = await controller.savePermission();
                                    if (ok && mounted) {
                                      _safePop(true);
                                    }
                                  },
                            backgroundColor: btnColor,
                            hoverColor: btnColor.withOpacity(0.88),
                            borderRadius: BorderRadius.circular(10),
                            isLoading: controller.isSaving.value,
                            builder: (_) => Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  isHaid ? Remix.heart_pulse_line : Remix.check_line,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    isEdit
                                        ? AppHelper.translate(
                                            'update_permission_data_btn',
                                          )
                                        : (count > 0
                                              ? AppHelper.translate(
                                                  'save_permission_for_n_students_btn',
                                                  args: [count.toString()],
                                                )
                                              : AppHelper.translate(
                                                  'save_activity_permission_btn',
                                                )),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSessionAndClassSection({
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final bool lockSession = widget.initialSession != null || widget.existingPermission != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('custom_attendance_activity_label'),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: textSub,
          ),
        ),
        const SizedBox(height: 6),
        Obx(() {
          final currentSession = controller.selectedSession.value;
          if (lockSession && currentSession != null) {
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _primarySoft.withOpacity(0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _primarySoft.withOpacity(0.28)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      currentSession.category == 'prayer' ? Remix.sparkling_line : Remix.calendar_check_line,
                      size: 16,
                      color: _primarySoft,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          currentSession.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: textMain,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "${currentSession.formattedScheduleLabel} • ${currentSession.startTime} - ${currentSession.endTime}",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: textSub),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      currentSession.scheduleTypeBadgeLabel,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: _primarySoft,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: Builder(
              builder: (_) {
                final seenIds = <String>{};
                final uniqueSessions = controller.allSessions.where((s) {
                  if (s.id.isEmpty || seenIds.contains(s.id)) return false;
                  seenIds.add(s.id);
                  return true;
                }).toList();
                final safeSession = uniqueSessions.firstWhereOrNull(
                  (s) => s.id == currentSession?.id,
                );
                return DropdownButtonHideUnderline(
                  child: DropdownButton<CustomAttendanceSessionModel>(
                    value: safeSession,
                    isExpanded: true,
                    icon: Icon(Remix.arrow_down_s_line, size: 16, color: textSub),
                    items: uniqueSessions.map((s) {
                      return DropdownMenuItem(
                        value: s,
                        child: Text(
                          "${s.title} (${s.startTime}-${s.endTime})",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: textMain,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) controller.changeSession(val);
                    },
                  ),
                );
              },
            ),
          );
        }),
        const SizedBox(height: 14),

        Text(
          AppHelper.translate('filter_class_optional_all_active_loaded'),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: textSub,
          ),
        ),
        const SizedBox(height: 6),
        Obx(() {
          final classes = controller.availableClasses;
          final isAllSelected = controller.selectedClass.value == null;

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () => controller.changeClass(null),
                    borderRadius: BorderRadius.circular(8),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isAllSelected ? _primarySoft : inputBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isAllSelected ? _primarySoft : borderColor,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Remix.team_line,
                            size: 12.5,
                            color: isAllSelected ? Colors.white : textSub,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            "${AppHelper.translate('all_classes')} (${controller.allActiveStudents.length})",
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: isAllSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isAllSelected ? Colors.white : textSub,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                ...classes.map((ClassroomModel cls) {
                  final isSelected = controller.selectedClass.value?.id == cls.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => controller.changeClass(cls),
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? textMain : inputBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected ? textMain : borderColor,
                          ),
                        ),
                        child: Text(
                          cls.name ?? '-',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? Theme.of(context).cardColor : textSub,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          );
        }),
      ],
    );
  }

  /// Pemilih 4 Status Kehadiran (`permission`, `sick`, `present`, `absent`)
  Widget _buildAttendanceStatusSelector({
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final currentStatus = controller.selectedAttendanceStatus.value;

      final statusItems = [
        (
          id: 'permission',
          label: AppHelper.translate('permission'),
          icon: Remix.mail_check_line,
          color: _colorPerm,
        ),
        (
          id: 'sick',
          label: AppHelper.translate('sick'),
          icon: Remix.hospital_line,
          color: _colorSick,
        ),
        (
          id: 'present',
          label: AppHelper.translate('present'),
          icon: Remix.checkbox_circle_line,
          color: _colorPresent,
        ),
        (
          id: 'absent',
          label: AppHelper.translate('absent'),
          icon: Remix.close_circle_line,
          color: _colorAbsent,
        ),
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('attendance_status'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: textSub,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: statusItems.map((st) {
              final selected = currentStatus == st.id;
              return InkWell(
                onTap: () => controller.setAttendanceStatus(st.id),
                borderRadius: BorderRadius.circular(9),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 8.5,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? st.color.withOpacity(0.12) : inputBg,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: selected ? st.color : borderColor,
                      width: selected ? 1.3 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        st.icon,
                        size: 15,
                        color: selected ? st.color : textSub,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        st.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? st.color : textMain,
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
    });
  }

  /// Pemilih Kategori Alasan (Menstruasi, Dispensasi, Izin Kegiatan, Sakit, Lainnya) + Input Teks Alasan
  Widget _buildReasonCategoryAndNoteSection({
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final isPrayer = controller.isPrayerOrMenstruationEnabled;
      final currentType = controller.selectedPermissionType.value;

      final reasonPresets = [
        if (isPrayer)
          (
            id: 'menstruation',
            label: AppHelper.translate('menstruation_leave_option_title'),
            icon: Remix.heart_pulse_line,
            color: _colorMenstruation,
          ),
        (
          id: 'dispensation',
          label: AppHelper.translate('dispensation_or_duty_title'),
          icon: Remix.award_line,
          color: _colorDispensation,
        ),
        (
          id: 'permission',
          label: AppHelper.translate('activity_permission'),
          icon: Remix.mail_check_line,
          color: _colorPerm,
        ),
        (
          id: 'sick',
          label: AppHelper.translate('sick'),
          icon: Remix.hospital_line,
          color: _colorSick,
        ),
        (
          id: 'other',
          label: AppHelper.translate('others_label'),
          icon: Remix.edit_2_line,
          color: _primarySoft,
        ),
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('permission_reason_or_note_label'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: textSub,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: reasonPresets.map((item) {
              final selected = currentType == item.id;
              return InkWell(
                onTap: () => controller.setPermissionType(item.id),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? item.color.withOpacity(0.12) : inputBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: selected ? item.color : borderColor,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(item.icon, size: 13, color: item.color),
                      const SizedBox(width: 5),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? item.color : textMain,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: controller.reasonController,
            maxLines: 2,
            style: AppDecoration.inputTextStyle(context),
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate('permission_reason_hint'),
              borderRadius: 10,
              bgColor: inputBg,
            ),
          ),
        ],
      );
    });
  }

  Widget _buildDurationAndDateSection({
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Obx(() {
      final isHaid = controller.selectedPermissionType.value == 'menstruation';
      final accent = isHaid ? _colorMenstruation : _primarySoft;
      final maxDays = controller.defaultMaxMenstruationDays;
      final curDays = controller.selectedDurationDays;
      final presetDays = {1, 3, 5, maxDays}.toList()..sort();

      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: accent.withOpacity(0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withOpacity(0.22)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Remix.calendar_event_line, size: 15, color: accent),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    isHaid
                        ? AppHelper.translate(
                            'menstruation_duration_and_date_range_title',
                          )
                        : AppHelper.translate(
                            'permission_duration_and_date_range_title',
                          ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: textMain,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    "$curDays ${AppHelper.translate('days_label')}",
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('multi_day_permission_auto_apply_desc'),
              style: TextStyle(fontSize: 10.5, color: textSub),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: presetDays.map((d) {
                final selected = curDays == d;
                return InkWell(
                  onTap: () => controller.applyDurationPreset(d),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? accent : Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: selected ? accent : borderColor,
                      ),
                    ),
                    child: Text(
                      d == 1 ? AppHelper.translate('one_day_today_only') : "$d ${AppHelper.translate('days_label')}",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : textMain,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildDateTrigger(
                    label: AppHelper.translate('start_date'),
                    date: controller.startDate.value,
                    onTap: () => _pickDate(isEndDate: false),
                    inputBg: Theme.of(context).cardColor,
                    borderColor: borderColor,
                    textMain: textMain,
                    textSub: textSub,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildDateTrigger(
                    label: AppHelper.translate('end_date'),
                    date: controller.endDate.value,
                    onTap: () => _pickDate(isEndDate: true),
                    inputBg: Theme.of(context).cardColor,
                    borderColor: borderColor,
                    textMain: textMain,
                    textSub: textSub,
                  ),
                ),
              ],
            ),
            if (isHaid && controller.primarySelectedStudentCycle != null && controller.primaryMenstruationVerification != null) ...[
              const SizedBox(height: 12),
              MenstrualCyclePhaseCard(
                cycleModel: controller.primarySelectedStudentCycle!,
                verification: controller.primaryMenstruationVerification!,
                selectedDurationDays: curDays,
                onApplyRecommendedDuration: () => controller.applyDurationPreset(
                  controller.primaryMenstruationVerification!.recommendedDurationDays,
                ),
                isDark: Theme.of(context).brightness == Brightness.dark,
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildDateTrigger({
    required String label,
    required DateTime date,
    required VoidCallback onTap,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: textSub,
          ),
        ),
        const SizedBox(height: 4),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    DateFormat('dd MMM yyyy').format(date),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: textMain,
                    ),
                  ),
                ),
                Icon(Remix.calendar_line, size: 14, color: textSub),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentSelectorSection({
    required Color cardBg,
    required Color inputBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
    required bool isEdit,
  }) {
    return Obx(() {
      final isHaid = controller.selectedPermissionType.value == 'menstruation';
      final accent = isHaid ? _colorMenstruation : _primarySoft;
      final selectedCount = controller.selectedStudentIds.length;
      final scannerOpen = controller.isBarcodeScannerOpen.value;
      final cameraMode = controller.isCameraScanMode.value;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                isEdit
                    ? AppHelper.translate('student_given_permission_label')
                    : AppHelper.translate(
                        'select_students_n_selected',
                        args: [selectedCount.toString()],
                      ),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: textMain,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: controller.toggleBarcodeScanner,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: scannerOpen ? _colorEmerald : _colorEmerald.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: scannerOpen ? _colorEmerald : _colorEmerald.withOpacity(0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            scannerOpen ? Remix.close_circle_line : Remix.qr_scan_2_line,
                            size: 13.5,
                            color: scannerOpen ? Colors.white : _colorEmerald,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            scannerOpen ? AppHelper.translate('close_scanner_btn') : AppHelper.translate('scan_student_id_btn'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: scannerOpen ? Colors.white : _colorEmerald,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!isEdit) ...[
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: controller.selectAllFilteredStudents,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 3,
                        ),
                        child: Text(
                          AppHelper.translate('select_all'),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: controller.clearSelectedStudents,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 3,
                        ),
                        child: Text(
                          AppHelper.translate('reset'),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: textSub,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (scannerOpen) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _colorEmerald.withOpacity(0.45),
                  width: 1.2,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: _colorEmerald.withOpacity(0.08),
                      border: Border(bottom: BorderSide(color: borderColor)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          cameraMode ? Remix.camera_lens_line : Remix.qr_scan_2_line,
                          size: 14,
                          color: _colorEmerald,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            AppHelper.translate(
                              'scan_student_barcode_to_select_title',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: textMain,
                            ),
                          ),
                        ),
                        if (cameraMode) ...[
                          InkWell(
                            onTap: controller.switchScannerCameraFacing,
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: borderColor),
                              ),
                              child: Icon(
                                Remix.camera_switch_line,
                                size: 13.5,
                                color: textMain,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Container(
                          height: 26,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: () => controller.switchScannerHardwareMode(true),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cameraMode ? _colorEmerald : Colors.transparent,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    AppHelper.translate('camera'),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: cameraMode ? Colors.white : textSub,
                                    ),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => controller.switchScannerHardwareMode(false),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: !cameraMode ? _colorEmerald : Colors.transparent,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    "USB",
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: !cameraMode ? Colors.white : textSub,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (cameraMode && controller.barcodeCameraController != null)
                    SizedBox(
                      height: 185,
                      width: double.infinity,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          MobileScanner(
                            controller: controller.barcodeCameraController!,
                            onDetect: (capture) {
                              if (capture.barcodes.isNotEmpty && capture.barcodes.first.rawValue != null) {
                                controller.processStudentBarcode(
                                  capture.barcodes.first.rawValue!,
                                );
                              }
                            },
                          ),
                          Container(
                            width: 135,
                            height: 135,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: _colorEmerald,
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          Positioned(
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.6),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                AppHelper.translate(
                                  'point_student_id_card_to_scanner',
                                ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Text(
                            AppHelper.translate('ensure_cursor_in_box'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11, color: textSub),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 38,
                            child: TextField(
                              controller: controller.externalBarcodeController,
                              focusNode: controller.externalBarcodeFocus,
                              autofocus: true,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: textMain,
                              ),
                              decoration: InputDecoration(
                                hintText: AppHelper.translate(
                                  'focus_typing_here',
                                ),
                                hintStyle: TextStyle(
                                  fontSize: 11,
                                  color: textSub,
                                ),
                                filled: true,
                                fillColor: inputBg,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(color: borderColor),
                                ),
                              ),
                              onSubmitted: controller.processStudentBarcode,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],

          if (selectedCount > 0) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.05),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: accent.withOpacity(0.25)),
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: controller.selectedStudentIds.map((uid) {
                  final name = controller.selectedStudentNamesMap[uid] ?? AppHelper.translate('student');
                  final cls = controller.selectedStudentClassesMap[uid] ?? '';
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: accent.withOpacity(0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.shield_user_line, size: 12, color: accent),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            cls.isNotEmpty && cls != '-' ? "$name ($cls)" : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                        ),
                        if (!isEdit) ...[
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () => controller.removeSelectedStudent(uid),
                            child: Icon(
                              Remix.close_line,
                              size: 13,
                              color: textSub,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          if (!isEdit) ...[
            SizedBox(
              height: 38,
              child: TextField(
                controller: controller.studentSearchController,
                onChanged: controller.searchStudents,
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  hintText: AppHelper.translate(
                    'search_student_name_nisn_or_class_hint',
                  ),
                  hintStyle: TextStyle(fontSize: 11.5, color: textSub),
                  prefixIcon: Icon(
                    Remix.search_line,
                    size: 15,
                    color: textSub,
                  ),
                  filled: true,
                  fillColor: inputBg,
                  contentPadding: EdgeInsets.zero,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide(color: borderColor),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],

          Container(
            constraints: const BoxConstraints(maxHeight: 260),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: controller.isFetchingStudents.value
                ? const Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Center(child: LoadingAnimationWidget()),
                  )
                : controller.filteredStudents.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Center(
                      child: Text(
                        AppHelper.translate('no_data_found'),
                        style: TextStyle(fontSize: 12, color: textSub),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    itemCount: controller.filteredStudents.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                    itemBuilder: (_, idx) {
                      final st = controller.filteredStudents[idx];
                      final uid = (st.userId ?? '').trim();
                      final clsName = controller.resolveStudentClassName(st);
                      return Obx(() {
                        final isSelected = controller.selectedStudentIds.contains(uid);
                        final existingOverlap = controller.getOverlappingPermissionForStudent(uid);
                        final bool hasConflict = existingOverlap != null;
                        final Color badgeColor = existingOverlap != null ? (existingOverlap.isMenstruation ? _colorMenstruation : (existingOverlap.isDispensation ? _colorDispensation : (existingOverlap.isSick ? _colorSick : _colorPerm))) : _colorPerm;

                        return InkWell(
                          onTap: () => controller.toggleStudentSelection(st),
                          borderRadius: BorderRadius.circular(8),
                          child: Opacity(
                            opacity: hasConflict && !isSelected ? 0.62 : 1.0,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    hasConflict && !isSelected ? Remix.error_warning_line : (isSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line),
                                    size: 17,
                                    color: hasConflict && !isSelected ? badgeColor : (isSelected ? accent : textSub),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      st.name ?? '-',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                        color: textMain,
                                      ),
                                    ),
                                  ),
                                  if (clsName.isNotEmpty && clsName != '-') ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _primarySoft.withOpacity(0.08),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        clsName,
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w600,
                                          color: _primarySoft,
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (existingOverlap != null) ...[
                                    const SizedBox(width: 6),
                                    Flexible(
                                      flex: 0,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: badgeColor.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                          border: Border.all(
                                            color: badgeColor.withOpacity(0.32),
                                          ),
                                        ),
                                        child: Text(
                                          "${existingOverlap.permissionTypeLabel} • ${existingOverlap.formattedDateRange}",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            color: badgeColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      });
                    },
                  ),
          ),
        ],
      );
    });
  }
}
