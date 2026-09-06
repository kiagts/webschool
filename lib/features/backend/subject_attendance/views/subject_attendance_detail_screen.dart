import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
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

  // Futuristic Soft Palette (Disamakan dengan referensi)
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFFB7185);
  final Color _orangeSoft = const Color(0xFFF59E0B);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    _controllerTag = widget.attendanceRecord.id ?? 'default_tag';

    // Manual injection with TAG
    controller = Get.put(
      SubjectAttendanceDetailController(attendanceRecord: widget.attendanceRecord),
      tag: _controllerTag,
    );
  }

  @override
  void dispose() {
    // Clean up controller
    Get.delete<SubjectAttendanceDetailController>(tag: _controllerTag);
    super.dispose();
  }

  String _formatDate(Timestamp? timestamp) {
    if (timestamp == null) return 'N/A';
    return DateFormat('dd MMM yyyy').format(timestamp.toDate());
  }

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    return DateFormat('HH:mm').format(timestamp.toDate());
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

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
                      boxShadow: [
                        if (isDesktop && !_isDark)
                          BoxShadow(
                            color: _primarySoft.withOpacity(0.1),
                            blurRadius: 40,
                            spreadRadius: -5,
                            offset: const Offset(0, 10),
                          ),
                      ],
                      border: Border.all(color: _borderColor, width: 1),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                            sliver: SliverList(
                              delegate: SliverChildListDelegate([
                                _buildHeaderSection(),
                                const SizedBox(height: 32),
                                _buildTimelineSection(),
                                const SizedBox(height: 24),
                                _buildStatsGrid(),
                                const SizedBox(height: 24),
                                if ((widget.attendanceRecord.note ?? '').isNotEmpty) ...[
                                  _buildNoteSection(),
                                  const SizedBox(height: 32),
                                ],
                                _buildStudentListHeader(),
                                const SizedBox(height: 16),
                                _buildStudentList(),
                                const SizedBox(height: 50),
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
        AppHelper.translate("attendance_detail_caps").toUpperCase(),
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
      ),
    );
  }

  // =====================================================================
  // KELOMPOK WIDGET
  // =====================================================================

  Widget _buildHeaderSection() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: _primarySoft.withOpacity(0.15),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(Remix.calendar_check_line, size: 32, color: _primarySoft),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.attendanceRecord.title?.toTitleCase() ?? "Absensi",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textMain, height: 1.2, letterSpacing: -0.2),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Remix.book_read_line, size: 14, color: _textSub),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      controller.subject.value?.name ?? "Memuat Mapel...",
                      style: TextStyle(fontSize: 12, color: _textSub, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Remix.user_3_line, size: 14, color: _textSub),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      "Instruktur: ${controller.teacher.value?.name ?? '-'}",
                      style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineSection() {
    // LayoutBuilder dihapus agar selalu menyamping (Row) baik di Desktop maupun Mobile
    final info1 = _buildInfoCard(
      icon: Remix.calendar_event_line,
      iconColor: _primarySoft,
      title: "Tanggal",
      value: _formatDate(widget.attendanceRecord.dateTime),
      desc: _formatTime(widget.attendanceRecord.dateTime),
    );

    final info2 = _buildInfoCard(
      icon: Remix.building_2_line,
      iconColor: _orangeSoft,
      title: "Kelas",
      value: controller.classroom.value?.name ?? "-",
      desc: "Slot: ${controller.getSlotText()}",
    );

    return Row(
      children: [
        Expanded(child: info1),
        const SizedBox(width: 12),
        Expanded(child: info2),
      ],
    );
  }

  Widget _buildInfoCard({required IconData icon, required Color iconColor, required String title, required String value, required String desc}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: iconColor.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: _textMain),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
          ),
          Text(desc, style: TextStyle(fontSize: 10, color: _textSub)),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    final stats = controller.stats;
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth > 600;
        final double spacing = 12.0;
        final double itemWidth = isDesktop ? (constraints.maxWidth - (spacing * 3)) / 4 : (constraints.maxWidth - spacing) / 2;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            SizedBox(
              width: itemWidth,
              child: _buildStatCard("Hadir", stats['present'].toString(), _emeraldSoft, Remix.checkbox_circle_line),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildStatCard("Alpha", stats['absent'].toString(), _roseSoft, Remix.close_circle_line),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildStatCard("Sakit", stats['sick'].toString(), _orangeSoft, Remix.heart_pulse_line),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildStatCard("Izin", stats['permission'].toString(), _primarySoft, Remix.file_info_line),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard(String title, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: _textMain),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  title.toTitleCase(),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSub),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoteSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF232530) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blueGrey.withOpacity(0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: Colors.blueGrey.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
            child: const Icon(Remix.sticky_note_line, color: Colors.blueGrey, size: 14),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("notes_label"),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blueGrey),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.attendanceRecord.note!,
                  style: TextStyle(fontSize: 12, color: _textSub, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentListHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          AppHelper.translate("student_list"),
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _primarySoft.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _primarySoft.withOpacity(0.2)),
          ),
          child: Text(
            "${controller.studentList.length} Siswa",
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _primarySoft),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentList() {
    if (controller.studentList.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Center(
          child: Column(
            children: [
              Icon(Remix.group_line, size: 40, color: _textSub.withOpacity(0.3)),
              const SizedBox(height: 12),
              Text(AppHelper.translate("no_student_data"), style: TextStyle(fontSize: 12, color: _textSub)),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: controller.studentList.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = controller.studentList[index];
        return _buildStudentCardItem(item);
      },
    );
  }

  Widget _buildStudentCardItem(StudentAttendanceStatus item) {
    final statusColor = _getStatusColor(item.status);
    final statusText = _getStatusText(item.status);
    final hasNote = item.note.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Theme.of(context).dividerColor.withOpacity(0.1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(40),
              child: (item.student.image ?? '').isNotEmpty
                  ? ImageWidget(
                      imageUrl: item.student.image,
                      width: 40,
                      height: 40,
                      borderRadius: 40,
                      initialFontSize: 12,
                      initial: AppHelper.getInitials(item.student.name),
                      bgColor: AppHelper.getBgImageColor(item.student.id),
                    )
                  : Center(
                      child: Text(
                        AppHelper.getInitials(item.student.name),
                        style: TextStyle(fontWeight: FontWeight.bold, color: _textSub, fontSize: 12),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          // Name and optional note
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.student.name ?? 'Unknown Student',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (hasNote) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.note,
                    style: TextStyle(fontSize: 11, color: _textSub, fontStyle: FontStyle.italic),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Status Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              statusText,
              style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // Helper Warna yang disesuaikan dengan Palette Futuristic Soft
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
        return 'UNKNOWN';
    }
  }
}
