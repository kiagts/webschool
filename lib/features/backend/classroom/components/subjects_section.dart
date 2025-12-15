import 'dart:ui'; // Required for ImageFilter
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/config/themes/app_theme.dart'; // Ensure AppTheme is imported

class SubjectClassController extends GetxController {
  final String classroomId;
  SubjectClassController({required this.classroomId});
  final dbRefs = Get.find<FirestoreReferences>();
  final GlobalKey<AnimatedListState> listKey = GlobalKey();

  final ta = RxList<TeachingAssignmentModel>([]);
  final subjects = RxList<SubjectModel>([]);
  final teachers = RxList<UserModel>([]);
  final firstLoading = RxBool(true);
  final isLoading = RxBool(false);

  InstitutionSettingController setting = Get.find();

  Future<void> getData() async {
    if (isLoading.value || classroomId == '') return;
    isLoading.value = true;

    Query query = dbRefs.teachingAssignmentRef;
    query = query.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    query = query.where('classroom_id', isEqualTo: classroomId);

    QuerySnapshot querySnapshot = await query.get();

    List<TeachingAssignmentModel> taData = [];
    List subjectListId = [];
    List teacherListId = [];

    var futureLoop = querySnapshot.docs.map((document) async {
      TeachingAssignmentModel data = TeachingAssignmentModel.fromFirestore(document);
      taData.add(data);
      if (!teachers.map((element) => element.id).contains(data.teacherId)) {
        teacherListId.add(data.teacherId);
      }
      if (!subjects.map((element) => element.id).contains(data.subjectId)) {
        subjectListId.add(data.subjectId);
      }
      await Future.delayed(const Duration(microseconds: 1));
    }).toList();
    await Future.wait(futureLoop);
    ta.addAll(taData);
    firstLoading.value = false;
    isLoading.value = false;
    List<SubjectModel> tmpSubject = await AcademyService.getSubjectByListId(subjectListId);
    tmpSubject.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
    await addItemsWithDelay(tmpSubject);
    teachers.addAll(await UserService.getUserByListId(teacherListId));
  }

  Future<void> addItemsWithDelay(List<SubjectModel> subjectData) async {
    for (SubjectModel tmpSubject in subjectData) {
      await Future.delayed(const Duration(milliseconds: 100));
      subjects.add(tmpSubject);
      listKey.currentState?.insertItem(subjects.length - 1);
    }
  }

  @override
  void onReady() {
    super.onReady();
    getData();
  }
}

class SubjectsSection extends StatefulWidget {
  final String classroomId;

  const SubjectsSection({super.key, required this.classroomId});

  @override
  State<SubjectsSection> createState() => _SubjectsSectionState();
}

class _SubjectsSectionState extends State<SubjectsSection> {
  late SubjectClassController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(SubjectClassController(classroomId: widget.classroomId), tag: widget.classroomId);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<SubjectClassController>(tag: widget.classroomId);
    });
    super.dispose();
  }

  Widget _buildItem(SubjectModel item, int index) {
    return Obx(
      () {
        List<TeachingAssignmentModel> listTA = controller.ta.where((element) => element.subjectId == item.id).toList();
        List<UserModel> teachers = controller.teachers.where((element) => listTA.map((e) => e.teacherId).contains(element.id)).toList();

        // Cycle through AppTheme harmony gradients
        final gradient = AppTheme.harmonyGradients[index % AppTheme.harmonyGradients.length];
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Stack(
            children: [
              // Glassmorphism Container
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withOpacity(0.05) : Colors.white.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.white.withOpacity(0.5), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Gradient Icon Background
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            gradient: gradient,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: gradient.colors.first.withOpacity(0.4),
                                blurRadius: 12,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: (item.image ?? '') == '' ? const Icon(Remix.book_open_line, color: Colors.white, size: 28) : ImageWidget(imageUrl: item.image ?? ''),
                          ),
                        ),
                        const SizedBox(width: 16),

                        // Text Content
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name ?? '',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                  letterSpacing: 0.3,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),

                              // Teachers List
                              teachers.isEmpty
                                  ? Text(
                                      AppHelper.translate('no_teacher_assigned'),
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).disabledColor, fontStyle: FontStyle.italic),
                                    )
                                  : Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: teachers.map((e) => _buildTeacherChip(e, isDark)).toList(),
                                    ),
                            ],
                          ),
                        ),

                        // Arrow Icon
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 16,
                          color: Theme.of(context).hintColor.withOpacity(0.3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTeacherChip(UserModel teacher, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Remix.user_3_line, size: 12, color: Theme.of(context).primaryColor),
          const SizedBox(width: 4),
          Text(
            teacher.name ?? '',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => controller.isLoading.value
          ? const Center(child: LoadingAnimationWidget())
          : controller.subjects.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Remix.book_3_line, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.2)),
                  const SizedBox(height: 16),
                  Text(
                    AppHelper.translate('no_subjects_available'),
                    style: TextStyle(color: Theme.of(context).disabledColor),
                  ),
                ],
              ),
            )
          : ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              itemCount: controller.subjects.length,
              itemBuilder: (context, index) {
                final item = controller.subjects[index];
                return _buildItem(item, index);
              },
            ),
    );
  }
}
