// teacher_dashboard_controller.dart
import 'package:get/get.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import '../../components/dashboard_model.dart';

class TeacherDashboardController extends GetxController {
  var isLoading = true.obs;
  var classPerformance = <ChartData>[].obs;
  var submissionRate = <ChartData>[].obs;
  var keyMetrics = <DashboardCardModel>[].obs;

  final String teacherId;

  TeacherDashboardController({required this.teacherId});

  @override
  void onInit() {
    super.onInit();
    fetchTeacherDashboardData();
  }

  Future<void> fetchTeacherDashboardData() async {
    isLoading.value = true;
    try {
      // --- Mock Data Fetching ---
      classPerformance.assignAll(DashboardData.teacherClassPerformance);
      submissionRate.assignAll([
        ChartData('Tasks Submitted', 85.0),
        ChartData('Quizzes Taken', 92.0),
      ]);
      keyMetrics.assignAll([
        DashboardCardModel('My Classes', '5', '3 Senior, 2 Junior', 'Symbols.door_open'),
        DashboardCardModel('Avg. Class Grade', '81.5%', 'Top in Science', 'Symbols.grade'),
        DashboardCardModel('Pending Tasks', '15', 'Due today', 'Symbols.assignment'),
        DashboardCardModel('Avg. Attendance', '95%', '3 late this week', 'Symbols.person_check'),
      ]);
    } catch (e) {
      print('Error fetching Teacher dashboard data: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
