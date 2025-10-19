import 'package:animate_do/animate_do.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_floating_menu_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/subject_attendance_student_view_controller.dart';

class SubjectAttendanceStudentViewScreen extends StatefulWidget {
  final ClassroomModel classroom;
  const SubjectAttendanceStudentViewScreen({super.key, required this.classroom});

  @override
  State<SubjectAttendanceStudentViewScreen> createState() => _SubjectAttendanceStudentViewScreenState();
}

class _SubjectAttendanceStudentViewScreenState extends State<SubjectAttendanceStudentViewScreen> with TickerProviderStateMixin {
  late SubjectAttendanceStudentViewController controller;
  UserController userController = Get.find();
  UserModel? get user => userController.userData.value;
  final ScrollController _localController = ScrollController();
  late final AnimationController _fabController;
  final ValueNotifier<bool> isFabVisible = ValueNotifier(true);
  bool _isUpdatingFab = false;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      SubjectAttendanceStudentViewController(provider: this, classroom: widget.classroom),
      tag: widget.classroom.id,
    );

    _fabController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _localController.addListener(() {
      if (_isUpdatingFab) return;
      _isUpdatingFab = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final offset = _localController.offset;
        if (offset <= 250 && !isFabVisible.value) {
          isFabVisible.value = true;
        } else if (offset > 250 && isFabVisible.value) {
          isFabVisible.value = false;
        }
        _isUpdatingFab = false;
      });
    });

    _fabController.forward();
  }

  @override
  void dispose() {
    _localController.dispose();
    _fabController.dispose();
    Get.delete<SubjectAttendanceStudentViewController>(tag: widget.classroom.id);
    super.dispose();
  }

  void _showSubjectFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(
            AppHelper.translate('filter_by_subject').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          contentPadding: const EdgeInsets.all(16),
          content: SizedBox(
            width: double.maxFinite.clamp(0, 400),
            child: SubjectFilterDialog(controller: controller),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                AppHelper.translate('close').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showDateRangeFilterDialog() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(
            AppHelper.translate('filter_by_date_range').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          contentPadding: const EdgeInsets.all(16),
          content: SizedBox(
            width: double.maxFinite.clamp(0, 400),
            child: DateRangeFilterDialog(controller: controller),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                AppHelper.translate('close').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
              ),
            ),
          ],
        );
      },
    );
  }

  FloatingMenuItem _buildMenuItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? iconColor,
  }) {
    return FloatingMenuItem(
      icon: Icon(icon, color: iconColor),
      label: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w400, fontSize: 13),
      ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = !ResponsiveBuilder.isDesktop(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppHelper.translate('subject_attendance').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        elevation: 0,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: CustomFloatingMenuButton(
        animationController: _fabController,
        isVisible: isFabVisible,
        mainIcon: Icons.filter_list,
        animationDuration: const Duration(milliseconds: 300),
        items: [
          _buildMenuItem(
            icon: Remix.refresh_fill,
            label: AppHelper.translate('refresh'),
            onTap: () => controller.refreshData(),
          ),
          _buildMenuItem(
            icon: Remix.draft_fill,
            label: AppHelper.translate('filter_by_subject'),
            iconColor: controller.selectedSubject.value != null ? Theme.of(context).colorScheme.primary : null,
            onTap: _showSubjectFilterDialog,
          ),
          _buildMenuItem(
            icon: Remix.calendar_2_fill,
            label: AppHelper.translate('filter_by_date_range'),
            iconColor: controller.startDate.value != null && controller.endDate.value != null ? Theme.of(context).colorScheme.primary : null,
            onTap: _showDateRangeFilterDialog,
          ),
        ],
      ),
      body: SingleChildScrollView(
        controller: _localController,
        padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isMobile(context) ? kSpacing : desktopContentPadding, vertical: kSpacing),
        child: attendanceData(),
      ),
    );
  }

  Widget attendanceData() => Obx(
    () => controller.firstLoading.value
        ? SizedBox(height: 300, width: double.infinity)
        : controller.listData.isEmpty
        ? SizedBox(
            height: 300,
            child: Center(
              child: FadeIn(
                duration: const Duration(milliseconds: 500),
                child: Text(
                  AppHelper.translate('no_attendance_records').toSentenceCase(),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                ),
              ),
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Obx(
                () => StaggeredGrid.count(
                  crossAxisCount: ResponsiveBuilder.isMobile(context) ? 1 : 3,
                  crossAxisSpacing: kSpacing,
                  mainAxisSpacing: kSpacing,
                  children: controller.listData.map((attendance) {
                    Map? studentAtt = attendance.attendanceData?[user?.id];
                    SubjectModel? subject = controller.listSubject.firstWhereOrNull((s) => s.id == attendance.subjectId);
                    if (studentAtt == null) return const SizedBox();
                    return StaggeredGridTile.fit(
                      crossAxisCellCount: 1,
                      child: FadeInUp(
                        duration: Duration(milliseconds: 300 + (controller.listData.indexOf(attendance) * 100)),
                        child: _buildAttendanceCard(attendance, studentAtt, subject, ResponsiveBuilder.isMobile(context)),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 20),
              _buildFilterInfo(),
              const SizedBox(height: 20),
              _buildAttendanceSummary(),
              const SizedBox(height: 20),
              Obx(() => controller.totalPages.value > 1 ? _buildPagination(isMobile: ResponsiveBuilder.isMobile(context)) : const SizedBox()),
            ],
          ),
  );

  Widget _buildFilterInfo() {
    return Obx(() {
      final subject = controller.selectedSubject.value?.name ?? AppHelper.translate('all_subjects');
      final dateRange = (controller.startDate.value != null && controller.endDate.value != null)
          ? '${AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.startDate.value!), format: 'dd MMM yyyy')} - '
                '${AppHelper.dateFormat(timestamp: Timestamp.fromDate(controller.endDate.value!), format: 'dd MMM yyyy')}'
          : AppHelper.translate('all_dates');
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text(
          '${AppHelper.translate('showing_attendance_for')}: $subject, $dateRange',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
        ),
      );
    });
  }

  Widget _buildAttendanceCard(SubjectAttendanceModel attendance, Map studentAtt, SubjectModel? subject, bool isMobile) {
    final status = studentAtt['status'] ?? 'not_set';
    final color = attStatusHex(status);
    final slots = attendance.slotNumbers?.map((n) => 'Slot $n').join(', ') ?? 'N/A';

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
        borderRadius: BorderRadius.circular(kSpacing),
      ),
      child: InkWell(
        onTap: () {
          showDialog(
            context: context,
            builder: (dialogContext) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              title: Text(
                AppHelper.translate(status).toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 18, color: color),
              ),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildDetailRow('Title', attendance.title ?? 'N/A', color),
                    _buildDetailRow('Subject', subject?.name ?? 'Unknown', color),
                    _buildDetailRow('Date', AppHelper.dateFormat(timestamp: attendance.dateTime, format: 'dd MMM yyyy'), color),
                    _buildDetailRow('Time', AppHelper.dateFormat(timestamp: attendance.dateTime, format: 'hh:mm a'), color),
                    _buildDetailRow('Slots', slots, color),
                    if ((studentAtt['note'] ?? '') != '') _buildDetailRow('Note', studentAtt['note'], color),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(AppHelper.translate('close'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
                ),
              ],
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.only(bottomRight: Radius.circular(10)),
              ),
              child: Text(
                AppHelper.translate(status).toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text(
                    subject?.name ?? 'Unknown',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppHelper.dateFormat(timestamp: attendance.dateTime, format: 'dd MMM yyyy, hh:mm a'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Slots: $slots',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              ' : $value',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceSummary() {
    return Obx(() {
      final summary = controller.getAttendanceSummary(studentId: user?.id ?? '');
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _buildSummaryChip('Total', summary['total'] ?? 0, Theme.of(context).primaryColor),
          _buildSummaryChip('Present', summary['present'] ?? 0, const Color(0xff4CAF50)),
          _buildSummaryChip('Absent', summary['absent'] ?? 0, const Color(0xffFF5252)),
          _buildSummaryChip('Permission', summary['permission'] ?? 0, const Color(0xff607D8B)),
          _buildSummaryChip('Sick', summary['sick'] ?? 0, const Color(0xff9E9E9E)),
        ],
      );
    });
  }

  Widget _buildSummaryChip(String label, int count, Color color) {
    return Chip(
      label: Text(
        '$label: $count',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Colors.white),
      ),
      backgroundColor: color,
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide.none),
    );
  }

  Widget _buildPagination({required bool isMobile}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TextButton(
          onPressed: controller.currentPage.value > 1
              ? () {
                  controller.getAttendance(page: controller.currentPage.value - 1);
                }
              : null,
          child: Text(
            AppHelper.translate('prev'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              color: controller.currentPage.value > 1 ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (!isMobile) ...[
          _buildPageNumbers(),
          const SizedBox(width: 8),
        ],
        TextButton(
          onPressed: controller.currentPage.value < controller.totalPages.value
              ? () {
                  controller.getAttendance(page: controller.currentPage.value + 1);
                }
              : null,
          child: Text(
            AppHelper.translate('next'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              color: controller.currentPage.value < controller.totalPages.value ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ),
        const SizedBox(width: 16),
        if (!isMobile) ...[
          Row(
            children: [
              Text(
                AppHelper.translate('per_page'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
              ),
              const SizedBox(width: 8),
              _buildPerPageSelector(),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildPageNumbers() {
    const int maxVisiblePages = 5;
    List<Widget> pageButtons = [];
    int currentPage = controller.currentPage.value;
    int totalPages = controller.totalPages.value;

    int startPage = (currentPage - maxVisiblePages ~/ 2).clamp(1, totalPages);
    int endPage = (startPage + maxVisiblePages - 1).clamp(1, totalPages);

    if (endPage == totalPages) {
      startPage = (endPage - maxVisiblePages + 1).clamp(1, totalPages);
    }

    if (startPage > 1) {
      pageButtons.add(_buildPageButton(1));
      if (startPage > 2) {
        pageButtons.add(const Text('...', style: TextStyle(fontSize: 14)));
      }
    }

    for (int i = startPage; i <= endPage; i++) {
      pageButtons.add(_buildPageButton(i));
    }

    if (endPage < totalPages) {
      if (endPage < totalPages - 1) {
        pageButtons.add(const Text('...', style: TextStyle(fontSize: 14)));
      }
      pageButtons.add(_buildPageButton(totalPages));
    }

    return Row(
      children: pageButtons,
    );
  }

  Widget _buildPageButton(int page) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: GestureDetector(
        onTap: () {
          controller.getAttendance(page: page);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: controller.currentPage.value == page ? Theme.of(context).colorScheme.primary : Colors.transparent,
            border: Border.all(color: controller.currentPage.value == page ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            page.toString(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14,
              color: controller.currentPage.value == page ? Colors.white : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPerPageSelector() {
    return PopupMenuButton<int>(
      onSelected: (value) {
        controller.pageSize.value = value;
        controller.refreshData();
      },
      itemBuilder: (context) => [
        const PopupMenuItem(value: 50, child: Text('50')),
        const PopupMenuItem(value: 100, child: Text('100')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            Obx(
              () => Text(
                controller.pageSize.value.toString(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.arrow_drop_down, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
          ],
        ),
      ),
    );
  }

  Color attStatusHex(String status) {
    switch (status) {
      case 'present':
        return const Color(0xff4CAF50);
      case 'absent':
        return const Color(0xffFF5252);
      case 'permission':
        return const Color(0xff607D8B);
      case 'sick':
        return const Color(0xff9E9E9E);
      default:
        return const Color(0xffE0E0E0);
    }
  }

  String attStatusMark(String status) {
    switch (status) {
      case 'present':
        return 'P';
      case 'absent':
        return 'A';
      case 'permission':
        return 'Pe';
      case 'sick':
        return 'S';
      default:
        return 'N/A';
    }
  }

  String timestampToString(Timestamp? timestamp) {
    return AppHelper.dateFormat(timestamp: timestamp ?? Timestamp.now(), format: 'd MMM y');
  }
}

class SubjectFilterDialog extends StatefulWidget {
  final SubjectAttendanceStudentViewController controller;

  const SubjectFilterDialog({super.key, required this.controller});

  @override
  _SubjectFilterDialogState createState() => _SubjectFilterDialogState();
}

class _SubjectFilterDialogState extends State<SubjectFilterDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<SubjectModel> _filteredSubjects = [];

  @override
  void initState() {
    super.initState();
    _filteredSubjects = widget.controller.listSubject.toList();
    _searchController.addListener(() {
      setState(() {
        _filteredSubjects = widget.controller.listSubject.where((subject) {
          final name = subject.name?.toLowerCase() ?? '';
          return name.contains(_searchController.text.toLowerCase());
        }).toList();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).cardColor,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchController,
            style: AppDecoration.inputTextStyle(context),
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate('search').toSentenceCase(),
              prefixIcon: Icon(
                Icons.search,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 300,
            child: ListView.separated(
              itemCount: _filteredSubjects.length + 1,
              separatorBuilder: (context, index) => Divider(height: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return ListTile(
                    title: Text(
                      AppHelper.translate('all_subjects').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16),
                    ),
                    tileColor: widget.controller.selectedSubject.value == null ? Theme.of(context).colorScheme.primary.withOpacity(0.1) : null,
                    onTap: () {
                      widget.controller.selectedSubject.value = null;
                      widget.controller.refreshData();
                      Navigator.pop(context);
                    },
                  );
                }
                final subject = _filteredSubjects[index - 1];
                return ListTile(
                  title: Text(
                    subject.name ?? AppHelper.translate('unknown'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16),
                  ),
                  tileColor: widget.controller.selectedSubject.value?.id == subject.id ? Theme.of(context).colorScheme.primary.withOpacity(0.1) : null,
                  onTap: () {
                    widget.controller.selectedSubject.value = subject;
                    widget.controller.refreshData();
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class DateRangeFilterDialog extends StatefulWidget {
  final SubjectAttendanceStudentViewController controller;

  const DateRangeFilterDialog({super.key, required this.controller});

  @override
  _DateRangeFilterDialogState createState() => _DateRangeFilterDialogState();
}

class _DateRangeFilterDialogState extends State<DateRangeFilterDialog> {
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    _startDate = widget.controller.startDate.value;
    _endDate = widget.controller.endDate.value;
  }

  Future<void> _selectDateRange(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      initialDateRange: _startDate != null && _endDate != null ? DateTimeRange(start: _startDate!, end: _endDate!) : null,
      builder: (context, child) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 400,
              maxHeight: 600,
            ),
            child: child,
          ),
        );
      },
    );
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: 400),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('select_date_range').toSentenceCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => _selectDateRange(context),
                  child: Text(
                    _startDate == null ? AppHelper.translate('select_start_date') : AppHelper.dateFormat(timestamp: Timestamp.fromDate(_startDate!), format: 'dd MMM yyyy'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton(
                  onPressed: () => _selectDateRange(context),
                  child: Text(
                    _endDate == null ? AppHelper.translate('select_end_date') : AppHelper.dateFormat(timestamp: Timestamp.fromDate(_endDate!), format: 'dd MMM yyyy'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () {
                  widget.controller.clearDateRange();
                  Navigator.pop(context);
                },
                child: Text(
                  AppHelper.translate('clear'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
                  if (_startDate != null && _endDate != null) {
                    widget.controller.startDate.value = _startDate;
                    widget.controller.endDate.value = _endDate;
                    widget.controller.refreshData();
                    Navigator.pop(context);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                ),
                child: Text(
                  AppHelper.translate('apply'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
