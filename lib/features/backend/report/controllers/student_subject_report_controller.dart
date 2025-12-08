import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/report/student_subject_report_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';

class StudentSubjectReportController extends GetxController {
  final FirestoreReferences firestoreRefs = FirestoreReferences.instance;

  // Observable state for UI
  var isLoading = false.obs;
  var reportList = <StudentSubjectReportModel>[].obs;

  // Dynamic Weights (Observable so UI sliders can update them)
  var weightAttendance = 25.0.obs;
  var weightTask = 25.0.obs;
  var weightQuiz = 25.0.obs;
  var weightActivity = 25.0.obs;

  /// Generate Report for a Classroom (or specific student)
  Future<void> generateReport({
    required String classroomId,
    required String subjectId, // For Attendance
    required String studyProgramId, // For Tasks, Quizzes, Activities
    required ReportDateRange dateRange, // For Attendance filtering
    String? specificStudentId, // Optional: Generate for only 1 student
  }) async {
    isLoading.value = true;
    reportList.clear();

    try {
      // 1. Fetch Students (All in class or single target)
      List<UserModel> targetStudents = [];
      if (specificStudentId != null) {
        final doc = await firestoreRefs.userRef.doc(specificStudentId).get();
        if (doc.exists) {
          targetStudents.add(UserModel.fromFirestore(doc));
        }
      } else {
        targetStudents = await UserService.getStudentByClass(classroomId);
      }

      if (targetStudents.isEmpty) {
        isLoading.value = false;
        return;
      }

      // 2. Fetch Attendance (Filtered by Subject & DateRange)
      // Note: We fetch ALL attendance for the class in range to minimize reads if generating for multiple students
      Query attendanceQuery = firestoreRefs.subjectAttendanceRef
          .where('classroom_id', isEqualTo: classroomId)
          .where('subject_id', isEqualTo: 'k9GVDJXbLEXEGwBuG5UO')
          .where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(dateRange.start))
          .where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(dateRange.end));

      final attendanceSnap = await attendanceQuery.get();
      final attendanceList = attendanceSnap.docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();

      // 3. Fetch Tasks (Filtered by Study Program)
      Query taskQuery = firestoreRefs.taskSubmissionsRef.where('classroomId', isEqualTo: classroomId).where('studyProgramId', isEqualTo: '7aBEn2nvxmigVIDeZrW8');

      final taskSnap = await taskQuery.get();
      final taskList = taskSnap.docs.map((d) => TaskSubmission.fromFirestore(d)).toList();

      // 4. Fetch Quizzes (Filtered by Study Program)
      Query quizQuery = firestoreRefs.quizResultRef.where('classroomId', isEqualTo: classroomId).where('programId', isEqualTo: '7aBEn2nvxmigVIDeZrW8').where('status', isEqualTo: 'finish'); // Only completed quizzes

      final quizSnap = await quizQuery.get();
      final quizList = quizSnap.docs.map((d) => QuizResultModel.fromFirestore(d)).toList();

      // 5. Fetch Activity Relations (Filtered by Study Program)
      Query relationQuery = firestoreRefs.studentStudyProgramRelationRef.where('classroomId', isEqualTo: classroomId).where('studyProgramId', isEqualTo: '7aBEn2nvxmigVIDeZrW8');

      final relationSnap = await relationQuery.get();
      final relationList = relationSnap.docs.map((d) => StudentStudyProgramRelation.fromFirestore(d)).toList();

      // 6. Process Data for Each Student
      List<StudentSubjectReportModel> generatedReports = [];

      for (var student in targetStudents) {
        final uid = student.id ?? '';

        // --- A. Calculate Attendance ---
        int present = 0, absent = 0, late = 0, sick = 0, permission = 0;
        int totalSessions = 0;

        for (var att in attendanceList) {
          // Check if this student is in the attendance list for this session
          // (Assuming listStudentId exists or checking attendanceData keys)
          if (att.attendanceData != null && att.attendanceData!.containsKey(uid)) {
            totalSessions++;
            String status = att.attendanceData![uid]['status'] ?? 'absent';
            switch (status) {
              case 'present':
                present++;
                break;
              case 'late':
                late++;
                break;
              case 'sick':
                sick++;
                break;
              case 'permission':
                permission++;
                break;
              default:
                absent++;
                break; // Treats 'absent' or null as absent
            }
          }
        }

        // Logic: (Present + Late) / Total
        double attScore = totalSessions > 0 ? ((present + late) / totalSessions) * 100 : 0.0;

        // --- B. Calculate Tasks ---
        final studentTasks = taskList.where((t) => t.submittedBy == uid).toList();
        final gradedTasks = studentTasks.where((t) => t.grade != null).toList();

        double totalTaskGrade = 0;
        for (var t in gradedTasks) {
          totalTaskGrade += (t.grade ?? 0);
        }

        double avgTaskGrade = gradedTasks.isNotEmpty ? totalTaskGrade / gradedTasks.length : 0.0;

        // --- C. Calculate Quizzes ---
        final studentQuizzes = quizList.where((q) => q.userId == uid).toList();

        double totalQuizPercent = 0;
        for (var q in studentQuizzes) {
          // Calculate percentage: (totalMark / maxMark) * 100
          // Fallback to stored markPercentage if available
          double p = q.markPercentage ?? 0.0;
          if (q.maxMark != null && q.maxMark! > 0 && q.totalMark != null) {
            p = (q.totalMark! / q.maxMark!) * 100;
          }
          totalQuizPercent += p;
        }

        double avgQuizScore = studentQuizzes.isNotEmpty ? totalQuizPercent / studentQuizzes.length : 0.0;

        // --- D. Activity Progress ---
        final relation = relationList.firstWhereOrNull((r) => r.studentId == uid);
        int totalActs = relation?.activityProgress.length ?? 0;
        int learnedActs = relation?.activityProgress.where((a) => a.isLearned).length ?? 0;

        double activityScore = totalActs > 0 ? (learnedActs / totalActs) * 100 : 0.0;

        // --- E. Final Weight Calculation ---
        // Ensure weights sum to 100 for normalization, or just use direct sum if UI handles it.
        // Here we assume weights are raw values (e.g., 25, 25, 25, 25)
        double totalWeight = weightAttendance.value + weightTask.value + weightQuiz.value + weightActivity.value;
        if (totalWeight == 0) totalWeight = 1; // Prevent division by zero

        double finalGrade = ((attScore * weightAttendance.value) + (avgTaskGrade * weightTask.value) + (avgQuizScore * weightQuiz.value) + (activityScore * weightActivity.value)) / totalWeight;

        generatedReports.add(
          StudentSubjectReportModel(
            student: student,
            totalSessions: totalSessions,
            presentCount: present,
            absentCount: absent,
            lateCount: late,
            sickCount: sick,
            permissionCount: permission,
            attendancePercentage: attScore,
            tasksAssigned: studentTasks.length, // Or relation?.activityProgress.whereType<Task>().length
            tasksSubmitted: studentTasks.length,
            averageTaskGrade: avgTaskGrade,
            quizzesTaken: studentQuizzes.length,
            averageQuizScore: avgQuizScore,
            totalActivities: totalActs,
            activitiesCompleted: learnedActs,
            progressPercentage: activityScore,
            finalGrade: finalGrade,
            attendanceDateRange: dateRange,
          ),
        );
      }

      // Sort alphabetically by student name
      generatedReports.sort((a, b) => (a.student.name ?? '').compareTo(b.student.name ?? ''));
      reportList.assignAll(generatedReports);
    } catch (e) {
      print("Error generating report: $e");
    } finally {
      isLoading.value = false;
    }
  }
}
