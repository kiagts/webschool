import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// Uncomment routing ini ketika sudah disesuaikan
// import 'package:skulhub/config/routes/app_routes.dart';
// import 'package:skulhub/features/backend/exam/views/exam_player_screen.dart';

class OnlineExamDetailController extends GetxController {
  final String examId;
  OnlineExamDetailController({required this.examId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  // Reactive States
  final isLoading = true.obs;
  final errorMessage = ''.obs;
  final exam = Rxn<OnlineExamModel>();

  // Data UI
  final Rxn<SubjectModel> subject = Rxn<SubjectModel>();
  final classroomsMap = <String, ClassroomModel>{}.obs;

  // History & Scopes
  final myRelevantClassIds = <String>[].obs;
  final examResults = <ExamResultModel>[].obs;
  final isFetchingResults = true.obs;

  bool get isStudent => userController.userData.value?.role == 'student';

  // Logika Resume Ujian
  ExamResultModel? get activeResult => examResults.firstWhereOrNull((r) => r.status == ExamResultStatus.working || r.status == ExamResultStatus.paused);

  bool get canStartNew => (exam.value?.maxAttempts ?? 1) > examResults.length && activeResult == null;

  @override
  void onInit() {
    super.onInit();
    _loadExamDetails();
  }

  Future<void> _loadExamDetails() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final doc = await dbRefs.onlineExamRef.doc(examId).get();
      if (!doc.exists) throw Exception("Exam not found");

      final examData = OnlineExamModel.fromFirestore(doc);
      exam.value = examData;

      if (examData.subjectId != null) {
        final subjectDoc = await dbRefs.subjectRef.doc(examData.subjectId).get();
        if (subjectDoc.exists) {
          subject.value = SubjectModel.fromFirestore(subjectDoc);
        }
      }

      final currentUser = userController.userData.value;
      if (currentUser != null) {
        if (isStudent) {
          // --- Kumpulkan data kelas ---
          final myClasses = await AcademyService.getStudentClassroom(currentUser.id ?? '');
          final myClassIds = myClasses.map((c) => c.id ?? '').toList();

          myRelevantClassIds.assignAll(examData.assignedClassIds.where((id) => myClassIds.contains(id)).toList());

          for (var c in myClasses) {
            if (myRelevantClassIds.contains(c.id)) {
              classroomsMap[c.id!] = c;
            }
          }

          // --- Ambil History Exam Result ---
          isFetchingResults.value = true;
          final resultsQuery = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('studentId', isEqualTo: currentUser.id).get();

          examResults.assignAll(resultsQuery.docs.map((e) => ExamResultModel.fromFirestore(e)).toList());
          examResults.sort((a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()));
          isFetchingResults.value = false;
        } else {
          // Teacher/Admin Logic
          List<String> monitoredClasses = [];
          if (currentUser.role == 'admin') {
            monitoredClasses = examData.assignedClassIds;
          } else {
            bool isSpecificClassProctor = false;
            if (examData.classProctors != null) {
              examData.classProctors.forEach((classId, proctors) {
                if (proctors.contains(currentUser.id) && examData.assignedClassIds.contains(classId)) {
                  monitoredClasses.add(classId);
                  isSpecificClassProctor = true;
                }
              });
            }
            if (!isSpecificClassProctor) {
              monitoredClasses = examData.assignedClassIds;
            }
          }

          myRelevantClassIds.assignAll(monitoredClasses);

          if (monitoredClasses.isNotEmpty) {
            for (var i = 0; i < monitoredClasses.length; i += 10) {
              final chunk = monitoredClasses.skip(i).take(10).toList();
              final classDocs = await dbRefs.classroomRef.where(FieldPath.documentId, whereIn: chunk).get();
              for (var c in classDocs.docs) {
                classroomsMap[c.id] = ClassroomModel.fromFirestore(c);
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint("Error loading exam details: $e");
      errorMessage.value = "Failed to load exam details.";
    } finally {
      isLoading.value = false;
    }
  }

  String getSubjectName() {
    return subject.value?.name ?? exam.value?.subjectId ?? 'Unknown Subject';
  }

  String getClassName(String classId) {
    return classroomsMap[classId]?.name ?? 'Unknown Class';
  }

  // ==========================================
  // START EXAM & TOKEN VERIFICATION
  // ==========================================
  void verifyBarcodeAndStartExam(BuildContext context, String scannedCode, String classroomId) {
    final validToken = exam.value?.startToken;

    if (validToken != null && validToken.isNotEmpty && scannedCode == validToken) {
      AppSnackbar.success(context, 'Token Valid! Starting exam...');

      // Navigasi ke Player (Baru)
      /*
      AppRoutes.pushGlobalScreen(
        child: ExamPlayerScreen(
          examId: examId,
          examResultId: null, 
          classroomId: classroomId,
          examEventId: exam.value?.examEventId ?? '',
          onExamSubmitted: (result) {
            _loadExamDetails(); // Refresh hasil setelah selesai
          }
        ),
      );
      */
    } else {
      AppSnackbar.error(context, 'Invalid Token or QR Code.');
    }
  }

  void continueExam(BuildContext context, String examResultId, String classroomId) {
    // Navigasi ke Player (Lanjutkan)
    /*
    AppRoutes.pushGlobalScreen(
      child: ExamPlayerScreen(
        examId: examId,
        examResultId: examResultId, // Kirim ID history untuk resume
        classroomId: classroomId,
        examEventId: exam.value?.examEventId ?? '',
        onExamSubmitted: (result) {
          _loadExamDetails(); // Refresh hasil setelah selesai
        }
      ),
    );
    */
  }
}
