import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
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
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _controllerTag = widget.attendanceRecord.id ?? 'default_tag';

    // Manual injection with TAG
    controller = Get.put(
      SubjectAttendanceDetailController(attendanceRecord: widget.attendanceRecord),
      tag: _controllerTag,
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  @override
  void dispose() {
    // Clean up controller
    Get.delete<SubjectAttendanceDetailController>(tag: _controllerTag);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    super.dispose();
  }

  String _formatDate(Timestamp? timestamp) {
    if (timestamp == null) return 'N/A';
    return DateFormat('dd MMM yyyy').format(timestamp.toDate());
  }

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    return DateFormat('hh:mm a').format(timestamp.toDate());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final backgroundColor = theme.scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          // --- Sliver App Bar ---
          SliverAppBar(
            pinned: true,
            centerTitle: true,
            elevation: 0,
            backgroundColor: backgroundColor,
            surfaceTintColor: Colors.transparent,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: theme.cardColor,
                child: BackButton(color: theme.colorScheme.onSurface),
              ),
            ),
            title: ValueListenableBuilder<bool>(
              valueListenable: _showTitleInAppBar,
              builder: (context, showTitle, _) {
                return AnimatedOpacity(
                  opacity: showTitle ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    "Detail Kehadiran",
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              },
            ),
          ),

          // --- Body Content ---
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? desktopContentPadding : kSpacing,
                vertical: kSpacing,
              ),
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const SizedBox(height: 300, child: Center(child: LoadingAnimationWidget()));
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Header Section
                    _buildHeaderSection(context),
                    const SizedBox(height: kSpacing * 3),

                    // 2. Info Timeline
                    _buildTimelineSection(context),
                    const SizedBox(height: kSpacing * 2),

                    // 3. Stats Grid
                    _buildStatsGrid(context),
                    const SizedBox(height: kSpacing * 2),

                    // 4. Note / Instructions
                    if ((widget.attendanceRecord.note ?? '').isNotEmpty) _buildNoteSection(context),

                    if ((widget.attendanceRecord.note ?? '').isNotEmpty) const SizedBox(height: kSpacing * 2),

                    // 5. Student List Header & List
                    _buildStudentListHeader(context),
                    const SizedBox(height: kSpacing),
                    _buildStudentList(context),

                    const SizedBox(height: kSpacing * 4),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  // === WIDGET HELPERS ===

  Widget _buildSoftCard({
    required BuildContext context,
    required Widget child,
    EdgeInsetsGeometry? padding,
    Color? color,
  }) {
    return Container(
      padding: padding ?? const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: color ?? Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
            spreadRadius: 0,
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildHeaderSection(BuildContext context) {
    return Column(
      children: [
        // Topic / Title
        if ((widget.attendanceRecord.title ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Text(
              widget.attendanceRecord.title!.toSentenceCase(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
                letterSpacing: -0.5,
                height: 1.2,
              ),
            ),
          ),

        // Subject Name
        Obx(
          () => Text(
            controller.subject.value?.name ?? "Memuat Mapel...",
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
          ),
        ),

        const SizedBox(height: 8),

        // Teacher
        Obx(
          () => Text(
            "Oleh: ${controller.teacher.value?.name ?? '-'}",
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineSection(BuildContext context) {
    return _buildSoftCard(
      context: context,
      child: Row(
        children: [
          Expanded(
            child: _buildInfoItem(
              context,
              "TANGGAL",
              _formatDate(widget.attendanceRecord.dateTime),
              Remix.calendar_line,
              Colors.blue,
              subtitle: _formatTime(widget.attendanceRecord.dateTime),
            ),
          ),
          Container(
            height: 40,
            width: 1,
            color: Theme.of(context).dividerColor,
            margin: const EdgeInsets.symmetric(horizontal: kSpacing),
          ),
          Expanded(
            child: _buildInfoItem(
              context,
              "KELAS & SLOT",
              controller.classroom.value?.name ?? "-",
              Remix.building_2_line,
              Colors.orange,
              subtitle: "Slot: ${controller.getSlotText()}",
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem(BuildContext context, String label, String value, IconData icon, Color color, {String? subtitle}) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null)
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatsGrid(BuildContext context) {
    final stats = controller.stats;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Responsive Grid logic
        final double itemWidth = (constraints.maxWidth - kSpacing) / 2;
        return Wrap(
          spacing: kSpacing,
          runSpacing: kSpacing,
          children: [
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                "HADIR",
                stats['present'].toString(),
                Remix.checkbox_circle_line,
                Colors.teal,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                "ALPHA",
                stats['absent'].toString(),
                Remix.close_circle_line,
                Colors.redAccent,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                "SAKIT",
                stats['sick'].toString(),
                Remix.heart_pulse_line,
                Colors.orange,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                "IZIN",
                stats['permission'].toString(),
                Remix.file_info_line,
                Colors.blue,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatPill(BuildContext context, String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: color, // Highlight value with color
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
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

  Widget _buildNoteSection(BuildContext context) {
    return _buildSoftCard(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.sticky_note_line, size: 22, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Text(
                "Catatan",
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            widget.attendanceRecord.note!,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              height: 1.6,
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentListHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            "Daftar Siswa",
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
            ),
          ),
        ),
        Obx(
          () => Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Theme.of(context).dividerColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              "${controller.studentList.length} Siswa",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentList(BuildContext context) {
    return Obx(() {
      if (controller.studentList.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                Icon(Remix.group_line, size: 40, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                const SizedBox(height: 8),
                Text("Tidak ada data siswa", style: TextStyle(color: Theme.of(context).disabledColor)),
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
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = controller.studentList[index];
          return _buildStudentCard(context, item);
        },
      );
    });
  }

  Widget _buildStudentCard(BuildContext context, StudentAttendanceStatus item) {
    final statusColor = _getStatusColor(item.status);
    final statusText = _getStatusText(item.status);
    final hasNote = item.note.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: IntrinsicHeight(
          child: Row(
            children: [
              // Colored Strip Indicator
              Container(width: 6, color: statusColor.withOpacity(0.8)),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  child: Row(
                    children: [
                      // Avatar
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Theme.of(context).dividerColor.withOpacity(0.1),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(48),
                          child: (item.student.image ?? '').isNotEmpty
                              ? ImageWidget(imageUrl: item.student.image, width: 48, height: 48, borderRadius: 48)
                              : Center(
                                  child: Text(
                                    (item.student.name ?? '?')[0].toUpperCase(),
                                    style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).disabledColor, fontSize: 18),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 16),

                      // Name & Note
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              item.student.name ?? 'Unknown Student',
                              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (hasNote) ...[
                              const SizedBox(height: 4),
                              Text(
                                item.note,
                                style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor, fontStyle: FontStyle.italic),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(width: 8),

                      // Status Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          statusText,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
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
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'present':
        return Colors.teal;
      case 'absent':
        return Colors.redAccent;
      case 'sick':
        return Colors.orange;
      case 'permission':
        return Colors.blue;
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
