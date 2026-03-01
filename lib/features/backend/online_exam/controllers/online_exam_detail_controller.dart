import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_player_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart'; // Import AppService
import 'package:skulhub/utils/ui/app_snackbar.dart';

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

  ExamResultModel? get activeResult => examResults.firstWhereOrNull((r) => r.status == ExamResultStatus.working || r.status == ExamResultStatus.paused || r.status == ExamResultStatus.pending);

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

      final subjectDoc = await dbRefs.subjectRef.doc(examData.subjectId).get();
      if (subjectDoc.exists) {
        subject.value = SubjectModel.fromFirestore(subjectDoc);
      }

      final currentUser = userController.userData.value;

      print(currentUser);

      if (currentUser != null) {
        if (isStudent) {
          final myClasses = await AcademyService.getStudentClassroom(currentUser.id ?? '');
          final myClassIds = myClasses.map((c) => c.id ?? '').toList();

          myRelevantClassIds.assignAll(examData.assignedClassIds.where((id) => myClassIds.contains(id)).toList());

          for (var c in myClasses) {
            if (myRelevantClassIds.contains(c.id)) classroomsMap[c.id!] = c;
          }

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

            print('teacher id: ${currentUser.id}');
            examData.classProctors.forEach((classId, proctors) {
              if (proctors.contains(currentUser.id) && examData.assignedClassIds.contains(classId)) {
                monitoredClasses.add(classId);
                isSpecificClassProctor = true;
              }
            });
            if (!isSpecificClassProctor) monitoredClasses = examData.assignedClassIds;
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
  // VALIDASI KETERSEDIAAN JADWAL (BARU)
  // ==========================================
  Future<bool> validateExamAvailability(BuildContext context, String classroomId) async {
    final currentExam = exam.value;
    if (currentExam == null) return false;

    // 1. Validasi Batas Attempts (hanya untuk mulai ujian baru)
    if (activeResult == null && examResults.length >= currentExam.maxAttempts) {
      AppSnackbar.error(context, 'Maximum attempts reached.');
      return false;
    }

    // 2. Validasi Ketersediaan Jadwal Kelas
    final schedule = currentExam.classSchedules[classroomId];
    if (schedule == null) {
      AppSnackbar.error(context, 'No schedule found for your class.');
      return false;
    }

    // Mengambil waktu dari internet untuk mencegah manipulasi jam HP
    final now = await AppService.getInternetTime() ?? DateTime.now();

    if (now.isBefore(schedule.start)) {
      AppSnackbar.error(context, 'The exam is not available yet. Please wait until the scheduled time.');
      return false;
    }

    if (now.isAfter(schedule.end)) {
      AppSnackbar.error(context, 'The exam time has already ended for your class.');
      return false;
    }

    return true; // Lolos semua validasi
  }

  // ==========================================
  // START & CONTINUE EXAM
  // ==========================================
  void verifyBarcodeAndStartExam(BuildContext context, String scannedCode, String classroomId) {
    final validToken = exam.value?.startToken;

    if (validToken != null && validToken.isNotEmpty && scannedCode == validToken) {
      AppSnackbar.success(context, 'Token Valid! Starting exam...');
      AppRoutes.pushGlobalScreen(
        child: ExamPlayerScreen(
          examId: examId,
          examResultId: null,
          classroomId: classroomId,
          examEventId: exam.value?.examEventId ?? '',
          // Add the callback here
          onExamSubmitted: (result) {
            _loadExamDetails(); // Refresh the detail screen data
          },
        ),
      );
    } else {
      AppSnackbar.error(context, 'Invalid Token or QR Code.');
    }
  }

  Future<void> continueExam(BuildContext context, String examResultId, String classroomId) async {
    // Memastikan kelas masih dalam rentang jadwal sebelum dapat melanjutkan ujian
    final isValid = await validateExamAvailability(context, classroomId);
    if (!isValid) return;

    AppRoutes.pushGlobalScreen(
      child: ExamPlayerScreen(
        examId: examId,
        examResultId: examResultId,
        classroomId: classroomId,
        examEventId: exam.value?.examEventId ?? '',
        // Add the callback here
        onExamSubmitted: (result) {
          _loadExamDetails(); // Refresh the detail screen data
        },
      ),
    );
  }
}
