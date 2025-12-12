// admin_dashboard_screen.dart

import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:bubble_chart/bubble_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
// NOTE: Please verify the paths below are correct for your project structure
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import '../../announcement_tile_component.dart';
import 'package:intl/intl.dart';

import '../controllers/admin_dashboard_controller.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final controller = Get.put(AdminDashboardController());

  @override
  void dispose() {
    // TODO: implement dispose
    super.dispose();
    Get.delete<AdminDashboardController>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).canvasColor : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _mobileBuilder(),
        desktopBuilder: (context, constraints) => _desktopBuilder(),
      ),
    );
  }

  // --- Layout Builders (Unchanged) ---

  Widget _mobileBuilder() {
    return StickyHeader(
      child: CustomScrollView(
        slivers: [
          const MobileSliverAppbar(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: Column(
                children: [
                  _buildSummaryGrid(crossAxisCount: 2),
                  const SizedBox(height: kSpacing),
                  AspectRatio(aspectRatio: 1, child: _buildAdmissionPieChart()),
                  const SizedBox(height: kSpacing),
                  AspectRatio(aspectRatio: 3 / 2, child: _buildAttendanceBarChart()),
                  const SizedBox(height: kSpacing),
                  AspectRatio(aspectRatio: 3 / 2, child: _buildMonthlyGrowthChart()),
                  const SizedBox(height: kSpacing),
                  AspectRatio(
                    aspectRatio: 1,
                    child: _buildDailyAttendanceChart(),
                  ),
                  const SizedBox(height: kSpacing),
                  AnnouncementTilePage(),
                  const SizedBox(height: kSpacing),
                  _buildCalendarSection(),
                  const SafeArea(top: false, child: SizedBox.shrink()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _desktopBuilder() {
    return Column(
      children: [
        const DesktopAppBar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpacing * 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSummaryGrid(crossAxisCount: 4),
                const SizedBox(height: kSpacing * 2),

                // Row 1: Pie + Overall Bars
                SizedBox(
                  height: 350,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 1, child: _buildAdmissionPieChart()),
                      const SizedBox(width: kSpacing),
                      Expanded(flex: 2, child: _buildAttendanceBarChart()),
                    ],
                  ),
                ),
                const SizedBox(height: kSpacing * 2),

                // Row 2: Monthly Growth + Daily Stats
                SizedBox(
                  height: 350,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 2, child: _buildMonthlyGrowthChart()),
                      const SizedBox(width: kSpacing),
                      Expanded(flex: 1, child: _buildDailyAttendanceChart()),
                    ],
                  ),
                ),
                const SizedBox(height: kSpacing * 2),

                // Row 3: Calendar + Announcements
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: _buildCalendarSection()),
                    const SizedBox(width: kSpacing * 2),
                    Expanded(flex: 1, child: AnnouncementTilePage()),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // --- Components ---

  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final stats = [
        _StatData("Students", controller.totalStudents.value.toString(), EvaIcons.people, [const Color(0xFF6A82FB), const Color(0xFFFC5C7D)]),
        _StatData("Teachers", controller.totalTeachers.value.toString(), EvaIcons.person, [const Color(0xFF11998e), const Color(0xFF38ef7d)]),
        _StatData("Classrooms", controller.totalClassrooms.value.toString(), EvaIcons.grid, [const Color(0xFFFF9966), const Color(0xFFFF5E62)]),
        _StatData("Subjects", controller.totalSubjects.value.toString(), EvaIcons.book, [const Color(0xFF8360c3), const Color(0xFF2ebf91)]),
      ];

      return LayoutBuilder(
        builder: (context, constraints) {
          double width = (constraints.maxWidth - (kSpacing * (crossAxisCount - 1))) / crossAxisCount;
          double itemWidth = (width > 150) ? width : constraints.maxWidth;
          return Wrap(
            spacing: kSpacing,
            runSpacing: kSpacing,
            children: stats
                .map(
                  (stat) => Container(
                    width: itemWidth,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: stat.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(color: stat.colors.last.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4)),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Icon(stat.icon, color: Colors.white, size: 24),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10)),
                              child: const Text("Active", style: TextStyle(color: Colors.white, fontSize: 10)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        Text(
                          stat.value,
                          style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 5),
                        Text(stat.title, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                      ],
                    ),
                  ),
                )
                .toList(),
          );
        },
      );
    });
  }

  Widget _buildAdmissionPieChart() {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Admission Behaviour", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          SizedBox(height: 15),
          Expanded(
            child: Obx(() {
              final data = controller.admissionStatusDistribution;
              if (data.isEmpty) return const Center(child: Text("No Data"));

              return Row(
                children: [
                  Expanded(
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 40,
                        sections: data.entries.map((e) {
                          return PieChartSectionData(
                            color: _getColorForAdmissionStatus(e.key),
                            value: e.value,
                            title: '${e.value.toInt()}',
                            radius: 50,
                            titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: data.entries
                        .map(
                          (e) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                CircleAvatar(backgroundColor: _getColorForAdmissionStatus(e.key), radius: 4),
                                const SizedBox(width: 8),
                                Text("${e.key} (${e.value.toInt()})", style: const TextStyle(fontSize: 11)),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceBarChart() {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Overall Attendance Status", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          SizedBox(height: 15),
          Expanded(
            child: Obx(() {
              final data = controller.attendanceOverview;
              if (data.values.every((element) => element == 0)) return const Center(child: Text("No Overall Attendance Data"));

              final maxY = (data.values.reduce((a, b) => a > b ? a : b)) > 0 ? (data.values.reduce((a, b) => a > b ? a : b)) * 1.1 : 100.0;

              return BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(getTooltipColor: (_) => Colors.blueGrey),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (double value, TitleMeta meta) {
                          final style = TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.bold, fontSize: 11);
                          String text;
                          switch (value.toInt()) {
                            case 0:
                              text = 'Present';
                              break;
                            case 1:
                              text = 'Absent';
                              break;
                            case 2:
                              text = 'Sick';
                              break;
                            case 3:
                              text = 'Permit';
                              break;
                            default:
                              text = '';
                          }
                          return SideTitleWidget(
                            meta: meta,
                            child: Text(text, style: style),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    _makeBarData(0, data['Present'] ?? 0, Colors.green, maxY),
                    _makeBarData(1, data['Absent'] ?? 0, Colors.red, maxY),
                    _makeBarData(2, data['Sick'] ?? 0, Colors.orange, maxY),
                    _makeBarData(3, data['Permission'] ?? 0, Colors.blue, maxY),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyGrowthChart() {
    Color getColorForStatus(String status) {
      switch (status) {
        case 'Present':
          return Colors.green;
        case 'Absent':
          return Colors.red;
        case 'Sick':
          return Colors.orange;
        case 'Permission':
          return Colors.blue;
        default:
          return Colors.grey;
      }
    }

    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Monthly Attendance Trends", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          SizedBox(height: 15),
          Expanded(
            child: Obx(() {
              final data = controller.monthlyAttendanceTrend;
              if (data.isEmpty || data.values.every((map) => map.values.every((count) => count == 0))) {
                return const Center(child: Text("No Monthly Attendance Data"));
              }

              final allStatuses = ['Present', 'Absent', 'Sick', 'Permission'];
              List<LineChartBarData> barData = [];
              double maxTotalY = 0;

              for (var status in allStatuses) {
                List<FlSpot> spots = [];
                double maxStatusY = 0;

                for (int i = 1; i <= 12; i++) {
                  double count = data[i]?[status] ?? 0;
                  spots.add(FlSpot(i.toDouble(), count));
                  if (count > maxStatusY) maxStatusY = count;
                }

                if (maxStatusY > 0) {
                  barData.add(
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: getColorForStatus(status),
                      barWidth: 2,
                      isStrokeCapRound: true,
                      dotData: FlDotData(show: false),
                      belowBarData: BarAreaData(show: false),
                    ),
                  );
                  if (maxStatusY > maxTotalY) maxTotalY = maxStatusY;
                }
              }

              final finalMaxY = maxTotalY * 1.1;

              return Column(
                children: [
                  // Legend
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: allStatuses
                          .map(
                            (status) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircleAvatar(backgroundColor: getColorForStatus(status), radius: 4),
                                const SizedBox(width: 4),
                                Text(status, style: const TextStyle(fontSize: 10)),
                              ],
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  Expanded(
                    child: LineChart(
                      LineChartData(
                        gridData: FlGridData(show: true, drawVerticalLine: false),
                        titlesData: FlTitlesData(
                          show: true,
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 30,
                              interval: 1,
                              getTitlesWidget: (value, meta) {
                                const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                                if (value >= 1 && value <= 12) {
                                  return SideTitleWidget(
                                    meta: meta,
                                    child: Text(months[value.toInt() - 1], style: const TextStyle(fontSize: 10)),
                                  );
                                }
                                return Container();
                              },
                            ),
                          ),
                          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
                          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        ),
                        borderData: FlBorderData(show: false),
                        minX: 1,
                        maxX: 12,
                        minY: 0,
                        maxY: finalMaxY,
                        lineBarsData: barData,
                        lineTouchData: const LineTouchData(enabled: true),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  // --- Daily Attendance Bubble Chart (MODIFIED) ---

  Widget _buildDailyAttendanceChart() {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Obx(() {
        final selectedDate = controller.selectedAttendanceDate.value;
        final dateString = DateFormat('dd/MM/yyyy').format(selectedDate);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // UPDATED TITLE
                Text("Daily Present", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),

                TextButton.icon(
                  icon: const Icon(EvaIcons.calendarOutline, size: 16),
                  label: Text(
                    dateString,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () => _pickDate(context),
                ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Text(
                // UPDATED HELPER TEXT
                'Attendance for: $dateString (Bubble size indicates Present Percentage)',
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ),

            SizedBox(height: 15),
            Expanded(
              child: _buildDailyChartContent(selectedDate),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedAttendanceDate.value,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      controller.updateSelectedDate(picked);
    }
  }

  // MODIFIED: Bubble Chart Content using the new 'presentPercentage' data field
  Widget _buildDailyChartContent(DateTime selectedDate) {
    // This variable now holds [{className: 'A', presentPercentage: 80.0, totalStudents: 30}, ...]
    final data = controller.dailyAttendanceClassroomData;

    if (data.isEmpty) {
      final isToday = selectedDate.day == DateTime.now().day && selectedDate.month == DateTime.now().month && selectedDate.year == DateTime.now().year;
      return Center(child: Text(isToday ? "No data found today" : "No data found on this date."));
    }

    // 1. Map controller data to BubbleNode.leaf
    final List<BubbleNode> leafNodes = data.map((classroomData) {
      final className = classroomData['className'] as String;
      // Fetch the percentage value
      final goodThreshold = 85;
      final warningThreshold = 70;
      final presentPercentage = double.tryParse(classroomData['presentPercentage'].toString()) ?? 0.0;
      final totalStudents = double.tryParse(classroomData['totalStudents'].toString()) ?? 0;

      // Use a consistent color for 'Present' attendance
      Color bubbleColor = Colors.red;

      if (presentPercentage >= goodThreshold) {
        bubbleColor = Colors.green;
      } else if (presentPercentage >= warningThreshold) {
        bubbleColor = Colors.amber;
      }

      return BubbleNode.leaf(
        // The 'value' determines the relative size of the bubble.
        // Use percentage (0-100). Adding a small offset (0.1) for visibility if percentage is 0.
        value: presentPercentage < 10 ? 10 : presentPercentage,
        options: BubbleOptions(
          color: bubbleColor.withOpacity(0.05),
          // Use a small border to make zero-attendance dots visible against the background
          border: Border.all(color: bubbleColor, width: 1),
          child: FittedBox(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  className,
                  textAlign: TextAlign.center,
                  // Ensure text is readable on the bubble
                  style: TextStyle(
                    color: bubbleColor,
                    fontSize: 12,
                  ),
                ),
                Text(
                  // Display percentage
                  '${presentPercentage.toStringAsFixed(0)}%',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: bubbleColor,
                    fontSize: 10,
                  ),
                ),
                // if (totalStudents > 0)
                //   Text(
                //     // Optionally display the total number of students
                //     '($totalStudents students)',
                //     textAlign: TextAlign.center,
                //     style: const TextStyle(
                //       color: Colors.white70,
                //       fontSize: 8,
                //     ),
                //   ),
              ],
            ),
          ),
        ),
      );
    }).toList();

    // 2. Create a root node to contain and arrange all leaves in the BubbleChartLayout
    final BubbleNode rootNode = BubbleNode.node(
      padding: 10, // Padding around the cluster of bubbles
      children: leafNodes,
      options: BubbleOptions(
        color: Colors.transparent, // Make the container node invisible
      ),
    );

    // 3. Render the BubbleChartLayout
    return BubbleChartLayout(
      children: [rootNode],
      duration: const Duration(milliseconds: 400),
    );
  }

  Widget _buildCalendarSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Academic Calendar", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Icon(EvaIcons.calendarOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          CalendarComponent(),
        ],
      ),
    );
  }

  // --- Helpers ---

  BarChartGroupData _makeBarData(int x, double y, Color color, double maxY) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: color,
          width: 20,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          backDrawRodData: BackgroundBarChartRodData(show: true, toY: maxY, color: color.withOpacity(0.1)),
        ),
      ],
    );
  }

  BoxDecoration _cardDecoration(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 5)),
      ],
      border: Border.all(color: Colors.grey.withOpacity(0.1)),
    );
  }

  Color _getColorForAdmissionStatus(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return const Color(0xFF2ebf91);
      case 'graduated':
        return const Color(0xFF8360c3);
      case 'terminated':
        return const Color(0xFFFF5E62);
      case 'inactive':
        return Colors.grey;
      default:
        return Colors.blue;
    }
  }
}

class _StatData {
  final String title;
  final String value;
  final IconData icon;
  final List<Color> colors;
  _StatData(this.title, this.value, this.icon, this.colors);
}
