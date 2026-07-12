import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart'; // <-- Added ImageWidget import
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../controllers/student_marks_report_controller.dart';

class StudentMarksReportScreen extends StatefulWidget {
  const StudentMarksReportScreen({super.key});

  @override
  State<StudentMarksReportScreen> createState() => _StudentMarksReportScreenState();
}

class _StudentMarksReportScreenState extends State<StudentMarksReportScreen> {
  late StudentMarksReportController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentMarksReportController());
  }

  @override
  void dispose() {
    Get.delete<StudentMarksReportController>();
    super.dispose();
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _subtleText => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
  Color get _primaryColor => Theme.of(context).primaryColor;

  List<BoxShadow> get _softShadow => [
    BoxShadow(
      color: Colors.black.withOpacity(_isDark ? 0.25 : 0.04),
      blurRadius: 20,
      spreadRadius: 0,
      offset: const Offset(0, 4),
    ),
  ];

  Color _getScoreColor(double score, double maxScore) {
    if (maxScore <= 0) return Colors.grey;
    double percentage = (score / maxScore) * 100;
    if (percentage >= 80) return Colors.green;
    if (percentage >= 50) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    final role = controller.user.value?.role;
    final isAuthorized = role == 'student' || role == 'admin';

    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).scaffoldBackgroundColor : Theme.of(context).cardColor,
      body: isAuthorized
          ? ResponsiveBuilder(
              mobileBuilder: (context, constraints) => _buildMobileLayout(),
              desktopBuilder: (context, constraints) => _buildDesktopLayout(),
            )
          : Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Remix.lock_password_line, size: 64, color: Theme.of(context).colorScheme.error.withOpacity(0.5)),
                  const SizedBox(height: 16),
                  Text(
                    AppHelper.translate('access_denied'),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppHelper.translate('no_permission_to_view_marks'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildDesktopLayout() {
    return Column(
      children: [
        // const DesktopAppBar(),
        // SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
              boxShadow: _softShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeaderAndFilters(),
                const SizedBox(height: 20),
                Expanded(
                  child: Obx(() {
                    if (controller.firstLoading.value || controller.isLoading.value) {
                      return const Center(child: LoadingAnimationWidget());
                    }
                    if (controller.listData.isEmpty) {
                      return Center(
                        child: Text(AppHelper.translate('no_records_found'), style: TextStyle(color: _subtleText)),
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: _buildSubjectCardsGrid(),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return Column(
      children: [
        // const MobileAppbar(),
        // SizedBox(height: 8),
        _buildFiltersMobile(),
        Expanded(
          child: Obx(() {
            if (controller.isLoading.value || controller.firstLoading.value) {
              return const Center(child: LoadingAnimationWidget());
            }
            if (controller.listData.isEmpty) {
              return Center(
                child: Text(AppHelper.translate('no_records_found'), style: TextStyle(color: _subtleText)),
              );
            }
            return _buildSubjectCardsList();
          }),
        ),
      ],
    );
  }

  // ===========================================================================
  // HEADERS AND FILTERS
  // ===========================================================================

  Widget _buildHeaderAndFilters() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('my_marks_report').toTitleCase(),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('view_your_academic_performance'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: _subtleText),
            ),
          ],
        ),
        Row(
          children: [
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedClassroom.value?.name ?? AppHelper.translate('select_class').toTitleCase(),
                icon: Remix.building_fill,
                color: Theme.of(context).primaryColor,
                isActive: controller.selectedClassroom.value != null,
                onTap: () => _openClassroomSelection(),
              ),
            ),
            const SizedBox(width: 12),
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedSubject.value?.name ?? AppHelper.translate('all_subjects').toTitleCase(),
                icon: Remix.book_3_fill,
                color: Theme.of(context).primaryColor,
                isActive: controller.selectedSubject.value != null,
                onTap: () => _openSubjectSelection(),
              ),
            ),
            const SizedBox(width: 12),
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedDateRange.value != null ? "${DateFormat('dd MMM').format(controller.selectedDateRange.value!.start)} - ${DateFormat('dd MMM').format(controller.selectedDateRange.value!.end)}" : AppHelper.translate('all_time').toTitleCase(),
                icon: Remix.calendar_event_fill,
                color: Theme.of(context).primaryColor,
                isActive: true,
                onTap: () => _pickDateRange(context),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFiltersMobile() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(color: Theme.of(context).cardColor, boxShadow: _softShadow),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedClassroom.value?.name ?? AppHelper.translate('class'),
                icon: Remix.building_fill,
                color: Theme.of(context).primaryColor,
                isActive: controller.selectedClassroom.value != null,
                onTap: () => _openClassroomSelection(),
              ),
            ),
            const SizedBox(width: 6),
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedSubject.value?.name ?? AppHelper.translate('subject'),
                icon: Remix.book_3_fill,
                color: Theme.of(context).primaryColor,
                isActive: controller.selectedSubject.value != null,
                onTap: () => _openSubjectSelection(),
              ),
            ),
            const SizedBox(width: 6),
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedDateRange.value != null ? "${DateFormat('dd MMM').format(controller.selectedDateRange.value!.start)} - ${DateFormat('dd MMM').format(controller.selectedDateRange.value!.end)}" : AppHelper.translate('all_time').toTitleCase(),
                icon: Remix.calendar_event_fill,
                color: Theme.of(context).primaryColor,
                isActive: true,
                onTap: () => _pickDateRange(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // CARDS LIST (GROUPED BY SUBJECT)
  // ===========================================================================

  List<SubjectModel> get _displayedSubjects {
    if (controller.selectedSubject.value != null) {
      return [controller.selectedSubject.value!];
    }
    return controller.listSubject.where((subject) {
      return controller.listData.any((mark) => mark.subjectId == subject.id);
    }).toList();
  }

  Widget _buildSubjectCardsList() {
    final subjects = _displayedSubjects;
    if (subjects.isEmpty) {
      return Center(
        child: Text(AppHelper.translate('no_records_found'), style: TextStyle(color: _subtleText)),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      physics: const BouncingScrollPhysics(),
      itemCount: subjects.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) => _buildSubjectCard(subjects[i]),
    );
  }

  Widget _buildSubjectCardsGrid() {
    final subjects = _displayedSubjects;
    if (subjects.isEmpty) {
      return Center(
        child: Text(AppHelper.translate('no_records_found'), style: TextStyle(color: _subtleText)),
      );
    }

    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: 2.5),
      itemCount: subjects.length,
      itemBuilder: (context, i) => _buildSubjectCard(subjects[i]),
    );
  }

  Widget _buildSubjectCard(SubjectModel subject) {
    final studentId = controller.user.value?.id;
    final subjectMarks = controller.listData.where((m) => m.subjectId == subject.id).toList();

    double totalWeightedScore = 0.0;
    double totalWeightAttempted = 0.0;

    for (var mark in subjectMarks) {
      final score = mark.marksData?[studentId]?['score'];
      if (score != null) {
        double s = (score as num).toDouble();
        double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
        double w = mark.weight;
        totalWeightedScore += (s / max) * w;
        totalWeightAttempted += w;
      }
    }

    double averagePercent = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100 : 0.0;

    return InkWell(
      onTap: () => _showSubjectDetailsModal(subject, subjectMarks, totalWeightedScore, totalWeightAttempted, averagePercent),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: _softShadow,
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: _primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              clipBehavior: Clip.antiAlias,
              child: subject.image != null && subject.image!.isNotEmpty ? ImageWidget(imageUrl: subject.image!) : Icon(Remix.book_3_fill, color: _primaryColor, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    subject.name ?? '-',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "${AppHelper.translate('total_marks')}: ${totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-'}",
                    style: TextStyle(color: _subtleText, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: totalWeightAttempted > 0 ? _getScoreColor(averagePercent, 100).withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                totalWeightAttempted > 0 ? "${averagePercent.toStringAsFixed(1)}%" : '-',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: totalWeightAttempted > 0 ? _getScoreColor(averagePercent, 100) : _subtleText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // DETAILS MODAL
  // ===========================================================================

  void _showSubjectDetailsModal(SubjectModel subject, List<StudentMarksModel> marks, double totalWeightedScore, double totalWeightAttempted, double averagePercent) {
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

                // Header
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(color: _primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                      clipBehavior: Clip.antiAlias,
                      child: subject.image != null && subject.image!.isNotEmpty ? ImageWidget(imageUrl: subject.image!) : Icon(Remix.book_3_fill, color: _primaryColor, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subject.name ?? AppHelper.translate('subject'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppHelper.translate('subject_records_details'),
                            style: TextStyle(fontSize: 13, color: _subtleText, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Overall Stats Card for this Subject
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: _softShadow,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('total_marks'),
                              style: TextStyle(fontSize: 12, color: _subtleText, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-',
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.blue),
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
                              AppHelper.translate('average_performance'),
                              style: TextStyle(fontSize: 12, color: _subtleText, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              totalWeightAttempted > 0 ? "${averagePercent.toStringAsFixed(1)}%" : '-',
                              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: totalWeightAttempted > 0 ? _getScoreColor(averagePercent, 100) : _subtleText),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // List of Records for the Subject
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    physics: const BouncingScrollPhysics(),
                    itemCount: marks.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final mark = marks[index];
                      final studentId = controller.user.value?.id;
                      final markData = mark.marksData?[studentId];
                      final score = markData?['score'];
                      final note = markData?['note'];

                      return Container(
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
                                        decoration: BoxDecoration(color: _primaryColor.withOpacity(0.12), borderRadius: BorderRadius.circular(4)),
                                        child: Text(
                                          AppHelper.translate(StudentMarksModel.markTypeString(mark.markType) ?? 'mark').toUpperCase(),
                                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: _primaryColor, letterSpacing: 0.5),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(mark.title ?? '-', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      const SizedBox(height: 4),
                                      Text(
                                        mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-',
                                        style: TextStyle(fontSize: 12, color: _subtleText, fontWeight: FontWeight.w600),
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
                                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: _getScoreColor((score as num).toDouble(), mark.maxScore), height: 1),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.only(bottom: 2, left: 2),
                                            child: Text(
                                              "/ ${mark.maxScore.toInt()}",
                                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: _subtleText),
                                            ),
                                          ),
                                        ],
                                      )
                                    else
                                      Text(
                                        "-",
                                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: _subtleText),
                                      ),
                                    const SizedBox(height: 6),
                                    Text(
                                      "${AppHelper.translate('weight')}: ${mark.weight.toInt()}%",
                                      style: TextStyle(fontSize: 11, color: _subtleText, fontWeight: FontWeight.w600),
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
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.secondary.withOpacity(0.05),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    note.toString(),
                                    style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface, fontStyle: FontStyle.italic),
                                  ),
                                ),
                              ),
                            ],
                          ],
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

  // ===========================================================================
  // UI HELPERS & PICKERS
  // ===========================================================================

  Widget _SoftDropdownButton({
    required String label,
    required IconData icon,
    required Color color,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    bool isMobile = ResponsiveBuilder.isMobile(context);
    double hPadding = isMobile ? 12.0 : 16.0;
    double vPadding = isMobile ? 8.0 : 10.0;
    double iconSize = isMobile ? 15.0 : 18.0;
    double fontSize = isMobile ? 11.5 : 13.0;
    double gap = isMobile ? 6.0 : 8.0;

    Color bgColor = isActive ? color.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.05);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: vPadding),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: iconSize, color: isActive ? color : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
              SizedBox(width: gap),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isMobile ? 150 : 220),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: fontSize, color: isActive ? color : Theme.of(context).colorScheme.onSurface),
                ),
              ),
              SizedBox(width: gap - 2),
              Icon(Remix.arrow_down_s_line, size: iconSize, color: isActive ? color : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
            ],
          ),
        ),
      ),
    );
  }

  void _openClassroomSelection() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2.5)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(Remix.building_fill, color: Theme.of(context).primaryColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    AppHelper.translate('select_class').toTitleCase(),
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Theme.of(context).colorScheme.onSurface),
                  ),
                ],
              ),
            ),
            Expanded(
              child: controller.listClassroom.isEmpty
                  ? Center(
                      child: Text(AppHelper.translate('no_class_found'), style: TextStyle(color: _subtleText)),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                      physics: const BouncingScrollPhysics(),
                      itemCount: controller.listClassroom.length,
                      separatorBuilder: (context, index) => Divider(
                        height: 1,
                        indent: 56,
                        color: Theme.of(context).dividerColor.withOpacity(0.2),
                      ),
                      itemBuilder: (ctx, index) {
                        final classroom = controller.listClassroom[index];
                        final isSelected = controller.selectedClassroom.value?.id == classroom.id;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isSelected ? _primaryColor.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.05),
                              shape: BoxShape.circle,
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: classroom.image != null && classroom.image!.isNotEmpty ? ImageWidget(imageUrl: classroom.image!) : Icon(Remix.building_fill, color: isSelected ? _primaryColor : _subtleText, size: 20),
                          ),
                          title: Text(
                            classroom.name ?? '-',
                            style: TextStyle(
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                              fontSize: 15,
                              color: isSelected ? _primaryColor : Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          trailing: isSelected ? Icon(Remix.check_line, color: _primaryColor) : null,
                          onTap: () {
                            controller.onClassroomChanged(classroom);
                            context.pop();
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _openSubjectSelection() {
    if (controller.selectedClassroom.value == null) {
      AppDialog.show(
        context: context,
        title: AppHelper.translate('info').toTitleCase(),
        content: AppHelper.translate('please_select_class_first').toSentenceCase(),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2.5)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(Remix.book_3_fill, color: Theme.of(context).primaryColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    AppHelper.translate('select_subject').toTitleCase(),
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Theme.of(context).colorScheme.onSurface),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                physics: const BouncingScrollPhysics(),
                itemCount: controller.listSubject.length + 1, // +1 for "All Subjects"
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  indent: 56,
                  color: Theme.of(context).dividerColor.withOpacity(0.2),
                ),
                itemBuilder: (ctx, index) {
                  if (index == 0) {
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.05), shape: BoxShape.circle),
                        child: Icon(Remix.apps_2_line, color: _subtleText, size: 20),
                      ),
                      title: Text(AppHelper.translate('all_subjects').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      trailing: controller.selectedSubject.value == null ? Icon(Remix.check_line, color: _primaryColor) : null,
                      onTap: () {
                        controller.onSubjectChanged(null);
                        context.pop();
                      },
                    );
                  }

                  final subject = controller.listSubject[index - 1];
                  final isSelected = controller.selectedSubject.value?.id == subject.id;

                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isSelected ? _primaryColor.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.05),
                        shape: BoxShape.circle,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: subject.image != null && subject.image!.isNotEmpty ? ImageWidget(imageUrl: subject.image!) : Icon(Remix.book_3_fill, color: isSelected ? _primaryColor : _subtleText, size: 20),
                    ),
                    title: Text(
                      subject.name ?? '-',
                      style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, fontSize: 15, color: isSelected ? _primaryColor : Theme.of(context).colorScheme.onSurface),
                    ),
                    trailing: isSelected ? Icon(Remix.check_line, color: _primaryColor) : null,
                    onTap: () {
                      controller.onSubjectChanged(subject);
                      context.pop();
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDateRange(BuildContext context) async {
    drp.DateRange? pickDateRange = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: controller.selectedDateRange.value ?? drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now()),
        onDateRangeChanged: (drp.DateRange? newRange) {
          if (newRange != null) {
            onDateRangeChanged(newRange);
          }
        },
        quickDateRanges: ResponsiveBuilder.isMobile(context)
            ? []
            : [
                drp.QuickDateRange(dateRange: null, label: AppHelper.translate('all_time')),
                drp.QuickDateRange(
                  label: AppHelper.translate('last_7_days'),
                  dateRange: drp.DateRange(DateTime.now().subtract(const Duration(days: 7)), DateTime.now()),
                ),
                drp.QuickDateRange(
                  label: AppHelper.translate('last_30_days'),
                  dateRange: drp.DateRange(DateTime.now().subtract(const Duration(days: 30)), DateTime.now()),
                ),
              ],
        maximumDateRangeLength: 365,
        minimumDateRangeLength: 1,
      ),
    );

    if (pickDateRange != null || controller.selectedDateRange.value != null) {
      if (pickDateRange != null) {
        controller.selectedDateRange.value = drp.DateRange(pickDateRange.start, pickDateRange.end);
      } else {
        controller.selectedDateRange.value = null;
      }
      controller.fetchData();
    }
  }
}
