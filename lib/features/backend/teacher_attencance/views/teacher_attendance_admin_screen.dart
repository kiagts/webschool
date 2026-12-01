// teacher_attendance_admin_screen.dart
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart'; // Dibutuhkan untuk scroll direction
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/teacher_attendance_admin_controller.dart';

class TeacherAttendanceAdminScreen extends StatefulWidget {
  const TeacherAttendanceAdminScreen({super.key});

  @override
  State<TeacherAttendanceAdminScreen> createState() => _TeacherAttendanceAdminScreenState();
}

class _TeacherAttendanceAdminScreenState extends State<TeacherAttendanceAdminScreen> {
  final controller = Get.put(TeacherAttendanceAdminController());

  // Menggunakan ValueNotifier untuk menggantikan setState pada FAB
  final ValueNotifier<bool> _isFabVisible = ValueNotifier(true);

  // Modern Soft Color Palette
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _warningSoft = const Color(0xFFF6C23E);
  final Color _infoSoft = const Color(0xFF8B5CF6);
  final Color _borderColor = const Color(0xFFE8EEF5);

  @override
  void dispose() {
    _isFabVisible.dispose();
    Get.delete<TeacherAttendanceAdminController>();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            datePickerTheme: DatePickerThemeData(
              headerBackgroundColor: _primarySoft,
              headerForegroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != controller.selectedDate.value) {
      controller.selectDate(picked);
    }
  }

