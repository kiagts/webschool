import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ClassSubjectScreen extends StatefulWidget {
  final ClassroomModel classroom;

  const ClassSubjectScreen({super.key, required this.classroom});

  @override
  State<ClassSubjectScreen> createState() => _ClassSubjectScreenState();
}

class _ClassSubjectScreenState extends State<ClassSubjectScreen> {
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController setting = Get.find();

  // Data State
  final RxList<TeachingAssignmentModel> displayItems = <TeachingAssignmentModel>[].obs;
  final RxList<UserModel> teachers = <UserModel>[].obs;
  final RxList<SubjectModel> subjects = <SubjectModel>[].obs;
  final RxBool isLoading = true.obs;

  @override
  void initState() {
    super.initState();
    getData();
  }

  Future<void> getData() async {
    try {
      isLoading.value = true;
      Query query = dbRefs.teachingAssignmentRef;
      query = query.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
      query = query.where('classroom_id', isEqualTo: widget.classroom.id);

      QuerySnapshot querySnapshot = await query.get();
      final newItems = querySnapshot.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc)).toList();

      final teacherIds = newItems.map((item) => item.teacherId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();
      final subjectIds = newItems.map((item) => item.subjectId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();

      if (teacherIds.isNotEmpty) {
        final existingTeacherIds = teachers.map((teacher) => teacher.id).toSet();
        final newTeacherIds = teacherIds.where((id) => !existingTeacherIds.contains(id)).toList();
        if (newTeacherIds.isNotEmpty) {
          final newTeachers = await UserService.getUserByListId(newTeacherIds);
          teachers.addAll(newTeachers);
        }
      }

      if (subjectIds.isNotEmpty) {
        final existingSubjectIds = subjects.map((subject) => subject.id).toSet();
        final newSubjectIds = subjectIds.where((id) => !existingSubjectIds.contains(id)).toList();
        if (newSubjectIds.isNotEmpty) {
          final newSubjects = await AcademyService.getSubjectByListId(newSubjectIds);
          subjects.addAll(newSubjects);
        }
      }

      displayItems.assignAll(newItems);
      isLoading.value = false;
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
      }
      isLoading.value = false;
    }
  }

  Future<void> refreshData() async {
    isLoading.value = true;
    teachers.clear();
    subjects.clear();
    displayItems.clear();
    await getData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate('subjects').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: refreshData,
            icon: Icon(Remix.refresh_line, color: Theme.of(context).iconTheme.color),
          ),
        ],
      ),
      body: Obx(() {
        if (isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        if (displayItems.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Remix.book_open_line, size: 64, color: Colors.grey.withOpacity(0.3)),
                const SizedBox(height: 16),
                Text(
                  AppHelper.translate('no_subjects_found').toSentenceCase(),
                  style: TextStyle(color: Colors.grey.withOpacity(0.5)),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: refreshData,
          child: MasonryGridView.count(
            padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isMobile(context) ? 16 : desktopContentPadding, vertical: 16),
            crossAxisCount: ResponsiveBuilder.isMobile(context) ? 2 : (ResponsiveBuilder.isTablet(context) ? 3 : 4),
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            itemCount: displayItems.length,
            itemBuilder: (context, index) {
              final item = displayItems[index];
              return _buildCleanCard(item, index);
            },
          ),
        );
      }),
    );
  }

  Widget _buildCleanCard(TeachingAssignmentModel assignment, int index) {
    final subject = subjects.firstWhereOrNull((s) => s.id == assignment.subjectId);
    final teacher = teachers.firstWhereOrNull((t) => t.id == assignment.teacherId);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final gradient = AppTheme.harmonyGradients[index % AppTheme.harmonyGradients.length];

    // Format weekly meetings text
    final meetingsCount = assignment.weeklyMeetings ?? 0;
    final meetingsText = '$meetingsCount ${AppHelper.translate('weekly_meetings')}';

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF262837) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(isDark ? 0.05 : 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            // Navigate to detail or action
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: gradient,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [BoxShadow(color: gradient.colors.first.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
                  ),
                  child: Center(
                    child: (subject?.image ?? '') == ''
                        ? const Icon(Remix.book_3_line, color: Colors.white, size: 24)
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: ImageWidget(imageUrl: subject!.image!, width: 48, height: 48),
                          ),
                  ),
                ),
                const SizedBox(height: 16),

                // Subject Name & Code
                Text(
                  subject?.name ?? 'Unknown Subject',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF262837), height: 1.2),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if ((subject?.code ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subject!.code!.toUpperCase(),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isDark ? Colors.white38 : Colors.grey[400], letterSpacing: 0.5),
                  ),
                ],

                const SizedBox(height: 16),
                Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey[100]),
                const SizedBox(height: 12),

                // Weekly Meetings Data
                Row(
                  children: [
                    Icon(Remix.calendar_event_line, size: 14, color: isDark ? Colors.white54 : Colors.grey[500]),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        meetingsText,
                        style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.grey[600], fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Teacher Info
                Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        shape: BoxShape.circle,
                        image: (teacher?.image ?? '') != '' ? DecorationImage(image: NetworkImage(teacher!.image!), fit: BoxFit.cover) : null,
                      ),
                      child: (teacher?.image ?? '') == '' ? Icon(Remix.user_smile_line, size: 14, color: Colors.grey[500]) : null,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        teacher?.name ?? AppHelper.translate('no_teacher'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
}
