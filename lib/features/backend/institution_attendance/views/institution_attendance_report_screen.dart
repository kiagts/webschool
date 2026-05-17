import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:skulhub/constans/app_constants.dart';

import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import '../controllers/institution_attendance_report_controller.dart';

class InstitutionAttendanceReportScreen extends StatefulWidget {
  const InstitutionAttendanceReportScreen({super.key});

  @override
  State<InstitutionAttendanceReportScreen> createState() => _InstitutionAttendanceReportScreenState();
}

class _InstitutionAttendanceReportScreenState extends State<InstitutionAttendanceReportScreen> {
  late final InstitutionAttendanceReportController controller;

  // --- Layout Constants ---
  final double widthName = 250; // Diperlebar untuk menampung nama + kelas
  final double widthStat = 45;
  final double widthPercent = 55;
  final double colSessionWidth = 110;

  final double minRowHeight = 50.0;

  final ScrollController _headerScrollCtrl = ScrollController();
  final ScrollController _bodyScrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(InstitutionAttendanceReportController());

    _headerScrollCtrl.addListener(() {
      if (_headerScrollCtrl.hasClients && _bodyScrollCtrl.hasClients && _headerScrollCtrl.offset != _bodyScrollCtrl.offset) {
        _bodyScrollCtrl.jumpTo(_headerScrollCtrl.offset);
      }
    });
    _bodyScrollCtrl.addListener(() {
      if (_headerScrollCtrl.hasClients && _bodyScrollCtrl.hasClients && _bodyScrollCtrl.offset != _headerScrollCtrl.offset) {
        _headerScrollCtrl.jumpTo(_bodyScrollCtrl.offset);
      }
    });
  }

  @override
  void dispose() {
    _headerScrollCtrl.dispose();
    _bodyScrollCtrl.dispose();
    Get.delete<InstitutionAttendanceReportController>();
    super.dispose();
  }

  Future<void> _pickDateRange() async {
    final initial = controller.selectedDateRange.value ?? drp.DateRange(DateTime.now().subtract(const Duration(days: 7)), DateTime.now());

    final picked = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: initial,
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );

    if (picked != null) controller.setDateRange(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).scaffoldBackgroundColor : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildMobileLayout(),
        desktopBuilder: (context, constraints) => _buildDesktopLayout(),
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Column(
      children: [
        const DesktopAppBar(),
        const SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeaderAndFilters(),
                const SizedBox(height: 20),
                Expanded(child: _buildSyncedTable()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return Column(
      children: [
        const MobileAppbar(),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    Obx(
                      () => _SoftDropdownButton(
                        label: controller.selectedClassroom.value?.name ?? "Semua Kelas",
                        icon: Remix.building_line,
                        color: const Color(0xFF6366F1),
                        isActive: controller.selectedClassroom.value != null,
                        onTap: _openClassroomSelection,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Obx(
                      () => _SoftDropdownButton(
                        label: _getDateRangeText(short: true),
                        icon: Remix.calendar_line,
                        color: const Color(0xFF14B8A6),
                        isActive: true,
                        onTap: _pickDateRange,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Obx(() {
                      if (controller.isLoading.value || controller.isFetchingData.value || controller.students.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return IconButton(
                        onPressed: () => controller.exportToExcel(context),
                        icon: controller.isExporting.value ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.green)) : const Icon(Remix.file_excel_2_fill, color: Colors.green, size: 20),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.green.withOpacity(0.1),
                          padding: const EdgeInsets.all(10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                "Note: Tampilan tabel penuh lebih nyaman diakses via Desktop.",
                style: TextStyle(color: Colors.grey, fontSize: 11, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
        Expanded(child: _buildSyncedTable()),
      ],
    );
  }

  Widget _buildHeaderAndFilters() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => context.pop(),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Laporan Kehadiran Institusi",
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFF1F2937)),
                ),
                const SizedBox(height: 4),
                Text(
                  "Rekapitulasi absensi harian dan event secara menyeluruh",
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF6B7280)),
                ),
              ],
            ),
          ],
        ),
        Row(
          children: [
            Obx(
              () => _SoftDropdownButton(
                label: controller.selectedClassroom.value?.name ?? "Semua Kelas",
                icon: Remix.building_fill,
                color: Theme.of(context).primaryColor,
                isActive: controller.selectedClassroom.value != null,
                onTap: _openClassroomSelection,
              ),
            ),
            const SizedBox(width: 12),
            Obx(
              () => _SoftDropdownButton(
                label: _getDateRangeText(),
                icon: Remix.calendar_event_fill,
                color: Theme.of(context).primaryColor,
                isActive: true,
                onTap: _pickDateRange,
              ),
            ),
            const SizedBox(width: 12),
            Obx(() {
              if (controller.isLoading.value || controller.isFetchingData.value || controller.students.isEmpty) return const SizedBox.shrink();
              return IconButton(
                onPressed: () => controller.exportToExcel(context),
                icon: controller.isExporting.value ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.green)) : const Icon(Remix.file_excel_2_fill, color: Colors.green),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.green.withOpacity(0.1),
                  padding: const EdgeInsets.all(12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                tooltip: "Export ke Excel",
              );
            }),
          ],
        ),
      ],
    );
  }

  Widget _buildSyncedTable() {
    return Obx(() {
      if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());

      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
          border: Border.all(color: Colors.grey.withOpacity(0.1)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            children: [
              SizedBox(
                height: 55,
                child: Row(
                  children: [
                    _buildFixedHeaderRow(),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _headerScrollCtrl,
                        scrollDirection: Axis.horizontal,
                        physics: const ClampingScrollPhysics(),
                        child: Row(
                          children: [
                            ..._buildStatsHeaderCells(),
                            ...controller.sessionHeaders.map((session) => _buildSessionHeaderCell(session)).toList(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, thickness: 1, color: Color(0xFFF3F4F6)),
              Expanded(
                child: controller.students.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Remix.user_unfollow_line, size: 40, color: Colors.grey.withOpacity(0.3)),
                            const SizedBox(height: 12),
                            const Text("Tidak ada siswa ditemukan", style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      )
                    : controller.isFetchingData.value
                    ? const Center(child: LoadingAnimationWidget())
                    : SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), offset: const Offset(2, 0), blurRadius: 5)],
                              ),
                              child: Column(
                                children: List.generate(controller.students.length, (index) {
                                  return _buildFixedStudentRow(controller.students[index], index, minRowHeight);
                                }),
                              ),
                            ),
                            Expanded(
                              child: SingleChildScrollView(
                                controller: _bodyScrollCtrl,
                                scrollDirection: Axis.horizontal,
                                physics: const ClampingScrollPhysics(),
                                child: Column(
                                  children: List.generate(controller.students.length, (index) {
                                    return _buildAttendanceDataRow(controller.students[index], index, minRowHeight);
                                  }),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
    });
  }

  // --- Fixed Left Section (Name & Class) ---
  Widget _buildFixedHeaderRow() {
    return Container(
      width: widthName,
      height: 55,
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        border: Border(right: BorderSide(color: Colors.grey.withOpacity(0.1))),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), offset: const Offset(2, 0), blurRadius: 5)],
      ),
      child: _headerTextCell("NAMA & KELAS", widthName, alignLeft: true),
    );
  }

  Widget _buildFixedStudentRow(StudentAdmissionModel student, int index, double height) {
    final bgColor = index % 2 == 0 ? Colors.white : const Color(0xFFF9FAFB);
    final initials = AppHelper.getInitials(student.name ?? '?');

    return Container(
      width: widthName,
      height: height,
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          bottom: BorderSide(color: Colors.grey.withOpacity(0.05)),
          right: BorderSide(color: Colors.grey.withOpacity(0.1)),
        ),
      ),
      child: Container(
        width: widthName,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Container(
              height: 30,
              width: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppHelper.getBgImageColor(student.userId ?? ''),
                shape: BoxShape.circle,
              ),
              child: Text(
                initials,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    student.name ?? '-',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1F2937)),
                  ),
                  Text(
                    student.className ?? '-',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Table Headers ---
  Widget _headerTextCell(String text, double w, {bool alignLeft = false, Color? color}) {
    return Container(
      width: w,
      alignment: alignLeft ? Alignment.centerLeft : Alignment.center,
      padding: alignLeft ? const EdgeInsets.only(left: 16) : EdgeInsets.zero,
      child: Text(
        text,
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: color ?? const Color(0xFF9CA3AF)),
      ),
    );
  }

  List<Widget> _buildStatsHeaderCells() {
    return [
      _headerTextCell("P", widthStat, color: Colors.green),
      _headerTextCell("L", widthStat, color: Colors.orange),
      _headerTextCell("S", widthStat, color: Colors.purple),
      _headerTextCell("Pe", widthStat, color: Colors.blue),
      _headerTextCell("A", widthStat, color: Colors.red),
      _headerTextCell("%", widthPercent),
    ];
  }

  Widget _buildSessionHeaderCell(InstitutionAttendanceRecapModel session) {
    final dateStr = DateFormat('dd MMM').format(session.date.toDate());
    final isEvent = session.attendanceType == 'event';

    return Container(
      width: colSessionWidth,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: Colors.grey.withOpacity(0.05))),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            dateStr,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF374151)),
          ),
          Text(
            isEvent ? 'Event' : 'Harian',
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: isEvent ? Colors.purple : Colors.blue),
          ),
        ],
      ),
    );
  }

  // --- Table Body Rows ---
  Widget _buildAttendanceDataRow(StudentAdmissionModel student, int index, double height) {
    final stats = controller.getStudentStats(student.userId ?? '');
    return Container(
      height: height,
      color: index % 2 == 0 ? Colors.white : const Color(0xFFF9FAFB),
      child: Row(
        children: [
          _statCell(stats.present.toString(), widthStat, Colors.green.shade700),
          _statCell(stats.late.toString(), widthStat, Colors.orange.shade800),
          _statCell(stats.sick.toString(), widthStat, Colors.purple.shade700),
          _statCell(stats.permit.toString(), widthStat, Colors.blue.shade700),
          _statCell(stats.absent.toString(), widthStat, Colors.red.shade700),
          SizedBox(
            width: widthPercent,
            child: Center(child: _buildBadge(stats.percent)),
          ),

          ...controller.sessionHeaders.map((session) {
            final detail = controller.studentAttendanceMap[student.userId]?[session.id];
            return Container(
              width: colSessionWidth,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: Colors.grey.withOpacity(0.05))),
              ),
              child: detail == null
                  ? Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(color: Color(0xFFE5E7EB), shape: BoxShape.circle),
                    )
                  : _buildStatusChipUI(detail.finalStatus, detail.notes != null),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _statCell(String text, double w, Color textColor) {
    return Container(
      width: w,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: Colors.grey.withOpacity(0.05))),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: text == '0' ? Colors.grey.shade300 : textColor),
      ),
    );
  }

  Widget _buildBadge(double percent) {
    Color c = percent >= 80 ? const Color(0xFF059669) : (percent >= 50 ? const Color(0xFFD97706) : const Color(0xFFDC2626));
    Color bg = percent >= 80 ? const Color(0xFFD1FAE5) : (percent >= 50 ? const Color(0xFFFEF3C7) : const Color(0xFFFEE2E2));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(
        "${percent.toStringAsFixed(0)}%",
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: c),
      ),
    );
  }

  Widget _buildStatusChipUI(String status, bool hasNote) {
    Color bg, text;
    String label;
    switch (status) {
      case 'present':
        bg = const Color(0xFFF0FDF4);
        text = const Color(0xFF16A34A);
        label = "P";
        break;
      case 'late':
        bg = const Color(0xFFFFFBEB);
        text = const Color(0xFFD97706);
        label = "L";
        break;
      case 'sick':
        bg = const Color(0xFFF3E8FF);
        text = const Color(0xFF7E22CE);
        label = "S";
        break;
      case 'permit':
        bg = const Color(0xFFEFF6FF);
        text = const Color(0xFF2563EB);
        label = "Pe";
        break;
      case 'absent':
        bg = const Color(0xFFFEF2F2);
        text = const Color(0xFFDC2626);
        label = "A";
        break;
      default:
        bg = const Color(0xFFF9FAFB);
        text = const Color(0xFF6B7280);
        label = "-";
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: text.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(color: text, fontWeight: FontWeight.w900, fontSize: 10),
          ),
          if (hasNote)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(Remix.sticky_note_fill, size: 10, color: text.withOpacity(0.7)),
            ),
        ],
      ),
    );
  }

  void _openClassroomSelection() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Color(0xFFF9FAFB),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2.5)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(Remix.building_fill, color: Theme.of(context).primaryColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    "Filter Kelas",
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Color(0xFF1F2937)),
                  ),
                ],
              ),
            ),
            // Tombol "Semua Kelas"
            InkWell(
              onTap: () {
                controller.onClassroomChanged(null);
                Navigator.pop(context);
              },
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: controller.selectedClassroom.value == null ? Theme.of(context).primaryColor : Colors.grey.withOpacity(0.1), width: controller.selectedClassroom.value == null ? 2 : 1),
                ),
                child: Row(
                  children: [
                    Icon(Remix.global_line, color: Colors.grey.shade400),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        "Semua Kelas",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: controller.selectedClassroom.value == null ? Theme.of(context).primaryColor : const Color(0xFF374151)),
                      ),
                    ),
                    if (controller.selectedClassroom.value == null) const Icon(Remix.check_line, size: 16, color: Colors.green),
                  ],
                ),
              ),
            ),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: Divider()),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                itemCount: controller.classrooms.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (ctx, idx) {
                  final classroom = controller.classrooms[idx];
                  final isSelected = controller.selectedClassroom.value?.id == classroom.id;
                  return InkWell(
                    onTap: () {
                      controller.onClassroomChanged(classroom);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isSelected ? Theme.of(context).primaryColor : Colors.grey.withOpacity(0.1), width: isSelected ? 2 : 1),
                      ),
                      child: Row(
                        children: [
                          Icon(Remix.community_line, color: Colors.grey.shade400),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              classroom.name ?? 'Unknown',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: isSelected ? Theme.of(context).primaryColor : const Color(0xFF374151)),
                            ),
                          ),
                          if (isSelected) const Icon(Remix.check_line, size: 16, color: Colors.green),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getDateRangeText({bool short = false}) {
    final range = controller.selectedDateRange.value;
    if (range == null) return "Pilih Tanggal";
    final fmt = short ? DateFormat('d MMM') : DateFormat('MMM dd');
    return "${fmt.format(range.start)} - ${fmt.format(range.end)}";
  }
}

class _SoftDropdownButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool isActive;

  const _SoftDropdownButton({required this.label, required this.icon, required this.color, required this.onTap, this.isActive = false});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? color.withOpacity(0.1) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isActive ? color.withOpacity(0.3) : Colors.grey.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isActive ? color : Colors.grey),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isActive ? color : const Color(0xFF374151)),
            ),
          ],
        ),
      ),
    );
  }
}
