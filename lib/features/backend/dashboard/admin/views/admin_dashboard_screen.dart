// admin_dashboard_screen.dart

import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:bubble_chart/bubble_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
// NOTE: Please verify the paths below are correct for your project structure
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../../announcement_tile_component.dart';
import 'package:intl/intl.dart';

// Date Picker Import
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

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
    super.dispose();
    Get.delete<AdminDashboardController>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).canvasColor : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _mobileBuilder(),
        tabletBuilder: (context, constraints) => _tabletBuilder(),
        desktopBuilder: (context, constraints) => _desktopBuilder(),
      ),
    );
  }

  // --- Layout Builders ---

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
                  // Radar Chart with Date Filter
                  AspectRatio(aspectRatio: 1, child: _buildAttendanceRadarChart()),
                  const SizedBox(height: kSpacing),
                  AspectRatio(aspectRatio: 3 / 2, child: _buildMonthlyGrowthChart()),
                  const SizedBox(height: kSpacing),
                  // Daily Present (Bubble Chart)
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

  Widget _tabletBuilder() {
    return StickyHeader(
      child: CustomScrollView(
        slivers: [
          const MobileSliverAppbar(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: Column(
                children: [
                  _buildSummaryGrid(crossAxisCount: 4),
                  const SizedBox(height: kSpacing),
                  SizedBox(
                    height: 350,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 1, child: _buildAdmissionPieChart()),
                        const SizedBox(width: kSpacing),
                        Expanded(flex: 2, child: _buildAttendanceRadarChart()),
                      ],
                    ),
                  ),
                  const SizedBox(height: kSpacing),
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
                  const SizedBox(height: kSpacing),
                  // Row 3: Calendar + Announcements
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: _buildCalendarSection()),
                      const SizedBox(width: kSpacing),
                      Expanded(flex: 1, child: AnnouncementTilePage()),
                    ],
                  ),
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

                // Row 1: Pie + Overall Radar
                SizedBox(
                  height: 350,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 1, child: _buildAdmissionPieChart()),
                      const SizedBox(width: kSpacing),
                      Expanded(flex: 2, child: _buildAttendanceRadarChart()),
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
                                Text("${e.key.toTitleCase()} (${e.value.toInt()})", style: const TextStyle(fontSize: 11)),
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

  // --- UPDATED: Radar Chart with Date Range Picker ---
  Widget _buildAttendanceRadarChart() {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Overall Attendance", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),

              // Date Picker Button
              Obx(() {
                final range = controller.selectedAttendanceRange.value;
                final String label = range == null ? "All Time" : "${DateFormat('d MMM').format(range.start)} - ${DateFormat('d MMM').format(range.end)}";

                return TextButton.icon(
                  onPressed: () => _pickDateRange(context),
                  icon: Icon(EvaIcons.calendarOutline, size: 16, color: Theme.of(context).primaryColor),
                  label: Text(label, style: const TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                );
              }),
            ],
          ),

          const SizedBox(height: 15),
          Expanded(
            child: Obx(() {
              final data = controller.attendanceOverview;

              if (data.values.every((element) => element == 0)) {
                return const Center(child: Text("No Data for Selected Period"));
              }

              // Data values
              final present = data['Present'] ?? 0.0;
              final absent = data['Absent'] ?? 0.0;
              final sick = data['Sick'] ?? 0.0;
              final permit = data['Permission'] ?? 0.0;

              // Color Logic
              final total = present + absent + sick + permit;
              final presentPercentage = total > 0 ? (present / total) * 100 : 0.0;

              Color radarColor = Colors.red;
              if (presentPercentage >= 85) {
                radarColor = Colors.green;
              } else if (presentPercentage >= 70) {
                radarColor = Colors.orange;
              }

              final gridColor = Colors.grey.withOpacity(0.2);

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: RadarChart(
                  RadarChartData(
                    radarTouchData: RadarTouchData(enabled: true),
                    dataSets: [
                      RadarDataSet(
                        fillColor: radarColor.withOpacity(0.2),

                        borderColor: radarColor,
                        entryRadius: 3,
                        borderWidth: 2,
                        dataEntries: [
                          RadarEntry(value: present),
                          RadarEntry(value: absent),
                          RadarEntry(value: sick),
                          RadarEntry(value: permit),
                        ],
                      ),
                    ],
                    radarBackgroundColor: Colors.transparent,
                    borderData: FlBorderData(show: false),
                    radarBorderData: const BorderSide(color: Colors.transparent),

                    titlePositionPercentageOffset: 0.2,
                    titleTextStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                    tickCount: 5,
                    ticksTextStyle: const TextStyle(color: Colors.transparent, fontSize: 0),
                    gridBorderData: BorderSide(color: gridColor, width: 1),
                    tickBorderData: BorderSide(color: gridColor, width: 1),
                    getTitle: (index, angle) {
                      switch (index) {
                        case 0:
                          return RadarChartTitle(
                            text: 'Present\n(${present.toInt()})',
                            angle: angle,
                          );
                        case 1:
                          return RadarChartTitle(text: 'Absent\n(${absent.toInt()})', angle: angle);
                        case 2:
                          return RadarChartTitle(text: 'Sick\n(${sick.toInt()})', angle: angle);
                        case 3:
                          return RadarChartTitle(text: 'Permit\n(${permit.toInt()})', angle: angle);
                        default:
                          return const RadarChartTitle(text: '');
                      }
                    },
                  ),
                  swapAnimationDuration: const Duration(milliseconds: 400),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // --- UPDATED: Date Picker Logic ---
  Future<void> _pickDateRange(BuildContext context) async {
    final initialStart = controller.selectedAttendanceRange.value?.start ?? DateTime.now().subtract(const Duration(days: 30));
    final initialEnd = controller.selectedAttendanceRange.value?.end ?? DateTime.now();

    drp.DateRange? pickedRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return Row(
          children: [
            TextButton(
              onPressed: () {
                Navigator.of(context, rootNavigator: true).pop();
              },
              child: const Text("Close"),
            ),
            TextButton(
              onPressed: () {
                if (selectedDateRange != null) {
                  controller.updateAttendanceFilter(DateTimeRange(start: selectedDateRange.start, end: selectedDateRange.end));
                }
                Navigator.of(context, rootNavigator: true).pop();
              },
              child: const Text("Confirm"),
            ),
          ],
        );
      },
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: drp.DateRange(initialStart, initialEnd),
        onDateRangeChanged: onDateRangeChanged,
        quickDateRanges: !ResponsiveBuilder.isDesktop(context)
            ? []
            : [
                drp.QuickDateRange(dateRange: null, label: "All Time (Remove Filter)"),
                drp.QuickDateRange(
                  label: 'Last 7 days',
                  dateRange: drp.DateRange(
                    DateTime.now().subtract(const Duration(days: 7)),
                    DateTime.now(),
                  ),
                ),
                drp.QuickDateRange(
                  label: 'Last 30 days',
                  dateRange: drp.DateRange(
                    DateTime.now().subtract(const Duration(days: 30)),
                    DateTime.now(),
                  ),
                ),
              ],
        maximumDateRangeLength: 365,
      ),
    );
  }

  // --- Other Charts ---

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
          Text("Monthly Trends", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          SizedBox(height: 15),
          Expanded(
            child: Obx(() {
              final data = controller.monthlyAttendanceTrend;
              if (data.isEmpty || data.values.every((map) => map.values.every((count) => count == 0))) {
                return const Center(child: Text("No Data"));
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

              return LineChart(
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
                              child: Text(months[value.toInt() - 1], style: TextStyle(fontSize: 10)),
                              meta: meta,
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
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // --- UNTOUCHED: Daily Present Chart (Bubble Chart with Single Date Picker) ---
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

  Widget _buildDailyChartContent(DateTime selectedDate) {
    // This variable now holds [{className: 'A', presentPercentage: 80.0, totalStudents: 30}, ...]
    final data = controller.dailyAttendanceClassroomData;

    if (data.isEmpty) {
      final isToday = selectedDate.day == DateTime.now().day && selectedDate.month == DateTime.now().month && selectedDate.year == DateTime.now().year;
      return Center(child: Text(isToday ? "No data found today" : "No data found on this date."));
    }

    final List<BubbleNode> leafNodes = data.map((classroomData) {
      final className = classroomData['className'] as String;
      final goodThreshold = 85;
      final warningThreshold = 70;
      final presentPercentage = double.tryParse(classroomData['presentPercentage'].toString()) ?? 0.0;

      Color bubbleColor = Colors.red;

      if (presentPercentage >= goodThreshold) {
        bubbleColor = Colors.green;
      } else if (presentPercentage >= warningThreshold) {
        bubbleColor = Colors.amber;
      }

      return BubbleNode.leaf(
        value: presentPercentage < 10 ? 10 : presentPercentage,
        options: BubbleOptions(
          color: bubbleColor.withOpacity(0.05),
          border: Border.all(color: bubbleColor, width: 1),
          child: FittedBox(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  className,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: bubbleColor,
                    fontSize: 12,
                  ),
                ),
                Text(
                  '${presentPercentage.toStringAsFixed(0)}%',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: bubbleColor,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }).toList();

    final BubbleNode rootNode = BubbleNode.node(
      padding: 10,
      children: leafNodes,
      options: BubbleOptions(color: Colors.transparent),
    );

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
