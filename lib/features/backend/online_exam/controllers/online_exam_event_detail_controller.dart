import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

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
  final displayExams = RxList<OnlineExamModel>([]);

  // Filter State
  final availableSubjects = RxList<String>([]);
  final selectedSubjectFilter = RxString('All');
  final studentClassId = RxString('');

  @override
  void onInit() {
    super.onInit();
    loadData();
  }

  Future<void> loadData() async {
    try {
      isLoading.value = true;

      // 1. Fetch Event Info
      final eventDoc = await dbRefs.onlineExamEventRef.doc(eventId).get();
      if (!eventDoc.exists) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Event not found"), backgroundColor: Colors.red),
          );
          context.pop(); // GoRouter back
        }
        return;
      }
      event.value = ExamEventModel.fromSnapshot(eventDoc);

      // 2. Identify Student Class
      final user = userController.userData.value;
      if (user?.role == 'student') {
        await _fetchStudentClassId(user!.id ?? 'xxx');
      }

      // 3. Fetch All Exams for this Event
      final querySnapshot = await dbRefs.onlineExamRef.where('examEventId', isEqualTo: eventId).get();

      var fetchedExams = querySnapshot.docs.map((doc) => OnlineExamModel.fromMap(doc.data() as Map<String, dynamic>, doc.id)).toList();

      // 4. FILTER: Show ONLY exams assigned to the student's specific class
      if (user?.role == 'student') {
        if (studentClassId.isNotEmpty) {
          fetchedExams = fetchedExams.where((exam) {
            return exam.assignedClassIds.contains(studentClassId.value);
          }).toList();
        } else {
          // If student has no class assigned, show nothing
          fetchedExams = [];
        }
      }

      // 5. Sort & Setup UI
      fetchedExams.sort((a, b) => a.title.compareTo(b.title));
      _allExams.assignAll(fetchedExams);

      // Extract unique subjects for the filter
      final subjects = fetchedExams.map((e) => e.subjectId).toSet().toList();
      subjects.sort();
      availableSubjects.assignAll(['All', ...subjects]);

      applyFilters();
    } catch (e) {
      debugPrint("Error loading details: $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to load details: $e"), backgroundColor: Colors.red),
        );
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchStudentClassId(String userId) async {
    final admissionSnapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: userId).where('admission_status', isEqualTo: 'active').limit(1).get();

    if (admissionSnapshot.docs.isNotEmpty) {
      final admission = StudentAdmissionModel.fromFirestore(admissionSnapshot.docs.first);
      studentClassId.value = admission.classroomId ?? '';
    }
  }

  void selectSubjectFilter(String subjectId) {
    selectedSubjectFilter.value = subjectId;
    applyFilters();
  }

  void applyFilters() {
    if (selectedSubjectFilter.value == 'All') {
      displayExams.assignAll(_allExams);
    } else {
      displayExams.assignAll(_allExams.where((e) => e.subjectId == selectedSubjectFilter.value).toList());
    }
  }

  bool isExamAccessible(OnlineExamModel exam) {
    if (event.value == null) return false;
    final now = DateTime.now();
    // Logic: Event must be active
    // You can extend this to check specific exam.classSchedules if needed
    return now.isAfter(event.value!.startDate) && now.isBefore(event.value!.endDate);
  }
}
