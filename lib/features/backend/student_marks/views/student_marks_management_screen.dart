// student_marks_management_screen.dart
import 'dart:math' as math;

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/user/user_model.dart';

import 'package:skulhub/shared_components/backend/widget/custom_floating_menu_button.dart';
import 'package:skulhub/shared_components/backend/widget/classroom_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/subject_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/student_marks_management_controller.dart';

class StudentMarksManagementScreen extends StatefulWidget {
  const StudentMarksManagementScreen({super.key});

  @override
  State<StudentMarksManagementScreen> createState() => _StudentMarksManagementScreenState();
}

class _StudentMarksManagementScreenState extends State<StudentMarksManagementScreen> with TickerProviderStateMixin {
  late final StudentMarksManagementController controller;

  // Modern Soft Color Palette diselaraskan dengan Report Screen
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _warningSoft = const Color(0xFFF6C23E);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _infoSoft = const Color(0xFF8B5CF6);
  final Color _borderColor = const Color(0xFFE8EEF5);

  // FAB Variables
  late final AnimationController _fabController;
  final ValueNotifier<bool> isFabVisible = ValueNotifier(true);

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentMarksManagementController());
    _fabController = AnimationController(duration: const Duration(milliseconds: 500), vsync: this);
  }

  @override
  void dispose() {
    _fabController.dispose();
    isFabVisible.dispose();
    Get.delete<StudentMarksManagementController>();
    super.dispose();
  }

  Color _getPercentColor(double percent) {
    if (percent >= 80) return _successSoft;
    if (percent >= 60) return _warningSoft;
    return _dangerSoft;
  }

  List<BoxShadow> get _softShadow => [
    BoxShadow(
      color: Colors.black.withOpacity(Theme.of(context).brightness == Brightness.dark ? 0.25 : 0.04),
      blurRadius: 20,
      spreadRadius: 0,
      offset: const Offset(0, 4),
    ),
  ];

  // ==========================================
  // FILTERS & SELECTION MANAGEMENT (MODULAR)
  // ==========================================
  Future<void> _pickDateRange(BuildContext context) async {
    final initial = controller.selectedDateRange.value ?? drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now());
    drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: initial,
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );
    if (pickDateRange != null) {
      controller.selectedDateRange.value = pickDateRange;
      controller.fetchData();
    }
  }

  void _openClassroomSelection() {
    ClassroomSelectBottomSheet.show(
      context,
      classrooms: controller.listClassroom,
      selectedClassroom: controller.selectedClassroom.value,
      onClassroomSelected: (classroom) => controller.onClassroomChanged(classroom),
    );
  }

  void _openSubjectSelection() {
    if (controller.selectedClassroom.value == null) {
      AppSnackbar.error(context, AppHelper.translate('please_select_class_first').toSentenceCase());
      return;
    }
    SubjectSelectBottomSheet.show(
      context,
      subjects: controller.listSubject,
      selectedSubject: controller.selectedSubject.value,
      onSubjectSelected: (subject) => controller.onSubjectChanged(subject),
    );
  }

  String _getDateRangeText() {
    final range = controller.selectedDateRange.value;
    if (range == null) return AppHelper.translate('all_time').toSentenceCase();
    return "${DateFormat('dd MMM').format(range.start)} - ${DateFormat('dd MMM yyyy').format(range.end)}";
  }

  // ==========================================
  // DIRECT USER-FRIENDLY SINGLE EDIT DIALOG
  // ==========================================
  void _openDirectEditScoreModal(UserModel student, StudentMarksModel mark, dynamic currentScore, String? currentNote) {
    final theme = Theme.of(context);
    final scoreController = TextEditingController(text: currentScore?.toString() ?? '');
    final noteController = TextEditingController(text: currentNote ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: theme.cardColor,
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(24),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ImageWidget(imageUrl: student.image, height: 36, width: 36, borderRadius: 20, initial: AppHelper.getInitials(student.name), bgColor: AppHelper.getBgImageColor(student.id)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? '',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            "${mark.title} (Max: ${mark.maxScore.toInt()})",
                            style: TextStyle(fontSize: 11, color: theme.disabledColor),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  AppHelper.translate("score_caps"),
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: theme.disabledColor),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: scoreController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    hintText: "Enter student score",
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return "Score cannot be empty";
                    final val = double.tryParse(value);
                    if (val == null) return "Invalid number";
                    if (val < 0 || val > mark.maxScore) return "Range: 0 - ${mark.maxScore.toInt()}";
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  "TEACHER'S NOTE",
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: theme.disabledColor),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: noteController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: "Optional notes...",
                    contentPadding: const EdgeInsets.all(12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        AppHelper.translate("cancel"),
                        style: TextStyle(color: theme.disabledColor, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primarySoft,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        Navigator.pop(context);

                        double parsedScore = double.parse(scoreController.text);
                        Map<String, dynamic> updatedMarksData = Map<String, dynamic>.from(mark.marksData ?? {});
                        updatedMarksData[student.id!] = {
                          'score': parsedScore,
                          'note': noteController.text.trim(),
                        };

                        try {
                          await controller.marksRef.doc(mark.id).update({'marks_data': updatedMarksData});
                          controller.fetchData();
                          AppSnackbar.success(context, "Score updated successfully!");
                        } catch (e) {
                          AppSnackbar.error(context, "Failed to update score.");
                        }
                      },
                      child: Text(
                        AppHelper.translate("save_changes"),
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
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
  }

  // ==========================================
  // CALCULATION & RECORD MODALS
  // ==========================================
  void _showCalculationFormulaModal(UserModel student) {
    List<Widget> breakdownWidgets = [];
    double totalWeightedScore = 0.0;
    double totalWeightAttempted = 0.0;

    for (var mark in controller.listData) {
      final markData = mark.marksData?[student.id];
      final score = markData?['score'];

      if (score != null) {
        double s = (score as num).toDouble();
        double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
        double w = mark.weight;

        double weightedPortion = (s / max) * w;
        totalWeightedScore += weightedPortion;
        totalWeightAttempted += w;

        breakdownWidgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Text(mark.title ?? AppHelper.translate('assessment'), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    "(${s.toStringAsFixed(1)} / ${max.toInt()}) × ${w.toInt()}%",
                    style: TextStyle(fontFamily: 'monospace', color: Theme.of(context).disabledColor, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    weightedPortion.toStringAsFixed(2),
                    style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: Colors.blue),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ),
        );
      }
    }

    double finalAverage = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100 : 0.0;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(4)),
                ),
              ),
              Row(
                children: [
                  Icon(Remix.calculator_line, color: _primarySoft, size: 22),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('calculation_breakdown'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                "${AppHelper.translate('student_name')}: ${student.name}",
                style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 24),

              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), boxShadow: _softShadow),
                  child: ListView(
                    children: [
                      Text(
                        AppHelper.translate('step_1_weighted_scores').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor, letterSpacing: 1),
                      ),
                      const SizedBox(height: 12),
                      ...breakdownWidgets,
                      Divider(height: 32, color: Theme.of(context).dividerColor.withOpacity(0.1)),

                      Text(
                        AppHelper.translate('step_2_totals').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor, letterSpacing: 1),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("${AppHelper.translate('total_weight_attempted')}:", style: const TextStyle(fontSize: 13)),
                          Text(
                            "${totalWeightAttempted.toStringAsFixed(1)}%",
                            style: const TextStyle(fontWeight: FontWeight.w500, fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("${AppHelper.translate('total_weighted_score')}:", style: const TextStyle(fontSize: 13)),
                          Text(
                            totalWeightedScore.toStringAsFixed(2),
                            style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.blue, fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                      Divider(height: 32, color: Theme.of(context).dividerColor.withOpacity(0.1)),

                      Text(
                        AppHelper.translate('final_average').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor, letterSpacing: 1),
                      ),
                      const SizedBox(height: 8),
                      Text(AppHelper.translate('total_weighted_score_formula'), style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            finalAverage.toStringAsFixed(1),
                            style: TextStyle(fontSize: 36, fontWeight: FontWeight.w500, color: _getPercentColor(finalAverage), height: 1),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6, left: 4),
                            child: Text(
                              "%",
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(onPressed: () => Navigator.pop(context), child: Text(AppHelper.translate('got_it_close'))),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMobileAssessmentsListModal() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(4)),
                ),
              ),
              Row(
                children: [
                  Icon(EvaIcons.fileOutline, color: _primarySoft, size: 22),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('assessment_records'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 4),
              Text(AppHelper.translate('select_a_record_to_view_details'), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13)),
              const SizedBox(height: 20),
              Expanded(
                child: controller.listData.isEmpty
                    ? Center(
                        child: Text(AppHelper.translate('no_records_found'), style: TextStyle(color: Theme.of(context).disabledColor)),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        physics: const BouncingScrollPhysics(),
                        itemCount: controller.listData.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final mark = controller.listData[index];
                          return InkWell(
                            onTap: () {
                              Navigator.pop(context);
                              _showMarkDetailsModal(mark);
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), boxShadow: _softShadow),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), shape: BoxShape.circle),
                                    child: Icon(Remix.file_text_line, color: _primarySoft, size: 20),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          mark.title ?? '-',
                                          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Text(
                                              mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-',
                                              style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                                              child: Text(
                                                AppHelper.translate(StudentMarksModel.markTypeString(mark.markType) ?? 'mark').toUpperCase(),
                                                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: _primarySoft),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Remix.arrow_right_s_line, color: Theme.of(context).disabledColor),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMarkDetailsModal(StudentMarksModel mark) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(4)),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(50)),
                          child: Text(
                            AppHelper.translate(StudentMarksModel.markTypeString(mark.markType) ?? 'mark').toUpperCase(),
                            style: TextStyle(color: _primarySoft, fontSize: 10, fontWeight: FontWeight.w500),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(mark.title ?? AppHelper.translate('assessment_details'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(20), boxShadow: _softShadow),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _infoItem(EvaIcons.calendarOutline, AppHelper.translate('date'), mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-')),
                        Expanded(child: _infoItem(EvaIcons.percentOutline, AppHelper.translate('weight'), '${mark.weight}%')),
                        Expanded(child: _infoItem(EvaIcons.awardOutline, AppHelper.translate('maximum_score'), '${mark.maxScore.toInt()}')),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.1)),
                    ),
                    Row(
                      children: [
                        Expanded(child: _infoItem(EvaIcons.pieChartOutline, AppHelper.translate('average'), controller.getAverageScore(mark).toStringAsFixed(1), color: Colors.blue)),
                        Expanded(child: _infoItem(EvaIcons.arrowUpwardOutline, AppHelper.translate('highest'), controller.getHighestScore(mark).toStringAsFixed(1), color: Colors.green)),
                        Expanded(child: _infoItem(EvaIcons.arrowDownwardOutline, AppHelper.translate('lowest'), controller.getLowestScore(mark).toStringAsFixed(1), color: Colors.orange)),
                      ],
                    ),
                  ],
                ),
              ),
              if ((mark.description ?? '').isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  AppHelper.translate('description'),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
                ),
                const SizedBox(height: 8),
                Text(mark.description!, style: const TextStyle(fontSize: 13, height: 1.5)),
              ],
              const SizedBox(height: 32),

              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        _confirmDelete(mark);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(color: _dangerSoft.withOpacity(0.08), borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Remix.delete_bin_line, size: 15, color: _dangerSoft),
                            const SizedBox(width: 8),
                            Text(
                              AppHelper.translate('delete'),
                              style: TextStyle(color: _dangerSoft, fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        controller.navigateToForm(context, mark: mark);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(color: _primarySoft, borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Remix.edit_line, size: 15, color: Colors.white),
                            const SizedBox(width: 8),
                            Text(
                              AppHelper.translate('edit'),
                              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMobileStudentDetailsModal(UserModel student, double totalWeightedScore, double totalWeightAttempted, double averagePercent) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ImageWidget(imageUrl: student.image, bgColor: AppHelper.getBgImageColor(student.id), initial: AppHelper.getInitials(student.name), initialFontSize: 11, borderRadius: 40, width: 40, height: 40),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? AppHelper.translate('unknown'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppHelper.translate('student_records'),
                            style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), boxShadow: _softShadow),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('total_marks'),
                              style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Colors.blue),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 40, color: Theme.of(context).dividerColor.withOpacity(0.2)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('average'),
                              style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              totalWeightAttempted > 0 ? "${averagePercent.toStringAsFixed(1)}%" : '-',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: totalWeightAttempted > 0 ? _getPercentColor(averagePercent) : Theme.of(context).disabledColor),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: totalWeightAttempted > 0 ? () => _showCalculationFormulaModal(student) : null,
                        icon: const Icon(Remix.calculator_line),
                        color: _primarySoft,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    physics: const BouncingScrollPhysics(),
                    itemCount: controller.listData.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final mark = controller.listData[index];
                      final markData = mark.marksData?[student.id];
                      final score = markData?['score'];
                      final note = markData?['note'];

                      return InkWell(
                        onTap: () => _openDirectEditScoreModal(student, mark, score, note?.toString()),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3)),
                          ),
                          child: Column(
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
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(color: _primarySoft.withOpacity(0.12), borderRadius: BorderRadius.circular(4)),
                                          child: Text(
                                            AppHelper.translate(StudentMarksModel.markTypeString(mark.markType) ?? 'mark').toUpperCase(),
                                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: _primarySoft, letterSpacing: 0.5),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(mark.title ?? '-', style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
                                        const SizedBox(height: 4),
                                        Text(
                                          mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-',
                                          style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      if (score != null)
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              score.toString(),
                                              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500, color: _getPercentColor((score / mark.maxScore) * 100), height: 1),
                                            ),
                                            Padding(
                                              padding: const EdgeInsets.only(bottom: 2, left: 2),
                                              child: Text("/ ${mark.maxScore.toInt()}", style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)),
                                            ),
                                          ],
                                        )
                                      else
                                        Text(
                                          "-",
                                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
                                        ),
                                      const SizedBox(height: 6),
                                      Text(
                                        "${AppHelper.translate('weight')}: ${mark.weight.toInt()}%",
                                        style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              if (note != null && note.toString().trim().isNotEmpty) ...[
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondary.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                                    child: Text(
                                      note.toString(),
                                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface, fontStyle: FontStyle.italic),
                                    ),
                                  ),
                                ),
                              ],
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
        },
      ),
    );
  }

  Widget _infoItem(IconData icon, String label, String value, {Color? color}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color ?? Theme.of(context).disabledColor),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14, color: color ?? Theme.of(context).colorScheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _confirmDelete(StudentMarksModel mark) {
    AppDialog.show(
      context: context,
      title: AppHelper.translate('delete'),
      content: AppHelper.translate('are_you_sure_want_to_delete_this_data'),
      onConfirm: () => controller.deleteMark(context, mark.id!),
    );
  }

  // ==========================================
  // WIDGET: EXPORT BUTTON
  // ==========================================
  Widget _buildExportButton({required bool isDesktop}) {
    return Obx(() {
      final isExporting = controller.isExporting.value;
      return InkWell(
        onTap: isExporting ? null : () => controller.exportToExcel(context),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: _successSoft.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _successSoft.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isExporting)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: LoadingAnimationWidget(),
                )
              else
                Icon(Remix.file_excel_2_line, size: 14, color: _successSoft),
              const SizedBox(width: 6),
              Text(
                isExporting ? "Exporting..." : (isDesktop ? "Export Excel" : "Export"),
                style: TextStyle(color: _successSoft, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    });
  }

  // ==========================================
  // VIEW INTERFACE CONTROLLERS & HOOKS
  // ==========================================
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);
    final role = controller.user.value?.role;
    final isAuthorized = role == 'admin' || role == 'teacher';

    if (!isAuthorized) {
      return Scaffold(
        backgroundColor: isMobile ? theme.scaffoldBackgroundColor : theme.cardColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Remix.lock_password_line, size: 64, color: theme.colorScheme.error.withOpacity(0.5)),
              const SizedBox(height: 16),
              Text(AppHelper.translate('access_denied'), style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Text(
                AppHelper.translate('no_permission_to_view_marks'),
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.6)),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: isMobile ? _floatingButton() : null,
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
            child: isMobile ? _buildMobileView(theme) : _buildDesktopView(theme, BoxConstraints(maxWidth: MediaQuery.of(context).size.width)),
          ),
        ),
      ),
    );
  }

  Widget _floatingButton() {
    return CustomFloatingMenuButton(
      animationController: _fabController,
      isVisible: isFabVisible,
      items: [
        FloatingMenuItem(
          icon: const Icon(EvaIcons.fileOutline),
          label: Text(AppHelper.translate('assessment_records'), style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
          onTap: () => _showMobileAssessmentsListModal(),
        ),
        FloatingMenuItem(
          icon: const Icon(EvaIcons.plus),
          label: Text(AppHelper.translate('add_mark'), style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
          onTap: () => controller.navigateToForm(context),
        ),
      ],
    );
  }

  Widget _buildDesktopHeader(ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("student_marks_management"),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 2),
              Text(AppHelper.translate("manage_view_student_exam_logs"), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Row(
          children: [
            Obx(() => _buildFilterChip(hint: controller.selectedClassroom.value?.name ?? AppHelper.translate('class').toSentenceCase(), icon: Remix.building_2_line, isActive: controller.selectedClassroom.value != null, onTap: _openClassroomSelection)),
            const SizedBox(width: 8),
            Obx(() => _buildFilterChip(hint: controller.selectedSubject.value?.name ?? AppHelper.translate('subject').toSentenceCase(), icon: Remix.book_3_line, isActive: controller.selectedSubject.value != null, onTap: _openSubjectSelection)),
            const SizedBox(width: 8),
            Obx(() => _buildFilterChip(hint: _getDateRangeText(), icon: Remix.calendar_line, isActive: true, onTap: () => _pickDateRange(context), hideChevron: true)),
            const SizedBox(width: 12),
            Obx(() {
              // Menampilkan tombol Export di Desktop hanya bila data sudah ada dan tidak sedang loading
              bool canExport = controller.listData.isNotEmpty && controller.listStudent.isNotEmpty && !controller.isLoading.value;
              if (!canExport) return const SizedBox.shrink();
              return Row(
                children: [
                  _buildExportButton(isDesktop: true),
                  const SizedBox(width: 12),
                ],
              );
            }),
            InkWell(
              onTap: () => controller.navigateToForm(context),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: _primarySoft,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [BoxShadow(color: _primarySoft.withOpacity(0.3), blurRadius: 6, offset: const Offset(0, 2))],
                ),
                child: Row(
                  children: [
                    const Icon(Remix.add_line, size: 14, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(
                      AppHelper.translate("add_mark"),
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileHeader(ThemeData theme) {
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
                    AppHelper.translate("student_marks"),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                  ),
                  const SizedBox(height: 2),
                  Text(AppHelper.translate("track_student_records_trends"), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
                ],
              ),
            ),
            Obx(() {
              // Menampilkan tombol Export di Mobile persis sejajar dengan Text Header di atas
              bool canExport = controller.listData.isNotEmpty && controller.listStudent.isNotEmpty && !controller.isLoading.value;
              if (!canExport) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: _buildExportButton(isDesktop: false),
              );
            }),
          ],
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              Obx(() => _buildFilterChip(hint: controller.selectedClassroom.value?.name ?? AppHelper.translate('class'), icon: Remix.building_2_line, isActive: controller.selectedClassroom.value != null, onTap: _openClassroomSelection)),
              const SizedBox(width: 8),
              Obx(() => _buildFilterChip(hint: controller.selectedSubject.value?.name ?? AppHelper.translate('subject'), icon: Remix.book_3_line, isActive: controller.selectedSubject.value != null, onTap: _openSubjectSelection)),
              const SizedBox(width: 8),
              Obx(() => _buildFilterChip(hint: _getDateRangeText(), icon: Remix.calendar_line, isActive: true, onTap: () => _pickDateRange(context), hideChevron: true)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip({required String hint, required IconData icon, required bool isActive, required VoidCallback onTap, bool hideChevron = false}) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isActive ? _primarySoft.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isActive ? _primarySoft.withOpacity(0.2) : theme.dividerColor.withOpacity(0.06)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: isActive ? _primarySoft : theme.disabledColor),
            const SizedBox(width: 6),
            Text(hint, style: TextStyle(fontSize: 11, color: isActive ? _primarySoft : theme.colorScheme.onSurface)),
            if (!hideChevron) ...[const SizedBox(width: 4), Icon(Remix.arrow_down_s_line, size: 12, color: theme.disabledColor)],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // REDESAIN PROPORSIONAL STATISTICS SECTION
  // ==========================================
  Widget _buildStatisticsSection(bool isMobile) {
    return Obx(() {
      int safe = 0, warning = 0, critical = 0;
      double sumAvg = 0;
      double highest = 0;
      double lowest = 0;

      if (controller.listData.isNotEmpty) {
        lowest = controller.listData.first.maxScore;
        for (var mark in controller.listData) {
          double avg = controller.getAverageScore(mark);
          double hi = controller.getHighestScore(mark);
          double lo = controller.getLowestScore(mark);

          sumAvg += avg;
          if (hi > highest) highest = hi;
          if (lo < lowest) lowest = lo;

          for (var student in controller.listStudent) {
            final score = mark.marksData?[student.id]?['score'];
            if (score != null) {
              double p = (score / mark.maxScore) * 100;
              if (p >= 80)
                safe++;
              else if (p >= 60)
                warning++;
              else
                critical++;
            }
          }
        }
      }

      double finalClassAvg = controller.listData.isNotEmpty ? (sumAvg / controller.listData.length) : 0;

      final donutChartWidget = Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: _buildDonutChartContent(finalClassAvg, safe, warning, critical),
        ),
      );

      final statsGrid = StaggeredGrid.count(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        children: [
          _buildModernStatCard("Total Assessment", controller.listData.length.toString(), Remix.file_list_3_line, _primarySoft, isMobile),
          _buildModernStatCard("Highest Recorded", controller.listData.isNotEmpty ? highest.toStringAsFixed(1) : '-', Remix.arrow_up_circle_line, _successSoft, isMobile),
          _buildModernStatCard("Lowest Recorded", controller.listData.isNotEmpty ? lowest.toStringAsFixed(1) : '-', Remix.arrow_down_circle_line, _dangerSoft, isMobile),
        ],
      );

      if (isMobile) return Column(children: [donutChartWidget, const SizedBox(height: 12), statsGrid]);

      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 4, child: donutChartWidget),
            const SizedBox(width: 16),
            Expanded(flex: 6, child: statsGrid),
          ],
        ),
      );
    });
  }

  List<Widget> _buildDonutChartContent(double finalClassAvg, int safe, int warning, int critical) {
    return [
      Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 70,
            height: 70,
            child: CustomPaint(
              painter: _SimpleDistributionPainter(safe: safe, warning: warning, critical: critical, cSafe: _successSoft, cWarning: _warningSoft, cCritical: _dangerSoft),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "${finalClassAvg.toStringAsFixed(0)}",
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: _primarySoft),
              ),
              Text(AppHelper.translate("class_avg"), style: TextStyle(fontSize: 8, color: Theme.of(context).disabledColor)),
            ],
          ),
        ],
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(AppHelper.translate("score_distribution"), style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _buildChartLegend("Pass ($safe)", _successSoft),
                _buildChartLegend("Alert ($warning)", _warningSoft),
                _buildChartLegend("Fail ($critical)", _dangerSoft),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  Widget _buildChartLegend(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 10)),
      ],
    );
  }

  Widget _buildModernStatCard(String label, String value, IconData icon, Color color, bool isMobile) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color, size: 15),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14, color: color),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 9, color: theme.disabledColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // DESKTOP LAYOUT (Tabular Grid Matrix)
  // ==========================================
  Widget _buildDesktopView(ThemeData theme, BoxConstraints constraints) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(24, 16, 24, 0), child: _buildDesktopHeader(theme)),
        Padding(padding: const EdgeInsets.fromLTRB(24, 16, 24, 12), child: _buildStatisticsSection(false)),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: _buildModernDataGrid(constraints, theme),
          ),
        ),
      ],
    );
  }

  Widget _buildModernDataGrid(BoxConstraints constraints, ThemeData theme) {
    return Obx(() {
      if (controller.firstLoading.value || controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
      if (controller.selectedClassroom.value == null || controller.selectedSubject.value == null) return _buildEmptyState(AppHelper.translate('please_select_class_and_subject_first').toSentenceCase(), Remix.book_3_line);
      if (controller.listStudent.isEmpty) return _buildEmptyState("No Students Found", Remix.user_unfollow_line);

      double minNeededWidth = 540 + (controller.listData.length * 100);
      double targetWidth = math.max(constraints.maxWidth, minNeededWidth);

      return Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: targetWidth,
              child: Column(
                children: [
                  // HEADER ROW
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                      border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.08))),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 40,
                          child: Center(
                            child: Text(
                              '#',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 180,
                          child: Text(
                            AppHelper.translate('student_name').toUpperCase(),
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor, letterSpacing: 0.8),
                          ),
                        ),
                        SizedBox(
                          width: 60,
                          child: Center(
                            child: Text(
                              '%',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 60,
                          child: Center(
                            child: Text(
                              AppHelper.translate("total_caps"),
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 80,
                          child: Center(
                            child: Text(
                              AppHelper.translate("trend_label"),
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.disabledColor, letterSpacing: 0.8),
                            ),
                          ),
                        ),

                        ...controller.listData.map((mark) {
                          return SizedBox(
                            width: 100,
                            child: Center(
                              child: InkWell(
                                onTap: () => _showMarkDetailsModal(mark),
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.all(4.0),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        mark.title ?? '-',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11, color: _primarySoft),
                                      ),
                                      Text(
                                        AppHelper.translate("weight_max_format", args: [mark.weight.toInt().toString(), mark.maxScore.toInt().toString()]),
                                        style: TextStyle(fontSize: 8, color: theme.disabledColor),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ],
                    ),
                  ),

                  // BODY ROWS
                  Expanded(
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      physics: const BouncingScrollPhysics(),
                      itemCount: controller.listStudent.length,
                      separatorBuilder: (_, __) => Divider(height: 1, color: theme.dividerColor.withOpacity(0.06)),
                      itemBuilder: (context, index) {
                        final student = controller.listStudent[index];

                        double totalWeightedScore = 0.0;
                        double totalWeightAttempted = 0.0;
                        List<double> trendPoints = [];

                        for (var mark in controller.listData) {
                          final score = mark.marksData?[student.id]?['score'];
                          if (score != null) {
                            double s = (score as num).toDouble();
                            double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
                            totalWeightedScore += (s / max) * mark.weight;
                            totalWeightAttempted += mark.weight;
                          }
                          if (totalWeightAttempted > 0) {
                            trendPoints.add((totalWeightedScore / totalWeightAttempted) * 100);
                          }
                        }

                        double averagePercent = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100 : 0.0;
                        final trendColor = _getPercentColor(averagePercent);

                        return Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 40,
                                child: Center(
                                  child: Text('${index + 1}', style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 180,
                                child: Row(
                                  children: [
                                    ImageWidget(imageUrl: student.image, initialFontSize: 9, bgColor: AppHelper.getBgImageColor(student.id ?? ''), initial: AppHelper.getInitials(student.name), height: 26, width: 26, borderRadius: 20),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        student.name ?? '',
                                        style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 60,
                                child: InkWell(
                                  onTap: totalWeightAttempted > 0 ? () => _showCalculationFormulaModal(student) : null,
                                  child: Center(
                                    child: _CompactPercentageBadge(percent: averagePercent, color: trendColor),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 60,
                                child: InkWell(
                                  onTap: totalWeightAttempted > 0 ? () => _showCalculationFormulaModal(student) : null,
                                  child: Center(
                                    child: Text(
                                      totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _primarySoft),
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                width: 80,
                                height: 24,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                child: CustomPaint(
                                  painter: _ScoreTrendLinePainter(dataPoints: trendPoints.isNotEmpty ? trendPoints : [0.0], color: trendColor),
                                ),
                              ),

                              ...controller.listData.map((mark) {
                                final markData = mark.marksData?[student.id];
                                final score = markData?['score'];
                                final note = markData?['note']?.toString();

                                return SizedBox(
                                  width: 100,
                                  child: Center(
                                    child: InkWell(
                                      onTap: () => _openDirectEditScoreModal(student, mark, score, note),
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: score != null ? BoxDecoration(color: _getPercentColor((score / mark.maxScore) * 100).withOpacity(0.08), borderRadius: BorderRadius.circular(6)) : null,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              score?.toString() ?? '-',
                                              style: TextStyle(fontSize: 12, fontWeight: score != null ? FontWeight.w500 : FontWeight.w400, color: score != null ? _getPercentColor((score / mark.maxScore) * 100) : theme.disabledColor),
                                            ),
                                            if (note != null && note.trim().isNotEmpty) ...[
                                              const SizedBox(width: 4),
                                              Icon(Remix.chat_4_fill, size: 9, color: _getPercentColor((score! / mark.maxScore) * 100)),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ],
                          ),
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
    });
  }

  // ==========================================
  // MOBILE VIEW (ALL SCROLLABLE)
  // ==========================================
  Widget _buildMobileView(ThemeData theme) {
    return NotificationListener<UserScrollNotification>(
      onNotification: (notification) {
        if (notification.direction == ScrollDirection.reverse) {
          if (isFabVisible.value) isFabVisible.value = false;
        } else if (notification.direction == ScrollDirection.forward) {
          if (!isFabVisible.value) isFabVisible.value = true;
        }
        return false;
      },
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMobileHeader(theme),
                  const SizedBox(height: 20),
                  _buildStatisticsSection(true),
                ],
              ),
            ),
          ),
          _buildMobileStudentCardList(),
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }

  Widget _buildMobileStudentCardList() {
    return Obx(() {
      if (controller.isLoading.value)
        return const SliverToBoxAdapter(
          child: Center(
            child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
          ),
        );
      if (controller.listStudent.isEmpty) return SliverToBoxAdapter(child: _buildEmptyState("No Data Available", Remix.inbox_line));

      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        sliver: SliverList.separated(
          itemCount: controller.listStudent.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final student = controller.listStudent[i];
            double totalWeightedScore = 0.0;
            double totalWeightAttempted = 0.0;
            List<double> trendPoints = [];

            for (var mark in controller.listData) {
              final score = mark.marksData?[student.id]?['score'];
              if (score != null) {
                totalWeightedScore += (score / mark.maxScore) * mark.weight;
                totalWeightAttempted += mark.weight;
              }
              if (totalWeightAttempted > 0) trendPoints.add((totalWeightedScore / totalWeightAttempted) * 100);
            }

            double averagePercent = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100 : 0.0;
            final trendColor = _getPercentColor(averagePercent);

            return InkWell(
              onTap: () => _showMobileStudentDetailsModal(student, totalWeightedScore, totalWeightAttempted, averagePercent),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: _primarySoft.withOpacity(0.1),
                      radius: 16,
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(color: _primarySoft, fontWeight: FontWeight.w500, fontSize: 11),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? '-',
                            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text(AppHelper.translate("trend_label"), style: TextStyle(fontSize: 8, color: Theme.of(context).disabledColor)),
                              const SizedBox(width: 6),
                              SizedBox(
                                width: 44,
                                height: 12,
                                child: CustomPaint(
                                  painter: _ScoreTrendLinePainter(dataPoints: trendPoints.isNotEmpty ? trendPoints : [0.0], color: trendColor),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    _CompactPercentageBadge(percent: averagePercent, color: trendColor),
                  ],
                ),
              ),
            );
          },
        ),
      );
    });
  }

  Widget _buildEmptyState(String msg, IconData icon) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(height: 40),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: _primarySoft.withOpacity(0.05), shape: BoxShape.circle),
          child: Icon(icon, size: 36, color: _primarySoft.withOpacity(0.5)),
        ),
        const SizedBox(height: 12),
        Text(
          msg,
          style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    ),
  );
}

// ==========================================
// PAINTERS & SUPPORT OBJECTS (OUTSIDE STATE)
// ==========================================
class _CompactPercentageBadge extends StatelessWidget {
  final double percent;
  final Color color;
  const _CompactPercentageBadge({required this.percent, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(
        "${percent.toStringAsFixed(0)}%",
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: color),
      ),
    );
  }
}

class _SimpleDistributionPainter extends CustomPainter {
  final int safe, warning, critical;
  final Color cSafe, cWarning, cCritical;
  _SimpleDistributionPainter({required this.safe, required this.warning, required this.critical, required this.cSafe, required this.cWarning, required this.cCritical});

  @override
  void paint(Canvas canvas, Size size) {
    double total = (safe + warning + critical).toDouble();
    Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.0
      ..strokeCap = StrokeCap.round;
    Rect rect = Rect.fromLTWH(0, 0, size.width, size.height);

    if (total == 0) {
      paint.color = Colors.grey.withOpacity(0.1);
      canvas.drawArc(rect, 0, 2 * math.pi, false, paint);
      return;
    }
    double startAngle = -math.pi / 2;
    const double gap = 0.08;

    void drawSegment(int value, Color color) {
      if (value > 0) {
        paint.color = color;
        double sweepAngle = (value / total) * (2 * math.pi) - (gap * 2);
        if (sweepAngle < 0.1) sweepAngle = 0.1;
        canvas.drawArc(rect, startAngle + gap, sweepAngle, false, paint);
        startAngle += sweepAngle + (gap * 2);
      }
    }

    drawSegment(safe, cSafe);
    drawSegment(warning, cWarning);
    drawSegment(critical, cCritical);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _ScoreTrendLinePainter extends CustomPainter {
  final List<double> dataPoints;
  final Color color;
  _ScoreTrendLinePainter({required this.dataPoints, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (dataPoints.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path();
    final dx = size.width / (dataPoints.length > 1 ? dataPoints.length - 1 : 1);

    for (int i = 0; i < dataPoints.length; i++) {
      final x = i * dx;
      final y = size.height - ((dataPoints[i] / 100.0).clamp(0.0, 1.0) * size.height);
      if (i == 0)
        path.moveTo(x, y);
      else
        path.lineTo(x, y);
    }
    canvas.drawPath(path, paint);

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withOpacity(0.2), color.withOpacity(0.0)]).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
