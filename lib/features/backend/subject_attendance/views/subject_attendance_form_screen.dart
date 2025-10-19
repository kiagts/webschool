import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/schedule/teacher_schedule_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/subject_attendance_form_controller.dart';

class SubjectAttendanceFormScreen extends StatefulWidget {
  final ClassroomModel? classroom;
  final SubjectModel subject;
  final String teacherId;
  final SubjectAttendanceModel? attendance;

  const SubjectAttendanceFormScreen({
    super.key,
    required this.classroom,
    this.attendance,
    required this.teacherId,
    required this.subject,
  });

  @override
  State<SubjectAttendanceFormScreen> createState() => _SubjectAttendanceFormScreenState();
}

class _SubjectAttendanceFormScreenState extends State<SubjectAttendanceFormScreen> {
  late SubjectAttendanceFormController controller;

  @override
  void initState() {
    super.initState();
    if (widget.classroom == null) return;
    controller = Get.put(
      SubjectAttendanceFormController(
        classroom: widget.classroom!,
        subject: widget.subject,
        attendance: widget.attendance,
        context: context,
        teacherId: widget.teacherId,
      ),
    );
    controller.initData();
  }

  @override
  void dispose() {
    Get.delete<SubjectAttendanceFormController>();
    super.dispose();
  }

