import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
// Import Material Symbols Package
import 'package:material_symbols_icons/symbols.dart';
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
import 'package:skulhub/utils/helpers/capitalize.dart';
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

  // --- Visual Constants ---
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

  // --- Helper Getters ---
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _dividerColor => Theme.of(context).dividerColor;
  Color get _subtleText => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
  Color get _primaryColor => Theme.of(context).primaryColor;
  Color get _cardColor => Theme.of(context).cardColor;

  // Modern Soft Shadow getter
  List<BoxShadow> get _softShadow => [
    BoxShadow(
      color: Colors.black.withOpacity(_isDark ? 0.1 : 0.05), // Softer, lower opacity
      blurRadius: 30, // Higher blur for softness
      spreadRadius: 0,
      offset: const Offset(0, 4), // Subtle downward offset
    ),
  ];

  // --- Icon & Color Mappings (Using Material Symbols) ---
  ({Color color, IconData icon}) _getStatusConfig(String status) {
    switch (status) {
      case 'present':
        return (color: const Color(0xFF4CAF50), icon: Icons.check_circle_outline); // Green
      case 'absent':
        return (color: const Color(0xFFE53935), icon: Icons.cancel_outlined); // Red
      case 'permission':
        return (color: const Color(0xFF2196F3), icon: Icons.info_outline); // Blue
      case 'sick':
        return (color: const Color(0xFFFF9800), icon: Icons.medication_outlined); // Orange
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
        widget.attendance != null ? AppHelper.translate('subject_attendance_trans.edit_attendance').toTitleCase() : AppHelper.translate('subject_attendance_trans.add_attendance').toTitleCase(),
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
                    AppHelper.translate('subject_attendance_trans.save').toSentenceCase(),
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
        message: AppHelper.translate('subject_attendance_trans.invalid_slots_detected'),
        action: TextButton.icon(
          onPressed: () => controller.deleteAttendance(context),
          icon: const Icon(Symbols.delete, color: Colors.red),
          label: Text(AppHelper.translate('subject_attendance_trans.delete_attendance'), style: const TextStyle(color: Colors.red)),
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
          // Warning Banner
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
                            ? 'subject_attendance_trans.no_slots_scheduled'
                            : controller.slotsExhausted.value
                            ? 'subject_attendance_trans.slots_exhausted'
                            : 'subject_attendance_trans.you_have_no_active_slot_this_moment',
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

          // Session Info Card
          _buildSessionDetailsCard(isDesktop),

          const SizedBox(height: 24),

          // Bulk Actions
          _buildBulkActionSection(),

          const SizedBox(height: 24),

          // Student List Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${AppHelper.translate('subject_attendance_trans.student_list').toTitleCase()} (${controller.listStudent.length})",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface),
                ),
                if (isDesktop)
                  Text(
                    AppHelper.translate('subject_attendance_trans.select_status_for_each_student'),
                    style: TextStyle(fontSize: 12, color: _subtleText),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // List Body
          if (isDesktop) _buildDesktopStudentTable() else _buildMobileStudentList(),

          const SizedBox(height: 50),
        ],
      ),
    );
  }

  // --- Section 1: Session Details ---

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
          // Title Input Row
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
                      AppHelper.translate('subject_attendance_trans.title').toUpperCase(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _subtleText, letterSpacing: 1),
                    ),
                    InkWell(
                      onTap: () => controller.editTitle(context),
                      child: Text(
                        controller.titleTX.text.isEmpty ? AppHelper.translate('subject_attendance_trans.enter_title') : controller.titleTX.text,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: controller.titleTX.text.isEmpty ? _subtleText : Theme.of(context).colorScheme.onSurface),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => controller.editTitle(context),
                icon: Icon(Symbols.edit, color: _subtleText, size: 20),
                tooltip: AppHelper.translate('subject_attendance_trans.edit_title'),
              ),
            ],
          ),

          Divider(height: 32, color: _dividerColor.withOpacity(0.5)),

          // Grid Content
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
          label: AppHelper.translate('subject_attendance_trans.subject'),
          value: widget.subject.name ?? '',
          icon: Symbols.book,
        ),
        const SizedBox(height: 16),
        _buildInfoRow(
          label: AppHelper.translate('subject_attendance_trans.date'),
          value: controller.dateTime.value == null ? AppHelper.translate('subject_attendance_trans.not_set') : controller.timestampToString(controller.dateTime.value),
          icon: Symbols.calendar_month,
          // Only Admin can edit Date, or if it's not set
          isEditable: true, //controller.user.value?.role == 'admin',
          onTap: () => controller.selectDateTime(context),
        ),
      ],
    );
  }

  Widget _buildSessionRightCol() {
    return Column(
      children: [
        _buildInfoRow(
          label: AppHelper.translate('subject_attendance_trans.slots'),
          value: controller.selectedSlotNumbers.isEmpty ? AppHelper.translate(controller.availableSlots.isEmpty ? 'subject_attendance_trans.no_slot_available' : 'subject_attendance_trans.select_slots').toTitleCase() : controller.selectedSlotNumbers.map((n) => 'Slot $n').join(', '),
          icon: Symbols.grid_view,
          // Allow clicking only if there are slots to pick. If empty, dialog is useless.
          isEditable: widget.attendance == null && controller.availableSlots.isNotEmpty,
          onTap: () => _showSlotSelectionDialog(context),
        ),
        const SizedBox(height: 16),
        _buildInfoRow(
          label: AppHelper.translate('subject_attendance_trans.note'),
          value: controller.attNoteTX.text.isEmpty ? AppHelper.translate('subject_attendance_trans.add_note') : controller.attNoteTX.text,
          icon: Symbols.note,
          isEditable: true,
          onTap: () => controller.editNote(context),
        ),
      ],
    );
  }

  // --- Section 2: Bulk Actions ---

  Widget _buildBulkActionSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(_cardRadius),
        boxShadow: _softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('subject_attendance_trans.mark_all_as').toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _subtleText, letterSpacing: 1),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _buildBulkPill(AppHelper.translate('subject_attendance_trans.present'), 'present'),
              _buildBulkPill(AppHelper.translate('subject_attendance_trans.absent'), 'absent'),
              _buildBulkPill(AppHelper.translate('subject_attendance_trans.sick'), 'sick'),
              _buildBulkPill(AppHelper.translate('subject_attendance_trans.permission'), 'permission'),
            ],
          ),
        ],
      ),
    );
  }

  // --- Section 3: Lists ---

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
            final hasNote = (attData['note'] ?? '').isNotEmpty;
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
                    children: [
                      Text(
                        '${index + 1}.',
                        style: TextStyle(fontWeight: FontWeight.bold, color: _subtleText),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          student.name ?? AppHelper.translate('subject_attendance_trans.unknown'),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        onPressed: () => _editStudentNote(student),
                        icon: Icon(hasNote ? Symbols.description : Symbols.note_add, size: 20),
                        color: hasNote ? _primaryColor : _subtleText,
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
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_cardRadius),
        child: Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          border: TableBorder(horizontalInside: BorderSide(color: _dividerColor.withOpacity(0.5))),
          columnWidths: const {
            0: FixedColumnWidth(60), // No
            1: FlexColumnWidth(2), // Name
            2: FlexColumnWidth(1), // Present
            3: FlexColumnWidth(1), // Absent
            4: FlexColumnWidth(1), // Sick
            5: FlexColumnWidth(1), // Permit
            6: FixedColumnWidth(80), // Note
          },
          children: [
            // Header
            TableRow(
              decoration: BoxDecoration(color: _isDark ? Colors.white.withOpacity(0.02) : Colors.grey[50]),
              children: [
                _tableHeader('#', align: TextAlign.center),
                _tableHeader(AppHelper.translate('subject_attendance_trans.student_name')),
                _tableHeader(AppHelper.translate('subject_attendance_trans.present'), align: TextAlign.center),
                _tableHeader(AppHelper.translate('subject_attendance_trans.absent'), align: TextAlign.center),
                _tableHeader(AppHelper.translate('subject_attendance_trans.sick'), align: TextAlign.center),
                _tableHeader(AppHelper.translate('subject_attendance_trans.permission'), align: TextAlign.center),
                _tableHeader(AppHelper.translate('subject_attendance_trans.note'), align: TextAlign.center),
              ],
            ),
            // Body
            ...controller.listStudent.asMap().entries.map((entry) {
              final index = entry.key;
              final student = entry.value;
              final attData = controller.studentAttendanceStatus[student.id] ?? {};
              final currentStatus = attData['status'] ?? 'not_set';
              final hasNote = (attData['note'] ?? '').isNotEmpty;

              return TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      "${index + 1}",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _subtleText),
                    ),
                  ),
                  Text(student.name ?? '', style: const TextStyle(fontWeight: FontWeight.w500)),
                  Center(child: _buildIconStatusBtn('present', currentStatus, student.id!, isCompact: true)),
                  Center(child: _buildIconStatusBtn('absent', currentStatus, student.id!, isCompact: true)),
                  Center(child: _buildIconStatusBtn('sick', currentStatus, student.id!, isCompact: true)),
                  Center(child: _buildIconStatusBtn('permission', currentStatus, student.id!, isCompact: true)),
                  Center(
                    child: IconButton(
                      icon: Icon(hasNote ? Symbols.description : Symbols.note_add, size: 20),
                      color: hasNote ? _primaryColor : _subtleText,
                      onPressed: () => _editStudentNote(student),
                    ),
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  // --- Components ---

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
            Icon(icon, size: 20, color: _subtleText), // Slightly larger for Symbols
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
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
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
      message: AppHelper.translate('subject_attendance_trans.$statusId').toTitleCase(),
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
            AppHelper.translate('subject_attendance_trans.$statusId').toTitleCase(),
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

  Widget _tableHeader(String text, {TextAlign align = TextAlign.left}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      child: Text(
        text.toUpperCase(),
        textAlign: align,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _subtleText),
      ),
    );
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
        title: AppHelper.translate('subject_attendance_trans.student_note').toTitleCase(),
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
          AppHelper.translate('subject_attendance_trans.select_slots'),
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
                            controller.selectedSlotNumbers.sort(); // Keep selected slots sorted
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
                          'Slot $slotNumber',
                          style: TextStyle(fontWeight: FontWeight.bold, color: !isAvailable ? _subtleText.withOpacity(0.5) : Theme.of(context).colorScheme.onSurface),
                        ),
                        const SizedBox(width: 8),
                        Text('(${timeRange.format(context)})', style: TextStyle(color: !isAvailable ? _subtleText.withOpacity(0.5) : _subtleText, fontSize: 13)),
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
              AppHelper.translate('subject_attendance_trans.confirm').toUpperCase(),
              style: TextStyle(color: _primaryColor, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
