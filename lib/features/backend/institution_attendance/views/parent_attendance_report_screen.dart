import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';

import '../controllers/parent_attendance_report_controller.dart';

class ParentAttendanceReportScreen extends StatefulWidget {
  const ParentAttendanceReportScreen({super.key});

  @override
  State<ParentAttendanceReportScreen> createState() => _ParentAttendanceReportScreenState();
}

class _ParentAttendanceReportScreenState extends State<ParentAttendanceReportScreen> {
  late final ParentAttendanceReportController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ParentAttendanceReportController(context: context));
  }

  @override
  void dispose() {
    Get.delete<ParentAttendanceReportController>();
    super.dispose();
  }

  void _showDateRangePicker() {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("Pilih Rentang Waktu", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                SizedBox(
                  height: 350,
                  child: drp.DateRangePickerWidget(
                    maxDate: DateTime.now(),
                    initialDateRange: controller.selectedDateRange.value,
                    onDateRangeChanged: (range) {
                      if (range != null) controller.updateDateRange(range);
                      Navigator.pop(context);
                    },
                    theme: drp.CalendarTheme(
                      selectedColor: Theme.of(context).primaryColor,
                      dayNameTextStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      inRangeColor: Theme.of(context).primaryColor.withOpacity(0.1),
                      inRangeTextStyle: TextStyle(color: Theme.of(context).primaryColor),
                      selectedTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      todayTextStyle: const TextStyle(fontWeight: FontWeight.bold),
                      defaultTextStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                      disabledTextStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                      radius: 12,
                      tileSize: 40,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatDateRange({bool short = false}) {
    final range = controller.selectedDateRange.value;
    if (range == null) return "Pilih Tanggal";
    final fmt = short ? DateFormat('d MMM') : DateFormat('dd MMM yyyy');
    return "${fmt.format(range.start)} - ${fmt.format(range.end)}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isMobile(context) ? Theme.of(context).cardColor : Theme.of(context).scaffoldBackgroundColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            const MobileSliverAppbar(),
            ..._buildBodySlivers(context, isMobile: true),
          ],
        ),
        tabletBuilder: (context, constraints) => Column(
          children: [
            const MobileAppbar(),
            const SizedBox(height: 16),
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  color: Theme.of(context).cardColor,
                  border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                ),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: _buildBodySlivers(context, isMobile: false),
                ),
              ),
            ),
          ],
        ),
        desktopBuilder: (context, constraints) => Column(
          children: [
            const DesktopAppBar(),
            const SizedBox(height: 16),
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  color: Theme.of(context).cardColor,
                  border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                ),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: _buildBodySlivers(context, isMobile: false),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBodySlivers(BuildContext context, {required bool isMobile}) {
    return [
      SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Padding(
              padding: isMobile ? const EdgeInsets.all(kSpacing) : EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- HEADER & DATE PICKER ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Laporan Kehadiran Anak", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      InkWell(
                        onTap: _showDateRangePicker,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(EvaIcons.calendarOutline, size: 16, color: Theme.of(context).primaryColor),
                              const SizedBox(width: 8),
                              Text(
                                _formatDateRange(short: isMobile),
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Theme.of(context).primaryColor),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // --- CHILD SELECTOR (JIKA ANAK > 1) ---
                  Obx(() {
                    if (controller.isLoading.value || controller.linkedStudents.isEmpty) return const SizedBox.shrink();

                    if (controller.linkedStudents.length == 1) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: Row(
                          children: [
                            Text("Siswa: ", style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13)),
                            Text(controller.selectedStudent.value?.name ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ],
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: SizedBox(
                        height: 44,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: controller.linkedStudents.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final student = controller.linkedStudents[index];
                            final isSelected = controller.selectedStudent.value?.id == student.id;

                            return GestureDetector(
                              onTap: () => controller.changeSelectedStudent(student),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.1)),
                                  boxShadow: isSelected ? [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))] : [],
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 10,
                                      backgroundColor: isSelected ? Colors.white.withOpacity(0.2) : Theme.of(context).primaryColor.withOpacity(0.1),
                                      child: Text(
                                        student.name![0].toUpperCase(),
                                        style: TextStyle(color: isSelected ? Colors.white : Theme.of(context).primaryColor, fontSize: 10, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      student.name ?? 'Unknown',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                        color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  }),

                  // --- KARTU PERSENTASE & STATISTIK ---
                  _buildSummaryCard(isMobile),
                  const SizedBox(height: 24),

                  const Text("Riwayat Kehadiran", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),

      // --- DAFTAR RIWAYAT HARIAN (SLIVER LIST) ---
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? kSpacing : 0),
        sliver: Obx(() {
          if (controller.isLoading.value || controller.isFetchingAttendance.value) {
            return const SliverToBoxAdapter(
              child: Center(
                child: Padding(padding: EdgeInsets.all(40.0), child: LoadingAnimationWidget()),
              ),
            );
          }

          if (controller.linkedStudents.isEmpty) {
            return SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(40.0),
                  child: Column(
                    children: [
                      Icon(EvaIcons.peopleOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                      const SizedBox(height: 12),
                      Text("Belum ada data siswa yang tertaut dengan akun Anda.", style: TextStyle(color: Theme.of(context).disabledColor)),
                    ],
                  ),
                ),
              ),
            );
          }

          if (controller.historyList.isEmpty) {
            return SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(40.0),
                  child: Column(
                    children: [
                      Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                      const SizedBox(height: 12),
                      Text("Tidak ada riwayat kehadiran di rentang tanggal ini.", style: TextStyle(color: Theme.of(context).disabledColor)),
                    ],
                  ),
                ),
              ),
            );
          }
          return SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 800),
                    child: _buildHistoryCard(controller.historyList[index], isMobile),
                  ),
                );
              },
              childCount: controller.historyList.length,
            ),
          );
        }),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 40)),
    ];
  }

  // --- KARTU AKUMULASI (GRADIENT & GRID) ---
  Widget _buildSummaryCard(bool isMobile) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor, // Background soft
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Obx(() {
        if (controller.isFetchingAttendance.value) {
          return const Center(
            child: Padding(padding: EdgeInsets.symmetric(vertical: 40), child: LoadingAnimationWidget()),
          );
        }

        final percent = controller.attendancePercentage;
        Color c = percent >= 80 ? const Color(0xFF059669) : (percent >= 50 ? const Color(0xFFD97706) : const Color(0xFFDC2626));

        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Persentase Kehadiran", style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(
                        "${percent.toStringAsFixed(1)}%",
                        style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: c),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    percent >= 80 ? "Sangat Baik" : (percent >= 50 ? "Perlu Perhatian" : "Berbahaya"),
                    style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
            const SizedBox(height: 20),

            LayoutBuilder(
              builder: (context, constraints) {
                final double spacing = 10.0;
                final int crossAxisCount = isMobile ? 3 : 6;
                final width = (constraints.maxWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    _buildStatBox(width, "Hadir", controller.totalPresent.value, Colors.green),
                    _buildStatBox(width, "Cepat", controller.totalEarly.value, Colors.blue),
                    _buildStatBox(width, "Telat", controller.totalLate.value, Colors.orange),
                    _buildStatBox(width, "Izin", controller.totalPermission.value, Colors.purple),
                    _buildStatBox(width, "Sakit", controller.totalSick.value, Colors.amber),
                    _buildStatBox(width, "Alpa", controller.totalAbsent.value, Colors.redAccent),
                  ],
                );
              },
            ),
          ],
        );
      }),
    );
  }

  Widget _buildStatBox(double width, String label, int value, Color color) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: color.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value.toString(),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color.withOpacity(0.8)),
          ),
        ],
      ),
    );
  }

  // --- KARTU HISTORY PER HARI ---
  Widget _buildHistoryCard(SessionAttendanceDetail detail, bool isMobile) {
    Color statusColor = Colors.redAccent;
    String statusText = "Alpa";

    if (detail.finalStatus == 'present') {
      statusColor = Colors.green;
      statusText = "Hadir";
    } else if (detail.finalStatus == 'late') {
      statusColor = Colors.orange;
      statusText = "Telat";
    } else if (detail.finalStatus == 'early') {
      statusColor = Colors.blue;
      statusText = "Cepat Pulang";
    } else if (detail.finalStatus == 'permission') {
      statusColor = Colors.purple;
      statusText = "Izin";
    } else if (detail.finalStatus == 'sick') {
      statusColor = Colors.amber;
      statusText = "Sakit";
    }

    final dateStr = DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(detail.date);
    final inStr = detail.inTime != null ? DateFormat('HH:mm').format(detail.inTime!) : '--:--';
    final outStr = detail.outTime != null ? DateFormat('HH:mm').format(detail.outTime!) : '--:--';
    final isEvent = detail.type == 'event';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: isEvent ? Colors.purple.withOpacity(0.1) : Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(isEvent ? EvaIcons.starOutline : EvaIcons.calendarOutline, size: 18, color: isEvent ? Colors.purple : Colors.blue),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(detail.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 2),
                Text(dateStr, style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)),
                const SizedBox(height: 10),

                // Jam Masuk & Pulang
                Row(
                  children: [
                    Icon(Remix.login_circle_line, size: 14, color: Theme.of(context).disabledColor),
                    const SizedBox(width: 4),
                    Text(inStr, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(width: 16),
                    Icon(Remix.logout_circle_line, size: 14, color: Theme.of(context).disabledColor),
                    const SizedBox(width: 4),
                    Text(outStr, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ],
                ),

                if (detail.notes != null)
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.purple.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Remix.sticky_note_line, size: 14, color: Colors.purple.shade400),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            detail.notes!,
                            style: TextStyle(fontSize: 11, color: Colors.purple.shade600, fontStyle: FontStyle.italic),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Text(
              statusText,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
            ),
          ),
        ],
      ),
    );
  }
}
