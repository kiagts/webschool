import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:loading_overlay/loading_overlay.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/student_marks_form_controller.dart';

class StudentMarksFormScreen extends StatefulWidget {
  final ClassroomModel classroom;
  final SubjectModel subject;
  final String teacherId;
  final StudentMarksModel? initialMark;

  const StudentMarksFormScreen({
    super.key,
    required this.classroom,
    required this.subject,
    required this.teacherId,
    this.initialMark,
  });

  @override
  State<StudentMarksFormScreen> createState() => _StudentMarksFormScreenState();
}

class _StudentMarksFormScreenState extends State<StudentMarksFormScreen> {
  late StudentMarksFormController controller;
  final double _cardRadius = 20.0;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      StudentMarksFormController(
        classroom: widget.classroom,
        subject: widget.subject,
        initialMark: widget.initialMark,
        context: context,
        teacherId: widget.teacherId,
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<StudentMarksFormController>();
    super.dispose();
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _dividerColor => Theme.of(context).dividerColor;
  Color get _subtleText => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
  Color get _primaryColor => Theme.of(context).primaryColor;
  Color get _cardColor => Theme.of(context).cardColor;

  List<BoxShadow> get _softShadow => [
    BoxShadow(
      color: Colors.black.withOpacity(_isDark ? 0.1 : 0.05),
      blurRadius: 30,
      spreadRadius: 0,
      offset: const Offset(0, 4),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => LoadingOverlay(
        isLoading: controller.isLoading.value && !controller.firstLoading.value,
        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.8),
        progressIndicator: const LoadingAnimationWidget(),
        child: Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: _buildAppBar(context),
          body: controller.firstLoading.value ? const Center(child: LoadingAnimationWidget()) : _buildMainContent(context),
        ),
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context) {
    return AppBar(
      title: Text(
        widget.initialMark != null ? AppHelper.translate('edit_mark').toTitleCase() : AppHelper.translate('add_mark').toTitleCase(),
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
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: DynamicButton(
            isLoading: controller.saving.value,
            onTap: () => controller.saveMarks(context),
            builder: (isHovered) => Row(
              children: [
                const Icon(Symbols.save, size: 20, color: Colors.white),
                const SizedBox(width: 8),
                Text(
                  AppHelper.translate('save').toSentenceCase(),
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
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? desktopContentPadding : kSpacing,
        vertical: kSpacing,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Session Info Card
          _buildMarkDetailsCard(isDesktop),

          const SizedBox(height: 24),

          // Student List Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${AppHelper.translate('student_list').toTitleCase()} (${controller.listStudent.length})",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface),
                ),
                if (isDesktop)
                  Text(
                    AppHelper.translate('enter_scores_for_students'),
                    style: TextStyle(fontSize: 12, color: _subtleText),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // List Body
          if (isDesktop) _buildDesktopStudentTable() else _buildMobileStudentList(),

          const SizedBox(height: 80),
        ],
      ),
    );
  }

  // --- Section 1: Details ---

  Widget _buildMarkDetailsCard(bool isDesktop) {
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
                child: Icon(Symbols.grade, color: _primaryColor, size: 22),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Obx(
                  () => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate('title').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _subtleText, letterSpacing: 1),
                      ),
                      InkWell(
                        onTap: () => controller.editTextInput(context, controller: controller.titleTX, title: 'title', rxValue: controller.titleRx),
                        child: Text(
                          controller.titleRx.value.isEmpty ? AppHelper.translate('enter_title') : controller.titleRx.value,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: controller.titleRx.value.isEmpty ? _subtleText : Theme.of(context).colorScheme.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: () => controller.editTextInput(context, controller: controller.titleTX, title: 'title', rxValue: controller.titleRx),
                icon: Icon(Symbols.edit, color: _subtleText, size: 20),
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
                Container(width: 1, height: 160, color: _dividerColor.withOpacity(0.5), margin: const EdgeInsets.symmetric(horizontal: 24)),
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
        Obx(
          () => _buildInfoRow(
            label: AppHelper.translate('date'),
            value: controller.dateTime.value == null ? AppHelper.translate('not_set') : controller.timestampToString(controller.dateTime.value),
            icon: Symbols.calendar_month,
            isEditable: true,
            onTap: () => controller.selectDateTime(context),
          ),
        ),
        const SizedBox(height: 16),
        Obx(
          () => _buildInfoRow(
            label: AppHelper.translate('description'),
            value: controller.descriptionRx.value.isEmpty ? AppHelper.translate('add_description') : controller.descriptionRx.value,
            icon: Symbols.description,
            isEditable: true,
            onTap: () => controller.editTextInput(context, controller: controller.descriptionTX, title: 'description', rxValue: controller.descriptionRx),
          ),
        ),
      ],
    );
  }

  Widget _buildSessionRightCol() {
    return Column(
      children: [
        Obx(
          () {
            final markTypeStr = StudentMarksModel.markTypeString(controller.selectedMarkType.value);
            return _buildInfoRow(
              label: AppHelper.translate('mark_type'),
              value: markTypeStr != null ? AppHelper.translate(markTypeStr).toTitleCase() : '-',
              icon: Symbols.category,
              isEditable: true,
              onTap: () => _showMarkTypeSelection(context),
            );
          },
        ),
        const SizedBox(height: 16),
        Obx(
          () => _buildInfoRow(
            label: AppHelper.translate('max_score'),
            value: controller.maxScoreRx.value,
            icon: Symbols.score,
            isEditable: true,
            onTap: () => controller.editTextInput(context, controller: controller.maxScoreTX, title: 'max_score', isNumeric: true, rxValue: controller.maxScoreRx),
          ),
        ),
        const SizedBox(height: 16),
        Obx(
          () => _buildInfoRow(
            label: AppHelper.translate('weight_percentage'),
            value: '${controller.weightRx.value}%',
            icon: Symbols.percent,
            isEditable: true,
            onTap: () => controller.editTextInput(context, controller: controller.weightTX, title: 'weight', isNumeric: true, rxValue: controller.weightRx),
          ),
        ),
      ],
    );
  }

  // --- Section 2: Lists ---

  Widget _buildMobileStudentList() {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: controller.listStudent.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final student = controller.listStudent[index];
        final markData = controller.studentMarksStatus[student.id] ?? {};
        final currentScore = markData['score'];
        final hasNote = (markData['note'] ?? '').isNotEmpty;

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
                      student.name ?? AppHelper.translate('unknown'),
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
                children: [
                  Text(
                    '${AppHelper.translate('score')}:',
                    style: TextStyle(color: _subtleText, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      initialValue: currentScore?.toString() ?? '',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        hintText: '0 - ${controller.maxScoreTX.text}',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onChanged: (val) => controller.updateStudentScore(student.id!, val),
                    ),
                  ),
                ],
              ),
            ],
          ),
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
            1: FlexColumnWidth(3), // Name
            2: FixedColumnWidth(150), // Score Input
            3: FixedColumnWidth(80), // Note
          },
          children: [
            TableRow(
              decoration: BoxDecoration(color: _isDark ? Colors.white.withOpacity(0.02) : Colors.grey[50]),
              children: [
                _tableHeader('#', align: TextAlign.center),
                _tableHeader(AppHelper.translate('student_name')),
                _tableHeader(AppHelper.translate('score'), align: TextAlign.center),
                _tableHeader(AppHelper.translate('note'), align: TextAlign.center),
              ],
            ),
            ...controller.listStudent.asMap().entries.map((entry) {
              final index = entry.key;
              final student = entry.value;
              final markData = controller.studentMarksStatus[student.id] ?? {};
              final currentScore = markData['score'];
              final hasNote = (markData['note'] ?? '').isNotEmpty;

              return TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      "${index + 1}",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _subtleText),
                    ),
                  ),
                  Text(student.name ?? '', style: const TextStyle(fontWeight: FontWeight.w500)),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    child: TextFormField(
                      initialValue: currentScore?.toString() ?? '',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        hintText: '-',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onChanged: (val) => controller.updateStudentScore(student.id!, val),
                    ),
                  ),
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

  void _editStudentNote(UserModel student) {
    controller.singleNoteTX.text = controller.studentMarksStatus[student.id]?['note'] ?? '';
    AppModal.show(
      context: context,
      builder: (dialogContext) => controller.inputSheet(
        title: AppHelper.translate('student_note').toTitleCase(),
        controller: controller.singleNoteTX,
        onSubmit: () {
          controller.updateStudentNote(context, student.id, controller.singleNoteTX.text);
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  void _showMarkTypeSelection(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        padding: const EdgeInsets.only(top: 12, left: 24, right: 24, bottom: 24),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Clean Drag Handle
            Container(
              width: 48,
              height: 4,
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                color: _dividerColor.withOpacity(0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Title
            Text(
              AppHelper.translate('select_mark_type').toTitleCase(),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface),
            ),
            const SizedBox(height: 24),

            // Scrollable Options List
            Flexible(
              child: Obx(
                () => SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: MarkType.values.map((type) {
                      final isSelected = controller.selectedMarkType.value == type;
                      final typeStr = StudentMarksModel.markTypeString(type);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          onTap: () {
                            controller.selectedMarkType.value = type;
                            Navigator.pop(sheetContext);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            decoration: BoxDecoration(
                              color: isSelected ? _primaryColor.withOpacity(0.08) : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? _primaryColor.withOpacity(0.5) : _dividerColor.withOpacity(0.3),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                // Custom Selected Indicator
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: isSelected ? _primaryColor : _dividerColor.withOpacity(0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Symbols.check,
                                    size: 16,
                                    color: isSelected ? Colors.white : Colors.transparent,
                                    weight: 700,
                                  ),
                                ),
                                const SizedBox(width: 16),

                                // Label
                                Expanded(
                                  child: Text(
                                    typeStr != null ? AppHelper.translate(typeStr).toTitleCase() : '-',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                      color: isSelected ? _primaryColor : Theme.of(context).colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
