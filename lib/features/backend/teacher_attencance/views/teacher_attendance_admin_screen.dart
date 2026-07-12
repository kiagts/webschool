import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart'; // <-- ADDED IMPORT
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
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
  final TransformationController _transformationController = TransformationController();

  @override
  void initState() {
    super.initState();
    ever(controller.filterStatus, (_) => _resetInteractiveViewer());
    ever(controller.selectedDate, (_) => _resetInteractiveViewer());
    ever(controller.bodyLoading, (loading) {
      if (!loading) _resetInteractiveViewer();
    });
  }

  void _resetInteractiveViewer() {
    _transformationController.value = Matrix4.identity();
  }

  @override
  void dispose() {
    _transformationController.dispose();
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
              headerBackgroundColor: Theme.of(context).colorScheme.primary,
              headerForegroundColor: Colors.white,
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

  void _showAttendanceDialog(AdminScheduleEntry entry) {
    final noteController = TextEditingController(
      text: controller.teacherAttendanceNotes[entry.uniqueKey] ?? '',
    );
    String currentStatus = controller.teacherAttendanceStatus[entry.uniqueKey] ?? 'present';
    final List<int> selectedSlots = List<int>.from(controller.teacherAttendanceSlots[entry.uniqueKey] ?? [entry.slotNumber]);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return FutureBuilder<List<Map<String, dynamic>>>(
              future: controller.getAvailableSlotsForEntry(entry),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: LoadingAnimationWidget());
                }

                final availableSlots = snapshot.data!;
                final isDark = Theme.of(context).brightness == Brightness.dark;

                return Dialog(
                  backgroundColor: Theme.of(context).cardColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                                  Text(
                                    entry.teacherName,
                                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    "${entry.subjectName} • ${DateFormat('EEEE, d MMMM yyyy').format(controller.selectedDate.value)}",
                                    style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                            if (entry.adminAttendanceDocId != null)
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                tooltip: AppHelper.translate('delete').toSentenceCase(),
                                onPressed: () {
                                  Navigator.pop(dialogContext);
                                  controller.deleteTeacherAttendance(
                                    docId: entry.adminAttendanceDocId!,
                                    uniqueKey: entry.uniqueKey,
                                    context: context,
                                  );
                                },
                              ),
                          ],
                        ),
                        const Divider(height: 32),

                        Text(AppHelper.translate('select_slots').toSentenceCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: availableSlots.map((slot) {
                            final slotNumber = slot['slotNumber'] as int;
                            final isSubjectAttendance = slot['isSubjectAttendance'] as bool;
                            final isClickedSlot = slotNumber == entry.slotNumber;
                            final isSelected = selectedSlots.contains(slotNumber) || isSubjectAttendance;
                            final isDisabled = isSubjectAttendance;

                            return FilterChip(
                              label: Text("${AppHelper.translate('slot').toSentenceCase()} $slotNumber"),
                              selected: isSelected,
                              showCheckmark: false,
                              onSelected: isDisabled
                                  ? null
                                  : (bool selected) {
                                      setState(() {
                                        if (selected) {
                                          selectedSlots.add(slotNumber);
                                        } else if (!isClickedSlot) {
                                          selectedSlots.remove(slotNumber);
                                        }
                                      });
                                    },
                              selectedColor: Theme.of(context).colorScheme.primary,
                              labelStyle: TextStyle(color: isSelected ? Colors.white : Theme.of(context).textTheme.bodySmall?.color, fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                              backgroundColor: isDark ? Colors.grey[800] : Colors.grey[100],
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                              side: BorderSide.none,
                            );
                          }).toList(),
                        ),

                        const SizedBox(height: 24),

                        Text(AppHelper.translate('status').toSentenceCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(child: _buildSelectableStatusCard('present', Icons.check_circle_outline, Colors.green, currentStatus, () => setState(() => currentStatus = 'present'))),
                            const SizedBox(width: 8),
                            Expanded(child: _buildSelectableStatusCard('absent', Icons.cancel_outlined, Colors.red, currentStatus, () => setState(() => currentStatus = 'absent'))),
                            const SizedBox(width: 8),
                            Expanded(child: _buildSelectableStatusCard('sick', Icons.medical_services_outlined, Colors.orange, currentStatus, () => setState(() => currentStatus = 'sick'))),
                            const SizedBox(width: 8),
                            Expanded(child: _buildSelectableStatusCard('permission', Icons.assignment_outlined, Colors.blue, currentStatus, () => setState(() => currentStatus = 'permission'))),
                          ],
                        ),

                        const SizedBox(height: 24),

                        TextField(
                          controller: noteController,
                          maxLines: 3,
                          style: AppDecoration.inputTextStyle(context),
                          decoration: AppDecoration.customInputDecoration(
                            context,
                            labelText: AppHelper.translate('note_optional').toSentenceCase(),
                          ),
                        ),

                        const SizedBox(height: 32),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              child: Text(AppHelper.translate('cancel').toSentenceCase(), style: TextStyle(color: Theme.of(context).hintColor)),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton.icon(
                              onPressed: () {
                                if (selectedSlots.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('select_at_least_one_slot').toSentenceCase())));
                                  return;
                                }
                                controller.updateTeacherAttendance(
                                  uniqueKey: entry.uniqueKey,
                                  teacherId: entry.teacherId,
                                  subjectId: entry.subjectId,
                                  classroomId: entry.classroomId,
                                  status: currentStatus,
                                  note: noteController.text,
                                  slotNumbers: selectedSlots,
                                  context: context,
                                  existingDocId: entry.adminAttendanceDocId,
                                );
                                Navigator.pop(dialogContext);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Theme.of(context).colorScheme.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              icon: const Icon(Icons.save, size: 18),
                              label: Text(AppHelper.translate('save').toSentenceCase()),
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
      },
    );
  }

  Widget _buildSelectableStatusCard(String statusKey, IconData icon, Color color, String currentSelection, VoidCallback onTap) {
    final isSelected = currentSelection == statusKey;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : Theme.of(context).dividerColor,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isSelected ? color : Theme.of(context).hintColor, size: 24),
            const SizedBox(height: 6),
            Text(
              AppHelper.translate(statusKey).toSentenceCase(),
              style: TextStyle(
                color: isSelected ? color : Theme.of(context).hintColor,
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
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
    // --- AUTHORIZATION CHECK ---
    final role = Get.find<UserController>().userData.value?.role;
    final isAdmin = role == 'admin';

    if (!isAdmin) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_outline,
                size: 64,
                color: Theme.of(context).colorScheme.error.withOpacity(0.5),
              ),
              const SizedBox(height: 16),
              Text(
                "Access Denied",
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "You do not have permission to view teacher attendance.\nOnly Administrators can access this area.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
              ),
              // Intentionally omitting the "Go Back" button based on your request
            ],
          ),
        ),
      );
    }
    // --- END AUTHORIZATION CHECK ---

    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildScaffold(isMobile: true),
      desktopBuilder: (context, constraints) => _buildScaffold(isMobile: false),
    );
  }

  Widget _buildScaffold({required bool isMobile}) {
    return Scaffold(
      backgroundColor: isMobile ? Theme.of(context).cardColor : Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // isMobile ? const MobileAppbar() : const DesktopAppBar(),
          // if (!isMobile) const SizedBox(height: kSpacing),
          Expanded(
            child: isMobile
                ? _buildBodyContent(isMobile)
                : Container(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
                      color: Theme.of(context).cardColor,
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      child: Column(
                        children: [
                          _buildDesktopHeader(),
                          Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor),
                          Expanded(child: _buildBodyContent(isMobile)),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildStatisticsRow(isMobile: false),
              const SizedBox(width: 16),
              _buildActionControls(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsRow({required bool isMobile}) {
    return Obx(() {
      final stats = [
        _buildStatCard(AppHelper.translate('total_teacher').toSentenceCase(), controller.statTotalTeachers.value.toString(), Icons.people_alt_outlined, Colors.blueGrey),
        _buildStatCard(AppHelper.translate('present').toSentenceCase(), controller.statTotalPresent.value.toString(), Icons.check_circle_outline, Colors.green),
        _buildStatCard(AppHelper.translate('absent').toSentenceCase(), controller.statTotalAbsent.value.toString(), Icons.cancel_outlined, Colors.red),
        _buildStatCard(AppHelper.translate('sick').toSentenceCase(), controller.statTotalSick.value.toString(), Icons.medical_services_outlined, Colors.orange),
        _buildStatCard(AppHelper.translate('permission').toSentenceCase(), controller.statTotalPermission.value.toString(), Icons.assignment_ind_outlined, Colors.blue),
      ];

      if (isMobile) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: stats.map((e) => Padding(padding: const EdgeInsets.only(right: 8), child: e)).toList(),
          ),
        );
      } else {
        return Row(
          children: stats.map((e) => Padding(padding: const EdgeInsets.only(right: 12), child: e)).toList(),
        );
      }
    });
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
              Text(
                label, // Already converted
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).hintColor,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionControls() {
    return Obx(
      () => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PopupMenuButton<String>(
            tooltip: AppHelper.translate('filter_status').toSentenceCase(),
            icon: Icon(Icons.filter_list, color: Theme.of(context).hintColor),
            onSelected: (value) => controller.filterStatus.value = value,
            itemBuilder: (context) => ['All', 'Present', 'Absent', 'Sick', 'Permission']
                .map(
                  (status) => PopupMenuItem(
                    value: status,
                    child: Row(
                      children: [
                        Icon(controller.filterStatus.value == status ? Icons.check : Icons.circle_outlined, size: 16, color: controller.filterStatus.value == status ? Theme.of(context).colorScheme.primary : Theme.of(context).hintColor),
                        const SizedBox(width: 8),
                        Text(status),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: () => _confirmReset(context),
            icon: const Icon(Icons.refresh, size: 20),
            color: Theme.of(context).colorScheme.error,
            tooltip: AppHelper.translate('reset').toSentenceCase(),
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: () => controller.autoMarkAttendance(context),
            icon: const Icon(Icons.auto_fix_high, size: 20),
            color: Colors.amber,
            tooltip: AppHelper.translate('auto_mark').toSentenceCase(),
          ),
          const SizedBox(width: 8),
          Container(
            height: 36,
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: TextButton.icon(
              onPressed: () => _selectDate(context),
              icon: Icon(Icons.calendar_today, size: 14, color: Theme.of(context).colorScheme.primary),
              label: Text(
                DateFormat('d MMM yyyy').format(controller.selectedDate.value),
                style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color, fontSize: 13),
              ),
            ),
          ),
          const SizedBox(width: 8),
          DynamicButton(
            isLoading: controller.isLoading.value,
            onTap: () => controller.saveAllTeacherAttendance(context),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.save_outlined, size: 16),
                const SizedBox(width: 8),
                Text(
                  AppHelper.translate('save').toSentenceCase(),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            backgroundColor: Theme.of(context).colorScheme.primary,
            hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.9),
            borderRadius: BorderRadius.circular(8),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
        ],
      ),
    );
  }

  void _confirmReset(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppHelper.translate('confirm_reset').toSentenceCase()),
        content: Text(AppHelper.translate('reset_warning_discard_local').toSentenceCase()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(AppHelper.translate('cancel').toSentenceCase())),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              controller.resetAttendance(context);
            },
            child: Text(AppHelper.translate('discard_changes').toSentenceCase(), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildBodyContent(bool isMobile) {
    return Obx(() {
      if (controller.bodyLoading.value) return const Center(child: LoadingAnimationWidget());
      if (controller.teachers.isEmpty) return _buildEmptyState('no_teachers_found');

      final selectedDay = DateFormat('EEEE', 'en_US').format(controller.selectedDate.value);
      final isDayActive = controller.dayConfigs.any((config) => config.day == selectedDay && config.isActive);

      if (!isDayActive) return _buildEmptyState('not_active_day', icon: Icons.event_busy);

      final activeTeacherIndices = controller.getFilteredTeacherIndices();

      if (activeTeacherIndices.isEmpty) return _buildEmptyState('no_schedule_data');

      if (isMobile) {
        return _buildMobileLayout(activeTeacherIndices);
      } else {
        return _buildDesktopLayout(activeTeacherIndices);
      }
    });
  }

  Widget _buildMobileLayout(List<int> teacherIndices) {
    return Column(
      children: [
        const SizedBox(height: 12),
        _buildStatisticsRow(isMobile: true),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [_buildActionControls()]),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: teacherIndices.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final teacherIndex = teacherIndices[index];
              return _buildExpandableTeacherCard(teacherIndex);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildExpandableTeacherCard(int teacherIndex) {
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

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      color: Theme.of(context).cardColor,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: Border.all(color: Colors.transparent),
        title: Text(
          teacherName,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Row(
            children: [
              _buildMiniStat('T', total, Colors.blueGrey),
              const SizedBox(width: 8),
              _buildMiniStat('P', present, Colors.green),
              const SizedBox(width: 8),
              _buildMiniStat('A', absent, Colors.red),
              const SizedBox(width: 8),
              _buildMiniStat('S', sick, Colors.orange),
              const SizedBox(width: 8),
              _buildMiniStat('Pe', permission, Colors.blue),
            ],
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          const Divider(),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: slots.where((e) => e != null).map((entry) {
              return _buildSlotCell(teacherIndex, entry!.slotNumber - 1, isMobileView: true);
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopLayout(List<int> teacherIndices) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return InteractiveViewer(
          transformationController: _transformationController,
          constrained: false,
          scaleEnabled: false,
          panEnabled: true,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 200,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Text(
                        AppHelper.translate('teacher_label').toUpperCase(),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).hintColor),
                      ),
                    ),
                    ...List.generate(
                      controller.maxSlots,
                      (index) => Container(
                        width: 140,
                        padding: const EdgeInsets.all(12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          border: Border(
                            top: BorderSide(color: Theme.of(context).dividerColor),
                            bottom: BorderSide(color: Theme.of(context).dividerColor),
                            right: BorderSide(color: Theme.of(context).dividerColor),
                          ),
                        ),
                        child: Text(
                          '${AppHelper.translate('slot').toUpperCase()} ${index + 1}',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).hintColor),
                        ),
                      ),
                    ),
                  ],
                ),
                ...teacherIndices.map(
                  (index) => Row(
                    children: [
                      _buildTeacherNameCell(index, width: 200),
                      ...List.generate(controller.maxSlots, (slotIndex) {
                        return _buildSlotCell(index, slotIndex, width: 140);
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(String messageKey, {IconData icon = Icons.info_outline}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: Theme.of(context).disabledColor),
          const SizedBox(height: 16),
          Text(AppHelper.translate(messageKey).toSentenceCase(), style: TextStyle(color: Theme.of(context).disabledColor)),
        ],
      ),
    );
  }

  Widget _buildTeacherNameCell(int teacherIndex, {double width = 180}) {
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
        color: Theme.of(context).cardColor,
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
          left: BorderSide(color: Theme.of(context).dividerColor),
          right: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      alignment: Alignment.centerLeft,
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
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    teacherCode,
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _buildMiniStat('T', total, Colors.blueGrey),
              const SizedBox(width: 6),
              _buildMiniStat('P', present, Colors.green),
              const SizedBox(width: 6),
              _buildMiniStat('A', absent, Colors.red),
              const SizedBox(width: 6),
              _buildMiniStat('S', sick, Colors.orange),
              const SizedBox(width: 6),
              _buildMiniStat('Pe', permission, Colors.blue),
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
          style: TextStyle(fontSize: 10, color: Theme.of(context).hintColor, fontWeight: FontWeight.bold),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final double? cellWidth = isMobileView ? 140 : width;

    if (entry == null) {
      if (isMobileView) return const SizedBox.shrink();
      return Container(
        width: cellWidth,
        height: 70,
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withOpacity(0.02) : Colors.grey[50],
          border: Border(
            bottom: BorderSide(color: Theme.of(context).dividerColor),
            right: BorderSide(color: Theme.of(context).dividerColor),
          ),
        ),
        child: Center(
          child: Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.3), shape: BoxShape.circle),
          ),
        ),
      );
    }

    Color statusColor = Colors.grey;
    String statusText = 'Pending';

    final status = controller.getEffectiveStatus(entry);
    switch (status) {
      case 'present':
        statusColor = Colors.green;
        statusText = 'Present';
        break;
      case 'absent':
        statusColor = Colors.red;
        statusText = 'Absent';
        break;
      case 'sick':
        statusColor = Colors.orange;
        statusText = 'Sick';
        break;
      case 'permission':
        statusColor = Colors.blue;
        statusText = 'Permit';
        break;
      case 'unmarked':
        statusColor = Colors.grey;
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
          color: isMobileView ? Colors.transparent : Theme.of(context).cardColor,
          border: isMobileView
              ? Border.all(color: Theme.of(context).dividerColor)
              : Border(
                  bottom: BorderSide(color: Theme.of(context).dividerColor),
                  right: BorderSide(color: Theme.of(context).dividerColor),
                ),
          borderRadius: isMobileView ? BorderRadius.circular(8) : null,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.08),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: statusColor.withOpacity(0.4)),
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
                      style: TextStyle(fontSize: 8, color: Theme.of(context).hintColor),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      statusText.toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const Spacer(),
                  if (entry.adminAttendanceDocId != null) Icon(Icons.check_circle, size: 12, color: statusColor),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
