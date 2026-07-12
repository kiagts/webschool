import 'dart:math' as math;
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/custom_floating_menu_button.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../controllers/student_marks_management_controller.dart';

class StudentMarksManagementScreen extends StatefulWidget {
  const StudentMarksManagementScreen({super.key});

  @override
  State<StudentMarksManagementScreen> createState() => _StudentMarksManagementScreenState();
}

class _StudentMarksManagementScreenState extends State<StudentMarksManagementScreen> with TickerProviderStateMixin {
  late StudentMarksManagementController controller;

  // --- Layout Constants (Desktop Table) ---
  final double widthNo = 50;
  final double widthName = 220;
  final double widthMark = 120;
  final double widthTotal = 90;
  final double widthAvg = 100;

  // --- Floating Action Button Animation ---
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
    Get.delete<StudentMarksManagementController>();
    super.dispose();
  }

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardColor => Theme.of(context).cardColor;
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

  @override
  Widget build(BuildContext context) {
    final role = controller.user.value?.role;
    final isAuthorized = role == 'admin' || role == 'teacher';

    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).scaffoldBackgroundColor : Theme.of(context).cardColor,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: isAuthorized && !ResponsiveBuilder.isDesktop(context) ? _floatingButton() : null,
      body: isAuthorized
          ? ResponsiveBuilder(
              mobileBuilder: (context, constraints) => _buildMobileLayout(),
              desktopBuilder: (context, constraints) => _buildDesktopLayout(),
            )
          // 2. SHOW UNAUTHORIZED SCREEN IF NOT ADMIN OR TEACHER
          : Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Remix.lock_password_line,
                    size: 64,
                    color: Theme.of(context).colorScheme.error.withOpacity(0.5),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppHelper.translate('access_denied'),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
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

  // ===========================================================================
  // MOBILE FLOATING BUTTON
  // ===========================================================================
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

  // ===========================================================================
  // DESKTOP LAYOUT
  // ===========================================================================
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
                _buildDesktopHeaderAndFilters(),
                const SizedBox(height: 20),
                Expanded(
                  child: Obx(() {
                    if (controller.firstLoading.value || controller.isLoading.value) {
                      return const Center(child: LoadingAnimationWidget());
                    }
                    if (controller.listData.isEmpty) {
                      return _buildEmptyState();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: _buildCustomMarksTable(), // Desktop Custom Table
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

  Widget _buildDesktopHeaderAndFilters() {
    final role = controller.user.value?.role;
    final isAuthorized = role == 'admin' || role == 'teacher';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('student_marks_management').toTitleCase(),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('manage_and_view_all_student_examination_marks'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _subtleText,
              ),
            ),
          ],
        ),
        Row(
          children: [
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedClassroom.value?.name ?? AppHelper.translate('select_class').toTitleCase(),
                icon: EvaIcons.inboxOutline,
                color: Theme.of(context).primaryColor,
                isActive: controller.selectedClassroom.value != null,
                onTap: () => _openClassroomSelection(),
              ),
            ),
            const SizedBox(width: 12),
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedSubject.value?.name ?? AppHelper.translate('all_subjects').toTitleCase(),
                icon: EvaIcons.bookOutline,
                color: Theme.of(context).primaryColor,
                isActive: controller.selectedSubject.value != null,
                onTap: () => _openSubjectSelection(),
              ),
            ),
            const SizedBox(width: 12),
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedDateRange.value != null ? "${DateFormat('dd MMM').format(controller.selectedDateRange.value!.start)} - ${DateFormat('dd MMM').format(controller.selectedDateRange.value!.end)}" : AppHelper.translate('all_time').toTitleCase(),
                icon: EvaIcons.calendarOutline,
                color: Theme.of(context).primaryColor,
                isActive: true,
                onTap: () => _pickDateRange(context),
              ),
            ),
            const SizedBox(width: 12),
            DynamicButton(
              onTap: !isAuthorized ? null : () => controller.navigateToForm(context),
              builder: (isHovered) => Row(
                children: [
                  const Icon(EvaIcons.plus, size: 20, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate('add_mark').toSentenceCase(),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ===========================================================================
  // MOBILE LAYOUT
  // ===========================================================================
  Widget _buildMobileLayout() {
    return Column(
      children: [
        //const MobileAppbar(),
        //_buildMobileHeader(),
        SizedBox(height: 8),
        _buildFiltersMobileLikeReport(),
        Expanded(
          child: Obx(() {
            if (controller.isLoading.value || controller.firstLoading.value) {
              return const Center(child: LoadingAnimationWidget());
            }
            if (controller.listData.isEmpty) return _buildEmptyState();

            return _buildMobileStudentList(); // Mobile Card List
          }),
        ),
      ],
    );
  }

  // Widget _buildMobileHeader() {
  //   return Padding(
  //     padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
  //     child: Row(
  //       mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //       children: [
  //         Expanded(
  //           child: Column(
  //             crossAxisAlignment: CrossAxisAlignment.start,
  //             children: [
  //               Text(
  //                 AppHelper.translate('student_marks').toTitleCase(),
  //                 style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
  //               ),
  //               Obx(
  //                 () => Text(
  //                   "${controller.listData.length} ${AppHelper.translate('records')}",
  //                   style: TextStyle(fontSize: 12, color: _subtleText, fontWeight: FontWeight.w600),
  //                 ),
  //               ),
  //             ],
  //           ),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  Widget _buildFiltersMobileLikeReport() {
    return Container(
      // Reduced bottom padding from 16 to 12 for a tighter look
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: _softShadow,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedClassroom.value?.name ?? AppHelper.translate('class'),
                icon: EvaIcons.inboxOutline,
                color: Theme.of(context).primaryColor,
                isActive: controller.selectedClassroom.value != null,
                onTap: () => _openClassroomSelection(),
              ),
            ),
            const SizedBox(width: 6), // Reduced gap from 8 to 6
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedSubject.value?.name ?? AppHelper.translate('subject'),
                icon: EvaIcons.bookOutline,
                color: Theme.of(context).primaryColor,
                isActive: controller.selectedSubject.value != null,
                onTap: () => _openSubjectSelection(),
              ),
            ),
            const SizedBox(width: 6), // Reduced gap from 8 to 6
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedDateRange.value != null ? "${DateFormat('dd MMM').format(controller.selectedDateRange.value!.start)} - ${DateFormat('dd MMM').format(controller.selectedDateRange.value!.end)}" : AppHelper.translate('all_time').toTitleCase(),
                icon: EvaIcons.calendarOutline,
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
  // MOBILE: LIST OF ASSESSMENTS (RECORDS) MODAL
  // ===========================================================================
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
                  Icon(EvaIcons.fileOutline, color: _primaryColor, size: 22),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('assessment_records'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 4),
              Text(AppHelper.translate('select_a_record_to_view_details'), style: TextStyle(color: _subtleText, fontSize: 13)),
              const SizedBox(height: 20),
              Expanded(
                child: controller.listData.isEmpty
                    ? Center(
                        child: Text(AppHelper.translate('no_records_found'), style: TextStyle(color: _subtleText)),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        physics: const BouncingScrollPhysics(),
                        itemCount: controller.listData.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final mark = controller.listData[index];
                          final role = controller.user.value?.role;
                          final isAuthorized = role == 'admin' || role == 'teacher';
                          return InkWell(
                            onTap: !isAuthorized
                                ? null
                                : () {
                                    Navigator.pop(context); // Close list
                                    _showMarkDetailsModal(mark); // Open detail/edit modal
                                  },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: _softShadow,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(color: _primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                                    child: Icon(Remix.file_text_line, color: _primaryColor, size: 20),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          mark.title ?? '-',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Text(
                                              mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-',
                                              style: TextStyle(fontSize: 12, color: _subtleText, fontWeight: FontWeight.w600),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(color: _primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                                              child: Text(
                                                AppHelper.translate(StudentMarksModel.markTypeString(mark.markType) ?? 'mark').toUpperCase(),
                                                style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: _primaryColor),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Remix.arrow_right_s_line, color: _subtleText),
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

  // ===========================================================================
  // MOBILE: CARD-BASED LIST
  // ===========================================================================
  Widget _buildMobileStudentList() {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      physics: const BouncingScrollPhysics(),
      itemCount: controller.listStudent.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final student = controller.listStudent[i];

        // Pre-calculate stats for the card
        double totalWeightedScore = 0.0;
        double totalWeightAttempted = 0.0;

        for (var mark in controller.listData) {
          final score = mark.marksData?[student.id]?['score'];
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
          onTap: () => _showMobileStudentDetailsModal(student, totalWeightedScore, totalWeightAttempted, averagePercent),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(12), // Compact padding
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(_isDark ? 0.2 : 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: _primaryColor.withOpacity(0.1),
                  radius: 18, // Compact radius
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(color: _primaryColor, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 12), // Reduced spacing
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student.name ?? '-',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13), // Title FontSize 13
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "${AppHelper.translate('total_marks')}: ${totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-'}",
                        style: TextStyle(color: _subtleText, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: totalWeightAttempted > 0 ? _getScoreColor(averagePercent, 100).withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    totalWeightAttempted > 0 ? "${averagePercent.toStringAsFixed(1)}%" : '-',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13, // Made slightly smaller to match compact theme
                      color: totalWeightAttempted > 0 ? _getScoreColor(averagePercent, 100) : _subtleText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
                // Header: Student Name & Stats
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ImageWidget(
                      imageUrl: student.image,
                      bgColor: AppHelper.getBgImageColor(student.id),
                      initial: AppHelper.getInitials(student.name),
                      initialFontSize: 11,
                      borderRadius: 40,
                      width: 40,
                      height: 40,
                    ),

                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? AppHelper.translate('unknown'),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppHelper.translate('student_records'),
                            style: TextStyle(fontSize: 13, color: _subtleText, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Overall Stats Card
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
                              style: TextStyle(fontSize: 11, color: _subtleText, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.blue),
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
                              style: TextStyle(fontSize: 11, color: _subtleText, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              totalWeightAttempted > 0 ? "${averagePercent.toStringAsFixed(1)}%" : '-',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: totalWeightAttempted > 0 ? _getScoreColor(averagePercent, 100) : _subtleText),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact, // Make visual density compact
                        onPressed: totalWeightAttempted > 0 ? () => _showCalculationFormulaModal(student) : null,
                        icon: const Icon(Remix.calculator_line),
                        color: _primaryColor,
                        tooltip: AppHelper.translate('view_calculation_breakdown'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Records List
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
                                      Text(mark.title ?? '-', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                      const SizedBox(height: 4),
                                      Text(
                                        mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-',
                                        style: TextStyle(fontSize: 11, color: _subtleText, fontWeight: FontWeight.w600),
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
                                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: _getScoreColor(score, mark.maxScore), height: 1),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.only(bottom: 2, left: 2),
                                            child: Text(
                                              "/ ${mark.maxScore.toInt()}",
                                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _subtleText),
                                            ),
                                          ),
                                        ],
                                      )
                                    else
                                      Text(
                                        "-",
                                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: _subtleText),
                                      ),

                                    const SizedBox(height: 6),
                                    Text(
                                      "${AppHelper.translate('weight')}: ${mark.weight.toInt()}%",
                                      style: TextStyle(fontSize: 10, color: _subtleText, fontWeight: FontWeight.w600),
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
                                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface, fontStyle: FontStyle.italic),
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
  // DESKTOP: CUSTOM BEAUTIFUL TABLE
  // ===========================================================================
  Widget _buildCustomMarksTable() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double fixedColsWidth = widthNo + (controller.listData.length * widthMark) + widthTotal + widthAvg;
        double minRequiredWidth = fixedColsWidth + widthName;

        // Stretches to fill container, or scrolls if it needs more space
        double tableWidth = math.max(constraints.maxWidth, minRequiredWidth);

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: _softShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: SizedBox(
                width: tableWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Sticky Header
                    _buildCustomHeader(),

                    // Scrollable Body
                    Expanded(
                      child: ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        itemCount: controller.listStudent.length,
                        itemBuilder: (context, i) {
                          return _buildCustomRow(i, controller.listStudent[i]);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCustomHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.05),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: widthNo,
            child: const Text('#', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ),
          Expanded(
            child: Text(AppHelper.translate('student_name').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ),

          for (var mark in controller.listData)
            SizedBox(
              width: widthMark,
              child: InkWell(
                onTap: () => _showMarkDetailsModal(mark),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(mark.dateTime != null ? DateFormat('dd/MM').format(mark.dateTime!.toDate()) : '-', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                          const SizedBox(width: 4),
                          Icon(Remix.information_line, size: 14, color: Theme.of(context).primaryColor),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Theme.of(context).primaryColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          AppHelper.translate(StudentMarksModel.markTypeString(mark.markType) ?? 'mark').toTitleCase(),
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).primaryColor,
                            letterSpacing: 0.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "W: ${mark.weight.toInt()}% | Max: ${mark.maxScore.toInt()}",
                        style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          SizedBox(
            width: widthTotal,
            child: Center(
              child: Text(AppHelper.translate('total').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ),
          SizedBox(
            width: widthAvg,
            child: Center(
              child: Text(AppHelper.translate('average').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomRow(int i, UserModel student) {
    double totalWeightedScore = 0.0;
    double totalWeightAttempted = 0.0;

    List<Widget> markCells = [];

    for (var mark in controller.listData) {
      final markData = mark.marksData?[student.id];
      final score = markData?['score'];
      final note = markData?['note'];

      if (score != null) {
        double s = (score as num).toDouble();
        double max = mark.maxScore > 0 ? mark.maxScore : 100.0;
        double w = mark.weight;

        totalWeightedScore += (s / max) * w;
        totalWeightAttempted += w;
      }

      markCells.add(
        SizedBox(
          width: widthMark,
          child: InkWell(
            onTap: score != null ? () => _showStudentMarkNoteModal(student, mark, score, note?.toString()) : null,
            borderRadius: BorderRadius.circular(6),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: score != null
                    ? BoxDecoration(
                        color: _getScoreColor(score, mark.maxScore).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      )
                    : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      score?.toString() ?? '-',
                      style: TextStyle(
                        fontSize: 13,
                        color: score != null ? _getScoreColor(score, mark.maxScore) : _subtleText,
                        fontWeight: score != null ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    if (note != null && note.toString().trim().isNotEmpty) ...[
                      const SizedBox(width: 4),
                      Icon(Remix.chat_4_fill, size: 10, color: _getScoreColor(score, mark.maxScore)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    double averagePercent = totalWeightAttempted > 0 ? (totalWeightedScore / totalWeightAttempted) * 100 : 0.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {}, // Allows smooth hover effect
        hoverColor: Theme.of(context).primaryColor.withOpacity(0.02),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.05))),
          ),
          child: Row(
            children: [
              SizedBox(
                width: widthNo,
                child: Text('${i + 1}', style: TextStyle(fontSize: 13, color: _subtleText)),
              ),
              Expanded(
                child: Text(
                  student.name ?? '-',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              ...markCells,

              // TOTAL
              SizedBox(
                width: widthTotal,
                child: InkWell(
                  onTap: totalWeightAttempted > 0 ? () => _showCalculationFormulaModal(student) : null,
                  borderRadius: BorderRadius.circular(6),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        totalWeightAttempted > 0 ? totalWeightedScore.toStringAsFixed(1) : '-',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue, fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ),

              // AVERAGE
              SizedBox(
                width: widthAvg,
                child: InkWell(
                  onTap: totalWeightAttempted > 0 ? () => _showCalculationFormulaModal(student) : null,
                  borderRadius: BorderRadius.circular(6),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: totalWeightAttempted > 0
                          ? BoxDecoration(
                              color: _getScoreColor(averagePercent, 100).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            )
                          : null,
                      child: Text(
                        totalWeightAttempted > 0 ? "${averagePercent.toStringAsFixed(1)}%" : '-',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: totalWeightAttempted > 0 ? _getScoreColor(averagePercent, 100) : _subtleText,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // DATE RANGE PICKER (UI Method)
  // ===========================================================================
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
        controller.selectedDateRange.value = drp.DateRange(
          pickDateRange.start,
          DateTime(pickDateRange.end.year, pickDateRange.end.month, pickDateRange.end.day, 23, 59, 59),
        );
      } else {
        controller.selectedDateRange.value = null;
      }
      controller.fetchData();
    }
  }

  // ===========================================================================
  // DETAILED MODALS
  // ===========================================================================

  void _showStudentMarkNoteModal(UserModel student, StudentMarksModel mark, dynamic score, String? note) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: SingleChildScrollView(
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
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ImageWidget(
                      imageUrl: student.image,
                      height: 40,
                      width: 40,
                      borderRadius: 30,
                      initialFontSize: 11,
                      initial: AppHelper.getInitials(student.name),
                      bgColor: AppHelper.getBgImageColor(student.id),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? AppHelper.translate('unknown_student'),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "${AppHelper.translate(StudentMarksModel.markTypeString(mark.markType) ?? 'mark').toTitleCase()} • ${mark.title ?? AppHelper.translate('assessment')} • ${mark.dateTime != null ? DateFormat('dd MMM yyyy').format(mark.dateTime!.toDate()) : '-'}",
                            style: TextStyle(fontSize: 12, color: _subtleText, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: _softShadow,
                  ),
                  child: Column(
                    children: [
                      Text(
                        AppHelper.translate('student_score').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _subtleText, letterSpacing: 1),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            score.toString(),
                            style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: _getScoreColor(score, mark.maxScore), height: 1),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4, left: 4),
                            child: Text(
                              "/ ${mark.maxScore.toInt()}",
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _subtleText),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          "${AppHelper.translate('weight')}: ${mark.weight.toInt()}%",
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blue),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                Text(
                  AppHelper.translate('class_comparison'),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _subtleText),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: _infoItem(EvaIcons.pieChartOutline, AppHelper.translate('average'), controller.getAverageScore(mark).toStringAsFixed(1), color: Colors.blue)),
                      Expanded(child: _infoItem(EvaIcons.arrowUpwardOutline, AppHelper.translate('highest'), controller.getHighestScore(mark).toStringAsFixed(1), color: Colors.green)),
                      Expanded(child: _infoItem(EvaIcons.arrowDownwardOutline, AppHelper.translate('lowest'), controller.getLowestScore(mark).toStringAsFixed(1), color: Colors.orange)),
                    ],
                  ),
                ),

                if (note != null && note.trim().isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    AppHelper.translate('teachers_note'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _subtleText),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      note,
                      style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 24),
                  Center(
                    child: Text(
                      AppHelper.translate('no_teachers_note'),
                      style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: _subtleText),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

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
                  child: Text(mark.title ?? AppHelper.translate('assessment'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    "(${s.toStringAsFixed(1)} / ${max.toInt()}) × ${w.toInt()}%",
                    style: TextStyle(fontFamily: 'monospace', color: _subtleText, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    weightedPortion.toStringAsFixed(2),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.blue),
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
                  Icon(Remix.calculator_line, color: _primaryColor, size: 24),
                  const SizedBox(width: 12),
                  Text(AppHelper.translate('calculation_breakdown'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                "${AppHelper.translate('student_name')}: ${student.name}",
                style: TextStyle(fontSize: 13, color: _subtleText, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 24),

              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: _softShadow,
                  ),
                  child: ListView(
                    children: [
                      Text(
                        AppHelper.translate('step_1_weighted_scores').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _subtleText, letterSpacing: 1),
                      ),
                      const SizedBox(height: 12),
                      ...breakdownWidgets,
                      Divider(height: 32, color: Theme.of(context).dividerColor.withOpacity(0.1)),

                      Text(
                        AppHelper.translate('step_2_totals').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _subtleText, letterSpacing: 1),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("${AppHelper.translate('total_weight_attempted')}:", style: const TextStyle(fontSize: 13)),
                          Text(
                            "${totalWeightAttempted.toStringAsFixed(1)}%",
                            style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'monospace'),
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
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue, fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                      Divider(height: 32, color: Theme.of(context).dividerColor.withOpacity(0.1)),

                      Text(
                        AppHelper.translate('final_average').toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _subtleText, letterSpacing: 1),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppHelper.translate('total_weighted_score_formula'),
                        style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            finalAverage.toStringAsFixed(1),
                            style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: _getScoreColor(finalAverage, 100), height: 1),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6, left: 4),
                            child: Text(
                              "%",
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _subtleText),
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
                          decoration: BoxDecoration(color: _primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(50)),
                          child: Text(
                            AppHelper.translate(StudentMarksModel.markTypeString(mark.markType) ?? 'mark').toUpperCase(),
                            style: TextStyle(color: _primaryColor, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          mark.title ?? AppHelper.translate('assessment_details'),
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: _softShadow,
                ),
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
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _subtleText),
                ),
                const SizedBox(height: 8),
                Text(mark.description!, style: const TextStyle(fontSize: 13, height: 1.5)),
              ],
              const SizedBox(height: 32),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: const BorderSide(color: Colors.red),
                        foregroundColor: Colors.red,
                      ),
                      icon: const Icon(Remix.delete_bin_line, size: 18),
                      label: Text(AppHelper.translate('delete')),
                      onPressed: () {
                        Navigator.pop(context);
                        _confirmDelete(mark);
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      icon: const Icon(Remix.edit_line, size: 18),
                      label: Text(AppHelper.translate('edit')),
                      onPressed: () {
                        Navigator.pop(context);
                        controller.navigateToForm(context, mark: mark);
                      },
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

  Widget _infoItem(IconData icon, String label, String value, {Color? color}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color ?? _subtleText),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: TextStyle(fontSize: 10, color: _subtleText, fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color ?? Theme.of(context).colorScheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // MISC HELPERS
  // ===========================================================================
  Color _getScoreColor(dynamic score, double maxScore) {
    double s = (score as num).toDouble();
    double percent = (s / maxScore) * 100;
    if (percent >= 80) return Colors.green;
    if (percent >= 60) return Colors.orange;
    return Colors.red;
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(EvaIcons.fileTextOutline, size: 44, color: _subtleText),
          const SizedBox(height: 16),
          Text(AppHelper.translate('no_data'), style: TextStyle(color: _subtleText, fontSize: 16)),
        ],
      ),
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

  // ===========================================================================
  // Selection Bottom Sheets
  // ===========================================================================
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
                    child: Icon(EvaIcons.inboxOutline, color: Theme.of(context).primaryColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    AppHelper.translate('select_class').toTitleCase(),
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Theme.of(context).colorScheme.onSurface),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                itemCount: controller.listClassroom.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (ctx, idx) {
                  final classroom = controller.listClassroom[idx];
                  final isSelected = controller.selectedClassroom.value?.id == classroom.id;
                  return _buildSelectionItem(
                    title: classroom.name ?? '—',
                    imageUrl: classroom.image,
                    icon: Remix.community_line,
                    isSelected: isSelected,
                    onTap: () {
                      controller.onClassroomChanged(classroom);
                      Navigator.pop(ctx);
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
                    child: Icon(EvaIcons.bookOutline, color: Theme.of(context).primaryColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    AppHelper.translate('select_subject').toTitleCase(),
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Theme.of(context).colorScheme.onSurface),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                itemCount: controller.listSubject.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (ctx, idx) {
                  final subject = controller.listSubject[idx];
                  final isSelected = controller.selectedSubject.value?.id == subject.id;
                  return _buildSelectionItem(
                    title: subject.name ?? '—',
                    subtitle: subject.code != null ? "${AppHelper.translate('code')}: ${subject.code}" : null,
                    imageUrl: subject.image,
                    icon: Remix.book_mark_line,
                    isSelected: isSelected,
                    onTap: () {
                      controller.onSubjectChanged(subject);
                      Navigator.pop(ctx);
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

  Widget _buildSelectionItem({required String title, String? subtitle, String? imageUrl, required IconData icon, required bool isSelected, required VoidCallback onTap}) {
    return InkWell(
      hoverColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(_isDark ? 0.2 : 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: isSelected ? Border.all(color: Theme.of(context).primaryColor, width: 2) : Border.all(color: Colors.transparent, width: 2),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                image: imageUrl != null && imageUrl.isNotEmpty ? DecorationImage(image: NetworkImage(imageUrl), fit: BoxFit.cover) : null,
              ),
              child: imageUrl == null || imageUrl.isEmpty ? Icon(icon, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)) : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface),
                  ),
                  if (subtitle != null) ...[const SizedBox(height: 4), Text(subtitle, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)))],
                ],
              ),
            ),
            if (isSelected)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: Theme.of(context).primaryColor, shape: BoxShape.circle),
                child: const Icon(Remix.check_line, size: 16, color: Colors.white),
              ),
          ],
        ),
      ),
    );
  }
}

class _SoftDropdownButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isActive;
  final VoidCallback onTap;

  const _SoftDropdownButton({
    required this.label,
    required this.icon,
    required this.color,
    this.isActive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    bool isMobile = ResponsiveBuilder.isMobile(context); // Check if on mobile

    Color bgColor = isActive ? color.withOpacity(isDark ? 0.2 : 0.12) : (isDark ? Colors.white.withOpacity(0.05) : const Color(0xFFF3F4F6));

    // Dynamic sizing values based on screen type
    double hPadding = isMobile ? 10.0 : 14.0;
    double vPadding = isMobile ? 8.0 : 10.0;
    double iconSize = isMobile ? 15.0 : 18.0;
    double fontSize = isMobile ? 11.5 : 13.0;
    double gap = isMobile ? 6.0 : 8.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12), // Slightly softer radius for compact buttons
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
                constraints: BoxConstraints(maxWidth: isMobile ? 150 : 220), // Tighter constraint for mobile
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
}