  void _confirmReset(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppHelper.translate('confirm_reset').toSentenceCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: Text(AppHelper.translate('reset_warning_discard_local').toSentenceCase(), style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppHelper.translate('cancel').toSentenceCase(), style: TextStyle(color: Theme.of(context).disabledColor)),
          ),
          DynamicButton(
            onTap: () {
              Navigator.pop(context);
              controller.resetAttendance(context);
            },
            backgroundColor: _dangerSoft,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            builder: (_) => Text(
              AppHelper.translate('discard_changes').toSentenceCase(),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  void _showStatusFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 16, bottom: 24),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppHelper.translate('filter_status').toTitleCase(),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Theme.of(context).colorScheme.onSurface),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(ctx),
                      child: Icon(Remix.close_circle_fill, color: Theme.of(context).disabledColor, size: 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ...['All', 'Present', 'Absent', 'Sick', 'Permission'].map((status) {
                return Obx(() {
                  final isSelected = controller.filterStatus.value == status;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
                    title: Text(
                      status,
                      style: TextStyle(fontSize: 13, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500, color: isSelected ? _primarySoft : Theme.of(context).colorScheme.onSurface),
                    ),
                    trailing: isSelected ? Icon(Remix.check_line, color: _primarySoft, size: 18) : null,
                    onTap: () {
                      controller.filterStatus.value = status;
                      Navigator.pop(ctx);
                    },
                  );
                });
              }),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // MENGGUNAKAN VALUENOTIFIER MENGGANTIKAN SETSTATE
  void _showAttendanceDialog(AdminScheduleEntry entry) {
    final noteController = TextEditingController(text: controller.teacherAttendanceNotes[entry.uniqueKey] ?? '');

    // Value Notifiers untuk State Lokal
    final currentStatusNotifier = ValueNotifier<String>(controller.teacherAttendanceStatus[entry.uniqueKey] ?? 'present');
    final selectedSlotsNotifier = ValueNotifier<List<int>>(List<int>.from(controller.teacherAttendanceSlots[entry.uniqueKey] ?? [entry.slotNumber]));

    showDialog(
      context: context,
      builder: (dialogContext) {
        return FutureBuilder<List<Map<String, dynamic>>>(
          future: controller.getAvailableSlotsForEntry(entry),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: LoadingAnimationWidget());

            final availableSlots = snapshot.data!;
            final theme = Theme.of(context);

            return Dialog(
              backgroundColor: theme.cardColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              child: Container(
                width: 500,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(entry.teacherName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text("${entry.subjectName} • ${DateFormat('EEEE, d MMMM yyyy').format(controller.selectedDate.value)}", style: TextStyle(color: theme.disabledColor, fontSize: 12)),
                            ],
                          ),
                        ),
                        if (entry.adminAttendanceDocId != null)
                          InkWell(
                            onTap: () {
                              Navigator.pop(dialogContext);
                              controller.deleteTeacherAttendance(docId: entry.adminAttendanceDocId!, uniqueKey: entry.uniqueKey, context: context);
                            },
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: _dangerSoft.withOpacity(0.1), shape: BoxShape.circle),
                              child: Icon(Remix.delete_bin_4_line, color: _dangerSoft, size: 16),
                            ),
                          ),
                      ],
                    ),
                    Divider(height: 32, color: theme.dividerColor.withOpacity(0.06)),

                    Text(AppHelper.translate('select_slots').toSentenceCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),

                    // ValueListenableBuilder Untuk Slots
                    ValueListenableBuilder<List<int>>(
                      valueListenable: selectedSlotsNotifier,
                      builder: (context, selectedSlots, child) {
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: availableSlots.map((slot) {
                            final slotNumber = slot['slotNumber'] as int;
                            final isSubjectAttendance = slot['isSubjectAttendance'] as bool;
                            final isClickedSlot = slotNumber == entry.slotNumber;
                            final isSelected = selectedSlots.contains(slotNumber) || isSubjectAttendance;
                            final isDisabled = isSubjectAttendance;

                            return InkWell(
                              onTap: isDisabled
                                  ? null
                                  : () {
                                      final currentList = List<int>.from(selectedSlotsNotifier.value);
                                      if (!isSelected) {
                                        currentList.add(slotNumber);
                                      } else if (!isClickedSlot) {
                                        currentList.remove(slotNumber);
                                      }
                                      selectedSlotsNotifier.value = currentList;
                                    },
                              borderRadius: BorderRadius.circular(20),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSelected ? _primarySoft : theme.scaffoldBackgroundColor,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: isSelected ? _primarySoft : theme.dividerColor.withOpacity(0.1)),
                                  boxShadow: isSelected ? [BoxShadow(color: _primarySoft.withOpacity(0.2), blurRadius: 6, offset: const Offset(0, 2))] : [],
                                ),
                                child: Text(
                                  "${AppHelper.translate('slot').toSentenceCase()} $slotNumber",
                                  style: TextStyle(color: isSelected ? Colors.white : theme.disabledColor, fontSize: 11, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600),
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),

                    const SizedBox(height: 24),
                    Text(AppHelper.translate('status').toSentenceCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),

                    // ValueListenableBuilder Untuk Status
                    ValueListenableBuilder<String>(
                      valueListenable: currentStatusNotifier,
                      builder: (context, currentStatus, child) {
                        return Row(
                          children: [
                            Expanded(child: _buildSelectableStatusCard('present', Remix.check_line, _successSoft, currentStatus, () => currentStatusNotifier.value = 'present')),
                            const SizedBox(width: 8),
                            Expanded(child: _buildSelectableStatusCard('absent', Remix.close_line, _dangerSoft, currentStatus, () => currentStatusNotifier.value = 'absent')),
                            const SizedBox(width: 8),
                            Expanded(child: _buildSelectableStatusCard('sick', Remix.stethoscope_line, Colors.amber, currentStatus, () => currentStatusNotifier.value = 'sick')),
                            const SizedBox(width: 8),
                            Expanded(child: _buildSelectableStatusCard('permission', Remix.file_paper_2_line, _infoSoft, currentStatus, () => currentStatusNotifier.value = 'permission')),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 24),
                    TextField(
                      controller: noteController,
                      maxLines: 3,
                      style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        hintText: AppHelper.translate('note_optional').toSentenceCase(),
                        borderRadius: 12,
                        bgColor: theme.scaffoldBackgroundColor,
                      ),
                    ),

                    const SizedBox(height: 32),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text(
                            AppHelper.translate('cancel').toSentenceCase(),
                            style: TextStyle(color: theme.disabledColor, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 12),
                        DynamicButton(
                          onTap: () {
                            if (selectedSlotsNotifier.value.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('select_at_least_one_slot').toSentenceCase())));
                              return;
                            }
                            controller.updateTeacherAttendance(
                              uniqueKey: entry.uniqueKey,
                              teacherId: entry.teacherId,
                              subjectId: entry.subjectId,
                              classroomId: entry.classroomId,
                              status: currentStatusNotifier.value,
                              note: noteController.text,
                              slotNumbers: selectedSlotsNotifier.value,
                              context: context,
                              existingDocId: entry.adminAttendanceDocId,
                            );
                            Navigator.pop(dialogContext);
                          },
                          backgroundColor: _primarySoft,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          borderRadius: BorderRadius.circular(10),
                          builder: (_) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Remix.save_3_line, size: 16, color: Colors.white),
                              const SizedBox(width: 8),
                              Text(
                                AppHelper.translate('save').toSentenceCase(),
                                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSelectableStatusCard(String statusKey, IconData icon, Color color, String currentSelection, VoidCallback onTap) {
    final isSelected = currentSelection == statusKey;
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? color.withOpacity(0.5) : theme.dividerColor.withOpacity(0.05), width: 1.5),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isSelected ? color : theme.disabledColor, size: 20),
            const SizedBox(height: 6),
            Text(
              AppHelper.translate(statusKey).toSentenceCase(),
              style: TextStyle(color: isSelected ? color : theme.disabledColor, fontSize: 10, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = Get.find<UserController>().userData.value?.role;
    if (role != 'admin') {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: _dangerSoft.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(Remix.lock_unlock_line, size: 48, color: _dangerSoft),
              ),
              const SizedBox(height: 16),
              Text(AppHelper.translate("access_denied"), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
              const SizedBox(height: 8),
              Text(AppHelper.translate("only_admin_can_access"), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13)),
            ],
          ),
        ),
      );
    }

    final bool isMobile = !ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: isMobile
          ? ValueListenableBuilder<bool>(
              valueListenable: _isFabVisible,
              builder: (context, isVisible, child) {
                return AnimatedSlide(
                  offset: isVisible ? Offset.zero : const Offset(0, 2.5),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: Obx(
                    () => controller.isLoading.value
                        ? FloatingActionButton(
                            onPressed: null,
                            backgroundColor: _primarySoft,
                            child: const LoadingAnimationWidget(),
                          )
                        : FloatingActionButton.extended(
                            onPressed: () => controller.saveAllTeacherAttendance(context),
                            backgroundColor: _primarySoft,
                            foregroundColor: Colors.white,
                            elevation: 4,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                            icon: const Icon(Remix.save_3_line, size: 18),
                            label: Text(AppHelper.translate("save_label"), style: TextStyle(fontWeight: FontWeight.w600)),
                          ),
                  ),
                );
              },
            )
          : null,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: isMobile ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, -2))],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 16, isMobile ? 16 : 24, 0),
                  child: isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
                ),
                Expanded(
                  child: NotificationListener<UserScrollNotification>(
                    onNotification: (notification) {
                      if (notification.direction == ScrollDirection.reverse) {
                        if (_isFabVisible.value) _isFabVisible.value = false;
                      } else if (notification.direction == ScrollDirection.forward) {
                        if (!_isFabVisible.value) _isFabVisible.value = true;
                      }
                      return false;
                    },
                    child: _buildBodyContent(isMobile),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // HEADERS & TOOLBARS
  // ==========================================
  Widget _buildDesktopHeader() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate("teacher_attendance"),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                  ),
                  const SizedBox(height: 4),
                  Text(AppHelper.translate("manage_monitor_daily_teacher_attendance"), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
                ],
              ),
            ),
            Row(
              children: [
                _buildFilterChip(
                  hint: "Status: ${controller.filterStatus.value}",
                  icon: Remix.filter_3_line,
                  isActive: controller.filterStatus.value != 'All',
                  onTap: _showStatusFilterBottomSheet,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  hint: DateFormat('d MMM yyyy').format(controller.selectedDate.value),
                  icon: Remix.calendar_line,
                  isActive: true,
                  onTap: () => _selectDate(context),
                  hideChevron: true,
                ),
                const SizedBox(width: 8),
                _buildHeaderIconButton(icon: Remix.refresh_line, tooltip: "Reset Local Changes", onTap: () => _confirmReset(context), isDanger: true),
                const SizedBox(width: 8),
                _buildHeaderIconButton(icon: Remix.magic_line, tooltip: AppHelper.translate("auto_mark_all"), onTap: () => controller.autoMarkAttendance(context), isWarning: true),
                const SizedBox(width: 8),
                _buildSaveButton(isMobile: false),
              ],
            ),
          ],
        ),
        const SizedBox(height: 20),
        _buildGlobalStatsGrid(false),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildMobileHeader() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("teacher_attendance"),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 2),
        Text(AppHelper.translate("manage_daily_teacher_records"), style: TextStyle(fontSize: 11, color: theme.disabledColor)),
        const SizedBox(height: 16),
        _buildGlobalStatsGrid(true),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              Obx(
                () => _buildFilterChip(
                  hint: DateFormat('d MMM').format(controller.selectedDate.value),
                  icon: Remix.calendar_line,
                  isActive: true,
                  onTap: () => _selectDate(context),
                  hideChevron: true,
                ),
              ),
              const SizedBox(width: 8),
              Obx(
                () => _buildFilterChip(
                  hint: controller.filterStatus.value == 'All' ? 'Filter' : controller.filterStatus.value,
                  icon: Remix.filter_3_line,
                  isActive: controller.filterStatus.value != 'All',
                  onTap: _showStatusFilterBottomSheet,
                ),
              ),
              const SizedBox(width: 8),
              _buildHeaderIconButton(icon: Remix.refresh_line, tooltip: "Reset", onTap: () => _confirmReset(context), isDanger: true),
              const SizedBox(width: 8),
              _buildHeaderIconButton(icon: Remix.magic_line, tooltip: AppHelper.translate("auto_mark"), onTap: () => controller.autoMarkAttendance(context), isWarning: true),
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildFilterChip({required String hint, required IconData icon, required bool isActive, required VoidCallback onTap, bool hideChevron = false}) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isActive ? _primarySoft.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isActive ? _primarySoft.withOpacity(0.2) : theme.dividerColor.withOpacity(0.06)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isActive ? _primarySoft : theme.disabledColor),
            const SizedBox(width: 8),
            Text(
              hint,
              style: TextStyle(fontSize: 12, fontWeight: isActive ? FontWeight.w600 : FontWeight.w500, color: isActive ? _primarySoft : theme.colorScheme.onSurface),
            ),
            if (!hideChevron) ...[
              const SizedBox(width: 6),
              Icon(Remix.arrow_down_s_line, size: 14, color: theme.disabledColor),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderIconButton({required IconData icon, required VoidCallback onTap, String? tooltip, bool isDanger = false, bool isWarning = false}) {
    final theme = Theme.of(context);
    Color iconColor = theme.colorScheme.onSurface.withOpacity(0.7);
    Color bgColor = theme.scaffoldBackgroundColor.withOpacity(0.6);

    if (isDanger) {
      iconColor = _dangerSoft;
      bgColor = _dangerSoft.withOpacity(0.1);
    } else if (isWarning) {
      iconColor = _warningSoft;
      bgColor = _warningSoft.withOpacity(0.1);
    }

    Widget btn = Container(
      height: 38,
      width: 38,
      decoration: BoxDecoration(
        color: bgColor,
        border: Border.all(color: isDanger || isWarning ? Colors.transparent : theme.dividerColor.withOpacity(0.06)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: IconButton(
        onPressed: onTap,
        icon: Icon(icon, color: iconColor, size: 16),
        splashRadius: 20,
        padding: EdgeInsets.zero,
      ),
    );

    return tooltip != null ? Tooltip(message: tooltip, child: btn) : btn;
  }

  Widget _buildSaveButton({required bool isMobile}) {
    return Obx(
      () => controller.isLoading.value
          ? const SizedBox(
              height: 38,
              width: 38,
              child: Padding(padding: EdgeInsets.all(8.0), child: LoadingAnimationWidget()),
            )
          : SizedBox(
              height: 38,
              child: DynamicButton(
                onTap: () => controller.saveAllTeacherAttendance(context),
                backgroundColor: _primarySoft,
                borderRadius: BorderRadius.circular(10),
                padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16),
                builder: (_) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Remix.save_3_line, color: Colors.white, size: 16),
                    if (!isMobile) ...[
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate("save_label"),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  // ==========================================
  // STATS GRID & BODY CONTENT
  // ==========================================
  Widget _buildGlobalStatsGrid(bool isMobile) {
    return Obx(() {
      final double spacing = 10.0;
      final items = [
        _buildStatBox(isMobile ? 100 : 130, "Total", controller.statTotalTeachers.value, _primarySoft),
        _buildStatBox(isMobile ? 100 : 130, "Present", controller.statTotalPresent.value, _successSoft),
        _buildStatBox(isMobile ? 100 : 130, "Absent", controller.statTotalAbsent.value, _dangerSoft),
        _buildStatBox(isMobile ? 100 : 130, "Sick", controller.statTotalSick.value, Colors.amber),
        _buildStatBox(isMobile ? 100 : 130, "Permit", controller.statTotalPermission.value, _infoSoft),
      ];

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: items
              .map(
                (e) => Padding(
                  padding: EdgeInsets.only(right: spacing),
                  child: e,
                ),
              )
              .toList(),
        ),
      );
    });
  }

  Widget _buildStatBox(double width, String label, int value, Color color) {
    final theme = Theme.of(context);
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value.toString(),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface.withOpacity(0.5)),
          ),
        ],
      ),
    );
  }

  Widget _buildBodyContent(bool isMobile) {
    return Obx(() {
      if (controller.bodyLoading.value) return const Center(child: LoadingAnimationWidget());
      if (controller.teachers.isEmpty) return _buildEmptyState('no_teachers_found', Remix.user_search_line);

      final selectedDay = DateFormat('EEEE', 'en_US').format(controller.selectedDate.value);
      final isDayActive = controller.dayConfigs.any((config) => config.day == selectedDay && config.isActive);

      if (!isDayActive) return _buildEmptyState('not_active_day', Remix.calendar_close_line);

      final activeTeacherIndices = controller.getFilteredTeacherIndices();
      if (activeTeacherIndices.isEmpty) return _buildEmptyState('no_schedule_data', Remix.file_list_3_line);

      if (isMobile) {
        return ListView.separated(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          itemCount: activeTeacherIndices.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) => _buildExpandableTeacherCard(activeTeacherIndices[index]),
        );
      } else {
        return _buildDesktopLayout(activeTeacherIndices);
      }
    });
  }

  Widget _buildEmptyState(String messageKey, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: _primarySoft.withOpacity(0.05), shape: BoxShape.circle),
            child: Icon(icon, size: 40, color: _primarySoft.withOpacity(0.5)),
          ),
          const SizedBox(height: 16),
          Text(
            AppHelper.translate(messageKey).toSentenceCase(),
            style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // MOBILE TEACHER CARD (Flat Design)
  // ==========================================
  Widget _buildExpandableTeacherCard(int teacherIndex) {
    final theme = Theme.of(context);
    final teacherId = controller.teachers[teacherIndex];
    final teacherName = controller.teacherNames[teacherId] ?? AppHelper.translate('unknown_teacher').toSentenceCase();

    int total = 0, present = 0, absent = 0, sick = 0, permission = 0;
    final slots = controller.scheduleGrid[teacherIndex];
    for (var entry in slots) {
      if (entry != null) {
        total++;
        final status = controller.getEffectiveStatus(entry);
        if (status == 'present')
          present++;
        else if (status == 'absent')
          absent++;
        else if (status == 'sick')
          sick++;
        else if (status == 'permission')
          permission++;
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          iconColor: _primarySoft,
          collapsedIconColor: theme.disabledColor,
          title: Text(teacherName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildMicroBadge("T", total, _primarySoft),
                if (present > 0) _buildMicroBadge("P", present, _successSoft),
                if (absent > 0) _buildMicroBadge("A", absent, _dangerSoft),
                if (sick > 0) _buildMicroBadge("S", sick, Colors.amber),
                if (permission > 0) _buildMicroBadge("Pe", permission, _infoSoft),
              ],
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Container(height: 1, color: theme.dividerColor.withOpacity(0.06), margin: const EdgeInsets.only(bottom: 12)),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: slots.where((e) => e != null).map((entry) {
                return _buildSlotCell(teacherIndex, entry!.slotNumber - 1, isMobileView: true);
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMicroBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: color),
          ),
          const SizedBox(width: 4),
          Text(
            count.toString(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // DESKTOP GRID (Multi-Axis Lazy Load Fix)
  // ==========================================
  Widget _buildDesktopLayout(List<int> teacherIndices) {
    final theme = Theme.of(context);

    final double headerWidth = 220.0;
    final double columnWidth = 140.0;
    final double totalWidth = headerWidth + (controller.maxSlots * columnWidth);

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Scrollbar(
        // Menambahkan scrollbar horizontal
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: SizedBox(
            width: totalWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. HEADER ROW (Statik di Atas)
                Row(
                  children: [
                    Container(
                      width: headerWidth,
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.05),
                        border: Border(
                          bottom: BorderSide(color: _borderColor, width: 2),
                          right: BorderSide(color: _borderColor),
                        ),
                      ),
                      child: Text(
                        AppHelper.translate('teacher_label').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _primarySoft, letterSpacing: 0.5),
                      ),
                    ),
                    ...List.generate(
                      controller.maxSlots,
                      (index) => Container(
                        width: columnWidth,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                          border: Border(
                            bottom: BorderSide(color: _borderColor, width: 2),
                            right: BorderSide(color: _borderColor),
                          ),
                        ),
                        child: Text(
                          'SLOT ${index + 1}',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: theme.disabledColor, letterSpacing: 0.5),
                        ),
                      ),
                    ),
                  ],
                ),
                // 2. LAZY LIST VIEW UNTUK DATA BARIS (Solusi Laggy Scroll Vertikal)
                Expanded(
                  child: ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.zero,
                    itemCount: teacherIndices.length,
                    itemBuilder: (context, index) {
                      final teacherIndex = teacherIndices[index];
                      return Row(
                        children: [
                          _buildTeacherNameCell(teacherIndex, width: headerWidth),
                          ...List.generate(controller.maxSlots, (slotIndex) {
                            return _buildSlotCell(teacherIndex, slotIndex, width: columnWidth);
                          }),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTeacherNameCell(int teacherIndex, {double width = 220}) {
    final theme = Theme.of(context);
    final teacherId = controller.teachers[teacherIndex];
    final teacherName = controller.teacherNames[teacherId] ?? AppHelper.translate('unknown_teacher').toSentenceCase();
    final teacherCode = controller.teacherCodes[teacherId] ?? '';

    int total = 0, present = 0, absent = 0, sick = 0, permission = 0;
    final slots = controller.scheduleGrid[teacherIndex];
    for (var entry in slots) {
      if (entry != null) {
        total++;
        final status = controller.getEffectiveStatus(entry);
        if (status == 'present')
          present++;
        else if (status == 'absent')
          absent++;
        else if (status == 'sick')
          sick++;
        else if (status == 'permission')
          permission++;
      }
    }

    return Container(
      height: 70,
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(
          bottom: BorderSide(color: _borderColor),
          right: BorderSide(color: _borderColor),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  teacherName,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (teacherCode.isNotEmpty) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                  child: Text(
                    teacherCode,
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: _primarySoft),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _buildMiniStat('T', total, _primarySoft),
              const SizedBox(width: 6),
              if (present > 0) _buildMiniStat('P', present, _successSoft) else const SizedBox.shrink(),
              if (present > 0) const SizedBox(width: 6) else const SizedBox.shrink(),
              if (absent > 0) _buildMiniStat('A', absent, _dangerSoft) else const SizedBox.shrink(),
              if (absent > 0) const SizedBox(width: 6) else const SizedBox.shrink(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat(String label, int count, Color color) {
    return Row(
      children: [
        Text(
          "$label:",
          style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontWeight: FontWeight.bold),
        ),
        const SizedBox(width: 2),
        Text(
          count.toString(),
          style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildSlotCell(int teacherIndex, int slotIndex, {double width = 140, bool isMobileView = false}) {
    final entry = controller.scheduleGrid[teacherIndex][slotIndex];
    final theme = Theme.of(context);
    final double? cellWidth = isMobileView ? 140 : width;

    if (entry == null) {
      if (isMobileView) return const SizedBox.shrink();
      return Container(
        width: cellWidth,
        height: 70,
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.5),
          border: Border(
            bottom: BorderSide(color: _borderColor),
            right: BorderSide(color: _borderColor),
          ),
        ),
        child: Center(
          child: Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.2), shape: BoxShape.circle),
          ),
        ),
      );
    }

    Color statusColor = theme.disabledColor;
    String statusText = 'Pending';

    final status = controller.getEffectiveStatus(entry);
    switch (status) {
      case 'present':
        statusColor = _successSoft;
        statusText = 'Present';
        break;
      case 'absent':
        statusColor = _dangerSoft;
        statusText = 'Absent';
        break;
      case 'sick':
        statusColor = Colors.amber;
        statusText = 'Sick';
        break;
      case 'permission':
        statusColor = _infoSoft;
        statusText = 'Permit';
        break;
      case 'unmarked':
        statusColor = theme.disabledColor;
        statusText = 'Unmarked';
        break;
    }

    return GestureDetector(
      onTap: () => _showAttendanceDialog(entry),
      child: Container(
        width: cellWidth,
        height: 70,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isMobileView ? Colors.transparent : theme.cardColor,
          border: isMobileView
              ? null
              : Border(
                  bottom: BorderSide(color: _borderColor),
                  right: BorderSide(color: _borderColor),
                ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: statusColor.withOpacity(0.2)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      entry.subjectName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${entry.classroomName} • ${entry.timeRange.format(context)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 8, color: theme.disabledColor),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: statusColor.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                    child: Text(
                      statusText.toUpperCase(),
                      style: TextStyle(color: statusColor, fontSize: 8, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const Spacer(),
                  if (entry.adminAttendanceDocId != null) Icon(Remix.check_double_line, size: 12, color: statusColor),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
