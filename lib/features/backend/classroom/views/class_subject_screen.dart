import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/school_setting_controller.dart';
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

class _ClassSubjectScreenState extends State<ClassSubjectScreen> with AutomaticKeepAliveClientMixin {
  late final ClassSubjectController controller;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ClassSubjectController(context: context, classroom: widget.classroom));
  }

  @override
  void dispose() {
    Get.delete<ClassSubjectController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(
          '${AppHelper.translate('subjects_for').toSentenceCase()} ${widget.classroom.name}',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      body: Obx(
        () => controller.isLoading.value
            ? const Center(child: LoadingAnimationWidget())
            : controller.displayItems.isEmpty
            ? Center(
                child: Text(
                  AppHelper.translate('no_subjects_found').toSentenceCase(),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            : SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: kSpacing),
                child: Column(
                  children: controller.displayItems.asMap().entries.map((entry) {
                    final assignment = entry.value;
                    final teacher = controller.teachers.firstWhereOrNull((t) => t.id == assignment.teacherId);
                    final subject = controller.subjects.firstWhereOrNull((s) => s.id == assignment.subjectId);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          ImageWidget(
                            imageUrl: subject?.image,
                            width: 50,
                            height: 50,
                            borderRadius: 25,
                            initial: AppHelper.getInitials(subject?.name ?? ''),
                            bgColor: AppHelper.getBgImageColor(assignment.id ?? ''),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  subject?.name ?? AppHelper.translate('unknown_teacher'),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  teacher?.name ?? AppHelper.translate('unknown'),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 11,
                                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                  ),
                                ),
                                Text(
                                  '${AppHelper.translate('weekly_meetings')}: ${assignment.weeklyMeetings ?? 0}',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 11,
                                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
      ),
    );
  }
}

class ClassSubjectController extends GetxController {
  final BuildContext context;
  final ClassroomModel classroom;
  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<TeachingAssignmentModel>([]);
  final subjects = RxList<SubjectModel>([]);
  final teachers = RxList<UserModel>([]);
  final displayItems = RxList<TeachingAssignmentModel>([]);
  final isLoading = RxBool(false);
  final SchoolSettingController setting = Get.find();

  ClassSubjectController({required this.context, required this.classroom});

  @override
  void onInit() {
    super.onInit();
    getData();
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      // Build query for teaching assignments for the specific classroom
      Query query = dbRefs.teachingAssignmentRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear).where('classroom_id', isEqualTo: classroom.id).orderBy('teacher_id');

      QuerySnapshot querySnapshot = await query.get();
      debugPrint('Fetched ${querySnapshot.docs.length} teaching assignments for classroom ${classroom.name}');

      List<TeachingAssignmentModel> newItems = querySnapshot.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc)).toList();

      // Fetch related data
      List<String> teacherIds = newItems.map((item) => item.teacherId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();
      List<String> subjectIds = newItems.map((item) => item.subjectId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();

      List<UserModel> newTeachers = [];
      List<SubjectModel> newSubjects = [];

      if (teacherIds.isNotEmpty) {
        final existingTeacherIds = teachers.map((teacher) => teacher.id).toSet();
        final newTeacherIds = teacherIds.where((id) => !existingTeacherIds.contains(id)).toList();
        if (newTeacherIds.isNotEmpty) {
          newTeachers = await UserService.getUserByListId(newTeacherIds);
          teachers.addAll(newTeachers);
        }
      }

      if (subjectIds.isNotEmpty) {
        final existingSubjectIds = subjects.map((subject) => subject.id).toSet();
        final newSubjectIds = subjectIds.where((id) => !existingSubjectIds.contains(id)).toList();
        if (newSubjectIds.isNotEmpty) {
          newSubjects = await AcademyService.getSubjectByListId(newSubjectIds);
          subjects.addAll(newSubjects);
        }
      }

      // Update display items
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
    items.clear();
    teachers.clear();
    subjects.clear();
    displayItems.clear();
    await getData();
  }
}
