// student_dashboard_controller.dart
import 'package:get/get.dart';
import '../../components/dashboard_model.dart';

class StudentDashboardController extends GetxController {
  var isLoading = true.obs;
  var subjectGrades = <ChartData>[].obs;
  var attendanceData = <ChartData>[].obs;
  var keyMetrics = <DashboardCardModel>[].obs;

  final String studentId;

  StudentDashboardController({required this.studentId});

  @override
  void onInit() {
    super.onInit();
    fetchStudentDashboardData();
  }

  Future<void> fetchStudentDashboardData() async {
    isLoading.value = true;
    try {
      // --- Mock Data Fetching ---
      subjectGrades.assignAll(DashboardData.teacherClassPerformance);
      attendanceData.assignAll([
        ChartData('Present', 92.0),
        ChartData('Absent/Late', 8.0),
      ]);
      keyMetrics.assignAll([
        DashboardCardModel('Overall GPA', '85.5', 'A- Grade', 'Symbols.grade'),
        DashboardCardModel('Attendance', '92%', '4 absences this term', 'Symbols.person_check'),
        DashboardCardModel('Pending Tasks', '3', 'Due tomorrow', 'Symbols.assignment'),
        DashboardCardModel('Activity Progress', '75%', '3 modules remaining', 'Symbols.model_training'),
      ]);
    } catch (e) {
      print('Error fetching Student dashboard data: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
