import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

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

  // Colors Palette matching Curriculum Screen
  final Color _primarySoft = const Color(0xFF5B8DEF);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<ClassStudyProgramController>(tag: 'class_${widget.classroomId}')) {
      controller = Get.find<ClassStudyProgramController>(tag: 'class_${widget.classroomId}');
    } else {
      controller = Get.put(
        ClassStudyProgramController(context: context, classroomId: widget.classroomId),
        tag: 'class_${widget.classroomId}',
      );
    }
  }

  Color _getSubjectColor(String subjectName) {
    final List<Color> softColors = [
      const Color(0xFF6B9DFE),
      const Color(0xFFA78BFA),
      const Color(0xFF34D399),
      const Color(0xFFFBBF24),
      const Color(0xFFFB7185),
      const Color(0xFF2DD4BF),
    ];
    int index = subjectName.codeUnits.fold(0, (p, c) => p + c);
    return softColors[index % softColors.length];
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final lessonTitle = AppHelper.translate('lesson').toTitleCase();
    final String greetingText = isStudent ? AppHelper.translate('greeting_student') : AppHelper.translate('greeting_teacher');

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: _textMain),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Text(
          lessonTitle.toUpperCase(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: _textSub,
            letterSpacing: 1.2,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => controller.refreshData(),
            icon: Icon(Remix.refresh_line, size: 18, color: _textSub),
            splashRadius: 20,
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget(height: 30));
        }

        final grouped = controller.groupedItems;

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  if (isDesktop && !_isDark) BoxShadow(color: _primarySoft.withOpacity(0.1), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
                ],
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: RefreshIndicator(
                  onRefresh: () => controller.refreshData(),
                  color: _primarySoft,
                  backgroundColor: _cardBg,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    padding: EdgeInsets.fromLTRB(isDesktop ? 32 : 16, 24, isDesktop ? 32 : 16, 100),
                    children: [
                      // === INNER HEADER ===
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                            child: Icon(Remix.file_list_3_line, color: _primarySoft, size: 20),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lessonTitle,
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _textMain),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  greetingText,
                                  style: TextStyle(fontSize: 12, color: _textSub),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // === SEARCH & FILTER BAR ===
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 45,
                              child: TextField(
                                controller: controller.searchTextController,
                                onChanged: controller.onSearchTextChanged,
                                style: TextStyle(fontSize: 12, color: _textMain),
                                decoration: AppDecoration.customInputDecoration(
                                  context,
                                  hintText: AppHelper.translate('search_material'),
                                  prefixIcon: Icon(Remix.search_line, color: _textSub, size: 16),
                                  bgColor: _scaffoldBg,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Obx(() {
                            final isActive = controller.selectedSubjectId.value.isNotEmpty;
                            return InkWell(
                              onTap: _showFilterBottomSheet,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                height: 45,
                                width: 45,
                                decoration: BoxDecoration(
                                  color: isActive ? _primarySoft : _scaffoldBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: isActive ? _primarySoft : _borderColor),
                                ),
                                child: Icon(
                                  Remix.filter_3_line,
                                  color: isActive ? Colors.white : _textSub,
                                  size: 16,
                                ),
                              ),
                            );
                          }),
                        ],
                      ),

                      const SizedBox(height: 24),
                      Divider(color: _borderColor, height: 1),
                      const SizedBox(height: 24),

                      // === LIST GROUPING NODE ===
                      if (controller.items.isEmpty)
                        _buildEmptyState(lessonTitle)
                      else if (grouped.isEmpty && (controller.searchQuery.isNotEmpty || controller.selectedSubjectId.isNotEmpty))
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: Column(
                              children: [
                                Icon(Remix.search_eye_line, size: 36, color: _textSub.withOpacity(0.5)),
                                const SizedBox(height: 12),
                                Text(AppHelper.translate('no_results_found'), style: TextStyle(color: _textSub, fontSize: 12)),
                              ],
                            ),
                          ),
                        )
                      else
                        ListView.builder(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: grouped.length,
                          itemBuilder: (context, index) {
                            final entry = grouped.entries.elementAt(index);
                            return _buildGroupNode(entry.key, entry.value);
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // --- FUTURISTIC NODE GROUPING INTERAKTIF ---
  Widget _buildGroupNode(String compositeKey, List<StudyProgram> programs) {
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

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. NODE ANCHOR (Clickable Header)
          InkWell(
            onTap: () {
              final currentState = expandedNodes[compositeKey] ?? true;
              expandedNodes[compositeKey] = !currentState;
            },
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: subjectColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: subjectColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                subjectName,
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain, letterSpacing: -0.1),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: subjectColor.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                (subject?.code ?? 'MDL').toUpperCase(),
                                style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: subjectColor, letterSpacing: 0.5),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            ImageWidget(
                              imageUrl: teacherPhoto,
                              width: 16,
                              height: 16,
                              borderRadius: 8,
                              initialFontSize: 8,
                              initial: AppHelper.getInitials(teacherName),
                              bgColor: AppHelper.getBgImageColor(teacher?.id),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                teacherName,
                                style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.w500),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  AnimatedRotation(
                    turns: isExpanded ? 0.0 : -0.25,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Remix.arrow_down_s_line, size: 16, color: _textSub),
                  ),
                ],
              ),
            ),
          ),

          // 2. TIMELINE INNER PATH & CHILDREN LIST
          if (isExpanded)
            Container(
              margin: const EdgeInsets.only(left: 11),
              padding: const EdgeInsets.only(left: 24, bottom: 16, top: 12),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: subjectColor.withOpacity(0.2), width: 1.5)),
              ),
              child: Column(
                children: programs.asMap().entries.map((e) {
                  final idx = e.key;
                  final program = e.value;
                  return Padding(
                    padding: EdgeInsets.only(bottom: idx == programs.length - 1 ? 0 : 12),
                    child: _buildNodeProgramTile(program, subjectColor),
                  );
                }).toList(),
              ),
            )
          else
            const SizedBox(height: 12),
        ],
      );
    });
  }

  // --- CHILD LIST TILE CARDS ---
  Widget _buildNodeProgramTile(StudyProgram program, Color subjectColor) {
    return InkWell(
      onTap: () => context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${program.id}'),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF1E1E1E) : _scaffoldBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 48,
                height: 48,
                child: (program.image != null && program.image!.isNotEmpty)
                    ? ImageWidget(imageUrl: program.image!)
                    : Container(
                        color: subjectColor.withOpacity(0.08),
                        child: Icon(Remix.book_read_line, color: subjectColor, size: 20),
                      ),
              ),
            ),
            const SizedBox(width: 14),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    program.name,
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, height: 1.3, color: _textMain),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  _buildSoftProgressBar(program, subjectColor),
                ],
              ),
            ),
            const SizedBox(width: 12),

            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _cardBg,
                shape: BoxShape.circle,
                border: Border.all(color: _borderColor),
              ),
              child: Icon(Remix.arrow_right_s_line, color: _textSub, size: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSoftProgressBar(StudyProgram program, Color subjectColor) {
    return Obx(() {
      final progress = controller.completionRate[program.id] ?? 0.0;
      final missingCount = controller.missingActivities[program.id] ?? 0;

      final percent = (progress * 100).toInt();
      final displayPercent = percent > 100 ? 100 : percent;
      final isDone = displayPercent == 100;

      final progressColor = isDone ? const Color(0xFF10B981) : subjectColor;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('progress'),
                style: TextStyle(fontSize: 9, color: _textSub, fontWeight: FontWeight.w500),
              ),
              Row(
                children: [
                  if (isStudent && missingCount > 0)
                    InkWell(
                      onTap: () {
                        AppSnackbar.warning(context, AppHelper.translate('missing_activities', args: [missingCount.toString()]));
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(Remix.error_warning_line, color: const Color(0xFFFB7185), size: 10),
                      ),
                    ),
                  Text(
                    "$displayPercent%",
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 9, color: progressColor),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: _borderColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutQuint,
                    height: 4,
                    width: constraints.maxWidth * (progress > 1.0 ? 1.0 : progress),
                    decoration: BoxDecoration(
                      color: progressColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      );
    });
  }

  // --- FILTER MODAL SHEET ---
  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
          decoration: BoxDecoration(
            color: _scaffoldBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: _borderColor, borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppHelper.translate('filter_subject'),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textMain),
                    ),
                    if (controller.selectedSubjectId.isNotEmpty)
                      InkWell(
                        onTap: () {
                          controller.setSubjectFilter('');
                          Navigator.pop(context);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: Text(
                            AppHelper.translate('reset'),
                            style: TextStyle(color: _primarySoft, fontWeight: FontWeight.w600, fontSize: 11),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Divider(color: _borderColor),
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    children: [
                      _buildFilterItem(
                        icon: Remix.grid_line,
                        title: AppHelper.translate('all_subjects'),
                        isSelected: controller.selectedSubjectId.value.isEmpty,
                        onTap: () {
                          controller.setSubjectFilter('');
                          Navigator.pop(context);
                        },
                      ),
                      ...controller.subjects.map((subject) {
                        final isSelected = controller.selectedSubjectId.value == subject.id;
                        return _buildFilterItem(
                          icon: Remix.book_3_line,
                          title: subject.name ?? AppHelper.translate('unknown'),
                          isSelected: isSelected,
                          onTap: () {
                            controller.setSubjectFilter(subject.id);
                            Navigator.pop(context);
                          },
                        );
                      }),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterItem({
    required IconData icon,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isSelected ? _primarySoft.withOpacity(0.1) : _cardBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isSelected ? _primarySoft.withOpacity(0.2) : _borderColor),
        ),
        child: Icon(icon, color: isSelected ? _primarySoft : _textSub, size: 14),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          fontSize: 12,
          color: isSelected ? _textMain : _textSub,
        ),
      ),
      trailing: isSelected ? Icon(Remix.check_line, color: _primarySoft, size: 16) : null,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
    );
  }

  Widget _buildEmptyState(String lessonTitle) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(shape: BoxShape.circle, color: _borderColor),
            child: Icon(Remix.file_list_3_line, size: 36, color: _textSub),
          ),
          const SizedBox(height: 14),
          Text(
            AppHelper.translate('empty_lesson', args: [lessonTitle]),
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
          ),
          const SizedBox(height: 4),
          Text(
            isStudent ? AppHelper.translate('wait_for_teacher') : AppHelper.translate('material_will_appear_here'),
            style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }
}
