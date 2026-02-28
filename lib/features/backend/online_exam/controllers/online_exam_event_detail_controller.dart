import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

enum ExamStatus { active, upcoming, completed }

class OnlineExamEventDetailController extends GetxController {
  final BuildContext context;
  final String eventId;

  OnlineExamEventDetailController({required this.context, required this.eventId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final isLoading = RxBool(true);

  // Data State
  final Rxn<ExamEventModel> event = Rxn<ExamEventModel>();
  final _allExams = <OnlineExamModel>[];

  // Tab Lists
  final activeExams = RxList<OnlineExamModel>([]);
  final upcomingExams = RxList<OnlineExamModel>([]);
  final completedExams = RxList<OnlineExamModel>([]);

  // Maps for efficient UI lookups
  final RxMap<String, SubjectModel> subjectsMap = <String, SubjectModel>{}.obs;
  final RxMap<String, ClassroomModel> classroomsMap = <String, ClassroomModel>{}.obs;

  // Filters
  final availableSubjects = RxList<String>(['All Subjects']);
  final selectedSubjectFilter = RxString('All Subjects');

  // Student specific
  final RxList<String> studentClassIds = <String>[].obs;

  @override
  void onInit() {
    super.onInit();
    loadData();
  }

  Future<void> loadData() async {
    try {
      isLoading.value = true;

      // 1. Fetch Event
      final eventDoc = await dbRefs.onlineExamEventRef.doc(eventId).get();
      if (!eventDoc.exists) throw Exception("Event not found");
      event.value = ExamEventModel.fromSnapshot(eventDoc);

      // 2. Get User
      final currentUser = userController.userData.value;
      if (currentUser == null) throw Exception("User not logged in");

      final userId = currentUser.id ?? '';
      final role = currentUser.role ?? '';

      // 3. Base Query
      Query query = dbRefs.onlineExamRef.where('examEventId', isEqualTo: eventId);

      // 4. DB Filters
      if (role == 'student') {
        final classrooms = await AcademyService.getStudentClassroom(userId);
        studentClassIds.assignAll(classrooms.map((c) => c.id ?? '').toList());

        if (studentClassIds.isEmpty) {
          _allExams.assignAll([]);
          applyFilters();
          isLoading.value = false;
          return;
        }
        query = query.where('assignedClassIds', arrayContainsAny: studentClassIds);
      } else if (role == 'teacher') {
        query = query.where('proctorIds', arrayContains: userId);
      }

      // 5. Execute Query
      final examsSnapshot = await query.get();

      print(examsSnapshot.size);

      final fetchedExams = examsSnapshot.docs.map((doc) => OnlineExamModel.fromFirestore(doc)).toList();

      _allExams.assignAll(fetchedExams);

      // Fetch UI Models
      await _fetchModels(fetchedExams);

      // Setup Subject Filter
      final uniqueSubjects = fetchedExams.map((e) => getSubjectName(e.subjectId)).toSet().toList();
      availableSubjects.assignAll(['All Subjects', ...uniqueSubjects]);

      applyFilters();
    } catch (e) {
      debugPrint("Error loading exams: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // ==========================================
  // FILTERING & STATUS LOGIC
  // ==========================================

  void selectSubjectFilter(String subjectNameFilter) {
    selectedSubjectFilter.value = subjectNameFilter;
    applyFilters();
  }

  void applyFilters() {
    // 1. Filter by Subject
    List<OnlineExamModel> filtered = _allExams;
    if (selectedSubjectFilter.value != 'All Subjects') {
      filtered = _allExams.where((e) => getSubjectName(e.subjectId) == selectedSubjectFilter.value).toList();
    }

    // 2. Clear current tab lists
    activeExams.clear();
    upcomingExams.clear();
    completedExams.clear();

    // 3. Distribute into Tabs based on Status
    for (var exam in filtered) {
      final status = _determineExamStatus(exam);
      if (status == ExamStatus.active) {
        activeExams.add(exam);
      } else if (status == ExamStatus.upcoming) {
        upcomingExams.add(exam);
      } else {
        completedExams.add(exam);
      }
    }
  }

  ExamStatus _determineExamStatus(OnlineExamModel exam) {
    final relevantClasses = getRelevantClassIds(exam);
    final now = DateTime.now();

    bool hasActive = false;
    bool hasUpcoming = false;

    // Check schedules based on relevant classes for the user
    for (var classId in relevantClasses) {
      final schedule = exam.classSchedules[classId];
      if (schedule != null) {
        if (now.isAfter(schedule.start) && now.isBefore(schedule.end)) {
          hasActive = true;
        } else if (now.isBefore(schedule.start)) {
          hasUpcoming = true;
        }
      }
    }

    // Determine priority: Active > Upcoming > Completed
    if (hasActive) return ExamStatus.active;
    if (hasUpcoming) return ExamStatus.upcoming;

    // If no relevant classes had a schedule, fallback to Event dates
    if (relevantClasses.isEmpty || exam.classSchedules.isEmpty) {
      final eventStart = event.value?.startDate ?? now;
      final eventEnd = event.value?.endDate ?? now;
      if (now.isAfter(eventStart) && now.isBefore(eventEnd)) return ExamStatus.active;
      if (now.isBefore(eventStart)) return ExamStatus.upcoming;
    }

    return ExamStatus.completed;
  }

  // ==========================================
  // EXISTING HELPERS (Unchanged logic)
  // ==========================================

  List<String> getRelevantClassIds(OnlineExamModel exam) {
    final userId = userController.userData.value?.id ?? '';
    final role = userController.userData.value?.role ?? '';

    if (role == 'admin') return exam.assignedClassIds;
    if (role == 'student') return exam.assignedClassIds.where((id) => studentClassIds.contains(id)).toList();

    if (role == 'teacher') {
      print('teacher ${userId}');

      List<String> monitoredClasses = [];
      bool isSpecificClassProctor = false;
      exam.classProctors.forEach((classId, proctors) {
        if (proctors.contains(userId) && exam.assignedClassIds.contains(classId)) {
          monitoredClasses.add(classId);
          isSpecificClassProctor = true;
        }
      });
      if (isSpecificClassProctor) return monitoredClasses;
      return exam.assignedClassIds;
    }
    return [];
  }

  Future<void> _fetchModels(List<OnlineExamModel> exams) async {
    final subjectIds = exams.map((e) => e.subjectId).toSet().toList();
    final allClassIds = exams.expand((e) => e.assignedClassIds).toSet().toList();

    for (var i = 0; i < subjectIds.length; i += 10) {
      final chunk = subjectIds.skip(i).take(10).toList();
      if (chunk.isEmpty) continue;
      final snap = await dbRefs.subjectRef.where(FieldPath.documentId, whereIn: chunk).get();
      for (var doc in snap.docs) subjectsMap[doc.id] = SubjectModel.fromFirestore(doc);
    }
    for (var i = 0; i < allClassIds.length; i += 10) {
      final chunk = allClassIds.skip(i).take(10).toList();
      if (chunk.isEmpty) continue;
      final snap = await dbRefs.classroomRef.where(FieldPath.documentId, whereIn: chunk).get();
      for (var doc in snap.docs) classroomsMap[doc.id] = ClassroomModel.fromFirestore(doc);
    }
  }

  String getSubjectName(String subjectId) => subjectsMap[subjectId]?.name ?? subjectId;
  String getClassNames(List<String> classIds) {
    if (classIds.isEmpty) return 'Unassigned';
    return classIds.map((id) => classroomsMap[id]?.name ?? 'Unknown Class').join(', ');
  }
}
