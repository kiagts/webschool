import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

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

  final double _cardRadius = 20.0;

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

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _dividerColor => Theme.of(context).dividerColor;
  Color get _subtleText => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
  Color get _primaryColor => Theme.of(context).primaryColor;
  Color get _cardColor => Theme.of(context).cardColor;

  List<BoxShadow> get _softShadow => [
    BoxShadow(
      color: Colors.black.withOpacity(_isDark ? 0.05 : 0.02),
      blurRadius: 24,
      offset: const Offset(0, 4),
    ),
  ];

  ({Color color, IconData icon}) _getStatusConfig(String status) {
    switch (status) {
      case 'present':
        return (color: const Color(0xFF4CAF50), icon: Icons.check_circle_outline);
      case 'absent':
        return (color: const Color(0xFFE56A63), icon: Icons.cancel_outlined);
      case 'permission':
        return (color: const Color(0xFF2196F3), icon: Icons.info_outline);
      case 'sick':
        return (color: const Color(0xFFFF9800), icon: Icons.medication_outlined);
      default:
        return (color: _isDark ? Colors.grey[700]! : Colors.grey[400]!, icon: Icons.remove_circle_outline);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => LoadingOverlay(
        isLoading: controller.isLoading.value && !controller.firstLoading.value,
        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.8),
        progressIndicator: LoadingAnimationWidget(),
        child: Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: _buildAppBar(context),
          body: controller.firstLoading.value ? Center(child: LoadingAnimationWidget()) : _buildMainContent(context),
        ),
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context) {
    return AppBar(
      title: Text(
        widget.attendance != null ? AppHelper.translate('edit_attendance') : AppHelper.translate('add_attendance'),
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
      ),
      centerTitle: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: CircleAvatar(
          backgroundColor: _cardColor,
          child: IconButton(
            icon: Icon(EvaIcons.arrowBackOutline, color: Theme.of(context).colorScheme.onSurface, size: 20),
            onPressed: () => AppRoutes.goBack(context: context),
          ),
        ),
      ),
      actions: [
        if (controller.canEditAttendance.value)
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: DynamicButton(
              isLoading: controller.saving.value,
              onTap: () => controller.saveAttendance(context),
              builder: (isHovered) => Row(
                children: [
                  const Icon(Symbols.save, size: 20, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate('save'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMainContent(BuildContext context) {
    if (controller.hasInvalidSlots.value) {
      return _buildErrorState(
        icon: Symbols.warning,
        color: Colors.red,
        message: AppHelper.translate('invalid_slots_detected'),
        action: TextButton.icon(
          onPressed: () => controller.deleteAttendance(context),
          icon: const Icon(Symbols.delete, color: Colors.red),
          label: Text(AppHelper.translate('delete_attendance'), style: const TextStyle(color: Colors.red)),
        ),
      );
    }

    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? desktopContentPadding : kSpacing,
        vertical: kSpacing,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!controller.canEditAttendance.value)
            Container(
              margin: const EdgeInsets.only(bottom: 24),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.withOpacity(0.5)),
              ),
              child: Row(
                children: [
                  const Icon(Symbols.info, color: Colors.orange),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      AppHelper.translate(
                        controller.noSlotsScheduled.value
                            ? 'no_slots_scheduled'
                            : controller.slotsExhausted.value
                            ? 'slots_exhausted'
                            : 'you_have_no_active_slot_this_moment',
                      ),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          _buildSessionDetailsCard(isDesktop),

          // const SizedBox(height: 24),
          //
          // _buildBulkActionSection(),
          const SizedBox(height: 24),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${AppHelper.translate('student_list')} (${controller.listStudent.length})",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface),
                ),
                if (isDesktop)
                  Text(
                    AppHelper.translate('select_status_for_each_student'),
                    style: TextStyle(fontSize: 12, color: _subtleText),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (isDesktop) _buildDesktopStudentTable() else _buildMobileStudentList(),

          const SizedBox(height: 50),
        ],
      ),
    );
  }

  Widget _buildSessionDetailsCard(bool isDesktop) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        boxShadow: _softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: _primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(Symbols.description, color: _primaryColor, size: 22),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('title').toUpperCase(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _subtleText, letterSpacing: 1),
                    ),
                    InkWell(
                      onTap: () => controller.editTitle(context),
                      child: Text(
                        controller.titleTX.text.isEmpty ? AppHelper.translate('enter_title') : controller.titleTX.text,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: controller.titleTX.text.isEmpty ? _subtleText : Theme.of(context).colorScheme.onSurface),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => controller.editTitle(context),
                icon: Icon(Symbols.edit, color: _subtleText, size: 20),
                tooltip: AppHelper.translate('edit_title'),
              ),
            ],
          ),

          Divider(height: 32, color: _dividerColor.withOpacity(0.5)),

          if (isDesktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildSessionLeftCol()),
                Container(width: 1, height: 120, color: _dividerColor.withOpacity(0.5), margin: const EdgeInsets.symmetric(horizontal: 24)),
                Expanded(child: _buildSessionRightCol()),
              ],
            )
          else
            Column(
              children: [
                _buildSessionLeftCol(),
                const SizedBox(height: 16),
                _buildSessionRightCol(),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSessionLeftCol() {
    return Column(
      children: [
        _buildInfoRow(
          label: AppHelper.translate('subject'),
          value: widget.subject.name ?? '',
          icon: Symbols.book,
        ),
        const SizedBox(height: 16),
        _buildInfoRow(
          label: AppHelper.translate('date'),
          value: controller.dateTime.value == null ? AppHelper.translate('not_set') : controller.timestampToString(controller.dateTime.value),
          icon: Symbols.calendar_month,
          isEditable: true,
          onTap: () => controller.selectDateTime(context),
        ),
      ],
    );
  }

  Widget _buildSessionRightCol() {
    return Column(
      children: [
        _buildInfoRow(
          label: AppHelper.translate('slot'),
          value: controller.selectedSlotNumbers.isEmpty ? AppHelper.translate(controller.availableSlots.isEmpty ? 'no_slot_available' : 'select_slots') : controller.selectedSlotNumbers.map((n) => '${AppHelper.translate('slot')} $n').join(', '),
          icon: Symbols.grid_view,
          isEditable: widget.attendance == null && controller.availableSlots.isNotEmpty,
          onTap: () => _showSlotSelectionDialog(context),
        ),
        const SizedBox(height: 16),
        _buildInfoRow(
          label: AppHelper.translate('note'),
          value: controller.attNoteTX.text.isEmpty ? AppHelper.translate('add_note') : controller.attNoteTX.text,
          icon: Symbols.note,
          isEditable: true,
          onTap: () => controller.editNote(context),
        ),
      ],
    );
  }

  // Widget _buildBulkActionSection() {
  //   return Container(
  //     width: double.infinity,
  //     padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
  //     decoration: BoxDecoration(
  //       color: _cardColor,
  //       borderRadius: BorderRadius.circular(_cardRadius),
  //       boxShadow: _softShadow,
  //     ),
  //     child: Column(
  //       crossAxisAlignment: CrossAxisAlignment.start,
  //       children: [
  //         Text(
  //           AppHelper.translate('mark_all_as').toUpperCase(),
  //           style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _subtleText, letterSpacing: 1),
  //         ),
  //         const SizedBox(height: 16),
  //         Wrap(
  //           spacing: 12,
  //           runSpacing: 12,
  //           children: [
  //             _buildBulkPill(AppHelper.translate('present'), 'present'),
  //             _buildBulkPill(AppHelper.translate('absent'), 'absent'),
  //             _buildBulkPill(AppHelper.translate('sick'), 'sick'),
  //             _buildBulkPill(AppHelper.translate('permission'), 'permission'),
  //           ],
  //         ),
  //       ],
  //     ),
  //   );
  // }

  Widget _buildMobileStudentList() {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: controller.listStudent.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        return Obx(
          () {
            final student = controller.listStudent[index];
            final attData = controller.studentAttendanceStatus[student.id] ?? {};
            final currentStatus = attData['status'] ?? 'not_set';

            final String note = attData['note'] ?? '';
            final bool hasNote = note.isNotEmpty;

            final String warningReason = attData['warning_reason'] ?? '';
            final bool needsWarning = attData['needs_warning'] == 'true';

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: _softShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2.0),
                        child: Text(
                          '${index + 1}.',
                          style: TextStyle(fontWeight: FontWeight.bold, color: _subtleText),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              student.name ?? AppHelper.translate('unknown'),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),

                            if (needsWarning)
                              Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Remix.error_warning_fill, size: 12, color: Colors.orange),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        "${AppHelper.translate('info')} $warningReason",
                                        style: const TextStyle(color: Colors.orange, fontSize: 11, fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            if (hasNote)
                              Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Remix.message_3_fill, size: 12, color: Colors.blue),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        "${AppHelper.translate('note')}: $note",
                                        style: const TextStyle(color: Colors.blue, fontSize: 11, fontWeight: FontWeight.w500, fontStyle: FontStyle.italic),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => _editStudentNote(student),
                        icon: Icon(hasNote ? Remix.message_3_fill : Remix.message_3_line, size: 20),
                        color: hasNote ? Colors.blue : _subtleText,
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  Divider(height: 24, color: _dividerColor.withOpacity(0.5)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildIconStatusBtn('present', currentStatus, student.id!, showLabel: true),
                      _buildIconStatusBtn('absent', currentStatus, student.id!, showLabel: true),
                      _buildIconStatusBtn('sick', currentStatus, student.id!, showLabel: true),
                      _buildIconStatusBtn('permission', currentStatus, student.id!, showLabel: true),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDesktopStudentTable() {
    return Container(
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        boxShadow: _softShadow,
        border: Border.all(color: _dividerColor.withOpacity(0.06)),
      ),
      child: Column(
        children: [
          // 1. Header (Soft Modern)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
            decoration: BoxDecoration(
              color: _isDark ? Colors.white.withOpacity(0.02) : const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.vertical(top: Radius.circular(_cardRadius)),
              border: Border(bottom: BorderSide(color: _dividerColor.withOpacity(0.08))),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  child: Text(
                    '#',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _subtleText, letterSpacing: 0.5),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    AppHelper.translate('student_name').toUpperCase(),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _subtleText, letterSpacing: 0.5),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Text(
                        AppHelper.translate('present').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _subtleText, letterSpacing: 0.5),
                      ),
                      Text(
                        AppHelper.translate('absent').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _subtleText, letterSpacing: 0.5),
                      ),
                      Text(
                        AppHelper.translate('sick').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _subtleText, letterSpacing: 0.5),
                      ),
                      Text(
                        AppHelper.translate('permission').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _subtleText, letterSpacing: 0.5),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 80,
                  child: Center(
                    child: Text(
                      AppHelper.translate('note').toUpperCase(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _subtleText, letterSpacing: 0.5),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. Daftar List Siswa
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: controller.listStudent.length,
            separatorBuilder: (context, index) => Divider(height: 1, thickness: 1, color: _dividerColor.withOpacity(0.06), indent: 24, endIndent: 24),
            itemBuilder: (context, index) {
              final student = controller.listStudent[index];
              return Obx(() {
                final attData = controller.studentAttendanceStatus[student.id] ?? {};
                final currentStatus = attData['status'] ?? 'not_set';

                final String note = attData['note'] ?? '';
                final bool hasNote = note.isNotEmpty;

                final String warningReason = attData['warning_reason'] ?? '';
                final bool needsWarning = attData['needs_warning'] == 'true';

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  color: Colors.transparent,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 40,
                        child: Text(
                          "${index + 1}",
                          style: TextStyle(color: _subtleText, fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              student.name ?? AppHelper.translate('unknown'),
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
                            ),
                            if (needsWarning)
                              Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Remix.error_warning_fill, size: 12, color: Colors.orange),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        "${AppHelper.translate('info')} $warningReason",
                                        style: const TextStyle(color: Colors.orange, fontSize: 11, fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (hasNote)
                              Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Remix.message_3_fill, size: 12, color: Colors.blue),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        "${AppHelper.translate('note')}: $note",
                                        style: const TextStyle(color: Colors.blue, fontSize: 11, fontWeight: FontWeight.w500, fontStyle: FontStyle.italic),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildIconStatusBtn('present', currentStatus, student.id!, isCompact: true),
                            _buildIconStatusBtn('absent', currentStatus, student.id!, isCompact: true),
                            _buildIconStatusBtn('sick', currentStatus, student.id!, isCompact: true),
                            _buildIconStatusBtn('permission', currentStatus, student.id!, isCompact: true),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 80,
                        child: Center(
                          child: InkWell(
                            onTap: () => _editStudentNote(student),
                            borderRadius: BorderRadius.circular(12),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: hasNote ? Colors.blue.withOpacity(0.08) : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: hasNote ? Colors.blue.withOpacity(0.2) : Colors.transparent),
                              ),
                              child: Icon(
                                hasNote ? Remix.message_3_fill : Remix.message_3_line,
                                size: 20,
                                color: hasNote ? Colors.blue : _subtleText.withOpacity(0.5),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required String label,
    required String value,
    required IconData icon,
    bool isEditable = false,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: isEditable ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        child: Row(
          children: [
            Icon(icon, size: 20, color: _subtleText),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: _subtleText),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                  ),
                ],
              ),
            ),
            if (isEditable) Icon(Symbols.edit, size: 18, color: _primaryColor),
          ],
        ),
      ),
    );
  }

  Widget _buildBulkPill(String label, String id) {
    final config = _getStatusConfig(id);
    final isSelected = controller.bulkStatus.value == id;

    return InkWell(
      onTap: () {
        controller.bulkStatus.value = id;
        controller.changeStatusAll(id);
      },
      borderRadius: BorderRadius.circular(50),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? config.color.withOpacity(0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(50),
          border: Border.all(color: isSelected ? config.color : _dividerColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isSelected ? config.icon : Symbols.radio_button_unchecked, size: 20, color: isSelected ? config.color : _subtleText),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? config.color : _subtleText,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconStatusBtn(String statusId, String currentStatus, String studentId, {bool isCompact = false, bool showLabel = false}) {
    final config = _getStatusConfig(statusId);
    final isSelected = currentStatus == statusId;

    Widget btn = Tooltip(
      message: AppHelper.translate(statusId),
      child: InkWell(
        onTap: () => controller.changeAttendanceStatus(studentId, statusId),
        borderRadius: BorderRadius.circular(50),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: isCompact ? 35 : 40,
          height: isCompact ? 35 : 40,
          decoration: BoxDecoration(
            color: isSelected ? config.color.withOpacity(0.15) : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected ? config.color : _dividerColor,
              width: 1,
            ),
          ),
          child: Icon(
            config.icon,
            size: isCompact ? 20 : 22,
            color: isSelected ? config.color : _subtleText,
          ),
        ),
      ),
    );

    if (showLabel) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn,
          const SizedBox(height: 4),
          Text(
            AppHelper.translate(statusId),
            style: TextStyle(
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected ? config.color : _subtleText,
            ),
          ),
        ],
      );
    }

    return btn;
  }

  Widget _buildErrorState({required IconData icon, required Color color, required String message, Widget? action}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, size: 48, color: color),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(color: _subtleText, fontSize: 16),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[const SizedBox(height: 24), action],
        ],
      ),
    );
  }

  void _editStudentNote(UserModel student) {
    controller.singleNoteTX.text = controller.studentAttendanceStatus[student.id]?['note'] ?? '';
    AppModal.show(
      context: context,
      builder: (dialogContext) => controller.inputSheet(
        title: AppHelper.translate('note'),
        controller: controller.singleNoteTX,
        onSubmit: () {
          controller.changeAttendanceNotes(context, student.id, controller.singleNoteTX.text);
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  void _showSlotSelectionDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppHelper.translate('select_slots'),
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Theme.of(context).colorScheme.onSurface),
        ),
        content: Obx(
          () => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: controller.availableSlots.map((slot) {
                final slotNumber = slot['slotNumber'] as int;
                final timeRange = slot['timeRange'];
                final isAvailable = slot['isAvailable'] as bool? ?? true;
                final isSelected = controller.selectedSlotNumbers.contains(slotNumber);

                return InkWell(
                  onTap: isAvailable
                      ? () {
                          if (isSelected) {
                            controller.selectedSlotNumbers.remove(slotNumber);
                          } else {
                            controller.selectedSlotNumbers.add(slotNumber);
                            controller.selectedSlotNumbers.sort();
                          }
                        }
                      : null,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: !isAvailable ? Colors.grey.withOpacity(0.1) : (isSelected ? _primaryColor.withOpacity(0.1) : Colors.transparent),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: !isAvailable ? _dividerColor.withOpacity(0.3) : (isSelected ? _primaryColor : _dividerColor)),
                    ),
                    child: Row(
                      children: [
                        Icon(!isAvailable ? Symbols.block : (isSelected ? Symbols.check_box : Symbols.check_box_outline_blank), color: !isAvailable ? _subtleText.withOpacity(0.5) : (isSelected ? _primaryColor : _subtleText)),
                        const SizedBox(width: 12),
                        Text(
                          '${AppHelper.translate('slot')} $slotNumber',
                          style: TextStyle(fontWeight: FontWeight.bold, color: !isAvailable ? _subtleText.withOpacity(0.5) : Theme.of(context).colorScheme.onSurface),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppHelper.translate("time_range_format", args: [timeRange.format(context).toString()]),
                          style: TextStyle(color: !isAvailable ? _subtleText.withOpacity(0.5) : _subtleText, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              AppHelper.translate('confirm').toUpperCase(),
              style: TextStyle(color: _primaryColor, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
