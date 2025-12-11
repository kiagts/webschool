// dashboard_model.dart
class ChartData {
  final String category;
  final double value;
  final String? secondaryValue;

  ChartData(this.category, this.value, {this.secondaryValue});
}

class DashboardCardModel {
  final String title;
  final String value;
  final String subtext;
  final String icon; // Using string placeholder for Material Symbols Icon name

  DashboardCardModel(this.title, this.value, this.subtext, this.icon);
}

// Mock Data Structure for the different dashboards (Used by controllers)
class DashboardData {
  static List<ChartData> adminEnrollmentData = [
    ChartData('2022', 1500, secondaryValue: '1400'),
    ChartData('2023', 1750, secondaryValue: '1550'),
    ChartData('2024', 2000, secondaryValue: '1800'),
  ];

  static List<ChartData> teacherClassPerformance = [
    ChartData('Math', 78.5),
    ChartData('Science', 85.1),
    ChartData('History', 72.9),
    ChartData('English', 88.0),
  ];

  static List<ChartData> parentFeeStatus = [
    ChartData('Paid', 70.0),
    ChartData('Pending', 30.0),
  ];
}
