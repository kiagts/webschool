import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:material_ui/material_ui.dart' as mui;

import '../controllers/class_task_config_controller.dart';

class ClassTaskConfigScreen extends StatefulWidget {
  final void Function(
    String classId, {
    Timestamp? startTime,
    Timestamp? endTime,
    bool? isGroupTask,
    int? groupCount,
    List<Map<String, dynamic>>? groups,
  })
  onSave;
  final ClassroomModel classroom;
  final DateTime? initialStartTime;
  final DateTime? initialEndTime;
  final bool? initialIsGroupTask;
  final int? initialGroupCount;
  final List<Map<String, dynamic>>? initialGroups;

  const ClassTaskConfigScreen({
    super.key,
    required this.onSave,
    required this.classroom,
    this.initialStartTime,
    this.initialEndTime,
    this.initialIsGroupTask,
    this.initialGroupCount,
    this.initialGroups,
  });

  @override
  State<ClassTaskConfigScreen> createState() => _ClassTaskConfigScreenState();
}

class _ClassTaskConfigScreenState extends State<ClassTaskConfigScreen> {
  final formKey = GlobalKey<FormBuilderState>();
  late final ClassTaskConfigController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      ClassTaskConfigController(
        classId: widget.classroom.id!,
        context: context,
        initialStartTime: widget.initialStartTime,
        initialEndTime: widget.initialEndTime,
        initialIsGroupTask: widget.initialIsGroupTask,
        initialGroupCount: widget.initialGroupCount,
        initialGroups: widget.initialGroups,
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<ClassTaskConfigController>();
    super.dispose();
  }

  bool _isStudentAssigned(String studentId) {
    return controller.groups.any((Map<String, dynamic> g) => (g['studentIds'] as List<dynamic>).contains(studentId));
  }

