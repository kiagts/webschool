// student_marks_management_screen.dart
import 'dart:math' as math;

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/classroom_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/custom_floating_menu_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/subject_select_bottom_sheet.dart';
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
  final TextEditingController _searchController = TextEditingController();

  final Color _primarySoft = const Color(0xFF3B82F6);
  final Color _successSoft = const Color(0xFF10B981);
  final Color _warningSoft = const Color(0xFFF59E0B);
  final Color _dangerSoft = const Color(0xFFF43F5E);
  final Color _violetSoft = const Color(0xFF8B5CF6);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.06) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).hintColor;

  late final AnimationController _fabController;
  final ValueNotifier<bool> isFabVisible = ValueNotifier(true);

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentMarksManagementController());
    _fabController = AnimationController(duration: const Duration(milliseconds: 400), vsync: this);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _fabController.dispose();
    isFabVisible.dispose();
    if (Get.isRegistered<StudentMarksManagementController>()) {
      Get.delete<StudentMarksManagementController>();
    }
    super.dispose();
  }

  Color _getPercentColor(double percent) {
    if (percent >= 80) return _successSoft;
    if (percent >= 60) return _warningSoft;
    return _dangerSoft;
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final initial = controller.selectedDateRange.value ?? drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now());
    final drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return Row(
          children: [
            if (controller.selectedDateRange.value != null)
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop(null);
                  controller.selectedDateRange.value = null;
                  controller.fetchData();
                },
                child: const Text('Reset Tanggal', style: TextStyle(color: Colors.redAccent)),
              ),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppHelper.translate('close')),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(selectedDateRange),
              child: Text(
                AppHelper.translate('confirm'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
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

  // ===========================================================================
  // DIRECT SINGLE SCORE EDIT MODAL (Optimistic Instant Update)
  // ===========================================================================
  void _openDirectEditScoreModal(
    UserModel student,
    StudentMarksModel mark,
    dynamic currentScore,
    String? currentNote,
  ) {
    final theme = Theme.of(context);
    final scoreController = TextEditingController(text: currentScore?.toString() ?? '');
    final noteController = TextEditingController(text: currentNote ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (dialogCtx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        backgroundColor: theme.cardColor,
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(20),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ImageWidget(
                      imageUrl: student.image,
                      height: 36,
                      width: 36,
                      borderRadius: 18,
                      initial: AppHelper.getInitials(student.name),
                      bgColor: AppHelper.getBgImageColor(student.id),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? '',
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            "${mark.title} (Maks: ${mark.maxScore.toInt()} • Bobot: ${mark.weight.toInt()}%)",
                            style: TextStyle(fontSize: 11, color: _textSub),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  AppHelper.translate("score_caps"),
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _textSub),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: scoreController,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    hintText: "0 - ${mark.maxScore.toInt()} (Kosongkan untuk hapus nilai)",
                    hintStyle: TextStyle(fontSize: 12, color: _textSub),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return null;
                    final val = double.tryParse(value);
                    if (val == null) return "Masukkan angka yang valid";
                    if (val < 0 || val > mark.maxScore) {
                      return "Rentang nilai: 0 - ${mark.maxScore.toInt()}";
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  "CATATAN GURU (OPSIONAL)",
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _textSub),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: noteController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: "Tambahkan evaluasi atau umpan balik...",
                    hintStyle: TextStyle(fontSize: 12, color: _textSub),
                    contentPadding: const EdgeInsets.all(12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogCtx),
                      child: Text(
                        AppHelper.translate("cancel"),
                        style: TextStyle(color: _textSub, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primarySoft,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        Navigator.pop(dialogCtx);

                        final rawText = scoreController.text.trim();
                        final double? parsedScore = rawText.isEmpty ? null : double.parse(rawText);

                        final ok = await controller.updateSingleStudentScore(
                          mark: mark,
                          studentId: student.id!,
                          score: parsedScore,
                          note: noteController.text,
                        );

                        if (mounted) {
                          if (ok) {
                            AppSnackbar.success(context, "Nilai siswa berhasil diperbarui");
                          } else {
                            AppSnackbar.error(context, "Gagal memperbarui nilai");
                          }
                        }
                      },
                      child: Text(
                        AppHelper.translate("save_changes"),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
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

  // ===========================================================================
  // CALCULATION BREAKDOWN & ASSESSMENT DETAILS MODALS
  // ===========================================================================
  void _showCalculationFormulaModal(UserModel student) {
    final List<Widget> breakdownWidgets = [];
    double totalWeightedScore = 0.0;
    double totalWeightAttempted = 0.0;

    for (var mark in controller.listData) {
      final markData = mark.marksData?[student.id];
      final score = markData?['score'];

      if (score != null) {
        final double s = (score as num).toDouble();
        final double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
        final double w = mark.weight;

        final double weightedPortion = (s / max) * w;
        totalWeightedScore += weightedPortion;
        totalWeightAttempted += w;

        breakdownWidgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    mark.title ?? AppHelper.translate('assessment'),
                    style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12.5),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    "(${s.toStringAsFixed(1)}/${max.toInt()}) × ${w.toInt()}%",
                    style: TextStyle(fontFamily: 'monospace', color: _textSub, fontSize: 11.5),
                    textAlign: TextAlign.center,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    weightedPortion.toStringAsFixed(2),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                      color: _primarySoft,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ),
        );
      }
    }

    final double finalAverage = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100 : 0.0;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                children: [
                  Icon(Remix.calculator_line, color: _primarySoft, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate('calculation_breakdown'),
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                "${AppHelper.translate('student_name')}: ${student.name}",
                style: TextStyle(fontSize: 12, color: _textSub, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _borderColor),
                  ),
                  child: ListView(
                    children: [
                      Text(
                        AppHelper.translate('step_1_weighted_scores').toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _textSub,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...breakdownWidgets,
                      Divider(height: 24, color: _borderColor),
                      Text(
                        AppHelper.translate('step_2_totals').toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _textSub,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "${AppHelper.translate('total_weight_attempted')}:",
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            "${totalWeightAttempted.toStringAsFixed(1)}%",
                            style: const TextStyle(fontWeight: FontWeight.w600, fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "${AppHelper.translate('total_weighted_score')}:",
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            totalWeightedScore.toStringAsFixed(2),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _primarySoft,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 24, color: _borderColor),
                      Text(
                        AppHelper.translate('final_average').toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _textSub,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AppHelper.translate('total_weighted_score_formula'),
                        style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: _textSub),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            finalAverage.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                              color: _getPercentColor(finalAverage),
                              height: 1,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4, left: 3),
                            child: Text(
                              "%",
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textSub),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(AppHelper.translate('got_it_close')),
                ),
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.45,
        maxChildSize: 0.92,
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
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                children: [
                  Icon(EvaIcons.fileOutline, color: _primarySoft, size: 19),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate('assessment_records'),
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                AppHelper.translate('select_a_record_to_view_details'),
                style: TextStyle(color: _textSub, fontSize: 11.5),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: controller.listData.isEmpty
                    ? Center(
                        child: Text(
                          AppHelper.translate('no_records_found'),
                          style: TextStyle(color: _textSub),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        physics: const BouncingScrollPhysics(),
                        itemCount: controller.listData.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final mark = controller.listData[index];
                          return InkWell(
                            onTap: () {
                              Navigator.pop(context);
                              _showMarkDetailsModal(mark);
                            },
                            borderRadius: BorderRadius.circular(13),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(9),
                                    decoration: BoxDecoration(
                                      color: _primarySoft.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Icon(Remix.file_text_line, color: _primarySoft, size: 17),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          mark.title ?? '-',
                                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            Text(
                                              mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: _textSub,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: _primarySoft.withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(5),
                                              ),
                                              child: Text(
                                                AppHelper.translate(
                                                  StudentMarksModel.markTypeString(mark.markType) ?? 'mark',
                                                ).toUpperCase(),
                                                style: TextStyle(
                                                  fontSize: 8.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: _primarySoft,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Remix.arrow_right_s_line, color: _textSub, size: 18),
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  AppHelper.translate(StudentMarksModel.markTypeString(mark.markType) ?? 'mark').toUpperCase(),
                  style: TextStyle(color: _primarySoft, fontSize: 9.5, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                mark.title ?? AppHelper.translate('assessment_details'),
                style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _infoItem(
                            EvaIcons.calendarOutline,
                            AppHelper.translate('date'),
                            mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-',
                          ),
                        ),
                        Expanded(
                          child: _infoItem(
                            EvaIcons.percentOutline,
                            AppHelper.translate('weight'),
                            '${mark.weight.toInt()}%',
                          ),
                        ),
                        Expanded(
                          child: _infoItem(
                            EvaIcons.awardOutline,
                            AppHelper.translate('maximum_score'),
                            '${mark.maxScore.toInt()}',
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1, color: _borderColor),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _infoItem(
                            EvaIcons.pieChartOutline,
                            AppHelper.translate('average'),
                            controller.getAverageScore(mark).toStringAsFixed(1),
                            color: _primarySoft,
                          ),
                        ),
                        Expanded(
                          child: _infoItem(
                            EvaIcons.arrowUpwardOutline,
                            AppHelper.translate('highest'),
                            controller.getHighestScore(mark).toStringAsFixed(1),
                            color: _successSoft,
                          ),
                        ),
                        Expanded(
                          child: _infoItem(
                            EvaIcons.arrowDownwardOutline,
                            AppHelper.translate('lowest'),
                            controller.getLowestScore(mark).toStringAsFixed(1),
                            color: _warningSoft,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if ((mark.description ?? '').isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  AppHelper.translate('description'),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSub),
                ),
                const SizedBox(height: 4),
                Text(mark.description!, style: const TextStyle(fontSize: 12, height: 1.4)),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        _confirmDelete(mark);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _dangerSoft.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Remix.delete_bin_line, size: 15, color: _dangerSoft),
                            const SizedBox(width: 7),
                            Text(
                              AppHelper.translate('delete'),
                              style: TextStyle(
                                color: _dangerSoft,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        controller.navigateToForm(context, mark: mark);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Remix.edit_line, size: 15, color: Colors.white),
                            const SizedBox(width: 7),
                            Text(
                              AppHelper.translate('edit'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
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

  void _showMobileStudentDetailsModal(StudentComputedSummary summary) {
    final student = summary.student;
    final totalWeightedScore = summary.totalWeightedScore;
    final totalWeightAttempted = summary.totalWeightAttempted;
    final averagePercent = summary.averagePercent;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ImageWidget(
                      imageUrl: student.image,
                      bgColor: AppHelper.getBgImageColor(student.id),
                      initial: AppHelper.getInitials(student.name),
                      initialFontSize: 12,
                      borderRadius: 19,
                      width: 38,
                      height: 38,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? AppHelper.translate('unknown'),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Ketuk kartu penilaian untuk mengubah nilai siswa secara langsung',
                            style: TextStyle(fontSize: 11, color: _textSub),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('total_marks'),
                              style: TextStyle(fontSize: 10.5, color: _textSub),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w600,
                                color: _primarySoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 32, color: _borderColor),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('average'),
                              style: TextStyle(fontSize: 10.5, color: _textSub),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              totalWeightAttempted > 0 ? "${averagePercent.toStringAsFixed(1)}%" : '-',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w600,
                                color: totalWeightAttempted > 0 ? _getPercentColor(averagePercent) : _textSub,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: totalWeightAttempted > 0 ? () => _showCalculationFormulaModal(student) : null,
                        icon: const Icon(Remix.calculator_line, size: 19),
                        color: _primarySoft,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Obx(() {
                    return ListView.separated(
                      controller: scrollController,
                      physics: const BouncingScrollPhysics(),
                      itemCount: controller.listData.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final mark = controller.listData[index];
                        final markData = mark.marksData?[student.id];
                        final score = markData?['score'];
                        final note = markData?['note'];

                        return InkWell(
                          onTap: () => _openDirectEditScoreModal(student, mark, score, note?.toString()),
                          borderRadius: BorderRadius.circular(13),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: _borderColor),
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
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _primarySoft.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(5),
                                            ),
                                            child: Text(
                                              AppHelper.translate(
                                                StudentMarksModel.markTypeString(mark.markType) ?? 'mark',
                                              ).toUpperCase(),
                                              style: TextStyle(
                                                fontSize: 8.5,
                                                fontWeight: FontWeight.w600,
                                                color: _primarySoft,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            mark.title ?? '-',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-',
                                            style: TextStyle(fontSize: 10.5, color: _textSub),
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
                                                style: TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w600,
                                                  color: _getPercentColor(
                                                    ((score as num).toDouble() / mark.maxScore) * 100,
                                                  ),
                                                  height: 1,
                                                ),
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.only(bottom: 1, left: 2),
                                                child: Text(
                                                  "/ ${mark.maxScore.toInt()}",
                                                  style: TextStyle(fontSize: 11, color: _textSub),
                                                ),
                                              ),
                                            ],
                                          )
                                        else
                                          Text(
                                            "+ Nilai",
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: _primarySoft,
                                            ),
                                          ),
                                        const SizedBox(height: 3),
                                        Text(
                                          "${AppHelper.translate('weight')}: ${mark.weight.toInt()}%",
                                          style: TextStyle(fontSize: 9.5, color: _textSub),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                if (note != null && note.toString().trim().isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).scaffoldBackgroundColor,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        note.toString(),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: _textMain,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  }),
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
        Icon(icon, size: 15, color: color ?? _textSub),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: TextStyle(
                  fontSize: 9,
                  color: _textSub,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: color ?? _textMain,
                ),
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

  Widget _buildExportButton({required bool isDesktop}) {
    return Obx(() {
      final isExporting = controller.isExporting.value;
      return InkWell(
        onTap: isExporting ? null : () => controller.exportToExcel(context),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 31,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: _successSoft.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _successSoft.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isExporting) const SizedBox(width: 13, height: 13, child: LoadingAnimationWidget()) else Icon(Remix.file_excel_2_line, size: 13.5, color: _successSoft),
              const SizedBox(width: 5),
              Text(
                isExporting ? "Export..." : (isDesktop ? "Export Excel" : "Excel"),
                style: TextStyle(color: _successSoft, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);
    final role = controller.user.value?.role;
    final isAuthorized = role == 'admin' || role == 'principal' || role == 'teacher';

    if (!isAuthorized) {
      return Scaffold(
        backgroundColor: isMobile ? theme.scaffoldBackgroundColor : theme.cardColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Remix.lock_password_line, size: 54, color: theme.colorScheme.error.withOpacity(0.5)),
              const SizedBox(height: 14),
              Text(
                AppHelper.translate('access_denied'),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                AppHelper.translate('no_permission_to_view_marks'),
                textAlign: TextAlign.center,
                style: TextStyle(color: _textSub, fontSize: 12.5),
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
          border: isMobile ? null : Border.all(color: _borderColor),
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
          label: Text(
            AppHelper.translate('assessment_records'),
            style: TextStyle(color: _textMain),
          ),
          onTap: () => _showMobileAssessmentsListModal(),
        ),
        FloatingMenuItem(
          icon: const Icon(EvaIcons.plus),
          label: Text(
            AppHelper.translate('add_mark'),
            style: TextStyle(color: _textMain),
          ),
          onTap: () => controller.navigateToForm(context),
        ),
      ],
    );
  }

  // ===========================================================================
  // HEADER + QUICK SUBJECT STRIP
  // ===========================================================================
  Widget _buildHeaderAndFilters(ThemeData theme, {required bool isDesktop}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate("student_marks_management"),
                    style: TextStyle(
                      fontSize: isDesktop ? 16 : 14.5,
                      fontWeight: FontWeight.w600,
                      color: _textMain,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    AppHelper.translate("manage_view_student_exam_logs"),
                    style: TextStyle(fontSize: 11, color: _textSub),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Obx(() {
              final bool canExport = controller.listData.isNotEmpty && controller.listStudent.isNotEmpty && !controller.isLoading.value;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canExport) ...[
                    _buildExportButton(isDesktop: isDesktop),
                    if (isDesktop) const SizedBox(width: 8),
                  ],
                  if (isDesktop)
                    InkWell(
                      onTap: () => controller.navigateToForm(context),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        height: 31,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: _primarySoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Remix.add_line, size: 14, color: Colors.white),
                            const SizedBox(width: 5),
                            Text(
                              AppHelper.translate("add_mark"),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            }),
          ],
        ),
        const SizedBox(height: 8),

        // Filter Chips Row (Class + Subject Modal + Date Range)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              Obx(
                () => _buildFilterChip(
                  hint: controller.selectedClassroom.value?.name ?? AppHelper.translate('class').toSentenceCase(),
                  icon: Remix.building_2_line,
                  isActive: controller.selectedClassroom.value != null,
                  onTap: _openClassroomSelection,
                ),
              ),
              const SizedBox(width: 6),
              Obx(
                () => _buildFilterChip(
                  hint: controller.selectedSubject.value?.name ?? AppHelper.translate('subject').toSentenceCase(),
                  icon: Remix.book_3_line,
                  isActive: controller.selectedSubject.value != null,
                  onTap: _openSubjectSelection,
                ),
              ),
              const SizedBox(width: 6),
              Obx(
                () => _buildFilterChip(
                  hint: _getDateRangeText(),
                  icon: Remix.calendar_line,
                  isActive: controller.selectedDateRange.value != null,
                  onTap: () => _pickDateRange(context),
                  hideChevron: true,
                ),
              ),
            ],
          ),
        ),

        // Quick Subject Switcher Pills when Classroom has Multiple Subjects
        Obx(() {
          if (controller.listSubject.length <= 1) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 7),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: controller.listSubject.map((subj) {
                  final isSelected = controller.selectedSubject.value?.id == subj.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () {
                        if (!isSelected) controller.onSubjectChanged(subj);
                      },
                      borderRadius: BorderRadius.circular(7),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected ? _primarySoft.withOpacity(0.12) : theme.scaffoldBackgroundColor.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: isSelected ? _primarySoft.withOpacity(0.4) : _borderColor,
                          ),
                        ),
                        child: Text(
                          subj.name ?? '-',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected ? _primarySoft : _textSub,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildFilterChip({
    required String hint,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
    bool hideChevron = false,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 31,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isActive ? _primarySoft.withOpacity(0.1) : theme.scaffoldBackgroundColor.withOpacity(0.55),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? _primarySoft.withOpacity(0.3) : _borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.5, color: isActive ? _primarySoft : _textSub),
            const SizedBox(width: 5),
            Text(
              hint,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: isActive ? _primarySoft : _textMain,
              ),
            ),
            if (!hideChevron) ...[
              const SizedBox(width: 3),
              Icon(Remix.arrow_down_s_line, size: 13, color: _textSub),
            ],
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // INTERACTIVE ANALYTICS & GRAPHS (Ultra-Compact Mobile + Rich Desktop)
  // ===========================================================================
  Widget _buildStatisticsSection(bool isMobile) {
    return Obx(() {
      int safe = 0, warning = 0, critical = 0;
      double sumAvgPercent = 0;
      double highestRaw = 0;
      double lowestRaw = 0;

      if (controller.listData.isNotEmpty) {
        lowestRaw = controller.listData.first.maxScore;
        for (var mark in controller.listData) {
          final double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
          final double avg = controller.getAverageScore(mark);
          final double hi = controller.getHighestScore(mark);
          final double lo = controller.getLowestScore(mark);

          sumAvgPercent += (avg / max) * 100.0;
          if (hi > highestRaw) highestRaw = hi;
          if (lo < lowestRaw) lowestRaw = lo;
        }

        for (var student in controller.listStudent) {
          final summary = controller.computeStudentSummary(student);
          if (summary.totalWeightAttempted > 0) {
            if (summary.averagePercent >= 80) {
              safe++;
            } else if (summary.averagePercent >= 60) {
              warning++;
            } else {
              critical++;
            }
          }
        }
      }

      final double finalClassAvg = controller.listData.isNotEmpty ? (sumAvgPercent / controller.listData.length) : 0;
      final int chartTab = controller.selectedChartTab.value;

      return Container(
        padding: EdgeInsets.all(isMobile ? 11 : 18),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Single-line Header + Chart Mode Toggle
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMobile ? 'Analitik Nilai Kelas' : 'Analitik Nilai Kelas • ${controller.selectedSubject.value?.name ?? ""}',
                        style: TextStyle(
                          fontSize: isMobile ? 12.5 : 13.5,
                          fontWeight: FontWeight.w600,
                          color: _textMain,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${controller.listData.length} penilaian • Rata-rata ${finalClassAvg.toStringAsFixed(1)}%',
                        style: TextStyle(fontSize: 10.5, color: _textSub),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildChartModeBtn(
                        label: 'Proporsi',
                        icon: Remix.pie_chart_2_line,
                        isSelected: chartTab == 0,
                        onTap: () => controller.selectedChartTab.value = 0,
                      ),
                      const SizedBox(width: 2),
                      _buildChartModeBtn(
                        label: 'Tren',
                        icon: Remix.bar_chart_grouped_line,
                        isSelected: chartTab == 1,
                        onTap: () => controller.selectedChartTab.value = 1,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: isMobile ? 8 : 14),

            // KPI Metrics: 4-Column Inline Strip on Mobile vs 4 Cards on Desktop
            if (isMobile)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildMobileInlineMetric(
                        'Penilaian',
                        '${controller.listData.length}',
                        _primarySoft,
                      ),
                    ),
                    Container(width: 1, height: 24, color: _borderColor),
                    Expanded(
                      child: _buildMobileInlineMetric(
                        'Rata-rata',
                        controller.listData.isNotEmpty ? '${finalClassAvg.toStringAsFixed(1)}%' : '-',
                        _violetSoft,
                      ),
                    ),
                    Container(width: 1, height: 24, color: _borderColor),
                    Expanded(
                      child: _buildMobileInlineMetric(
                        'Tertinggi',
                        controller.listData.isNotEmpty ? highestRaw.toStringAsFixed(0) : '-',
                        _successSoft,
                      ),
                    ),
                    Container(width: 1, height: 24, color: _borderColor),
                    Expanded(
                      child: _buildMobileInlineMetric(
                        'Remedial',
                        '$critical Siswa',
                        _dangerSoft,
                      ),
                    ),
                  ],
                ),
              )
            else
              LayoutBuilder(
                builder: (context, kpiConstraints) {
                  final int cols = kpiConstraints.maxWidth >= 600 ? 4 : 2;
                  const double spacing = 10.0;
                  final double itemW = (kpiConstraints.maxWidth - (spacing * (cols - 1))) / cols;

                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      SizedBox(
                        width: itemW,
                        child: _buildModernStatCard(
                          "Total Penilaian",
                          '${controller.listData.length}',
                          Remix.file_list_3_line,
                          _primarySoft,
                        ),
                      ),
                      SizedBox(
                        width: itemW,
                        child: _buildModernStatCard(
                          "Rata-rata Kelas",
                          controller.listData.isNotEmpty ? '${finalClassAvg.toStringAsFixed(1)}%' : '-',
                          Remix.bar_chart_box_line,
                          _violetSoft,
                        ),
                      ),
                      SizedBox(
                        width: itemW,
                        child: _buildModernStatCard(
                          "Skor Tertinggi",
                          controller.listData.isNotEmpty ? highestRaw.toStringAsFixed(1) : '-',
                          Remix.arrow_up_circle_line,
                          _successSoft,
                        ),
                      ),
                      SizedBox(
                        width: itemW,
                        child: _buildModernStatCard(
                          "Perlu Remedial (<60%)",
                          '$critical Siswa',
                          Remix.error_warning_line,
                          _dangerSoft,
                        ),
                      ),
                    ],
                  );
                },
              ),

            if (controller.listData.isNotEmpty) ...[
              SizedBox(height: isMobile ? 8 : 14),
              if (chartTab == 0)
                _buildInteractiveDonutDistribution(
                  finalClassAvg,
                  safe,
                  warning,
                  critical,
                  isMobile: isMobile,
                )
              else
                _buildInteractiveAssessmentBarChart(isMobile: isMobile),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildMobileInlineMetric(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: TextStyle(fontSize: 9.5, color: _textSub, fontWeight: FontWeight.w500),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildChartModeBtn({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? _primarySoft.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: isSelected ? _primarySoft : _textSub),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? _primarySoft : _textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractiveDonutDistribution(
    double finalClassAvg,
    int safe,
    int warning,
    int critical, {
    required bool isMobile,
  }) {
    final items = [
      (label: 'Sangat Baik (≥80%)', count: safe, color: _successSoft, filterKey: 'safe'),
      (label: 'Cukup (60–79%)', count: warning, color: _warningSoft, filterKey: 'warning'),
      (label: 'Remedial (<60%)', count: critical, color: _dangerSoft, filterKey: 'critical'),
    ];
    final activeSlices = items.where((e) => e.count > 0).toList();
    final double donutSize = isMobile ? 64 : 88;
    final double centerRad = isMobile ? 20 : 28;

    return Container(
      padding: EdgeInsets.all(isMobile ? 10 : 14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          SizedBox(
            width: donutSize,
            height: donutSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        if (!event.isInterestedForInteractions || response == null || response.touchedSection == null) {
                          controller.touchedPieIndex.value = -1;
                          return;
                        }
                        controller.touchedPieIndex.value = response.touchedSection!.touchedSectionIndex;
                      },
                    ),
                    borderData: FlBorderData(show: false),
                    sectionsSpace: 2,
                    centerSpaceRadius: centerRad,
                    sections: activeSlices.isEmpty
                        ? [
                            PieChartSectionData(
                              value: 1,
                              color: _borderColor,
                              radius: isMobile ? 9 : 12,
                              showTitle: false,
                            ),
                          ]
                        : List.generate(activeSlices.length, (i) {
                            final isTouched = controller.touchedPieIndex.value == i;
                            return PieChartSectionData(
                              value: activeSlices[i].count.toDouble(),
                              color: activeSlices[i].color,
                              radius: isTouched ? (isMobile ? 12 : 15) : (isMobile ? 9 : 12),
                              showTitle: false,
                            );
                          }),
                  ),
                ),
                Text(
                  "${finalClassAvg.toStringAsFixed(0)}%",
                  style: TextStyle(
                    fontSize: isMobile ? 11.5 : 13.5,
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: isMobile ? 12 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sebaran Capaian Siswa:',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: _textSub),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: items.map((item) {
                    final isSelected = controller.studentFilterMode.value == item.filterKey;
                    return InkWell(
                      onTap: () {
                        if (isSelected) {
                          controller.studentFilterMode.value = 'all';
                        } else {
                          controller.studentFilterMode.value = item.filterKey;
                        }
                      },
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: isSelected ? item.color.withOpacity(0.15) : item.color.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: isSelected ? item.color.withOpacity(0.5) : item.color.withOpacity(0.18),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(color: item.color, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${item.label}: ${item.count}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                color: isSelected ? item.color : _textMain,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveAssessmentBarChart({required bool isMobile}) {
    final points = controller.assessmentChartPoints;
    if (points.isEmpty) return const SizedBox.shrink();

    final displayPoints = points.length > 10 ? points.sublist(points.length - 10) : points;

    return Container(
      padding: EdgeInsets.fromLTRB(12, isMobile ? 8 : 14, 12, isMobile ? 6 : 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildBarLegendDot('Tertinggi', _successSoft),
              const SizedBox(width: 10),
              _buildBarLegendDot('Rata-rata', _primarySoft),
              const SizedBox(width: 10),
              _buildBarLegendDot('Terendah', _warningSoft),
            ],
          ),
          SizedBox(height: isMobile ? 8 : 14),
          SizedBox(
            height: isMobile ? 105 : 150,
            child: BarChart(
              BarChartData(
                maxY: 100,
                alignment: BarChartAlignment.spaceAround,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchCallback: (event, response) {
                    if (event is FlTapUpEvent && response != null && response.spot != null) {
                      final idx = response.spot!.touchedBarGroupIndex;
                      if (idx >= 0 && idx < displayPoints.length) {
                        _showMarkDetailsModal(displayPoints[idx].mark);
                      }
                    }
                  },
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final pt = displayPoints[group.x];
                      return BarTooltipItem(
                        '${pt.mark.title ?? "Penilaian"}\n',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                        children: [
                          TextSpan(
                            text: 'Rata-rata: ${pt.avgRaw.toStringAsFixed(1)} (${pt.avgPercent.toStringAsFixed(0)}%)\nTertinggi: ${pt.highRaw.toStringAsFixed(1)} • Terendah: ${pt.lowRaw.toStringAsFixed(1)}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w400,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      getTitlesWidget: (val, meta) {
                        if (val == 0 || val == 50 || val == 100) {
                          return Text(
                            '${val.toInt()}%',
                            style: TextStyle(fontSize: 8.5, color: _textSub),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 20,
                      getTitlesWidget: (val, meta) {
                        final idx = val.toInt();
                        if (idx < 0 || idx >= displayPoints.length) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            displayPoints[idx].shortLabel,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                              color: _textSub,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(color: _borderColor, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(displayPoints.length, (i) {
                  final pt = displayPoints[i];
                  return BarChartGroupData(
                    x: i,
                    barsSpace: 2.5,
                    barRods: [
                      BarChartRodData(
                        toY: pt.highPercent,
                        width: isMobile ? 5 : 6,
                        color: _successSoft,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      BarChartRodData(
                        toY: pt.avgPercent,
                        width: isMobile ? 6.5 : 8,
                        color: _primarySoft,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      BarChartRodData(
                        toY: pt.lowPercent,
                        width: isMobile ? 5 : 6,
                        color: _warningSoft,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarLegendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6.5,
          height: 6.5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 9.5, color: _textSub, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildModernStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _textMain),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: _textSub),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // STUDENT SEARCH, FILTER & SORT STRIP
  // ===========================================================================
  Widget _buildStudentSearchAndFilterBar() {
    return Obx(() {
      final f = controller.studentFilterMode.value;
      final sort = controller.studentSortMode.value;
      final query = controller.studentSearchQuery.value;
      final sortLabel = sort == 'highest' ? 'Nilai Tertinggi' : (sort == 'lowest' ? 'Nilai Terendah' : 'Nama A-Z');

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => controller.studentSearchQuery.value = v,
                    style: TextStyle(fontSize: 12, color: _textMain),
                    decoration: InputDecoration(
                      hintText: 'Cari nama siswa...',
                      hintStyle: TextStyle(fontSize: 11.5, color: _textSub),
                      prefixIcon: Icon(Remix.search_line, size: 14, color: _textSub),
                      suffixIcon: query.isNotEmpty
                          ? IconButton(
                              icon: Icon(Remix.close_circle_fill, size: 14, color: _textSub),
                              onPressed: () {
                                _searchController.clear();
                                controller.studentSearchQuery.value = '';
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.55),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: _borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: _borderColor),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              InkWell(
                onTap: () {
                  if (sort == 'name') {
                    controller.studentSortMode.value = 'highest';
                  } else if (sort == 'highest') {
                    controller.studentSortMode.value = 'lowest';
                  } else {
                    controller.studentSortMode.value = 'name';
                  }
                },
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.sort_desc, size: 13.5, color: _primarySoft),
                      const SizedBox(width: 4),
                      Text(
                        sortLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: _textMain,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterModeChip('all', 'Semua (${controller.listStudent.length})', f == 'all', _primarySoft),
                const SizedBox(width: 6),
                _buildFilterModeChip('safe', 'Sangat Baik (≥80%)', f == 'safe', _successSoft),
                const SizedBox(width: 6),
                _buildFilterModeChip('warning', 'Cukup (60–79%)', f == 'warning', _warningSoft),
                const SizedBox(width: 6),
                _buildFilterModeChip('critical', 'Remedial (<60%)', f == 'critical', _dangerSoft),
                const SizedBox(width: 6),
                _buildFilterModeChip('incomplete', 'Belum Lengkap', f == 'incomplete', _violetSoft),
              ],
            ),
          ),
        ],
      );
    });
  }

  Widget _buildFilterModeChip(String key, String label, bool isSelected, Color color) {
    return InkWell(
      onTap: () => controller.studentFilterMode.value = key,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.12) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.45),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isSelected ? color.withOpacity(0.4) : _borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? color : _textSub,
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // DESKTOP LAYOUT (Tabular Grid Matrix)
  // ===========================================================================
  Widget _buildDesktopView(ThemeData theme, BoxConstraints constraints) {
    return ListView(
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      children: [
        _buildHeaderAndFilters(theme, isDesktop: true),
        const SizedBox(height: 16),
        _buildStatisticsSection(false),
        const SizedBox(height: 16),
        _buildStudentSearchAndFilterBar(),
        const SizedBox(height: 12),
        _buildModernDataGrid(constraints, theme),
      ],
    );
  }

  Widget _buildModernDataGrid(BoxConstraints constraints, ThemeData theme) {
    return Obx(() {
      final _ = controller.studentSearchQuery.value;
      final __ = controller.studentFilterMode.value;
      final ___ = controller.studentSortMode.value;

      if (controller.firstLoading.value || controller.isLoading.value) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 60),
          child: Center(child: LoadingAnimationWidget()),
        );
      }
      if (controller.selectedClassroom.value == null || controller.selectedSubject.value == null) {
        return _buildEmptyState(
          AppHelper.translate('please_select_class_and_subject_first').toSentenceCase(),
          Remix.book_3_line,
        );
      }
      if (controller.listStudent.isEmpty) {
        return _buildEmptyState("Belum ada siswa di kelas ini", Remix.user_unfollow_line);
      }

      final summaries = controller.filteredStudentSummaries;
      final double minNeededWidth = 540 + (controller.listData.length * 105);
      final double targetWidth = math.max(constraints.maxWidth - 48, minNeededWidth);

      return Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: targetWidth,
              child: Column(
                children: [
                  // HEADER ROW
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                      border: Border(bottom: BorderSide(color: _borderColor)),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 40,
                          child: Center(
                            child: Text(
                              '#',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _textSub),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 185,
                          child: Text(
                            AppHelper.translate('student_name').toUpperCase(),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: _textSub,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 64,
                          child: Center(
                            child: Text(
                              '%',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _textSub),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 64,
                          child: Center(
                            child: Text(
                              AppHelper.translate("total_caps"),
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _textSub),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 80,
                          child: Center(
                            child: Text(
                              AppHelper.translate("trend_label"),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: _textSub,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ),
                        ...controller.listData.map((mark) {
                          return SizedBox(
                            width: 105,
                            child: Center(
                              child: InkWell(
                                onTap: () => _showMarkDetailsModal(mark),
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        mark.title ?? '-',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
                                          color: _primarySoft,
                                        ),
                                      ),
                                      Text(
                                        AppHelper.translate(
                                          "weight_max_format",
                                          args: [
                                            mark.weight.toInt().toString(),
                                            mark.maxScore.toInt().toString(),
                                          ],
                                        ),
                                        style: TextStyle(fontSize: 9, color: _textSub),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  // BODY ROWS
                  if (summaries.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(28.0),
                      child: Text(
                        'Tidak ada siswa yang sesuai dengan filter.',
                        style: TextStyle(fontSize: 12, color: _textSub),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: summaries.length,
                      separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor),
                      itemBuilder: (context, index) {
                        final item = summaries[index];
                        final student = item.student;
                        final trendColor = _getPercentColor(item.averagePercent);

                        return Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 40,
                                child: Center(
                                  child: Text(
                                    '${index + 1}',
                                    style: TextStyle(fontSize: 11, color: _textSub),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 185,
                                child: Row(
                                  children: [
                                    ImageWidget(
                                      imageUrl: student.image,
                                      initialFontSize: 9,
                                      bgColor: AppHelper.getBgImageColor(student.id ?? ''),
                                      initial: AppHelper.getInitials(student.name),
                                      height: 28,
                                      width: 28,
                                      borderRadius: 14,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        student.name ?? '',
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 64,
                                child: InkWell(
                                  onTap: item.totalWeightAttempted > 0 ? () => _showCalculationFormulaModal(student) : null,
                                  child: Center(
                                    child: _CompactPercentageBadge(
                                      percent: item.averagePercent,
                                      color: trendColor,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 64,
                                child: InkWell(
                                  onTap: item.totalWeightAttempted > 0 ? () => _showCalculationFormulaModal(student) : null,
                                  child: Center(
                                    child: Text(
                                      item.totalWeightAttempted > 0 ? item.totalWeightedScore.toStringAsFixed(1) : '-',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _primarySoft,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                width: 80,
                                height: 24,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                child: CustomPaint(
                                  painter: _ScoreTrendLinePainter(
                                    dataPoints: item.trendPoints.isNotEmpty ? item.trendPoints : [0.0],
                                    color: trendColor,
                                  ),
                                ),
                              ),
                              ...controller.listData.map((mark) {
                                final markData = mark.marksData?[student.id];
                                final score = markData?['score'];
                                final note = markData?['note']?.toString();

                                return SizedBox(
                                  width: 105,
                                  child: Center(
                                    child: InkWell(
                                      onTap: () => _openDirectEditScoreModal(
                                        student,
                                        mark,
                                        score,
                                        note,
                                      ),
                                      borderRadius: BorderRadius.circular(7),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4.5,
                                        ),
                                        decoration: score != null
                                            ? BoxDecoration(
                                                color: _getPercentColor(
                                                  ((score as num).toDouble() / mark.maxScore) * 100,
                                                ).withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(7),
                                              )
                                            : BoxDecoration(
                                                border: Border.all(color: _borderColor),
                                                borderRadius: BorderRadius.circular(7),
                                              ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              score?.toString() ?? '+ Nilai',
                                              style: TextStyle(
                                                fontSize: score != null ? 12 : 10,
                                                fontWeight: score != null ? FontWeight.w600 : FontWeight.w400,
                                                color: score != null
                                                    ? _getPercentColor(
                                                        ((score as num).toDouble() / mark.maxScore) * 100,
                                                      )
                                                    : _textSub,
                                              ),
                                            ),
                                            if (note != null && note.trim().isNotEmpty) ...[
                                              const SizedBox(width: 4),
                                              Icon(
                                                Remix.chat_4_fill,
                                                size: 10,
                                                color: score != null
                                                    ? _getPercentColor(
                                                        ((score as num).toDouble() / mark.maxScore) * 100,
                                                      )
                                                    : _primarySoft,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  // ===========================================================================
  // MOBILE VIEW (Compact, High-Density, Scannable)
  // ===========================================================================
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
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderAndFilters(theme, isDesktop: false),
                  const SizedBox(height: 10),
                  _buildStatisticsSection(true),
                  const SizedBox(height: 10),
                  _buildStudentSearchAndFilterBar(),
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
      final _ = controller.studentSearchQuery.value;
      final __ = controller.studentFilterMode.value;
      final ___ = controller.studentSortMode.value;

      if (controller.isLoading.value) {
        return const SliverToBoxAdapter(
          child: Center(
            child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
          ),
        );
      }
      if (controller.listStudent.isEmpty) {
        return SliverToBoxAdapter(
          child: _buildEmptyState("Belum ada data siswa", Remix.inbox_line),
        );
      }

      final summaries = controller.filteredStudentSummaries;
      if (summaries.isEmpty) {
        return SliverToBoxAdapter(
          child: _buildEmptyState("Tidak ada siswa yang sesuai filter", Remix.search_line),
        );
      }

      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        sliver: SliverList.separated(
          itemCount: summaries.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final summary = summaries[i];
            final student = summary.student;
            final trendColor = _getPercentColor(summary.averagePercent);

            return InkWell(
              onTap: () => _showMobileStudentDetailsModal(summary),
              borderRadius: BorderRadius.circular(13),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    ImageWidget(
                      imageUrl: student.image,
                      bgColor: AppHelper.getBgImageColor(student.id ?? ''),
                      initial: AppHelper.getInitials(student.name),
                      initialFontSize: 10.5,
                      width: 34,
                      height: 34,
                      borderRadius: 17,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? '-',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Text(
                                '${summary.gradedCount}/${summary.totalAssessments} Penilaian • Poin ${summary.totalWeightedScore.toStringAsFixed(1)}',
                                style: TextStyle(fontSize: 10.5, color: _textSub),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 38,
                                height: 11,
                                child: CustomPaint(
                                  painter: _ScoreTrendLinePainter(
                                    dataPoints: summary.trendPoints.isNotEmpty ? summary.trendPoints : [0.0],
                                    color: trendColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _CompactPercentageBadge(percent: summary.averagePercent, color: trendColor),
                    const SizedBox(width: 4),
                    Icon(Remix.arrow_right_s_line, size: 16, color: _textSub),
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
        const SizedBox(height: 36),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _primarySoft.withOpacity(0.06),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 30, color: _primarySoft.withOpacity(0.6)),
        ),
        const SizedBox(height: 10),
        Text(
          msg,
          style: TextStyle(color: _textSub, fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    ),
  );
}

class _CompactPercentageBadge extends StatelessWidget {
  final double percent;
  final Color color;
  const _CompactPercentageBadge({required this.percent, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        "${percent.toStringAsFixed(0)}%",
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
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
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withOpacity(0.22), color.withOpacity(0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
