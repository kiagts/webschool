// parent_dashboard_controller.dart
import 'package:get/get.dart';
import '../../components/dashboard_model.dart';

class ParentDashboardController extends GetxController {
  var isLoading = true.obs;
  var childOverallGrade = 0.0.obs;
  var feeStatusData = <ChartData>[].obs;
  var keyMetrics = <DashboardCardModel>[].obs;
  var childName = 'Child'.obs;

  final String parentId;

  ParentDashboardController({required this.parentId});

  @override
  void onInit() {
    super.onInit();
    fetchParentDashboardData();
  }

  Future<void> fetchParentDashboardData() async {
    isLoading.value = true;
    try {
      // --- Mock Data Fetching ---
      childName.value = 'Aisha Smith';
      childOverallGrade.value = 85.5;
      feeStatusData.assignAll(DashboardData.parentFeeStatus);
      keyMetrics.assignAll([
        DashboardCardModel('Child\'s GPA', '85.5', 'Great progress!', 'Symbols.grade'),
        DashboardCardModel('Attendance', '92%', '4 absences this term', 'Symbols.person_check'),
        DashboardCardModel('Fee Status', 'Pending: \$500', 'Due next month', 'Symbols.currency_exchange'),
        DashboardCardModel('Teacher Contact', 'Ms. Evelyn (Math)', 'Check details', 'Symbols.call'),
      ]);
    } catch (e) {
      print('Error fetching Parent dashboard data: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
