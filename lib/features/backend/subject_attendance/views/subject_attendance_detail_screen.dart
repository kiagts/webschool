import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/subject_attendance_detail_controller.dart';

class SubjectAttendanceDetailScreen extends StatefulWidget {
  final SubjectAttendanceModel attendanceRecord;

  const SubjectAttendanceDetailScreen({
    super.key,
    required this.attendanceRecord,
  });

  @override
  State<SubjectAttendanceDetailScreen> createState() => _SubjectAttendanceDetailScreenState();
}

class _SubjectAttendanceDetailScreenState extends State<SubjectAttendanceDetailScreen> {
  late final SubjectAttendanceDetailController controller;
  late final String _controllerTag;
  final TextEditingController _searchController = TextEditingController();

  final Color _primarySoft = const Color(0xFF3B82F6);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFF43F5E);
  final Color _orangeSoft = const Color(0xFFF59E0B);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.06) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).hintColor;

  @override
  void initState() {
    super.initState();
    _controllerTag = widget.attendanceRecord.id ?? 'default_tag';
    controller = Get.put(
      SubjectAttendanceDetailController(attendanceRecord: widget.attendanceRecord),
      tag: _controllerTag,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (Get.isRegistered<SubjectAttendanceDetailController>(tag: _controllerTag)) {
      Get.delete<SubjectAttendanceDetailController>(tag: _controllerTag);
    }
    super.dispose();
  }

  String _formatDate(Timestamp? timestamp) {
    if (timestamp == null) return 'N/A';
    return DateFormat('EEEE, dd MMM yyyy').format(timestamp.toDate());
  }

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    return DateFormat('HH:mm').format(timestamp.toDate());
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 28.0 : 16.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      body: Obx(
        () => controller.isLoading.value
            ? const Center(child: LoadingAnimationWidget())
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Container(
                    height: double.infinity,
                    margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      border: Border.all(color: _borderColor, width: 1),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 20),
                            sliver: SliverList(
                              delegate: SliverChildListDelegate([
                                _buildHeaderSection(),
                                const SizedBox(height: 18),
                                _buildInteractiveAnalyticsSection(isDesktop),
                                const SizedBox(height: 18),
                                if ((widget.attendanceRecord.note ?? '').isNotEmpty) ...[
                                  _buildNoteSection(),
                                  const SizedBox(height: 18),
                                ],
                                _buildFilterAndSearchSection(),
                                const SizedBox(height: 14),
                                _buildStudentList(),
                                const SizedBox(height: 48),
                              ]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Text(
        AppHelper.translate("attendance_detail_caps").toTitleCase(),
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textMain),
      ),
    );
  }

  // =====================================================================
  // 1. HEADER & SESSION METADATA
  // =====================================================================
  Widget _buildHeaderSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _scaffoldBg.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Remix.calendar_check_line, size: 24, color: _primarySoft),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: _primarySoft.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            controller.classroom.value?.name ?? 'Kelas',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: _primarySoft,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: _orangeSoft.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Slot Jam: ${controller.getSlotText()}',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: _orangeSoft,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.attendanceRecord.title?.toTitleCase() ?? "Sesi Absensi",
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: _textMain,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${controller.subject.value?.name ?? "Mata Pelajaran"} • Pengajar: ${controller.teacher.value?.name ?? "-"}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _textSub,
                        fontWeight: FontWeight.w400,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Remix.calendar_event_line, size: 14, color: _textSub),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${_formatDate(widget.attendanceRecord.dateTime)} • Pukul ${_formatTime(widget.attendanceRecord.dateTime)}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: _textMain.withOpacity(0.85),
                  ),
                ),
              ),
              Text(
                '${controller.studentList.length} Siswa',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _primarySoft,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =====================================================================
  // 2. INTERACTIVE DONUT CHART + CLICKABLE KPI CARDS
  // =====================================================================
  Widget _buildInteractiveAnalyticsSection(bool isDesktop) {
    final stats = controller.stats;
    final int p = stats['present'] ?? 0;
    final int a = stats['absent'] ?? 0;
    final int s = stats['sick'] ?? 0;
    final int perm = stats['permission'] ?? 0;
    final int rate = controller.attendancePercentage.round();

    final chartWidget = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            height: 88,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        if (!event.isInterestedForInteractions || response == null || response.touchedSection == null) {
                          controller.touchedPieIndex.value = -1;
                          return;
                        }
                        controller.touchedPieIndex.value = response.touchedSection!.touchedSectionIndex;
                      },
                    ),
                    borderData: FlBorderData(show: false),
                    sectionsSpace: 2.5,
                    centerSpaceRadius: 28,
                    sections: _buildPieSections(p, a, s, perm),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$rate%',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _textMain,
                      ),
                    ),
                    Text(
                      'Hadir',
                      style: TextStyle(fontSize: 9.5, color: _textSub),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Proporsi Kehadiran Sesi',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  controller.nonPresentCount > 0 ? '${controller.nonPresentCount} siswa tidak hadir pada sesi ini. Ketuk kartu status untuk memfilter daftar siswa.' : 'Seluruh siswa hadir pada sesi pelajaran ini.',
                  style: TextStyle(
                    fontSize: 11,
                    color: _textSub,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final kpiGrid = LayoutBuilder(
      builder: (context, constraints) {
        const double spacing = 10.0;
        final double itemWidth = (constraints.maxWidth - spacing) / 2;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            SizedBox(
              width: itemWidth,
              child: _buildInteractiveStatCard(
                title: 'Hadir',
                filterKey: 'present',
                count: p,
                color: _emeraldSoft,
                icon: Remix.checkbox_circle_line,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildInteractiveStatCard(
                title: 'Alpha',
                filterKey: 'absent',
                count: a,
                color: _roseSoft,
                icon: Remix.close_circle_line,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildInteractiveStatCard(
                title: 'Sakit',
                filterKey: 'sick',
                count: s,
                color: _orangeSoft,
                icon: Remix.heart_pulse_line,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildInteractiveStatCard(
                title: 'Izin',
                filterKey: 'permission',
                count: perm,
                color: _primarySoft,
                icon: Remix.file_info_line,
              ),
            ),
          ],
        );
      },
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 5, child: chartWidget),
          const SizedBox(width: 14),
          Expanded(flex: 6, child: kpiGrid),
        ],
      );
    }

    return Column(
      children: [
        chartWidget,
        const SizedBox(height: 12),
        kpiGrid,
      ],
    );
  }

  List<PieChartSectionData> _buildPieSections(int p, int a, int s, int perm) {
    final total = p + a + s + perm;
    if (total == 0) {
      return [
        PieChartSectionData(
          value: 1,
          color: _borderColor,
          radius: 12,
          showTitle: false,
        ),
      ];
    }

    final data = [
      (val: p.toDouble(), color: _emeraldSoft),
      (val: a.toDouble(), color: _roseSoft),
      (val: s.toDouble(), color: _orangeSoft),
      (val: perm.toDouble(), color: _primarySoft),
    ].where((e) => e.val > 0).toList();

    return List.generate(data.length, (i) {
      final isTouched = controller.touchedPieIndex.value == i;
      return PieChartSectionData(
        value: data[i].val,
        color: data[i].color,
        radius: isTouched ? 15 : 12,
        showTitle: false,
      );
    });
  }

  Widget _buildInteractiveStatCard({
    required String title,
    required String filterKey,
    required int count,
    required Color color,
    required IconData icon,
  }) {
    final bool isSelected = controller.selectedFilter.value == filterKey;

    return InkWell(
      onTap: () => controller.toggleFilter(filterKey),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.12) : (_isDark ? const Color(0xFF1E1E1E) : _cardBg),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? color.withOpacity(0.45) : _borderColor,
            width: isSelected ? 1.3 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: color.withOpacity(0.14),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: color, size: 15),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: _textMain,
                    ),
                  ),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: isSelected ? color : _textSub,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected) Icon(Remix.filter_3_fill, size: 13, color: color),
          ],
        ),
      ),
    );
  }

  Widget _buildNoteSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF232530) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.blueGrey.withOpacity(0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.blueGrey.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Remix.sticky_note_line, color: Colors.blueGrey, size: 14),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("notes_label"),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.blueGrey,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.attendanceRecord.note!,
                  style: TextStyle(fontSize: 12, color: _textSub, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================================
  // 3. FILTER CHIPS & SEARCH BAR
  // =====================================================================
  Widget _buildFilterAndSearchSection() {
    final nonPresent = controller.nonPresentCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              AppHelper.translate("student_list"),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _textMain,
              ),
            ),
            Text(
              'Menampilkan ${controller.filteredStudentList.length} dari ${controller.studentList.length} siswa',
              style: TextStyle(fontSize: 11, color: _textSub),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildFilterChip('all', 'Semua (${controller.studentList.length})', _primarySoft),
              const SizedBox(width: 6),
              _buildFilterChip('attention', 'Tidak Hadir / Izin ($nonPresent)', _roseSoft),
              const SizedBox(width: 6),
              _buildFilterChip('present', 'Hadir (${controller.stats['present'] ?? 0})', _emeraldSoft),
              const SizedBox(width: 6),
              _buildFilterChip('absent', 'Alpha (${controller.stats['absent'] ?? 0})', _roseSoft),
              const SizedBox(width: 6),
              _buildFilterChip('sick', 'Sakit (${controller.stats['sick'] ?? 0})', _orangeSoft),
              const SizedBox(width: 6),
              _buildFilterChip('permission', 'Izin (${controller.stats['permission'] ?? 0})', _primarySoft),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: TextField(
            controller: _searchController,
            onChanged: (v) => controller.searchQuery.value = v,
            style: TextStyle(fontSize: 12, color: _textMain),
            decoration: InputDecoration(
              hintText: 'Cari nama siswa atau keterangan izin...',
              hintStyle: TextStyle(fontSize: 12, color: _textSub),
              prefixIcon: Icon(Remix.search_line, size: 15, color: _textSub),
              suffixIcon: controller.searchQuery.value.isNotEmpty
                  ? IconButton(
                      icon: Icon(Remix.close_circle_fill, size: 15, color: _textSub),
                      onPressed: () {
                        _searchController.clear();
                        controller.searchQuery.value = '';
                      },
                    )
                  : null,
              filled: true,
              fillColor: _scaffoldBg.withOpacity(0.55),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: _borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: _borderColor),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String key, String label, Color color) {
    final isSelected = controller.selectedFilter.value == key;
    return InkWell(
      onTap: () => controller.selectedFilter.value = key,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.12) : _scaffoldBg.withOpacity(0.5),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected ? color.withOpacity(0.38) : _borderColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? color : _textSub,
          ),
        ),
      ),
    );
  }

  Widget _buildStudentList() {
    final items = controller.filteredStudentList;

    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Column(
            children: [
              Icon(Remix.user_search_line, size: 34, color: _textSub.withOpacity(0.4)),
              const SizedBox(height: 10),
              Text(
                'Tidak ada siswa yang sesuai dengan filter.',
                style: TextStyle(fontSize: 12, color: _textSub),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = items[index];
        return _buildStudentCardItem(item);
      },
    );
  }

  Widget _buildStudentCardItem(StudentAttendanceStatus item) {
    final statusColor = _getStatusColor(item.status);
    final statusText = _getStatusText(item.status);
    final hasNote = item.note.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ImageWidget(
            imageUrl: item.student.image,
            width: 36,
            height: 36,
            borderRadius: 18,
            initialFontSize: 12,
            initial: AppHelper.getInitials(item.student.name),
            bgColor: AppHelper.getBgImageColor(item.student.id),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.student.name ?? 'Unknown Student',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    color: _textMain,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (hasNote) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Remix.message_3_line, size: 11, color: _textSub),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          item.note,
                          style: TextStyle(
                            fontSize: 11,
                            color: _textSub,
                            fontStyle: FontStyle.italic,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              statusText,
              style: TextStyle(
                color: statusColor,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'present':
        return _emeraldSoft;
      case 'absent':
        return _roseSoft;
      case 'sick':
        return _orangeSoft;
      case 'permission':
        return _primarySoft;
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'present':
        return 'HADIR';
      case 'absent':
        return 'ALPHA';
      case 'sick':
        return 'SAKIT';
      case 'permission':
        return 'IZIN';
      default:
        return 'BELUM DICEK';
    }
  }
}