  void editNotes(UserModel student) {
    controller.singleNoteTX.text = controller.studentAttendanceStatus[student.id]?['note'] ?? '';
    AppModal.show(
      context: context,
      builder: (dialogContext) => controller.inputSheet(
        title: AppHelper.translate('student_note').toTitleCase(),
        controller: controller.singleNoteTX,
        onSubmit: () {
          controller.changeAttendanceNotes(context, student.id, controller.singleNoteTX.text);
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => LoadingOverlay(
        isLoading: controller.isLoading.value && !controller.firstLoading.value,
        color: Colors.white.withAlpha((255 * 0.5).round()),
        progressIndicator: SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const LoadingAnimationWidget(),
                const SizedBox(height: 10),
                Text(
                  'Loading...',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor),
                ),
              ],
            ),
          ),
        ),
        child: Scaffold(
          appBar: AppBar(
            actions: [
              if (controller.canEditAttendance.value)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: DynamicButton(
                    onTap: controller.canEditAttendance.value ? () => controller.saveAttendance(context) : null,
                    builder: (isHovered) => Text(
                      AppHelper.translate('save').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
                    ),
                  ),
                ),
            ],
          ),
          body: Center(
            child: controller.firstLoading.value
                ? const LoadingAnimationWidget()
                : controller.hasInvalidSlots.value
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          AppHelper.translate('invalid_slots_detected').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.red),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: TextButton.icon(
                            onPressed: () => controller.deleteAttendance(context),
                            icon: const Icon(Remix.delete_bin_2_line, color: Colors.red),
                            label: Text(
                              AppHelper.translate('delete_attendance').toSentenceCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.red),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : controller.canEditAttendance.value
                ? CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                        sliver: SliverToBoxAdapter(
                          child: Container(
                            padding: EdgeInsets.all(kSpacing),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                              borderRadius: BorderRadius.circular(kSpacing),
                            ),
                            child: Column(
                              children: [
                                headerData(label: 'Subject', data: widget.subject.name ?? ''),
                                headerData(
                                  label: 'Title',
                                  data: controller.titleTX.text == '' ? 'Not Set' : controller.titleTX.text,
                                  onTap: () => controller.editTitle(context),
                                ),
                                headerData(
                                  label: 'Datetime',
                                  data: controller.dateTime.value == null ? 'Not Set' : controller.timestampToString(controller.dateTime.value),
                                  onTap: controller.user.value?.role == 'admin' ? () => controller.selectDateTime(context) : null,
                                ),
                                headerData(
                                  label: 'Note',
                                  data: controller.attNoteTX.text == '' ? 'Not Set' : controller.attNoteTX.text,
                                  onTap: () => controller.editNote(context),
                                ),
                                headerData(
                                  label: 'Slots',
                                  data: controller.selectedSlotNumbers.isEmpty
                                      ? AppHelper.translate(controller.availableSlots.isEmpty ? 'no_slot_available' : 'select_slots').toTitleCase()
                                      : controller.selectedSlotNumbers.map((n) => 'Slot $n (${controller.availableSlots.firstWhereOrNull((s) => s['slotNumber'] == n)?['timeRange']?.format(context) ?? ''})').join(', '),
                                  onTap: widget.attendance == null && controller.availableSlots.isNotEmpty ? () => _showSlotSelectionDialog(context) : null,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                        sliver: SliverToBoxAdapter(
                          child: Container(
                            padding: EdgeInsets.all(kSpacing),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                              borderRadius: BorderRadius.circular(kSpacing),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: kSpacing,
                              children: [
                                Wrap(
                                  spacing: kSpacing / 2,
                                  children: [
                                    buildChoice(title: AppHelper.translate('present').toSentenceCase(), id: 'present', selected: controller.bulkStatus.value == 'present'),
                                    buildChoice(title: AppHelper.translate('absent').toSentenceCase(), id: 'absent', selected: controller.bulkStatus.value == 'absent'),
                                    buildChoice(
                                      title: AppHelper.translate('permission').toSentenceCase(),
                                      id: 'permission',
                                      selected: controller.bulkStatus.value == 'permission',
                                    ),
                                    buildChoice(title: AppHelper.translate('sick').toSentenceCase(), id: 'sick', selected: controller.bulkStatus.value == 'sick'),
                                  ],
                                ),
                                selectionList(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Text(
                      controller.noSlotsScheduled.value
                          ? AppHelper.translate('no_slots_scheduled').toSentenceCase()
                          : controller.slotsExhausted.value
                          ? AppHelper.translate('slots_exhausted').toSentenceCase()
                          : AppHelper.translate('you_have_no_active_slot_this_moment').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget selectionList() => Table(
    border: TableBorder.all(
      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
      width: 1,
    ),
    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
    columnWidths: ResponsiveBuilder.isDesktop(context)
        ? const {
            0: FixedColumnWidth(60),
            1: FlexColumnWidth(),
            2: FixedColumnWidth(100),
            3: FixedColumnWidth(100),
            4: FixedColumnWidth(100),
            5: FixedColumnWidth(100),
            6: FixedColumnWidth(100),
          }
        : const {
            0: FixedColumnWidth(50),
            1: FlexColumnWidth(),
            2: FixedColumnWidth(40),
            3: FixedColumnWidth(40),
            4: FixedColumnWidth(40),
            5: FixedColumnWidth(40),
            6: FixedColumnWidth(40),
          },
    children: [
      TableRow(
        children: [
          Padding(
            padding: const EdgeInsets.all(4.0),
            child: Text(
              AppHelper.translate('no').toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(4.0),
            child: Text(
              AppHelper.translate('student').toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(4.0),
            child: Text(
              ResponsiveBuilder.isDesktop(context) ? AppHelper.translate('present').toSentenceCase() : 'P',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(4.0),
            child: Text(
              ResponsiveBuilder.isDesktop(context) ? AppHelper.translate('absent').toSentenceCase() : 'A',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(4.0),
            child: Text(
              ResponsiveBuilder.isDesktop(context) ? AppHelper.translate('permission').toSentenceCase() : 'PE',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(4.0),
            child: Text(
              ResponsiveBuilder.isDesktop(context) ? AppHelper.translate('sick').toSentenceCase() : 'S',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(4.0),
            child: Text(
              AppHelper.translate('note').toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
      ...controller.listStudent.asMap().entries.map((entry) {
        final index = entry.key;
        final student = entry.value;
        return TableRow(
          children: [
            Padding(
              padding: const EdgeInsets.all(4.0),
              child: Text(
                (index + 1).toString(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(4.0),
              child: Text(
                student.name ?? '',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(4.0),
              child: buildSingleChoice(
                title: 'P',
                id: 'present',
                studentId: student.id ?? '',
                isSelected: controller.studentAttendanceStatus[student.id]?['status'] == 'present',
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(4.0),
              child: buildSingleChoice(
                title: 'A',
                id: 'absent',
                studentId: student.id ?? '',
                isSelected: controller.studentAttendanceStatus[student.id]?['status'] == 'absent',
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(4.0),
              child: buildSingleChoice(
                title: 'PE',
                id: 'permission',
                studentId: student.id ?? '',
                isSelected: controller.studentAttendanceStatus[student.id]?['status'] == 'permission',
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(4.0),
              child: buildSingleChoice(
                title: 'S',
                id: 'sick',
                studentId: student.id ?? '',
                isSelected: controller.studentAttendanceStatus[student.id]?['status'] == 'sick',
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(4.0),
              child: IconButton(
                onPressed: controller.canEditAttendance.value ? () => editNotes(student) : null,
                icon: Icon(
                  (controller.studentAttendanceStatus[student.id]?['note'] ?? '') == '' ? EvaIcons.fileAddOutline : EvaIcons.fileText,
                  color: (controller.studentAttendanceStatus[student.id]?['note'] ?? '') == '' ? Theme.of(context).colorScheme.onSurface.withOpacity(0.6) : Theme.of(context).colorScheme.primary,
                ),
                iconSize: ResponsiveBuilder.isDesktop(context) ? 22 : 20,
              ),
            ),
          ],
        );
      }),
    ],
  );

  void _showSlotSelectionDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          AppHelper.translate('select_slots'),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        content: Obx(
          () => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: controller.availableSlots.map((slot) {
                final slotNumber = slot['slotNumber'] as int;
                final timeRange = slot['timeRange'] as TimeRange;
                return CheckboxListTile(
                  title: Text(
                    'Slot $slotNumber (${timeRange.format(context)})',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                  ),
                  value: controller.selectedSlotNumbers.contains(slotNumber),
                  onChanged: controller.canEditAttendance.value
                      ? (value) {
                          if (value == true) {
                            controller.selectedSlotNumbers.add(slotNumber);
                          } else {
                            controller.selectedSlotNumbers.remove(slotNumber);
                          }
                        }
                      : null,
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              AppHelper.translate('cancel'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
            ),
          ),
          TextButton(
            onPressed: () {
              if (controller.selectedSlotNumbers.isEmpty) {
                AppSnackbar.error(context, AppHelper.translate('select_at_least_one_slot'));
                return;
              }
              Navigator.pop(dialogContext);
            },
            child: Text(
              AppHelper.translate('ok'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget headerData({required String label, required String data, VoidCallback? onTap}) => Padding(
    padding: const EdgeInsets.only(bottom: 8.0),
    child: Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
        Flexible(
          child: InkWell(
            onTap: onTap,
            child: Text(
              ': $data',
              style: onTap == null ? Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13) : Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor, fontStyle: FontStyle.italic),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    ),
  );

  Widget buildChoice({required String title, required String id, required bool selected}) => ChoiceChip(
    label: Text(
      title,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: selected ? Colors.white : null),
    ),
    showCheckmark: false,
    selected: selected,
    selectedColor: controller.getAttendanceColor(selected ? id : 'not_set'),
    onSelected: controller.canEditAttendance.value
        ? (value) {
            controller.bulkStatus.value = id;
            controller.changeStatusAll(id);
          }
        : null,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide.none),
    backgroundColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
    side: BorderSide.none,
    disabledColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
  );

  Widget buildSingleChoice({
    required String title,
    required String id,
    required String studentId,
    required bool isSelected,
  }) {
    final theme = Theme.of(context);
    final borderColor = theme.colorScheme.onSurface.withOpacity(0.4);
    final isMobile = MediaQuery.of(context).size.width < 600; // adjust breakpoint if needed

    return Transform.scale(
      scale: isMobile ? 0.8 : 1.0, // make smaller on mobile
      child: Radio<String>(
        value: id,
        groupValue: controller.studentAttendanceStatus[studentId]?['status'] ?? 'not_set',
        onChanged: controller.canEditAttendance.value
            ? (String? value) {
                if (value != null) {
                  controller.changeAttendanceStatus(studentId, value);
                }
              }
            : null,
        activeColor: controller.getAttendanceColor(id),
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        fillColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) {
            if (states.contains(WidgetState.selected)) {
              return controller.getAttendanceColor(id);
            }
            return borderColor;
          },
        ),
      ),
    );
  }
}
