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

  // State reaktif untuk melacak status Expand/Collapse tanpa mutasi saat build
  final RxMap<String, bool> expandedNodes = <String, bool>{}.obs;

  // Clean Futuristic Pastel Palette
  final Color _bgScaffold = const Color(0xFFF4F7FC);
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _accentGlow = const Color(0xFF5B8DEF).withOpacity(0.15);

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

  // Soft Colorful Palette untuk Node & Efek Pendaran Bayangan Card
  Color _getSubjectColor(String subjectName) {
    final List<Color> softColors = [
      const Color(0xFF6B9DFE), // Soft Blue
      const Color(0xFFA78BFA), // Soft Purple
      const Color(0xFF34D399), // Soft Emerald
      const Color(0xFFFBBF24), // Soft Amber
      const Color(0xFFFB7185), // Soft Rose
      const Color(0xFF2DD4BF), // Soft Cyan
    ];
    int index = subjectName.codeUnits.fold(0, (p, c) => p + c);
    return softColors[index % softColors.length];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    // Multi-Language Translations
    final lessonTitle = AppHelper.translate('lesson').toTitleCase();
    final String greetingText = isStudent ? AppHelper.translate('greeting_student') : AppHelper.translate('greeting_teacher');

    final scaffoldBg = isDesktop ? (isDark ? theme.scaffoldBackgroundColor : _bgScaffold) : theme.cardColor;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: isDark ? Colors.white70 : Colors.black87),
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
            color: isDark ? Colors.white60 : Colors.black54,
            letterSpacing: 1.5,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => controller.refreshData(),
            icon: const Icon(Remix.refresh_line, size: 18),
            splashRadius: 20,
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget(height: 40));
        }

        final grouped = controller.groupedItems;

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: RefreshIndicator(
              onRefresh: () => controller.refreshData(),
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: isDesktop ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10) : EdgeInsets.zero,
                children: [
                  Container(
                    margin: isDesktop ? const EdgeInsets.only(bottom: 40) : EdgeInsets.zero,
                    padding: EdgeInsets.all(isDesktop ? 30 : 20),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: isDesktop ? BorderRadius.circular(20) : BorderRadius.zero,
                      boxShadow: [
                        if (isDesktop && !isDark) BoxShadow(color: _accentGlow, blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
                      ],
                      border: isDesktop ? Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.white.withOpacity(0.5), width: 2) : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // === INNER HEADER ===
                        Row(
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
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                                  ),
                                  Text(
                                    greetingText,
                                    style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.4)),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        // === SEARCH & FILTER BAR ===
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 45,
                                child: TextField(
                                  controller: controller.searchTextController,
                                  onChanged: controller.onSearchTextChanged,
                                  style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurface),
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    hintText: AppHelper.translate('search_material'),
                                    prefixIcon: Icon(Remix.search_line, color: theme.disabledColor, size: 16),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Obx(() {
                              final isActive = controller.selectedSubjectId.value.isNotEmpty;
                              return InkWell(
                                onTap: () => _showFilterBottomSheet(theme),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  height: 45,
                                  width: 45,
                                  decoration: BoxDecoration(
                                    color: isActive ? _primarySoft : (isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA)),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: isActive ? _primarySoft : theme.dividerColor.withOpacity(0.05)),
                                  ),
                                  child: Icon(
                                    Remix.filter_3_line,
                                    color: isActive ? Colors.white : theme.disabledColor,
                                    size: 18,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),

                        const SizedBox(height: 24),

                        // === LIST GROUPING NODE ===
                        if (controller.items.isEmpty)
                          _buildEmptyState(lessonTitle, theme)
                        else if (grouped.isEmpty && (controller.searchQuery.isNotEmpty || controller.selectedSubjectId.isNotEmpty))
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 40),
                              child: Column(
                                children: [
                                  Icon(Remix.search_eye_line, size: 36, color: theme.disabledColor.withOpacity(0.5)),
                                  const SizedBox(height: 12),
                                  Text(AppHelper.translate('no_results_found'), style: TextStyle(color: theme.disabledColor, fontSize: 13)),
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
                              return _buildGroupNode(entry.key, entry.value, isDark, theme);
                            },
                          ),
                      ],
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

  // --- FUTURISTIC NODE GROUPING INTERAKTIF ---
  Widget _buildGroupNode(String compositeKey, List<StudyProgram> programs, bool isDark, ThemeData theme) {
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
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: subjectColor.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: subjectColor,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: subjectColor.withOpacity(0.6), blurRadius: 6)],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                subjectName,
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: theme.colorScheme.onSurface, letterSpacing: -0.1),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: subjectColor.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                (subject?.code ?? 'MDL').toUpperCase(),
                                style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: subjectColor, letterSpacing: 0.5),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            ImageWidget(
                              imageUrl: teacherPhoto,
                              width: 24,
                              height: 24,
                              borderRadius: 245,
                              initialFontSize: 10,
                              initial: AppHelper.getInitials(teacherName),
                              bgColor: AppHelper.getBgImageColor(teacher?.id),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                teacherName,
                                style: TextStyle(color: theme.disabledColor, fontSize: 11, fontWeight: FontWeight.w500),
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
                    child: Icon(Remix.arrow_down_s_line, size: 18, color: theme.disabledColor.withOpacity(0.5)),
                  ),
                ],
              ),
            ),
          ),

          // 2. TIMELINE INNER PATH & CHILDREN LIST
          // Menggunakan Column standar dengan perulangan List mapping menggantikan ListView bersarang
          if (isExpanded)
            Container(
              margin: const EdgeInsets.only(left: 9),
              padding: const EdgeInsets.only(left: 24, bottom: 16, top: 8),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: subjectColor.withOpacity(0.2), width: 2)),
              ),
              child: Column(
                children: programs.asMap().entries.map((e) {
                  final idx = e.key;
                  final program = e.value;
                  return Padding(
                    padding: EdgeInsets.only(bottom: idx == programs.length - 1 ? 0 : 10),
                    child: _buildNodeProgramTile(program, subjectColor, isDark, theme),
                  );
                }).toList(),
              ),
            )
          else
            const SizedBox(height: 12), // Jarak renggang antar node jika dicollape
        ],
      );
    });
  }

  // --- CHILD LIST TILE CARDS (NO BORDER, SOFT SHADOW) ---
  Widget _buildNodeProgramTile(StudyProgram program, Color subjectColor, bool isDark, ThemeData theme) {
    return InkWell(
      onTap: () => context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${program.id}'),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(color: subjectColor.withOpacity(isDark ? 0.04 : 0.06), blurRadius: 12, offset: const Offset(0, 3)),
          ],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 54,
                height: 54,
                child: (program.image != null && program.image!.isNotEmpty)
                    ? ImageWidget(imageUrl: program.image!)
                    : Container(
                        color: subjectColor.withOpacity(0.08),
                        child: Icon(Remix.book_read_line, color: subjectColor, size: 22),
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
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, height: 1.3, color: theme.colorScheme.onSurface),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  _buildSoftProgressBar(program, subjectColor, theme),
                ],
              ),
            ),
            const SizedBox(width: 8),

            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: theme.cardColor,
                shape: BoxShape.circle,
              ),
              child: Icon(Remix.arrow_right_s_line, color: subjectColor.withOpacity(0.8), size: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSoftProgressBar(StudyProgram program, Color subjectColor, ThemeData theme) {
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
                style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.w500),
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
                        child: Icon(Remix.error_warning_line, color: const Color(0xFFFB7185), size: 12),
                      ),
                    ),
                  Text(
                    "$displayPercent%",
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 10, color: progressColor),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 5),
          LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.06),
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
  void _showFilterBottomSheet(ThemeData theme) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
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
                  decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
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
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: theme.colorScheme.onSurface),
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
                            style: TextStyle(color: _primarySoft, fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Divider(color: theme.dividerColor.withOpacity(0.05)),
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    children: [
                      _buildFilterItem(
                        theme: theme,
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
                          theme: theme,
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
    required ThemeData theme,
    required IconData icon,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isSelected ? _primarySoft.withOpacity(0.1) : theme.dividerColor.withOpacity(0.04),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: isSelected ? _primarySoft : theme.disabledColor, size: 16),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          fontSize: 12,
          color: isSelected ? theme.colorScheme.onSurface : theme.disabledColor,
        ),
      ),
      trailing: isSelected ? Icon(Remix.check_line, color: _primarySoft, size: 18) : null,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
    );
  }

  Widget _buildEmptyState(String lessonTitle, ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(shape: BoxShape.circle, color: theme.dividerColor.withOpacity(0.04)),
            child: Icon(Remix.file_list_3_line, size: 36, color: theme.disabledColor.withOpacity(0.4)),
          ),
          const SizedBox(height: 14),
          Text(
            AppHelper.translate('empty_lesson', args: [lessonTitle]),
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: theme.colorScheme.onSurface),
          ),
          const SizedBox(height: 4),
          Text(
            isStudent ? AppHelper.translate('wait_for_teacher') : AppHelper.translate('material_will_appear_here'),
            style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }
}
