import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart'; // Needed for BuildContext and ScaffoldMessenger
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';

class ExamMonitorController extends GetxController {
  final String examId;
  ExamMonitorController({required this.examId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  // Reactive States
  final isLoading = true.obs;
  final errorMessage = ''.obs;
  final exam = Rxn<OnlineExamModel>();

  // Data for the UI
  final monitoredClasses = <ClassroomModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    _loadMonitorData();
  }

  Future<void> _loadMonitorData() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final doc = await dbRefs.onlineExamRef.doc(examId).get();
      if (!doc.exists) throw Exception("Exam not found");

      final examData = OnlineExamModel.fromFirestore(doc);
      exam.value = examData;

      final currentUser = userController.userData.value;
      if (currentUser == null) throw Exception("User not logged in");

      List<String> relevantClassIds = [];

      // Determine which classes this user is allowed to monitor
      if (currentUser.role == 'admin' || currentUser.role == 'adminDepartment') {
        relevantClassIds = examData.assignedClassIds;
      } else {
        bool isSpecificClassProctor = false;
        examData.classProctors.forEach((classId, proctors) {
          if (proctors.contains(currentUser.id) && examData.assignedClassIds.contains(classId)) {
            relevantClassIds.add(classId);
            isSpecificClassProctor = true;
          }
        });

        if (!isSpecificClassProctor) {
          relevantClassIds = examData.assignedClassIds;
        }
      }

      // Fetch the classroom models for the tabs
      if (relevantClassIds.isNotEmpty) {
        List<ClassroomModel> fetchedClasses = [];
        for (var i = 0; i < relevantClassIds.length; i += 10) {
          final chunk = relevantClassIds.skip(i).take(10).toList();
          final classDocs = await dbRefs.classroomRef.where(FieldPath.documentId, whereIn: chunk).get();
          for (var c in classDocs.docs) {
            fetchedClasses.add(ClassroomModel.fromFirestore(c));
          }
        }

        fetchedClasses.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
        monitoredClasses.assignAll(fetchedClasses);
      } else {
        errorMessage.value = "You are not assigned to monitor any classes for this exam.";
      }
    } catch (e) {
      debugPrint("Error loading monitor data: $e");
      errorMessage.value = "Failed to load monitor dashboard. Please try again.";
    } finally {
      isLoading.value = false;
    }
  }

  Future<List<UserModel>> getStudentsForClass(String classId) async {
    try {
      List<UserModel> students = await UserService.getStudentByClass(classId);
      students.sort((a, b) {
        final nameA = (a.name ?? '').toLowerCase();
        final nameB = (b.name ?? '').toLowerCase();
        return nameA.compareTo(nameB);
      });
      return students;
    } catch (e) {
      debugPrint("Error fetching students for class $classId: $e");
      return [];
    }
  }

  // ==========================================
  // REAL-TIME STREAM
  // ==========================================

  Stream<List<ExamResultModel>> streamClassExamResults(String classId) {
    return dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('classroomId', isEqualTo: classId).snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => ExamResultModel.fromFirestore(doc)).toList();
    });
  }

  // ==========================================
  // PROCTOR ACTIONS (Using standard ScaffoldMessenger)
  // ==========================================

  void _showSnackBar(BuildContext context, String message, {bool isError = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> sendStudentMessage(BuildContext context, String resultId, String message) async {
    try {
      await dbRefs.examResultsRef.doc(resultId).update({'proctorMessage': message});
      _showSnackBar(context, 'Message sent to student.');
    } catch (e) {
      _showSnackBar(context, 'Failed to send message: $e', isError: true);
    }
  }

  Future<void> sendGlobalMessage(BuildContext context, String classId, String message) async {
    try {
      final snapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('classroomId', isEqualTo: classId).get();

      if (snapshot.docs.isEmpty) {
        _showSnackBar(context, 'No active students to message in this class.', isError: true);
        return;
      }

      WriteBatch batch = FirebaseFirestore.instance.batch();
      for (var doc in snapshot.docs) {
        batch.update(doc.reference, {'proctorMessage': message});
      }

      await batch.commit();
      _showSnackBar(context, 'Broadcast sent to ${snapshot.docs.length} students.');
    } catch (e) {
      _showSnackBar(context, 'Failed to broadcast message: $e', isError: true);
    }
  }

  Future<void> toggleStudentPause(BuildContext context, ExamResultModel result) async {
    try {
      if (result.isPaused) {
        // RESUME: Calculate new end time
        final newEndAt = DateTime.now().add(Duration(seconds: result.remainingSeconds));
        await dbRefs.examResultsRef.doc(result.id).update({
          'isPaused': false,
          'endAt': Timestamp.fromDate(newEndAt),
          'remainingSeconds': 0,
        });
        _showSnackBar(context, 'Exam resumed for student.');
      } else {
        // PAUSE: Freeze remaining time
        int remaining = 0;
        if (result.endAt != null) {
          remaining = result.endAt!.toDate().difference(DateTime.now()).inSeconds;
          if (remaining < 0) remaining = 0;
        }
        await dbRefs.examResultsRef.doc(result.id).update({
          'isPaused': true,
          'remainingSeconds': remaining,
          'endAt': FieldValue.delete(),
        });
        _showSnackBar(context, 'Exam paused for student.');
      }
    } catch (e) {
      _showSnackBar(context, 'Failed to toggle pause: $e', isError: true);
    }
  }

  Future<void> suspendStudentExam(BuildContext context, String resultId) async {
    try {
      await dbRefs.examResultsRef.doc(resultId).update({
        'status': examResultStatusRequest(ExamResultStatus.auto_submitted),
        'finishAt': FieldValue.serverTimestamp(),
        'isPaused': false,
        'proctorMessage': 'Your exam was suspended by the proctor.',
      });
      _showSnackBar(context, 'Student exam has been suspended.');
    } catch (e) {
      _showSnackBar(context, 'Failed to suspend exam: $e', isError: true);
    }
  }
}