  void _showStudentSelectBottomSheet(int groupIndex) {
    // Ambil hanya siswa yang belum ada di grup mana pun
    final unassignedStudents = controller.classMembers.where((s) => !_isStudentAssigned(s.id!)).toList();

    if (unassignedStudents.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('all_students_assigned'));
      return;
    }

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _StudentSelectBottomSheet(
        unassignedStudents: unassignedStudents,
        onStudentSelected: (selectedStudent) {
          controller.assignStudentToGroup(groupIndex, selectedStudent.id!);
        },
      ),
    );
  }

  Widget _buildGroupColumn(int groupIndex, Color textMain, Color textSub, Color inputBg, Color borderColor) => Obx(
    () {
      if (groupIndex >= controller.groups.length) {
        return const SizedBox.shrink();
      }
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: inputBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${AppHelper.translate('group').toUpperCase()} ${groupIndex + 1}',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 10, color: Theme.of(context).primaryColor, letterSpacing: 0.5),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${(controller.groups[groupIndex]['studentIds'] as List<dynamic>? ?? []).length} ${AppHelper.translate('members')}',
                      style: TextStyle(fontSize: 10, color: textSub),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => _showStudentSelectBottomSheet(groupIndex),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Theme.of(context).primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(Remix.add_line, size: 14, color: Theme.of(context).primaryColor),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            if ((controller.groups[groupIndex]['studentIds'] as List<dynamic>? ?? []).isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text(
                    AppHelper.translate('drag_student_here'),
                    style: TextStyle(fontSize: 10, color: textSub, fontStyle: FontStyle.italic),
                  ),
                ),
              )
            else
              Column(
                children: (controller.groups[groupIndex]['studentIds'] as List<dynamic>? ?? []).map((studentId) {
                  UserModel? student = controller.classMembers.firstWhereOrNull((s) => s.id == studentId);
                  bool isLeader = controller.groups[groupIndex]['leaderId'] == studentId;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(6)),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 10,
                          backgroundColor: Theme.of(context).primaryColor,
                          child: Text(
                            AppHelper.getInitials(student?.name ?? '?'),
                            style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            student?.name ?? AppHelper.translate('student').toTitleCase(),
                            style: TextStyle(fontSize: 11, color: textMain, fontWeight: FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        InkWell(
                          onTap: isLeader ? null : () => controller.setGroupLeader(groupIndex, studentId!),
                          child: Icon(
                            isLeader ? Remix.star_fill : Remix.star_line,
                            size: 14,
                            color: isLeader ? Colors.amber : textSub,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => controller.removeStudentFromGroup(groupIndex, studentId!),
                          child: const Icon(Remix.subtract_line, size: 14, color: Colors.redAccent),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      );
    },
  );

  Widget _buildDateTimePickerField({
    required String name,
    required String title,
    required DateTime? initialValue,
    required String hintText,
    required Color textSub,
    required Color inputBg,
    required IconData prefixIcon,
    ValueChanged<DateTime?>? onChanged,
    String? Function(DateTime?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: textSub),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 40,
          child: FormBuilderDateTimePicker(
            name: name,
            initialValue: initialValue,
            inputType: InputType.both,
            decoration: AppDecoration.muiCustomInputDecoration(
              context,
              hintText: hintText,
              borderRadius: 8,
              bgColor: inputBg,
              prefixIcon: Icon(prefixIcon, color: textSub, size: 16),
            ),
            style: const TextStyle(fontSize: 12),
            onChanged: onChanged,
            validator: validator,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;
    final Color borderColor = isDark ? const Color(0xFF35384B) : Colors.grey.shade200;
    final Color inputBg = isDark ? scaffoldBg : const Color(0xFFF9FAFB);

    final Color iconBgColor = isDark ? const Color(0xFF143020) : const Color(0xFFDCFCE7);
    final Color iconColor = isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);
    final Color disabledBtnColor = isDark ? const Color(0xFF333333) : const Color(0xFFE5E7EB);

    // Desain list siswa 1 per baris memanjang ke bawah
    Widget studentDraggableItem(UserModel student, bool isUnassignedSection) {
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: inputBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 12,
              backgroundColor: primaryColor,
              child: Text(
                AppHelper.getInitials(student.name ?? '?'),
                style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                student.name ?? '',
                style: TextStyle(fontSize: 11, color: textMain, fontWeight: FontWeight.w500),
              ),
            ),
            Icon(Remix.draggable, size: 14, color: textSub.withOpacity(0.5)),
          ],
        ),
      );
    }

    Widget bodyContent() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: iconBgColor, borderRadius: BorderRadius.circular(10)),
                child: Icon(Remix.settings_4_line, color: iconColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${AppHelper.translate(widget.initialStartTime == null ? 'configure_class' : 'edit_class_config').toTitleCase()} ${widget.classroom.name ?? ''}',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textMain),
                    ),
                    Text(AppHelper.translate('set_task_schedule_and_groups'), style: TextStyle(fontSize: 11, color: textSub)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          FormBuilder(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildDateTimePickerField(
                        name: 'start_time',
                        title: AppHelper.translate('start_time').toTitleCase(),
                        initialValue: widget.initialStartTime,
                        hintText: AppHelper.translate('select_start_time').toSentenceCase(),
                        textSub: textSub,
                        inputBg: inputBg,
                        prefixIcon: Remix.calendar_event_line,
                        onChanged: (value) => controller.startTime.value = value,
                        validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildDateTimePickerField(
                        name: 'end_time',
                        title: AppHelper.translate('end_time').toTitleCase(),
                        initialValue: widget.initialEndTime,
                        hintText: AppHelper.translate('select_end_time').toSentenceCase(),
                        textSub: textSub,
                        inputBg: inputBg,
                        prefixIcon: Remix.calendar_check_line,
                        onChanged: (value) => controller.endTime.value = value,
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          (value) {
                            if (value != null && controller.startTime.value != null && value.isBefore(controller.startTime.value!)) {
                              return AppHelper.translate('end_time_must_be_after_start_time');
                            }
                            return null;
                          },
                        ]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Checkbox tanpa Container wrapper
                FormBuilderCheckbox(
                  name: 'is_group_task',
                  title: Text(
                    AppHelper.translate('is_group_task').toSentenceCase(),
                    style: TextStyle(fontSize: 12, color: textMain, fontWeight: FontWeight.w500),
                  ),
                  initialValue: controller.isGroupTask.value,
                  activeColor: primaryColor,
                  checkColor: Colors.white,
                  decoration: const mui.InputDecoration(border: mui.InputBorder.none, contentPadding: EdgeInsets.zero),
                  onChanged: (value) {
                    controller.isGroupTask.value = value ?? false;
                    if (!controller.isGroupTask.value) {
                      controller.groupCount.value = 0;
                      controller.groupCountController.text = '0';
                      controller.groups.clear();
                      controller.groups.refresh();
                    }
                    controller.initializeGroups();
                  },
                ),

                if (controller.isGroupTask.value) ...[
                  const SizedBox(height: 16),
                  Divider(color: borderColor, height: 1),
                  const SizedBox(height: 16),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppHelper.translate('group_settings').toUpperCase(),
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 0.5),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DynamicButton(
                            onTap: controller.groupCount.value > 0 ? () => controller.autoArrangeGroups() : () => AppSnackbar.error(context, AppHelper.translate('set_group_count_first')),
                            backgroundColor: controller.groupCount.value > 0 ? primaryColor : disabledBtnColor,
                            borderRadius: BorderRadius.circular(6),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            builder: (isHovered) => Row(
                              children: [
                                Icon(Remix.magic_line, color: controller.groupCount.value > 0 ? Colors.white : textSub, size: 12),
                                const SizedBox(width: 4),
                                Text(
                                  AppHelper.translate('auto').toTitleCase(),
                                  style: TextStyle(color: controller.groupCount.value > 0 ? Colors.white : textSub, fontSize: 10, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          DynamicButton(
                            onTap: controller.groupCount.value > 0 ? () => controller.resetGroups() : () => AppSnackbar.error(context, AppHelper.translate('set_group_count_first')),
                            backgroundColor: controller.groupCount.value > 0 ? Colors.redAccent : disabledBtnColor,
                            borderRadius: BorderRadius.circular(6),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            builder: (isHovered) => Row(
                              children: [
                                Icon(Remix.restart_line, color: controller.groupCount.value > 0 ? Colors.white : textSub, size: 12),
                                const SizedBox(width: 4),
                                Text(
                                  AppHelper.translate('reset').toTitleCase(),
                                  style: TextStyle(color: controller.groupCount.value > 0 ? Colors.white : textSub, fontSize: 10, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate('number_of_groups').toTitleCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: textSub),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 40,
                        child: FormBuilderTextField(
                          name: 'group_count',
                          controller: controller.groupCountController,
                          decoration: AppDecoration.muiCustomInputDecoration(
                            context,
                            hintText: AppHelper.translate('enter_number_of_groups').toSentenceCase(),
                            borderRadius: 8,
                            bgColor: inputBg,
                            prefixIcon: Icon(Remix.team_line, color: textSub, size: 16),
                          ),
                          style: const TextStyle(fontSize: 12),
                          keyboardType: TextInputType.number,
                          validator: FormBuilderValidators.compose([
                            FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                            FormBuilderValidators.numeric(),
                            FormBuilderValidators.min(1, errorText: AppHelper.translate('group_count_must_be_positive')),
                          ]),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  Text(
                    AppHelper.translate('group_division').toTitleCase(),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textSub),
                  ),
                  const SizedBox(height: 8),
                  Obx(
                    () => StaggeredGrid.count(
                      // Menggunakan maksimal 2 kolom di desktop agar lebih luas
                      crossAxisCount: isDesktop ? 2 : (ResponsiveBuilder.isTablet(context) ? 2 : 1),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      children: [
                        for (int index = 0; index < controller.groupCount.value; index++)
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: DragTarget<UserModel>(
                              onAccept: (student) {
                                controller.assignStudentToGroup(index, student.id!);
                              },
                              builder: (context, candidateData, rejectedData) => Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: candidateData.isNotEmpty ? Border.all(color: primaryColor, width: 2) : null,
                                ),
                                child: _buildGroupColumn(index, textMain, textSub, inputBg, borderColor),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Daftar Unassigned Student - Vertical List
                  Text(
                    AppHelper.translate('unassigned_students').toTitleCase(),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textSub),
                  ),
                  const SizedBox(height: 8),
                  Obx(
                    () {
                      final unassigned = controller.classMembers.where((student) => !_isStudentAssigned(student.id!)).toList();
                      if (unassigned.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              AppHelper.translate('all_students_assigned'),
                              style: TextStyle(fontSize: 10, color: textSub, fontStyle: FontStyle.italic),
                            ),
                          ),
                        );
                      }
                      return Column(
                        children: unassigned
                            .map(
                              (student) => Draggable<UserModel>(
                                data: student,
                                feedback: Material(
                                  color: Colors.transparent,
                                  child: SizedBox(width: 200, child: studentDraggableItem(student, false)),
                                ),
                                childWhenDragging: Opacity(opacity: 0.5, child: studentDraggableItem(student, false)),
                                onDragStarted: controller.groupCount.value == 0 ? () => AppSnackbar.error(context, AppHelper.translate('set_group_count_first')) : null,
                                child: studentDraggableItem(student, true),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                ],

                const SizedBox(height: 32),

                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: DynamicButton(
                    onTap: () {
                      if (formKey.currentState!.saveAndValidate()) {
                        if (controller.isGroupTask.value && controller.groupCount.value == 0) {
                          AppSnackbar.error(context, AppHelper.translate('group_count_required'));
                          return;
                        }
                        widget.onSave(
                          widget.classroom.id!,
                          startTime: controller.startTime.value != null ? Timestamp.fromDate(controller.startTime.value!) : null,
                          endTime: controller.endTime.value != null ? Timestamp.fromDate(controller.endTime.value!) : null,
                          isGroupTask: controller.isGroupTask.value,
                          groupCount: controller.groupCount.value,
                          groups: controller.groups,
                        );
                        Navigator.pop(context);
                      }
                    },
                    backgroundColor: primaryColor,
                    borderRadius: BorderRadius.circular(8),
                    builder: (isHovered) => Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          AppHelper.translate('save').toUpperCase(),
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.0),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Remix.arrow_right_up_line, color: Colors.white, size: 16),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Obx(
      () => Scaffold(
        backgroundColor: scaffoldBg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: textMain),
          centerTitle: true,
          title: Text(
            AppHelper.translate('task_configuration').toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.0),
          ),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 20 : 0),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                border: Border.all(color: borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.all(isDesktop ? 24 : 16).copyWith(bottom: MediaQuery.of(context).padding.bottom + 20),
                  child: bodyContent(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Widget Private BottomSheet Khusus untuk Pilih Siswa
class _StudentSelectBottomSheet extends StatefulWidget {
  final List<UserModel> unassignedStudents;
  final ValueChanged<UserModel> onStudentSelected;

  const _StudentSelectBottomSheet({
    required this.unassignedStudents,
    required this.onStudentSelected,
  });

  @override
  State<_StudentSelectBottomSheet> createState() => _StudentSelectBottomSheetState();
}

class _StudentSelectBottomSheetState extends State<_StudentSelectBottomSheet> {
  List<UserModel> _filteredStudents = [];
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredStudents = widget.unassignedStudents;
  }

  void _filterStudents(String query) {
    setState(() {
      _filteredStudents = widget.unassignedStudents.where((s) => (s.name ?? '').toLowerCase().contains(query.toLowerCase())).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7, minHeight: 300),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 12),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    AppHelper.translate('select_student').toTitleCase(),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(EvaIcons.close, size: 18, color: theme.disabledColor),
                  style: IconButton.styleFrom(
                    backgroundColor: theme.scaffoldBackgroundColor,
                    minimumSize: const Size(32, 32),
                    padding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SizedBox(
              height: 40,
              child: TextField(
                controller: _searchController,
                onChanged: _filterStudents,
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  hintText: "${AppHelper.translate('search')}...",
                  hintStyle: const TextStyle(fontSize: 12),
                  prefixIcon: const Icon(EvaIcons.searchOutline, size: 16),
                  isDense: true,
                  filled: true,
                  fillColor: theme.scaffoldBackgroundColor,
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: _filteredStudents.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(AppHelper.translate('no_students_found'), style: TextStyle(color: theme.disabledColor, fontSize: 12)),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: _filteredStudents.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final student = _filteredStudents[index];

                      return InkWell(
                        onTap: () {
                          widget.onStudentSelected(student);
                          Navigator.pop(context);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                          ),
                          child: Row(
                            children: [
                              ImageWidget(
                                imageUrl: student.image,
                                height: 26,
                                width: 26,
                                borderRadius: 13,
                                bgColor: AppHelper.getBgImageColor(student.id),
                                initial: AppHelper.getInitials(student.name),
                                initialFontSize: 10,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  student.name ?? '',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                              ),
                              Icon(Remix.add_line, color: theme.primaryColor, size: 16),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
