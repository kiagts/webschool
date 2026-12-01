import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/class_study_program_controller.dart';

class ClassStudyProgram extends StatefulWidget {
  final String classroomId;

  const ClassStudyProgram({super.key, required this.classroomId});

  @override
  State<ClassStudyProgram> createState() => _ClassStudyProgramState();
}

class _ClassStudyProgramState extends State<ClassStudyProgram> {
  late ClassStudyProgramController controller;
  UserModel? get user => Get.find<UserController>().userData.value;
  bool get isStudent => user?.role == 'student';

  final RxMap<String, bool> expandedNodes = <String, bool>{}.obs;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.06) : Theme.of(context).dividerColor.withOpacity(0.06);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).hintColor;

  Color get _indigo => const Color(0xFF3B82F6);
  Color get _emerald => const Color(0xFF10B981);
  Color get _amber => const Color(0xFFF59E0B);

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<ClassStudyProgramController>(
      tag: 'class_${widget.classroomId}',
    )) {
      controller = Get.find<ClassStudyProgramController>(
        tag: 'class_${widget.classroomId}',
      );
    } else {
      controller = Get.put(
        ClassStudyProgramController(
          context: context,
          classroomId: widget.classroomId,
        ),
        tag: 'class_${widget.classroomId}',
      );
    }
  }

  Color _getSubjectColor(String subjectName) {
    const List<Color> softColors = [
      Color(0xFF3B82F6),
      Color(0xFF6366F1),
      Color(0xFF10B981),
      Color(0xFF8B5CF6),
      Color(0xFF06B6D4),
      Color(0xFFF59E0B),
    ];
    final int index = subjectName.codeUnits.fold(0, (p, c) => p + c);
    return softColors[index % softColors.length];
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final lessonTitle = AppHelper.translate('lesson').toTitleCase();

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: _cardBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(Remix.arrow_left_line, size: 20, color: _textMain),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              lessonTitle,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: _textMain,
              ),
            ),
            Text(
              '${AppHelper.translate('subject').toTitleCase()} & ${AppHelper.translate('modules').toTitleCase()}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: _textSub,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => controller.refreshData(),
            icon: Icon(Remix.refresh_line, size: 18, color: _textSub),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _borderColor),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget(height: 30));
        }

        final grouped = controller.groupedItems;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: RefreshIndicator(
              onRefresh: () => controller.refreshData(),
              color: _indigo,
              backgroundColor: _cardBg,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 24 : 16,
                  16,
                  isDesktop ? 24 : 16,
                  60,
                ),
                children: [
                  if (controller.items.isNotEmpty) ...[
                    _buildLearningOverviewCard(),
                    const SizedBox(height: 14),
                  ],

                  _buildSearchAndFilterSection(),
                  const SizedBox(height: 16),

                  if (controller.items.isEmpty)
                    _buildEmptyState(lessonTitle)
                  else if (grouped.isEmpty)
                    _buildNoFilterMatchState()
                  else
                    ...grouped.entries.map(
                      (entry) => _buildSubjectSectionCard(
                        entry.key,
                        entry.value,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildLearningOverviewCard() {
    final totalModules = controller.items.length;
    int completedModules = 0;
    int pendingMandatoryActivities = 0;
    double sumProgress = 0.0;

    for (final p in controller.items) {
      final rate = (controller.completionRate[p.id] ?? 0.0).clamp(0.0, 1.0);
      final missing = controller.missingActivities[p.id] ?? 0;

      sumProgress += rate;
      pendingMandatoryActivities += missing;
      if (rate >= 0.999 && missing == 0) {
        completedModules++;
      }
    }

    final avgPct = totalModules > 0 ? (sumProgress / totalModules) * 100.0 : 0.0;
    final inProgressModules = math.max(0, totalModules - completedModules);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _indigo.withOpacity(_isDark ? 0.28 : 0.18),
              width: 0.8,
            ),
            gradient: LinearGradient(
              colors: [
                _indigo.withOpacity(_isDark ? 0.14 : 0.065),
                const Color(0xFF38BDF8).withOpacity(_isDark ? 0.06 : 0.03),
                Colors.transparent,
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _indigo.withOpacity(_isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Remix.book_open_line, size: 19, color: _indigo),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isStudent ? AppHelper.translate('your_progress').toTitleCase() : AppHelper.translate('overall_progress').toTitleCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _textMain,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isStudent && pendingMandatoryActivities > 0 ? '$pendingMandatoryActivities ${AppHelper.translate('needs_attention')}' : '$completedModules / $totalModules ${AppHelper.translate('modules')} ${AppHelper.translate('completed')}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isStudent && pendingMandatoryActivities > 0 ? _amber : _textSub,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _indigo.withOpacity(_isDark ? 0.22 : 0.11),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _indigo.withOpacity(0.28), width: 0.7),
                    ),
                    child: Text(
                      '${avgPct.toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _indigo,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: (avgPct / 100.0).clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: _indigo.withOpacity(_isDark ? 0.14 : 0.10),
                  valueColor: AlwaysStoppedAnimation<Color>(_indigo),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildOverviewStatCol(
                AppHelper.translate('modules').toTitleCase(),
                '$totalModules',
                _indigo,
                Remix.folder_open_line,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildOverviewStatCol(
                AppHelper.translate('completed').toTitleCase(),
                '$completedModules',
                _emerald,
                Remix.checkbox_circle_line,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildOverviewStatCol(
                isStudent ? AppHelper.translate('pending').toTitleCase() : AppHelper.translate('in_progress').toTitleCase(),
                '$inProgressModules',
                _amber,
                Remix.time_line,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOverviewStatCol(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withOpacity(_isDark ? 0.28 : 0.18), width: 0.8),
        gradient: LinearGradient(
          colors: [color.withOpacity(_isDark ? 0.13 : 0.055), Colors.transparent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: _textSub),
                ),
              ),
              Icon(icon, size: 14, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w600,
              color: _textMain,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilterSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 40,
          child: TextField(
            controller: controller.searchTextController,
            onChanged: controller.onSearchTextChanged,
            style: TextStyle(fontSize: 12.5, color: _textMain),
            decoration: InputDecoration(
              hintText: AppHelper.translate('search_material'),
              hintStyle: TextStyle(fontSize: 12, color: _textSub),
              prefixIcon: Icon(Remix.search_line, color: _textSub, size: 16),
              suffixIcon: Obx(
                () => controller.searchQuery.value.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          controller.searchTextController.clear();
                          controller.searchQuery.value = '';
                        },
                        icon: Icon(
                          Remix.close_circle_fill,
                          size: 16,
                          color: _textSub,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              filled: true,
              fillColor: _cardBg,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide(color: _borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide(color: _borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide(color: _indigo.withOpacity(0.4)),
              ),
            ),
          ),
        ),

        if (controller.subjects.isNotEmpty) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildSubjectChip(
                  label: AppHelper.translate('all_subjects').toTitleCase(),
                  isSelected: controller.selectedSubjectId.value.isEmpty,
                  onTap: () => controller.setSubjectFilter(''),
                ),
                ...controller.subjects.map((subj) {
                  final isSel = controller.selectedSubjectId.value == subj.id;
                  return _buildSubjectChip(
                    label: subj.name ?? AppHelper.translate('subject').toTitleCase(),
                    isSelected: isSel,
                    onTap: () => controller.setSubjectFilter(isSel ? '' : subj.id),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSubjectChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? _indigo.withOpacity(0.1) : _cardBg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isSelected ? _indigo.withOpacity(0.3) : _borderColor,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? _indigo : _textSub,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubjectSectionCard(
    String compositeKey,
    List<StudyProgram> programs,
  ) {
    final parts = compositeKey.split('|');
    final subjectId = parts[0];
    final teacherId = parts.length > 1 ? parts[1] : '';

    final subject = controller.getSubjectById(subjectId);
    final teacher = controller.getAuthorById(teacherId);

    final subjectName = subject?.name ?? AppHelper.translate('general').toTitleCase();
    final teacherName = teacher?.name ?? AppHelper.translate('teacher');
    final teacherPhoto = teacher?.image;
    final subjectColor = _getSubjectColor(subjectName);

    return Obx(() {
      final isExpanded = expandedNodes[compositeKey] ?? true;

      return Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: subjectColor.withOpacity(_isDark ? 0.26 : 0.18), width: 0.8),
          gradient: LinearGradient(
            colors: [
              subjectColor.withOpacity(_isDark ? 0.08 : 0.035),
              Colors.transparent,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () {
                expandedNodes[compositeKey] = !isExpanded;
              },
              borderRadius: BorderRadius.vertical(
                top: const Radius.circular(16),
                bottom: Radius.circular(isExpanded ? 0 : 16),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: subjectColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        Remix.book_2_line,
                        color: subjectColor,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subjectName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: _textMain,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              ImageWidget(
                                imageUrl: teacherPhoto,
                                width: 14,
                                height: 14,
                                borderRadius: 7,
                                initialFontSize: 7.5,
                                initial: AppHelper.getInitials(teacherName),
                                bgColor: AppHelper.getBgImageColor(teacher?.id),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  teacherName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _textSub,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: subjectColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${programs.length} ${AppHelper.translate('modules').toTitleCase()}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: subjectColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line,
                      size: 18,
                      color: _textSub,
                    ),
                  ],
                ),
              ),
            ),

            if (isExpanded) ...[
              Divider(height: 1, color: _borderColor),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: List.generate(programs.length, (idx) {
                    final program = programs[idx];
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: idx == programs.length - 1 ? 0 : 8,
                      ),
                      child: _buildStudentFriendlyModuleCard(
                        program,
                        subjectColor,
                        moduleNumber: idx + 1,
                      ),
                    );
                  }),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildStudentFriendlyModuleCard(
    StudyProgram program,
    Color subjectColor, {
    required int moduleNumber,
  }) {
    return Obx(() {
      final progress = (controller.completionRate[program.id] ?? 0.0).clamp(0.0, 1.0);
      final missingCount = controller.missingActivities[program.id] ?? 0;

      final displayPercent = (progress * 100).round().clamp(0, 100);
      final isDone = displayPercent >= 100 && missingCount == 0;
      final progressColor = isDone ? _emerald : subjectColor;

      return InkWell(
        onTap: () => context.push(
          '${AppUrl.classroom}/${widget.classroomId}/study-program/${program.id}',
        ),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _isDark ? Colors.white.withOpacity(0.025) : _scaffoldBg.withOpacity(0.6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: (program.image != null && program.image!.isNotEmpty)
                      ? ImageWidget(imageUrl: program.image!)
                      : Container(
                          color: subjectColor.withOpacity(0.1),
                          alignment: Alignment.center,
                          child: Text(
                            '$moduleNumber',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: subjectColor,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      program.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                        color: _textMain,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 4,
                              backgroundColor: subjectColor.withOpacity(0.1),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                progressColor,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$displayPercent%',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: isDone ? _emerald : _textSub,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),

              if (isStudent && missingCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _amber.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$missingCount ${AppHelper.translate('missing').toTitleCase()}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: _amber,
                    ),
                  ),
                )
              else
                Icon(
                  Remix.arrow_right_s_line,
                  size: 16,
                  color: _textSub.withOpacity(0.6),
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildNoFilterMatchState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        children: [
          Icon(Remix.search_eye_line, size: 34, color: _textSub),
          const SizedBox(height: 10),
          Text(
            AppHelper.translate('no_results_found'),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: _textMain,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppHelper.translate('try_different_keywords'),
            textAlign: TextAlign.center,
            style: TextStyle(color: _textSub, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String lessonTitle) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Remix.book_open_line, size: 38, color: _textSub),
          const SizedBox(height: 12),
          Text(
            AppHelper.translate('empty_lesson', args: [lessonTitle]),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
              color: _textMain,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isStudent ? AppHelper.translate('wait_for_teacher') : AppHelper.translate('material_will_appear_here'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: _textSub),
          ),
        ],
      ),
    );
  }
}
