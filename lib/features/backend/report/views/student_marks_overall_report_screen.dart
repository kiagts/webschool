// student_marks_overall_report_screen.dart

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:remixicon_updated/remixicon_updated.dart';

import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/student_marks_overall_report_controller.dart';

class StudentMarksOverallReportScreen extends StatefulWidget {
  const StudentMarksOverallReportScreen({super.key});

  @override
  State<StudentMarksOverallReportScreen> createState() => _StudentMarksOverallReportScreenState();
}

class _StudentMarksOverallReportScreenState extends State<StudentMarksOverallReportScreen> {
  late final StudentMarksOverallReportController controller;
  final TextEditingController _searchController = TextEditingController();

  // Modern Soft Color Palette
  static const Color _primarySoft = Color(0xFF5B8DEF);
  static const Color _indigoSoft = Color(0xFF6366F1);
  static const Color _emeraldSoft = Color(0xFF10B981);
  static const Color _amberSoft = Color(0xFFF59E0B);
  static const Color _roseSoft = Color(0xFFEF4444);

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentMarksOverallReportController());
  }

  @override
  void dispose() {
    _searchController.dispose();
    Get.delete<StudentMarksOverallReportController>();
    super.dispose();
  }

  Color _getScoreColor(double percent) {
    if (percent >= 85) return _emeraldSoft;
    if (percent >= 75) return _primarySoft;
    if (percent >= 60) return _amberSoft;
    return _roseSoft;
  }

  String _getScorePredicateLabel(double percent) {
    if (percent >= 85) return 'Sangat Baik (A)';
    if (percent >= 75) return 'Baik (B)';
    if (percent >= 60) return 'Cukup (C)';
    return 'Perlu Bimbingan (D)';
  }

  // ===========================================================================
  // 🔹 FILTER PICKERS (BOTTOMSHEETS & COMPACT POPOVER DATE RANGE)
  // ===========================================================================
  void _showClassroomBottomSheet() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final RxString searchRx = ''.obs;
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.85,
          expand: false,
          builder: (_, scrollCtrl) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const Text(
                  'Pilih Filter Kelas',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => searchRx.value = v.toLowerCase(),
                  decoration: InputDecoration(
                    hintText: 'Cari nama kelas...',
                    prefixIcon: const Icon(Remix.search_line, size: 16),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: theme.dividerColor.withOpacity(0.15),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Obx(() {
                    final q = searchRx.value;
                    final filtered = controller.classrooms.where((c) => (c.name ?? '').toLowerCase().contains(q)).toList();
                    return ListView(
                      controller: scrollCtrl,
                      children: [
                        _buildBottomSheetOption(
                          title: 'Semua Kelas (All Classrooms)',
                          subtitle: 'Tampilkan gabungan seluruh kelas',
                          icon: Remix.building_4_line,
                          isSelected: controller.selectedClassroomId.value == 'all',
                          onTap: () {
                            Navigator.pop(ctx);
                            controller.onClassroomChanged('all');
                          },
                        ),
                        ...filtered.map(
                          (c) => _buildBottomSheetOption(
                            title: c.name ?? '-',
                            icon: Remix.building_2_line,
                            isSelected: controller.selectedClassroomId.value == c.id,
                            onTap: () {
                              Navigator.pop(ctx);
                              controller.onClassroomChanged(c.id ?? 'all');
                            },
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSubjectBottomSheet() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final RxString searchRx = ''.obs;
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.85,
          expand: false,
          builder: (_, scrollCtrl) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const Text(
                  'Pilih Filter Mata Pelajaran',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => searchRx.value = v.toLowerCase(),
                  decoration: InputDecoration(
                    hintText: 'Cari mata pelajaran...',
                    prefixIcon: const Icon(Remix.search_line, size: 16),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: theme.dividerColor.withOpacity(0.15),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Obx(() {
                    final q = searchRx.value;
                    final filtered = controller.subjects.where((s) => (s.name ?? '').toLowerCase().contains(q)).toList();
                    return ListView(
                      controller: scrollCtrl,
                      children: [
                        _buildBottomSheetOption(
                          title: 'Semua Mata Pelajaran (All Subjects)',
                          subtitle: 'Tampilkan seluruh mata pelajaran',
                          icon: Remix.book_open_line,
                          isSelected: controller.selectedSubjectId.value == 'all',
                          onTap: () {
                            Navigator.pop(ctx);
                            controller.onSubjectChanged('all');
                          },
                        ),
                        ...filtered.map(
                          (s) => _buildBottomSheetOption(
                            title: s.name ?? '-',
                            icon: Remix.book_3_line,
                            isSelected: controller.selectedSubjectId.value == s.id,
                            onTap: () {
                              Navigator.pop(ctx);
                              controller.onSubjectChanged(s.id ?? 'all');
                            },
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showTeacherBottomSheet() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final RxString searchRx = ''.obs;
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.85,
          expand: false,
          builder: (_, scrollCtrl) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const Text(
                  'Pilih Filter Guru Pengampu',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => searchRx.value = v.toLowerCase(),
                  decoration: InputDecoration(
                    hintText: 'Cari nama guru...',
                    prefixIcon: const Icon(Remix.search_line, size: 16),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: theme.dividerColor.withOpacity(0.15),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Obx(() {
                    final q = searchRx.value;
                    final filtered = controller.teachers.where((t) => (t.name ?? '').toLowerCase().contains(q)).toList();
                    return ListView(
                      controller: scrollCtrl,
                      children: [
                        _buildBottomSheetOption(
                          title: 'Semua Guru (All Teachers)',
                          subtitle: 'Tampilkan penilaian dari seluruh guru',
                          icon: Remix.team_line,
                          isSelected: controller.selectedTeacherId.value == 'all',
                          onTap: () {
                            Navigator.pop(ctx);
                            controller.onTeacherChanged('all');
                          },
                        ),
                        ...filtered.map(
                          (t) => _buildBottomSheetOption(
                            title: t.name ?? '-',
                            subtitle: t.teacherCode != null && t.teacherCode!.isNotEmpty ? 'Kode: ${t.teacherCode}' : null,
                            icon: Remix.user_star_line,
                            isSelected: controller.selectedTeacherId.value == t.id,
                            onTap: () {
                              Navigator.pop(ctx);
                              controller.onTeacherChanged(t.id ?? 'all');
                            },
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomSheetOption({
    required String title,
    String? subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? _primarySoft.withOpacity(0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? _primarySoft.withOpacity(0.3) : theme.dividerColor.withOpacity(0.06),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? _primarySoft : theme.disabledColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: isSelected ? _primarySoft : theme.colorScheme.onSurface,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11, color: theme.disabledColor),
                    ),
                ],
              ),
            ),
            if (isSelected) const Icon(Remix.checkbox_circle_fill, size: 18, color: _primarySoft),
          ],
        ),
      ),
    );
  }

  Future<void> _openCompactDateRangePicker() async {
    final theme = Theme.of(context);
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    drp.DateRange tempRange =
        controller.selectedDateRange.value ??
        drp.DateRange(
          DateTime.now().subtract(const Duration(days: 30)),
          DateTime.now(),
        );

    if (isDesktop) {
      await showDialog(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: theme.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680, maxHeight: 460),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pilih Rentang Tanggal Penilaian',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Remix.close_line, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      child: drp.DateRangePickerWidget(
                        doubleMonth: true,
                        initialDateRange: tempRange,
                        onDateRangeChanged: (r) {
                          if (r != null) tempRange = r;
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primarySoft,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          controller.applyCustomDateRange(tempRange);
                        },
                        child: const Text('Terapkan'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      await showModalBottomSheet(
        context: context,
        backgroundColor: theme.cardColor,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const Text(
                  'Pilih Rentang Tanggal Penilaian',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 330,
                  child: SingleChildScrollView(
                    child: drp.DateRangePickerWidget(
                      doubleMonth: false,
                      initialDateRange: tempRange,
                      onDateRangeChanged: (r) {
                        if (r != null) tempRange = r;
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primarySoft,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      controller.applyCustomDateRange(tempRange);
                    },
                    child: const Text('Terapkan Rentang Tanggal'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
  }

  // ===========================================================================
  // 🔹 MAIN BUILDER & FULL-HEIGHT WRAPPER
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);

    return Obx(() {
      if (!controller.isAuthorized) {
        return Scaffold(
          backgroundColor: theme.cardColor,
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Remix.lock_password_line,
                  size: 56,
                  color: theme.colorScheme.error.withOpacity(0.5),
                ),
                const SizedBox(height: 12),
                Text(
                  AppHelper.translate('access_denied'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  'Halaman ini khusus untuk Admin dan Kepala Sekolah.',
                  style: TextStyle(fontSize: 12, color: theme.disabledColor),
                ),
              ],
            ),
          ),
        );
      }

      return Scaffold(
        backgroundColor: Colors.transparent,
        body: SizedBox.expand(
          child: Container(
            constraints: BoxConstraints(
              minHeight: MediaQuery.of(context).size.height,
            ),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
              border: isMobile ? null : Border.all(color: theme.dividerColor.withOpacity(0.06)),
            ),
            child: ClipRRect(
              borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
              child: controller.firstLoading.value ? const Center(child: LoadingAnimationWidget()) : _buildSmartScrollableContent(theme, isMobile),
            ),
          ),
        ),
      );
    });
  }

  // ===========================================================================
  // 🔹 SMART SCROLLABLE CONTENT (SLIVER-BASED FOR ZERO LAG)
  // ===========================================================================
  Widget _buildSmartScrollableContent(ThemeData theme, bool isMobile) {
    final double hPad = isMobile ? 16.0 : 24.0;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, isMobile ? 16 : 22, hPad, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopHeader(theme, isMobile),
                const SizedBox(height: 14),
                _buildCompactHorizontalFilterBar(theme),
                const SizedBox(height: 18),
                _buildKpiSummarySection(theme, isMobile),
                const SizedBox(height: 16),
                _buildInteractiveGraphsSection(theme, isMobile),
                const SizedBox(height: 20),
                _buildPerspectiveTabsAndSearch(theme, isMobile),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),

        // Loading indicator saat berganti filter tanggal
        if (controller.isLoading.value)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: LoadingAnimationWidget()),
            ),
          )
        else ...[
          _buildActiveTabSliverList(theme, isMobile, hPad),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 40),
              child: _buildSmartViewFooter(theme),
            ),
          ),
        ],
      ],
    );
  }

  // ===========================================================================
  // 🔹 HEADER & COMPACT HORIZONTAL FILTER BAR
  // ===========================================================================
  Widget _buildTopHeader(ThemeData theme, bool isMobile) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_primarySoft, _indigoSoft],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Remix.award_line, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Laporan Komprehensif Penilaian Siswa',
                style: TextStyle(
                  fontSize: isMobile ? 15 : 17,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Monitoring nilai akademik siswa, evaluasi penilaian oleh guru, dan perbandingan capaian antar kelas',
                style: TextStyle(fontSize: 11.5, color: theme.disabledColor),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Obx(() {
          final exporting = controller.isExporting.value;
          return InkWell(
            onTap: exporting ? null : () => controller.exportToExcel(context),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: _emeraldSoft.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _emeraldSoft.withOpacity(0.25)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    exporting ? Remix.loader_4_line : Remix.file_excel_2_line,
                    size: 15,
                    color: _emeraldSoft,
                  ),
                  if (!isMobile) ...[
                    const SizedBox(width: 6),
                    Text(
                      exporting ? 'Mengekspor...' : 'Export Excel',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _emeraldSoft,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildCompactHorizontalFilterBar(ThemeData theme) {
    return Obx(() {
      final preset = controller.activeDatePreset.value;
      final isClassFiltered = controller.selectedClassroomId.value != 'all';
      final isSubjFiltered = controller.selectedSubjectId.value != 'all';
      final isTeachFiltered = controller.selectedTeacherId.value != 'all';

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            // Dropdown BottomSheet: Kelas
            _buildCompactSelectorChip(
              icon: Remix.building_2_line,
              label: controller.selectedClassroomName,
              isActive: isClassFiltered,
              onTap: _showClassroomBottomSheet,
            ),
            const SizedBox(width: 8),

            // Dropdown BottomSheet: Mata Pelajaran
            _buildCompactSelectorChip(
              icon: Remix.book_3_line,
              label: controller.selectedSubjectName,
              isActive: isSubjFiltered,
              onTap: _showSubjectBottomSheet,
            ),
            const SizedBox(width: 8),

            // Dropdown BottomSheet: Guru
            _buildCompactSelectorChip(
              icon: Remix.user_star_line,
              label: controller.selectedTeacherName,
              isActive: isTeachFiltered,
              onTap: _showTeacherBottomSheet,
            ),
            Container(
              height: 20,
              width: 1,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: theme.dividerColor.withOpacity(0.15),
            ),

            // Preset Tanggal Cepat
            _buildPresetButton(
              label: 'Semua Waktu',
              isSelected: preset == 'all_time',
              onTap: () => controller.applyDatePreset('all_time'),
            ),
            const SizedBox(width: 6),
            _buildPresetButton(
              label: 'Bulan Ini',
              isSelected: preset == 'this_month',
              onTap: () => controller.applyDatePreset('this_month'),
            ),
            const SizedBox(width: 6),
            _buildPresetButton(
              label: '30 Hari',
              isSelected: preset == '30_days',
              onTap: () => controller.applyDatePreset('30_days'),
            ),
            const SizedBox(width: 6),
            _buildPresetButton(
              label: 'Semester (6 Bln)',
              isSelected: preset == 'semester',
              onTap: () => controller.applyDatePreset('semester'),
            ),
            const SizedBox(width: 6),
            _buildCompactSelectorChip(
              icon: Remix.calendar_event_line,
              label: preset == 'custom' ? controller.dateRangeLabel : 'Pilih Tanggal',
              isActive: preset == 'custom',
              onTap: _openCompactDateRangePicker,
            ),
          ],
        ),
      );
    });
  }

  Widget _buildCompactSelectorChip({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: isActive ? _primarySoft.withOpacity(0.1) : theme.scaffoldBackgroundColor.withOpacity(0.6),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isActive ? _primarySoft.withOpacity(0.35) : theme.dividerColor.withOpacity(0.1),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13,
                color: isActive ? _primarySoft : theme.disabledColor,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  color: isActive ? _primarySoft : theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Remix.arrow_down_s_line,
                size: 13,
                color: isActive ? _primarySoft : theme.disabledColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPresetButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? _primarySoft : theme.scaffoldBackgroundColor.withOpacity(0.6),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? _primarySoft : theme.dividerColor.withOpacity(0.1),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.75),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 4 KPI SUMMARY CARDS
  // ===========================================================================
  Widget _buildKpiSummarySection(ThemeData theme, bool isMobile) {
    return Obx(() {
      final avg = controller.overallSchoolAverage.value;
      final passRate = controller.overallPassRate.value;
      final sessions = controller.totalAssessmentSessions.value;
      final teachCount = controller.activeGradingTeachersCount.value;
      final subjCount = controller.activeGradedSubjectsCount.value;
      final gradedSt = controller.totalGradedStudents.value;
      final totalSt = controller.totalRegisteredStudents.value;

      final cards = [
        _buildKpiCard(
          theme: theme,
          title: 'Rata-rata Nilai',
          value: gradedSt > 0 ? '${avg.toStringAsFixed(1)}%' : '-',
          subtitle: gradedSt > 0 ? _getScorePredicateLabel(avg) : 'Belum ada nilai',
          icon: Remix.bar_chart_grouped_line,
          color: _primarySoft,
        ),
        _buildKpiCard(
          theme: theme,
          title: 'Total Sesi Penilaian',
          value: '$sessions Sesi',
          subtitle: '$teachCount Guru • $subjCount Mapel Aktif',
          icon: Remix.file_list_3_line,
          color: _indigoSoft,
        ),
        _buildKpiCard(
          theme: theme,
          title: 'Ketuntasan Siswa (≥60%)',
          value: gradedSt > 0 ? '${passRate.toStringAsFixed(1)}%' : '-',
          subtitle: '${controller.countExcellent.value + controller.countGood.value + controller.countAverage.value} dari $gradedSt siswa dinilai',
          icon: Remix.checkbox_circle_line,
          color: _emeraldSoft,
        ),
        _buildKpiCard(
          theme: theme,
          title: 'Perlu Bimbingan (<60%)',
          value: '${controller.countPoor.value} Siswa',
          subtitle: 'Total terdaftar: $totalSt siswa',
          icon: Remix.alert_line,
          color: _roseSoft,
        ),
      ];

      if (isMobile) {
        return GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.65,
          children: cards,
        );
      }

      return Row(
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: cards[i]),
          ],
        ],
      );
    });
  }

  Widget _buildKpiCard({
    required ThemeData theme,
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: theme.disabledColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: theme.disabledColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 🔹 INTERACTIVE GRAPHS SECTION (DONUT DISTRIBUTION + BAR/TREND CHART)
  // ===========================================================================
  Widget _buildInteractiveGraphsSection(ThemeData theme, bool isMobile) {
    final donutCard = _buildGradeDistributionDonutCard(theme);
    final barChartCard = _buildComparisonBarChartCard(theme, isMobile);

    if (isMobile) {
      return Column(
        children: [
          donutCard,
          const SizedBox(height: 12),
          barChartCard,
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 4, child: donutCard),
          const SizedBox(width: 14),
          Expanded(flex: 6, child: barChartCard),
        ],
      ),
    );
  }

  Widget _buildGradeDistributionDonutCard(ThemeData theme) {
    return Obx(() {
      final exc = controller.countExcellent.value;
      final gd = controller.countGood.value;
      final avg = controller.countAverage.value;
      final pr = controller.countPoor.value;
      final overallAvg = controller.overallSchoolAverage.value;
      final activeTier = controller.selectedTierFilter.value;

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.35),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Distribusi Predikat Nilai Siswa',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                if (activeTier != 'all')
                  InkWell(
                    onTap: () => controller.setTierFilter('all'),
                    child: const Text(
                      'Reset Filter',
                      style: TextStyle(
                        fontSize: 11,
                        color: _primarySoft,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Klik kategori di bawah untuk memfilter daftar siswa',
              style: TextStyle(fontSize: 10.5, color: theme.disabledColor),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 86,
                        height: 86,
                        child: CustomPaint(
                          painter: _FourTierDonutPainter(
                            excellent: exc,
                            good: gd,
                            average: avg,
                            poor: pr,
                            cExcellent: _emeraldSoft,
                            cGood: _primarySoft,
                            cAverage: _amberSoft,
                            cPoor: _roseSoft,
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${overallAvg.toStringAsFixed(0)}%',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: _primarySoft,
                            ),
                          ),
                          Text(
                            'Rata-rata',
                            style: TextStyle(
                              fontSize: 8.5,
                              color: theme.disabledColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    children: [
                      _buildInteractiveLegendRow(
                        tierKey: 'excellent',
                        label: 'Sangat Baik / A (≥85%)',
                        count: exc,
                        color: _emeraldSoft,
                        isSelected: activeTier == 'excellent',
                      ),
                      const SizedBox(height: 6),
                      _buildInteractiveLegendRow(
                        tierKey: 'good',
                        label: 'Baik / B (75–84%)',
                        count: gd,
                        color: _primarySoft,
                        isSelected: activeTier == 'good',
                      ),
                      const SizedBox(height: 6),
                      _buildInteractiveLegendRow(
                        tierKey: 'average',
                        label: 'Cukup / C (60–74%)',
                        count: avg,
                        color: _amberSoft,
                        isSelected: activeTier == 'average',
                      ),
                      const SizedBox(height: 6),
                      _buildInteractiveLegendRow(
                        tierKey: 'poor',
                        label: 'Perlu Bimbingan (<60%)',
                        count: pr,
                        color: _roseSoft,
                        isSelected: activeTier == 'poor',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _buildInteractiveLegendRow({
    required String tierKey,
    required String label,
    required int count,
    required Color color,
    required bool isSelected,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => controller.setTierFilter(tierKey),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? color.withOpacity(0.4) : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isSelected ? color : theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComparisonBarChartCard(ThemeData theme, bool isMobile) {
    return Obx(() {
      final mode = controller.activeChartMode.value;
      final points = controller.chartDataPoints;

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.35),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Grafik Perbandingan & Tren Nilai',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        mode == 'classrooms'
                            ? 'Rata-rata capaian nilai siswa antar kelas (%)'
                            : mode == 'subjects'
                            ? 'Rata-rata capaian nilai per mata pelajaran (%)'
                            : 'Tren perkembangan rata-rata nilai per bulan (%)',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: theme.disabledColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: theme.dividerColor.withOpacity(0.1),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildChartToggleMiniButton(
                        label: 'Kelas',
                        isSelected: mode == 'classrooms',
                        onTap: () => controller.setChartMode('classrooms'),
                      ),
                      _buildChartToggleMiniButton(
                        label: 'Mapel',
                        isSelected: mode == 'subjects',
                        onTap: () => controller.setChartMode('subjects'),
                      ),
                      _buildChartToggleMiniButton(
                        label: 'Bulanan',
                        isSelected: mode == 'monthly',
                        onTap: () => controller.setChartMode('monthly'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (points.isEmpty)
              SizedBox(
                height: 120,
                child: Center(
                  child: Text(
                    'Belum ada data grafik pada filter ini',
                    style: TextStyle(fontSize: 11.5, color: theme.disabledColor),
                  ),
                ),
              )
            else
              SizedBox(
                height: 130,
                width: double.infinity,
                child: CustomPaint(
                  painter: _MarksComparisonBarChartPainter(
                    points: points,
                    primaryColor: _primarySoft,
                    emeraldColor: _emeraldSoft,
                    amberColor: _amberSoft,
                    roseColor: _roseSoft,
                    textColor: theme.colorScheme.onSurface.withOpacity(0.7),
                    gridColor: theme.dividerColor.withOpacity(0.12),
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _buildChartToggleMiniButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? _primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.65),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 PERSPECTIVE TABS & SEARCH BAR
  // ===========================================================================
  Widget _buildPerspectiveTabsAndSearch(ThemeData theme, bool isMobile) {
    return Obx(() {
      final tab = controller.activeTab.value;
      final stCount = controller.filteredStudentSummaries.length;
      final tcCount = controller.filteredTeacherSummaries.length;
      final clCount = controller.filteredClassroomSummaries.length;

      final tabsRow = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildPerspectiveTabChip(
              icon: Remix.user_follow_line,
              label: 'Peringkat & Nilai Siswa ($stCount)',
              isSelected: tab == 'students',
              onTap: () => controller.setTab('students'),
            ),
            const SizedBox(width: 8),
            _buildPerspectiveTabChip(
              icon: Remix.slideshow_line,
              label: 'Evaluasi Guru & Mapel ($tcCount)',
              isSelected: tab == 'teachers',
              onTap: () => controller.setTab('teachers'),
            ),
            const SizedBox(width: 8),
            _buildPerspectiveTabChip(
              icon: Remix.building_2_line,
              label: 'Perbandingan Kelas ($clCount)',
              isSelected: tab == 'classrooms',
              onTap: () => controller.setTab('classrooms'),
            ),
          ],
        ),
      );

      final searchBox = SizedBox(
        height: 36,
        width: isMobile ? double.infinity : 260,
        child: TextField(
          controller: _searchController,
          onChanged: controller.onSearchChanged,
          style: const TextStyle(fontSize: 12),
          decoration: InputDecoration(
            hintText: 'Cari siswa, guru, mapel, kelas...',
            hintStyle: TextStyle(fontSize: 11.5, color: theme.disabledColor),
            prefixIcon: Icon(
              Remix.search_line,
              size: 15,
              color: theme.disabledColor,
            ),
            suffixIcon: controller.searchQuery.value.isNotEmpty
                ? IconButton(
                    icon: const Icon(Remix.close_circle_line, size: 15),
                    onPressed: () {
                      _searchController.clear();
                      controller.onSearchChanged('');
                    },
                  )
                : null,
            filled: true,
            fillColor: theme.scaffoldBackgroundColor.withOpacity(0.5),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 0,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: theme.dividerColor.withOpacity(0.1),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: theme.dividerColor.withOpacity(0.1),
              ),
            ),
          ),
        ),
      );

      if (isMobile) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            tabsRow,
            const SizedBox(height: 10),
            searchBox,
          ],
        );
      }

      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: tabsRow),
          const SizedBox(width: 12),
          searchBox,
        ],
      );
    });
  }

  Widget _buildPerspectiveTabChip({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? _primarySoft : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? _primarySoft : theme.dividerColor.withOpacity(0.1),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : theme.disabledColor,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 SLIVER LIST DISPATCHER BY ACTIVE TAB
  // ===========================================================================
  Widget _buildActiveTabSliverList(
    ThemeData theme,
    bool isMobile,
    double hPad,
  ) {
    final tab = controller.activeTab.value;
    if (tab == 'students') {
      final list = controller.visibleStudentSummaries;
      if (list.isEmpty) {
        return SliverToBoxAdapter(
          child: _buildEmptyState(
            'Tidak ada data penilaian siswa yang sesuai filter.',
            Remix.user_search_line,
          ),
        );
      }
      return SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: hPad),
        sliver: SliverList.separated(
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (ctx, idx) => _buildStudentSummaryRow(theme, list[idx], idx + 1, isMobile),
        ),
      );
    } else if (tab == 'teachers') {
      final list = controller.visibleTeacherSummaries;
      if (list.isEmpty) {
        return SliverToBoxAdapter(
          child: _buildEmptyState(
            'Tidak ada data evaluasi guru & mata pelajaran pada filter ini.',
            Remix.book_read_line,
          ),
        );
      }
      return SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: hPad),
        sliver: SliverList.separated(
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (ctx, idx) => _buildTeacherSubjectRow(theme, list[idx], idx + 1, isMobile),
        ),
      );
    } else {
      final list = controller.visibleClassroomSummaries;
      if (list.isEmpty) {
        return SliverToBoxAdapter(
          child: _buildEmptyState(
            'Tidak ada data kelas pada filter ini.',
            Remix.building_2_line,
          ),
        );
      }
      return SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: hPad),
        sliver: SliverList.separated(
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (ctx, idx) => _buildClassroomComparisonRow(theme, list[idx], idx + 1, isMobile),
        ),
      );
    }
  }

  // ===========================================================================
  // 🔹 TAB 1 ROW: STUDENT OVERALL MARK SUMMARY
  // ===========================================================================
  Widget _buildStudentSummaryRow(
    ThemeData theme,
    StudentOverallMarkSummary item,
    int rank,
    bool isMobile,
  ) {
    final bool hasMarks = item.totalAssessmentsGraded > 0;
    final Color scoreColor = hasMarks ? _getScoreColor(item.overallAveragePercent) : theme.disabledColor;

    return InkWell(
      onTap: () => _showStudentMarksDetailModal(item),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.35),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        ),
        child: Row(
          children: [
            // Rank Badge
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: rank <= 3 && hasMarks ? _amberSoft.withOpacity(0.15) : theme.cardColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$rank',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: rank <= 3 && hasMarks ? _amberSoft : theme.disabledColor,
                ),
              ),
            ),
            const SizedBox(width: 10),
            ImageWidget(
              imageUrl: item.studentImage,
              width: 36,
              height: 36,
              borderRadius: 18,
              initial: AppHelper.getInitials(item.studentName),
              bgColor: AppHelper.getBgImageColor(item.studentId),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.studentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _buildMiniPill(
                        item.classroomName,
                        _primarySoft,
                      ),
                      Text(
                        '${item.subjectsGradedCount} Mapel • ${item.totalAssessmentsGraded} Penilaian',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: theme.disabledColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!isMobile) ...[
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    Text(
                      'Tertinggi / Terendah',
                      style: TextStyle(fontSize: 9.5, color: theme.disabledColor),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      hasMarks ? '${item.highestScorePercent.toStringAsFixed(0)}% / ${item.lowestScorePercent.toStringAsFixed(0)}%' : '-',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(
                    height: 26,
                    child: CustomPaint(
                      painter: _MiniSparklinePainter(
                        dataPoints: item.trendPoints.isNotEmpty ? item.trendPoints : [0.0],
                        color: scoreColor,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: scoreColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    hasMarks ? '${item.overallAveragePercent.toStringAsFixed(1)}% (${item.gradeLetter})' : 'Belum Dinilai',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: scoreColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 6),
            Icon(
              Remix.arrow_right_s_line,
              size: 16,
              color: theme.disabledColor,
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 TAB 2 ROW: TEACHER & SUBJECT GRADING OVERVIEW
  // ===========================================================================
  Widget _buildTeacherSubjectRow(
    ThemeData theme,
    TeacherSubjectGradingSummary item,
    int index,
    bool isMobile,
  ) {
    final bool hasSessions = item.totalSessionsCreated > 0;
    final Color avgColor = hasSessions ? _getScoreColor(item.classAveragePercent) : theme.disabledColor;

    return InkWell(
      onTap: () => _showTeacherSessionsDetailModal(item),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.35),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        ),
        child: Row(
          children: [
            ImageWidget(
              imageUrl: item.teacherImage,
              width: 36,
              height: 36,
              borderRadius: 18,
              initial: AppHelper.getInitials(item.teacherName),
              bgColor: AppHelper.getBgImageColor(item.teacherId),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.subjectName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _buildMiniPill(item.classroomName, _indigoSoft),
                      Text(
                        'Guru: ${item.teacherName}',
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.disabledColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!isMobile) ...[
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    Text(
                      'Keaktifan Input Nilai',
                      style: TextStyle(fontSize: 9.5, color: theme.disabledColor),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${item.totalSessionsCreated} Sesi • ${item.totalStudentGradesEntered} Nilai',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    Text(
                      'Cakupan Siswa Dinilai',
                      style: TextStyle(fontSize: 9.5, color: theme.disabledColor),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 100,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (item.gradingCoveragePercent / 100.0).clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: theme.dividerColor.withOpacity(0.12),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            item.gradingCoveragePercent >= 80 ? _emeraldSoft : _primarySoft,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.gradingCoveragePercent.toStringAsFixed(0)}%',
                      style: TextStyle(fontSize: 9.5, color: theme.disabledColor),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: avgColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    hasSessions ? 'Avg ${item.classAveragePercent.toStringAsFixed(1)}%' : '0 Sesi',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: avgColor,
                    ),
                  ),
                ),
                if (isMobile) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${item.totalSessionsCreated} Sesi',
                    style: TextStyle(fontSize: 10, color: theme.disabledColor),
                  ),
                ],
              ],
            ),
            const SizedBox(width: 6),
            Icon(
              Remix.arrow_right_s_line,
              size: 16,
              color: theme.disabledColor,
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 TAB 3 ROW: CLASSROOM COMPARISON
  // ===========================================================================
  Widget _buildClassroomComparisonRow(
    ThemeData theme,
    ClassroomMarkComparisonSummary item,
    int index,
    bool isMobile,
  ) {
    final bool hasData = item.gradedStudentsCount > 0;
    final Color avgColor = hasData ? _getScoreColor(item.classAveragePercent) : theme.disabledColor;

    return InkWell(
      onTap: () {
        controller.onClassroomChanged(item.classroomId);
        controller.setTab('students');
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.35),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _primarySoft.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Remix.building_2_line,
                color: _primarySoft,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.classroomName,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${item.gradedStudentsCount}/${item.totalStudents} Siswa Dinilai • ${item.totalAssessmentSessions} Sesi • ${item.activeSubjectsCount} Mapel',
                    style: TextStyle(fontSize: 11, color: theme.disabledColor),
                  ),
                ],
              ),
            ),
            if (!isMobile) ...[
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Siswa Terbaik',
                      style: TextStyle(fontSize: 9.5, color: theme.disabledColor),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.topStudentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    Text(
                      'Ketuntasan Kelas',
                      style: TextStyle(fontSize: 9.5, color: theme.disabledColor),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasData ? '${item.passRatePercent.toStringAsFixed(0)}%' : '-',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _emeraldSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: avgColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                hasData ? '${item.classAveragePercent.toStringAsFixed(1)}%' : 'Belum Ada',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: avgColor,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Remix.arrow_right_s_line,
              size: 16,
              color: theme.disabledColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 SMART VIEW FOOTER (LOAD MORE / SHOW ALL)
  // ===========================================================================
  Widget _buildSmartViewFooter(ThemeData theme) {
    return Obx(() {
      final total = controller.currentTotalFilteredCount;
      final shown = math.min(controller.visibleCount.value, total);
      if (total == 0) return const SizedBox.shrink();

      return Column(
        children: [
          Text(
            'Menampilkan $shown dari $total data',
            style: TextStyle(fontSize: 11, color: theme.disabledColor),
          ),
          if (controller.hasMoreItems) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: controller.loadMoreItems,
                  icon: const Icon(Remix.arrow_down_s_line, size: 16),
                  label: const Text('Muat 25 Lagi', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primarySoft,
                    side: BorderSide(color: _primarySoft.withOpacity(0.35)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                TextButton(
                  onPressed: controller.showAllItems,
                  child: const Text(
                    'Tampilkan Semua',
                    style: TextStyle(fontSize: 12, color: _primarySoft),
                  ),
                ),
              ],
            ),
          ],
        ],
      );
    });
  }

  // ===========================================================================
  // 🔹 DRILL-DOWN MODAL 1: DETAIL NILAI SISWA PER MAPEL & RIWAYAT PENILAIAN GURU
  // ===========================================================================
  void _showStudentMarksDetailModal(StudentOverallMarkSummary student) {
    final theme = Theme.of(context);
    final avgColor = _getScoreColor(student.overallAveragePercent);

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.82,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        expand: false,
        builder: (_, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                children: [
                  ImageWidget(
                    imageUrl: student.studentImage,
                    width: 44,
                    height: 44,
                    borderRadius: 22,
                    initial: AppHelper.getInitials(student.studentName),
                    bgColor: AppHelper.getBgImageColor(student.studentId),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          student.studentName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Kelas: ${student.classroomName} • NIS: ${student.regId}',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.disabledColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: avgColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${student.overallAveragePercent.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: avgColor,
                          ),
                        ),
                        Text(
                          'Predikat ${student.gradeLetter}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: avgColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Expanded(
                child: student.totalAssessmentsGraded == 0
                    ? _buildEmptyState(
                        'Siswa ini belum memiliki catatan penilaian dari guru.',
                        Remix.inbox_line,
                      )
                    : ListView(
                        controller: scrollCtrl,
                        physics: const BouncingScrollPhysics(),
                        children: [
                          const Text(
                            'Rekapitulasi Nilai per Mata Pelajaran',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...student.subjectSummaries.map((sm) {
                            final c = _getScoreColor(sm.averagePercent);
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: theme.scaffoldBackgroundColor.withOpacity(0.4),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: theme.dividerColor.withOpacity(0.08),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${sm.subjectName} (${sm.teacherName})',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${sm.averagePercent.toStringAsFixed(1)}%',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: c,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: (sm.averagePercent / 100.0).clamp(0.0, 1.0),
                                      minHeight: 6,
                                      backgroundColor: theme.dividerColor.withOpacity(0.12),
                                      valueColor: AlwaysStoppedAnimation<Color>(c),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${sm.assessmentsCount} Penilaian • Tertinggi: ${sm.highestPercent.toStringAsFixed(0)}% • Terendah: ${sm.lowestPercent.toStringAsFixed(0)}%',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: theme.disabledColor,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                          const SizedBox(height: 16),
                          const Text(
                            'Rincian Penilaian oleh Guru',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...student.assessmentDetails.map((d) {
                            final c = _getScoreColor(d.normalizedPercent);
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: theme.scaffoldBackgroundColor.withOpacity(0.35),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: theme.dividerColor.withOpacity(0.08),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      _buildMiniPill(
                                        d.markTypeLabel,
                                        _primarySoft,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          d.title,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${d.score.toStringAsFixed(1)} / ${d.maxScore.toInt()}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: c,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${d.subjectName} • Guru: ${d.teacherName} • Bobot: ${d.weight.toInt()}% • ${d.dateTime != null ? DateFormat('dd MMM yyyy').format(d.dateTime!) : '-'}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: theme.disabledColor,
                                    ),
                                  ),
                                  if (d.note.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: theme.cardColor,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Catatan Guru: "${d.note}"',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 DRILL-DOWN MODAL 2: DETAIL SESI PENILAIAN OLEH GURU
  // ===========================================================================
  void _showTeacherSessionsDetailModal(TeacherSubjectGradingSummary item) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Text(
                '${item.subjectName} — ${item.classroomName}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Guru Pengampu: ${item.teacherName} • ${item.totalSessionsCreated} Sesi Penilaian • Cakupan: ${item.gradingCoveragePercent.toStringAsFixed(0)}%',
                style: TextStyle(fontSize: 12, color: theme.disabledColor),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: item.sessionDetails.isEmpty
                    ? _buildEmptyState(
                        'Guru ini belum membuat sesi penilaian pada kelas/mapel ini.',
                        Remix.file_list_line,
                      )
                    : ListView.separated(
                        controller: scrollCtrl,
                        physics: const BouncingScrollPhysics(),
                        itemCount: item.sessionDetails.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final s = item.sessionDetails[idx];
                          final c = _getScoreColor(s.sessionAveragePercent);
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: theme.scaffoldBackgroundColor.withOpacity(0.4),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: theme.dividerColor.withOpacity(0.08),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          _buildMiniPill(
                                            s.markTypeLabel,
                                            _indigoSoft,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              s.title,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Tanggal: ${s.dateTime != null ? DateFormat('dd MMM yyyy').format(s.dateTime!) : '-'} • Bobot: ${s.weight.toInt()}% • Dinilai: ${s.gradedStudentCount}/${s.totalClassStudents} Siswa',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: theme.disabledColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      'Avg ${s.sessionAveragePercent.toStringAsFixed(1)}%',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: c,
                                      ),
                                    ),
                                    Text(
                                      'Max ${s.sessionHighestPercent.toStringAsFixed(0)}% / Min ${s.sessionLowestPercent.toStringAsFixed(0)}%',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: theme.disabledColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _primarySoft.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: _primarySoft),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).disabledColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
// 🔹 CUSTOM PAINTERS FOR GRAPHS (DONUT CHART, BAR/TREND CHART, SPARKLINE)
// ===========================================================================
class _FourTierDonutPainter extends CustomPainter {
  final int excellent, good, average, poor;
  final Color cExcellent, cGood, cAverage, cPoor;

  _FourTierDonutPainter({
    required this.excellent,
    required this.good,
    required this.average,
    required this.poor,
    required this.cExcellent,
    required this.cGood,
    required this.cAverage,
    required this.cPoor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double total = (excellent + good + average + poor).toDouble();
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.0
      ..strokeCap = StrokeCap.round;

    final Rect rect = Rect.fromLTWH(0, 0, size.width, size.height);

    if (total <= 0) {
      paint.color = Colors.grey.withOpacity(0.15);
      canvas.drawArc(rect, 0, 2 * math.pi, false, paint);
      return;
    }

    double startAngle = -math.pi / 2;
    const double gap = 0.06;

    void drawSegment(int val, Color color) {
      if (val <= 0) return;
      paint.color = color;
      double sweep = (val / total) * (2 * math.pi) - (gap * 2);
      if (sweep < 0.08) sweep = 0.08;
      canvas.drawArc(rect, startAngle + gap, sweep, false, paint);
      startAngle += sweep + (gap * 2);
    }

    drawSegment(excellent, cExcellent);
    drawSegment(good, cGood);
    drawSegment(average, cAverage);
    drawSegment(poor, cPoor);
  }

  @override
  bool shouldRepaint(covariant _FourTierDonutPainter oldDelegate) {
    return oldDelegate.excellent != excellent || oldDelegate.good != good || oldDelegate.average != average || oldDelegate.poor != poor;
  }
}

class _MarksComparisonBarChartPainter extends CustomPainter {
  final List<MarksChartDataPoint> points;
  final Color primaryColor;
  final Color emeraldColor;
  final Color amberColor;
  final Color roseColor;
  final Color textColor;
  final Color gridColor;

  _MarksComparisonBarChartPainter({
    required this.points,
    required this.primaryColor,
    required this.emeraldColor,
    required this.amberColor,
    required this.roseColor,
    required this.textColor,
    required this.gridColor,
  });

  Color _barColor(double val) {
    if (val >= 85) return emeraldColor;
    if (val >= 75) return primaryColor;
    if (val >= 60) return amberColor;
    return roseColor;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const double topPad = 18.0;
    const double bottomPad = 22.0;
    const double leftPad = 28.0;
    final double chartWidth = size.width - leftPad;
    final double chartHeight = size.height - topPad - bottomPad;

    final Paint gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;

    // Gambar 3 garis horizontal (0%, 50%, 100%)
    for (final double ratio in [0.0, 0.5, 1.0]) {
      final double y = topPad + chartHeight * (1.0 - ratio);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);

      final tp = TextPainter(
        text: TextSpan(
          text: '${(ratio * 100).toInt()}',
          style: TextStyle(fontSize: 8.5, color: textColor),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    final int n = points.length;
    final double slotWidth = chartWidth / n;
    final double barWidth = math.min(24.0, slotWidth * 0.52);

    final Path trendPath = Path();
    final List<Offset> trendCenters = [];

    for (int i = 0; i < n; i++) {
      final pt = points[i];
      final double ratio = (pt.averagePercent / 100.0).clamp(0.0, 1.0);
      final double barHeight = math.max(4.0, chartHeight * ratio);
      final double centerX = leftPad + (i + 0.5) * slotWidth;
      final double topY = topPad + chartHeight - barHeight;

      final RRect barRRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          centerX - barWidth / 2,
          topY,
          barWidth,
          barHeight,
        ),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      );

      final Color c = _barColor(pt.averagePercent);
      final Paint barPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c, c.withOpacity(0.55)],
        ).createShader(barRRect.outerRect);

      canvas.drawRRect(barRRect, barPaint);

      // Nilai di atas bar
      final valTp = TextPainter(
        text: TextSpan(
          text: '${pt.averagePercent.toStringAsFixed(0)}%',
          style: TextStyle(
            fontSize: 8.5,
            fontWeight: FontWeight.w700,
            color: c,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      valTp.paint(
        canvas,
        Offset(centerX - valTp.width / 2, topY - valTp.height - 2),
      );

      // Label di bawah bar
      final lblTp = TextPainter(
        text: TextSpan(
          text: pt.shortLabel,
          style: TextStyle(fontSize: 8.5, color: textColor),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      lblTp.paint(
        canvas,
        Offset(centerX - lblTp.width / 2, topPad + chartHeight + 5),
      );

      final Offset ptCenter = Offset(centerX, topY);
      trendCenters.add(ptCenter);
      if (i == 0) {
        trendPath.moveTo(ptCenter.dx, ptCenter.dy);
      } else {
        trendPath.lineTo(ptCenter.dx, ptCenter.dy);
      }
    }

    // Gambar garis penghubung tren tipis di atas bar jika > 1 titik
    if (trendCenters.length > 1) {
      final Paint linePaint = Paint()
        ..color = primaryColor.withOpacity(0.35)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      canvas.drawPath(trendPath, linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MarksComparisonBarChartPainter oldDelegate) {
    return oldDelegate.points != points;
  }
}

class _MiniSparklinePainter extends CustomPainter {
  final List<double> dataPoints;
  final Color color;

  _MiniSparklinePainter({required this.dataPoints, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (dataPoints.isEmpty) return;
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final Path path = Path();
    final double dx = size.width / (dataPoints.length > 1 ? dataPoints.length - 1 : 1);

    for (int i = 0; i < dataPoints.length; i++) {
      final double x = i * dx;
      final double y = size.height - ((dataPoints[i] / 100.0).clamp(0.0, 1.0) * size.height);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MiniSparklinePainter oldDelegate) {
    return oldDelegate.dataPoints != dataPoints || oldDelegate.color != color;
  }
}
