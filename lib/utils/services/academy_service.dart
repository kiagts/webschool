import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/Get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'firebase_service.dart';

class AcademyService {
  static final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  static Future<List<ClassroomModel>> getClassroom({String? runningYear = ''}) async {
    InstitutionSettingController setting = Get.find();
    QuerySnapshot snapshot = await dbRefs.classroomRef.where('running_year', isEqualTo: (runningYear ?? '').isNotEmpty ? runningYear : (setting.schoolSetting.value?.runningYear ?? fiEqualSafety)).get();
    List<ClassroomModel> classrooms = snapshot.docs.map((doc) {
      ClassroomModel returnData = ClassroomModel.fromFirestore(doc);
      return returnData;
    }).toList();
    return classrooms;
  }

  static Future<List<ClassroomModel>> getStudentClassroom(String studentId) async {
    InstitutionSettingController setting = Get.find();
    Query query = dbRefs.studentAdmissionRef;
    query = query.where('user_id', isEqualTo: studentId);
    query = query.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    QuerySnapshot snapshot = await query.get();

    List classroomId = [];
    var futureLoop = snapshot.docs.map((document) async {
      StudentAdmissionModel data = StudentAdmissionModel.fromFirestore(document);
      classroomId.add(data.classroomId);
      await Future.delayed(const Duration(microseconds: 1));
    }).toList();
    await Future.wait(futureLoop);

    return await getClassroomByListId(classroomId);
  }

  static Future<List<ClassroomModel>> getTeacherClassroom(String teacherId) async {
    InstitutionSettingController setting = Get.find();
    Query query = dbRefs.teachingAssignmentRef;
    query = query.where('teacher_id', isEqualTo: teacherId);
    query = query.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    QuerySnapshot snapshot = await query.get();

    List classroomId = [];
    var futureLoop = snapshot.docs.map((document) async {
      TeachingAssignmentModel data = TeachingAssignmentModel.fromFirestore(document);
      classroomId.add(data.classroomId);
      await Future.delayed(const Duration(microseconds: 1));
    }).toList();
    await Future.wait(futureLoop);

    return await getClassroomByListId(classroomId);
  }

  static Future<List<SubjectModel>> getSubject(String filter) async {
    InstitutionSettingController setting = Get.find();
    QuerySnapshot snapshot = await dbRefs.subjectRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety).get();
    List<SubjectModel> subjects = snapshot.docs.map((doc) {
      SubjectModel returnData = SubjectModel.fromFirestore(doc);
      return returnData;
    }).toList();
    return subjects;
  }

  static Future<List<SubjectModel>> getSubjectTAByClass({required String classId, String? teacherId = ''}) async {
    InstitutionSettingController setting = Get.find();
    Query query = dbRefs.teachingAssignmentRef;
    if (teacherId != '') {
      query = query.where('teacher_id', isEqualTo: teacherId);
    }
    query = query.where('classroom_id', isEqualTo: classId);
    query = query.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    QuerySnapshot snapshot = await query.get();

    List subjectId = [];
    var futureLoop = snapshot.docs.map((document) async {
      TeachingAssignmentModel data = TeachingAssignmentModel.fromFirestore(document);
      subjectId.add(data.subjectId);
      await Future.delayed(const Duration(microseconds: 1));
    }).toList();
    await Future.wait(futureLoop);

    return await getSubjectByListId(subjectId);
  }

  static Future<List<SubjectModel>> getSubjectByListId(List listId) async {
    return FirebaseService.getItemsByListId<SubjectModel>(
      collectionRef: dbRefs.subjectRef,
      listIds: listId,
      fromFirestore: (DocumentSnapshot doc) => SubjectModel.fromFirestore(doc),
    );
  }

  static Future<List<ClassroomModel>> getClassroomByListId(List listId) async {
    return FirebaseService.getItemsByListId<ClassroomModel>(
      collectionRef: dbRefs.classroomRef,
      listIds: listId,
      fromFirestore: (DocumentSnapshot doc) => ClassroomModel.fromFirestore(doc),
    );
  }

  static Future<List<TeachingAssignmentModel>> getTAByClassIdSubjectList({
    required List subjectListId,
    required String classroomId,
  }) async {
    subjectListId.removeWhere((element) => element == null);
    if (subjectListId.isEmpty || classroomId == '') return [];
    List<TeachingAssignmentModel> taList = [];
    List chuckedList = AppHelper.chunkList(subjectListId, 10);
    for (List list in chuckedList) {
      list = list.toSet().toList();
      QuerySnapshot querySnapshot = await dbRefs.teachingAssignmentRef.where('subject_id', whereIn: list).where('classroom_id', isEqualTo: classroomId).get();
      taList.addAll(
        await Future.wait(
          querySnapshot.docs.map((doc) async {
            await Future.delayed(const Duration(microseconds: 1));
            return TeachingAssignmentModel.fromFirestore(doc);
          }),
        ),
      );
    }
    return taList;
  }

  static Future<void> setActivityRelationNoTimer({
    required List<String> studentIds, // Changed to List
    required String programId,
    required String activityId,
    required String classroomId,
  }) async {
    final FirestoreReferences firestoreRef = Get.find<FirestoreReferences>();
    final WriteBatch batch = FirebaseFirestore.instance.batch();

    // 1. Create a list of references and IDs to process
    final List<String> relationIds = studentIds.map((studentId) => '${studentId}_$programId').toList();

    final List<DocumentReference> docRefs = relationIds.map((id) => firestoreRef.studentStudyProgramRelationRef.doc(id)).toList();

    // 2. Fetch all existing documents in parallel for performance
    // This is much faster than awaiting inside a loop
    final List<DocumentSnapshot> snapshots = await Future.wait(
      docRefs.map((ref) => ref.get()),
    );

    // 3. Iterate through results and prepare the batch
    for (int i = 0; i < snapshots.length; i++) {
      final doc = snapshots[i];
      final studentId = studentIds[i]; // Match index to get original studentId
      final ref = docRefs[i];

      StudentStudyProgramRelation relation;

      if (doc.exists) {
        // --- UPDATE EXISTING ---
        relation = StudentStudyProgramRelation.fromFirestore(doc);

        final existingProgressIndex = relation.activityProgress.indexWhere((progress) => progress.activityId == activityId);

        List<ActivityProgress> updatedProgress = List.from(relation.activityProgress);

        // Only add if it doesn't exist
        if (existingProgressIndex == -1) {
          updatedProgress.add(
            ActivityProgress(
              activityId: activityId,
              firstAccessedAt: Timestamp.now(),
              lastAccessedAt: Timestamp.now(),
              isLearned: true,
            ),
          );
        }

        relation = relation.copyWith(
          activityProgress: updatedProgress,
          updatedAt: Timestamp.now(),
        );
      } else {
        // --- CREATE NEW ---
        relation = StudentStudyProgramRelation(
          id: ref.id,
          studentId: studentId,
          studyProgramId: programId,
          classroomId: classroomId,
          activityProgress: [
            ActivityProgress(activityId: activityId, firstAccessedAt: Timestamp.now(), lastAccessedAt: Timestamp.now(), isLearned: true),
          ],
          createdAt: Timestamp.now(),
          updatedAt: Timestamp.now(),
        );
      }

      // Add to batch instead of awaiting set() immediately
      batch.set(ref, relation.toFirestore());
    }

    // 4. Commit all changes in a single network call
    await batch.commit();
  }
}
