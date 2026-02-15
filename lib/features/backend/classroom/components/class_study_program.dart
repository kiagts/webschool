import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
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

  // --- CONSTANTS ---
  static const double desktopContentPadding = 200.0;
  static const double mobileContentPadding = 20.0;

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
    final List<Color> colors = [Colors.blueAccent, Colors.purpleAccent, Colors.teal, Colors.orange, Colors.pinkAccent, Colors.indigoAccent];
    int index = subjectName.codeUnits.fold(0, (p, c) => p + c);
    return colors[index % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lessonTitle = AppHelper.translate('lesson').toTitleCase();

    return Scaffold(
      backgroundColor: theme.cardColor,
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value) {
            return Center(child: LoadingAnimationWidget(height: 40));
          }

          final grouped = controller.groupedItems;

          return ResponsiveBuilder(
            mobileBuilder: (context, constraints) => _buildBody(mobileContentPadding, lessonTitle, grouped),
            tabletBuilder: (context, constraints) => _buildBody(40.0, lessonTitle, grouped),
            desktopBuilder: (context, constraints) => _buildBody(desktopContentPadding, lessonTitle, grouped),
          );
        }),
      ),
    );
  }

  Widget _buildBody(double padding, String lessonTitle, Map<String, List<StudyProgram>> grouped) {
    final theme = Theme.of(context);
    final String greetingText = isStudent ? "Silahkan pilih $lessonTitle yang ingin dipelajari hari ini." : "Kelola daftar $lessonTitle dan pantau progress siswa.";

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 50),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- HEADER ---
          Padding(
            padding: EdgeInsets.fromLTRB(padding, 24, padding, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: () => context.pop(),
                  borderRadius: BorderRadius.circular(50),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.scaffoldBackgroundColor,
                      border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
                    ),
                    child: Icon(EvaIcons.arrowBack, size: 22, color: theme.textTheme.bodyMedium?.color),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lessonTitle,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.textTheme.titleLarge?.color,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        greetingText,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.hintColor,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => controller.refreshData(),
                  icon: const Icon(EvaIcons.refreshOutline),
                  tooltip: "Refresh",
                  style: IconButton.styleFrom(foregroundColor: theme.hintColor),
                ),
              ],
            ),
          ),

          // --- SEARCH & FILTER BAR ---
          Padding(
            padding: EdgeInsets.symmetric(horizontal: padding, vertical: 8),
            child: Row(
              children: [
                // 1. Search Field
                Expanded(
                  child: TextField(
                    controller: controller.searchTextController,
                    onChanged: controller.onSearchTextChanged,
                    style: AppDecoration.inputTextStyle(context),
                    decoration:
                        AppDecoration.customInputDecoration(
                          context,
                          bgColor: theme.scaffoldBackgroundColor,
                          hintText: "Cari $lessonTitle...",
                          borderRadius: 14,
                          prefixIcon: Icon(EvaIcons.searchOutline, color: theme.hintColor),
                        ).copyWith(
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: theme.primaryColor.withOpacity(0.5), width: 1.5),
                          ),
                        ),
                  ),
                ),
                const SizedBox(width: 12),
                // 2. Filter Button
                Obx(() {
                  final isActive = controller.selectedSubjectId.value.isNotEmpty;
                  final activeColor = theme.primaryColor;
                  final inactiveColor = theme.scaffoldBackgroundColor;

                  return InkWell(
                    onTap: () => _showFilterBottomSheet(theme),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isActive ? activeColor : inactiveColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isActive ? activeColor : Colors.transparent,
                        ),
                      ),
                      child: Icon(
                        EvaIcons.funnelOutline,
                        color: isActive ? Colors.white : theme.hintColor,
                        size: 24,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),

          // --- CONTENT ---
          if (controller.items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 60),
              child: _buildEmptyState(lessonTitle),
            )
          else if (grouped.isEmpty && (controller.searchQuery.isNotEmpty || controller.selectedSubjectId.isNotEmpty))
            Padding(
              padding: EdgeInsets.all(padding),
              child: Center(
                child: Column(
                  children: [
                    const SizedBox(height: 40),
                    Icon(EvaIcons.searchOutline, size: 48, color: theme.disabledColor),
                    const SizedBox(height: 16),
                    Text(
                      "Tidak ada hasil ditemukan",
                      style: TextStyle(color: theme.hintColor),
                    ),
                    if (controller.selectedSubjectId.isNotEmpty)
                      TextButton(
                        onPressed: () => controller.setSubjectFilter(''),
                        child: const Text("Hapus Filter"),
                      ),
                  ],
                ),
              ),
            )
          else
            ...grouped.entries.map((entry) {
              return _buildGroupSection(entry.key, entry.value, padding, lessonTitle);
            }),
        ],
      ),
    );
  }

  // --- MODAL SHEET FILTER ---
  void _showFilterBottomSheet(ThemeData theme) {
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Filter Mata Pelajaran", style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    if (controller.selectedSubjectId.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          controller.setSubjectFilter('');
                          Navigator.pop(context);
                        },
                        child: const Text("Reset", style: TextStyle(color: Colors.redAccent)),
                      ),
                  ],
                ),
              ),
              Divider(color: Theme.of(context).dividerColor),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(EvaIcons.gridOutline),
                        title: const Text("Semua Mata Pelajaran"),
                        trailing: controller.selectedSubjectId.value.isEmpty ? Icon(EvaIcons.checkmarkCircle2, color: theme.primaryColor) : null,
                        onTap: () {
                          controller.setSubjectFilter('');
                          Navigator.pop(context);
                        },
                      ),
                      ...controller.subjects.map((subject) {
                        final isSelected = controller.selectedSubjectId.value == subject.id;
                        return ListTile(
                          leading: Icon(EvaIcons.bookOutline, color: isSelected ? theme.primaryColor : theme.hintColor),
                          title: Text(subject.name ?? '', style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                          trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, color: theme.primaryColor) : null,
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

  Widget _buildGroupSection(String compositeKey, List<StudyProgram> programs, double padding, String lessonTitle) {
    final parts = compositeKey.split('|');
    final subjectId = parts[0];
    final teacherId = parts.length > 1 ? parts[1] : '';

    final subject = controller.getSubjectById(subjectId);
    final teacher = controller.getAuthorById(teacherId);
    final theme = Theme.of(context);

    final subjectName = subject?.name ?? AppHelper.translate('general').toTitleCase();
    final teacherName = teacher?.name ?? "Pengajar";
    final teacherPhoto = teacher?.image;
    final subjectColor = _getSubjectColor(subjectName);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(padding, 24, padding, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.scaffoldBackgroundColor,
                  border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
                ),
                child: ClipOval(
                  child: (teacherPhoto != null && teacherPhoto.isNotEmpty) ? ImageWidget(imageUrl: teacherPhoto) : Icon(EvaIcons.person, color: theme.hintColor, size: 18),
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
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: theme.textTheme.bodyLarge?.color,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: subjectColor, shape: BoxShape.circle),
                        ),
                      ],
                    ),
                    Text(
                      teacherName,
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor, fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 220,
          child: ListView.separated(
            padding: EdgeInsets.symmetric(horizontal: padding),
            scrollDirection: Axis.horizontal,
            itemCount: programs.length,
            separatorBuilder: (c, i) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              return _buildProgramCard(programs[index], lessonTitle);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildProgramCard(StudyProgram program, String lessonTitle) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final double cardWidth = isDesktop ? 250.0 : 220.0;

    return Container(
      width: cardWidth,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${program.id}');
          },
          borderRadius: BorderRadius.circular(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                child: SizedBox(
                  height: 110,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      (program.image != null && program.image!.isNotEmpty) ? ImageWidget(imageUrl: program.image!) : Image.asset('assets/images/raster/course_bg.webp', fit: BoxFit.cover),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [Colors.black.withOpacity(0.1), Colors.transparent],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        program.name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: theme.textTheme.bodyLarge?.color,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      // Progress Bar untuk semua role (Based on Class Schedule)
                      _buildCompletionProgress(program, theme),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompletionProgress(StudyProgram program, ThemeData theme) {
    return Obx(() {
      // Logic Universal (Class Completion)
      final progress = controller.completionRate[program.id] ?? 0.0;
      final missingCount = controller.missingActivities[program.id] ?? 0;

      final percent = (progress * 100).toInt();
      final displayPercent = percent > 100 ? 100 : percent;
      final isDone = displayPercent == 100;
      final progressColor = isDone ? Colors.green : theme.primaryColor;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Class Progress", style: theme.textTheme.labelSmall?.copyWith(fontSize: 10, color: theme.hintColor)),

              Row(
                children: [
                  // --- WARNING ICON IF MISSING ACTIVITIES (Only for Student) ---
                  if (isStudent && missingCount > 0)
                    InkWell(
                      onTap: () {
                        AppSnackbar.warning(context, "Anda belum mengerjakan $missingCount aktivitas yang sudah selesai di kelas.");
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(EvaIcons.alertTriangle, color: Colors.redAccent, size: 14),
                      ),
                    ),

                  Text(
                    "$displayPercent%",
                    style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold, fontSize: 10, color: progressColor),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress > 1.0 ? 1.0 : progress,
              backgroundColor: theme.dividerColor.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              minHeight: 3,
            ),
          ),
        ],
      );
    });
  }

  Widget _buildEmptyState(String lessonTitle) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(shape: BoxShape.circle, color: theme.scaffoldBackgroundColor),
            child: Icon(EvaIcons.layersOutline, size: 48, color: theme.disabledColor),
          ),
          const SizedBox(height: 16),
          Text(
            "Belum ada $lessonTitle",
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: theme.textTheme.bodyMedium?.color),
          ),
          const SizedBox(height: 6),
          Text(
            isStudent ? "Tunggu gurumu menambahkan materi." : "Tap tombol (+) untuk menambah.",
            style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
          ),
        ],
      ),
    );
  }
}
