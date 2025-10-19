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
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<SubjectClassController>(tag: widget.classroomId);
    });
  }

  Widget _buildItem(SubjectModel item, int index) {
    return Obx(
      () {
        List<TeachingAssignmentModel> listTA = controller.ta.where((element) => element.subjectId == item.id).toList();
        List<UserModel> teachers = controller.teachers.where((element) => listTA.map((e) => e.teacherId).contains(element.id)).toList();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          margin: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(60),
                child: SizedBox(
                  width: 60,
                  height: 60,
                  child: (item.image ?? '') == ''
                      ? Container(
                          color: Colors.grey.withOpacity(0.1),
                          child: const Icon(Remix.book_2_line, color: Colors.black54),
                        )
                      : ImageWidget(imageUrl: item.image ?? ''),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name ?? '',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: teachers
                          .map(
                            (e) => Text(
                              e.name ?? '',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: 13,
                                color: Colors.black54,
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => controller.isLoading.value
          ? const Center(child: LoadingAnimationWidget())
          : controller.subjects.isEmpty
          ? Center(child: Text(AppHelper.translate('no_subjects_available')))
          : ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.subjects.length,
              itemBuilder: (context, index) {
                final item = controller.subjects[index];
                return _buildItem(item, index);
              },
            ),
    );
  }
}
