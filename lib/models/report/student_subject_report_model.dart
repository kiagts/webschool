import 'package:skulhub/models/user/user_model.dart';

class StudentSubjectReportModel {
  final UserModel student;

  // --- Attendance Metrics ---
  final int totalSessions;
  final int presentCount;
  final int absentCount;
  final int lateCount;
  final int sickCount;
  final int permissionCount;
  final double attendancePercentage; // (Present + Late) / Total * 100

  // --- Task Metrics ---
  final int tasksAssigned; // Based on submissions found or program total
  final int tasksSubmitted;
  final double averageTaskGrade; // 0-100 scale

  // --- Quiz Metrics ---
  final int quizzesTaken;
  final double averageQuizScore; // 0-100 scale

  // --- Activity/Content Metrics ---
  final int totalActivities;
  final int activitiesCompleted;
  final double progressPercentage;

  // --- Final Weighted Score ---
  final double finalGrade;

  // --- Configuration Used (for reference) ---
  final ReportDateRange? attendanceDateRange;

  StudentSubjectReportModel({
    required this.student,
    required this.totalSessions,
    required this.presentCount,
    required this.absentCount,
    required this.lateCount,
    required this.sickCount,
    required this.permissionCount,
    required this.attendancePercentage,
    required this.tasksAssigned,
    required this.tasksSubmitted,
    required this.averageTaskGrade,
    required this.quizzesTaken,
    required this.averageQuizScore,
    required this.totalActivities,
    required this.activitiesCompleted,
    required this.progressPercentage,
    required this.finalGrade,
    this.attendanceDateRange,
  });
}

// Helper class for passing date ranges easily
class ReportDateRange {
  final DateTime start;
  final DateTime end;
  ReportDateRange({required this.start, required this.end});
}
