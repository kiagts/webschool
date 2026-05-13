import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../../../../models/institution_attendance/daily_attendance_model.dart';
import '../controllers/institution_attendance_controller.dart';

class InstitutionAttendanceManagementScreen extends StatefulWidget {
  const InstitutionAttendanceManagementScreen({super.key});

  @override
  State<InstitutionAttendanceManagementScreen> createState() => _InstitutionAttendanceManagementScreenState();
}

class _InstitutionAttendanceManagementScreenState extends State<InstitutionAttendanceManagementScreen> {
  final RxString _selectedFilter = 'all'.obs;
  late InstitutionAttendanceController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(InstitutionAttendanceController(initialFilter: _selectedFilter.value, context: context));
  }

  @override
  void dispose() {
    Get.delete<InstitutionAttendanceController>();
    super.dispose();
  }

  void _updateFilter(String filter) {
    if (_selectedFilter.value != filter) {
      _selectedFilter.value = filter;
      controller.updateFilter(filter);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildMobileLayout(),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(),
    );
  }

  // --- MOBILE LAYOUT ---
  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: const Text("Attendance Overview", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatisticsRow(isMobile: true),
                  const SizedBox(height: 16),
                  topMenu(isMobile: true),
                  const SizedBox(height: 16),
                  _buildFilterChips(),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(child: _buildMainContent()),
        ],
      ),
    );
  }

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Daily Attendance", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 24, offset: const Offset(0, -4)),
                ],
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Attendance Overview",
                                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Manage daily attendance sessions and rules",
                                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                                ),
                              ],
                            ),
                            topMenu(),
                          ],
                        ),
                        const SizedBox(height: 24),
                        _buildStatisticsRow(isMobile: false),
                        const SizedBox(height: 16),
                        _buildFilterChips(),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),
                  Expanded(child: _buildMainContent(isDesktop: true)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- TOP MENU ---
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        DynamicButton(
          onTap: () {
            // TODO: Route to Special Cases Screen
          },
          backgroundColor: Colors.orange,
          hoverColor: Colors.orange.withOpacity(0.8),
          borderRadius: BorderRadius.circular(10),
          minimumSize: const Size(40, 40),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.calendarOutline, color: Colors.white, size: 18),
              if (!isMobile) ...[
                const SizedBox(width: 8),
                Text(
                  "Special Cases",
                  style: body?.copyWith(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ],
          ),
        ),
        DynamicButton(
          onTap: () {
            // TODO: Route to Institution Settings (InstitutionAttendanceModel)
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
          borderRadius: BorderRadius.circular(10),
          minimumSize: const Size(40, 40),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.settings2Outline, color: Colors.white, size: 18),
              if (!isMobile) ...[
                const SizedBox(width: 8),
                Text(
                  "Rules & Settings",
                  style: body?.copyWith(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // --- KARTU STATISTIK ---
  Widget _buildStatisticsRow({bool isMobile = false}) {
    return Obx(() {
      if (isMobile) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _statCard("Total Logs", controller.totalDays.value, EvaIcons.folderOutline, Colors.blue, isMobile: true),
              const SizedBox(width: 12),
              _statCard("Open Today", controller.totalOpenDays.value, EvaIcons.unlockOutline, Colors.green, isMobile: true),
              const SizedBox(width: 12),
              _statCard("Closed Logs", controller.totalClosedDays.value, EvaIcons.lockOutline, Colors.red, isMobile: true),
            ],
          ),
        );
      }

      return Row(
        children: [
          Expanded(child: _statCard("Total Logs", controller.totalDays.value, EvaIcons.folderOutline, Colors.blue, isMobile: false)),
          const SizedBox(width: 12),
          Expanded(child: _statCard("Open Days", controller.totalOpenDays.value, EvaIcons.unlockOutline, Colors.green, isMobile: false)),
          const SizedBox(width: 12),
          Expanded(child: _statCard("Closed Days", controller.totalClosedDays.value, EvaIcons.lockOutline, Colors.red, isMobile: false)),
        ],
      );
    });
  }

  Widget _statCard(String title, int count, IconData icon, Color color, {bool isMobile = false}) {
    return Container(
      width: isMobile ? 140 : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(count.toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- FILTER CHIPS ---
  Widget _buildFilterChips() {
    return Obx(
      () => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildFilterChip('all', 'All Days'),
            _buildFilterChip('open', 'Currently Open'),
            _buildFilterChip('closed', 'Closed'),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    bool isSelected = _selectedFilter.value == value;
    Color primary = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _updateFilter(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? primary : Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isSelected ? primary : Theme.of(context).dividerColor.withOpacity(0.2)),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- MAIN CONTENT AREA ---
  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.firstLoading.value) {
        return const Center(child: LoadingAnimationWidget());
      }

      if (controller.items.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(EvaIcons.calendarOutline, size: 48, color: Theme.of(context).dividerColor),
              const SizedBox(height: 16),
              Text("No attendance logs found.", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.all(kSpacing),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: controller.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final day = controller.items[index];
                return _buildCompactDayRow(day);
              },
            ),
            const SizedBox(height: 24),

            if (controller.hasMorePages.value)
              Center(
                child: DynamicButton(
                  onTap: controller.isLoading.value ? null : () => controller.loadMore(),
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.isLoading.value)
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).primaryColor),
                        )
                      else
                        Icon(EvaIcons.arrowDownwardOutline, size: 16, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 8),
                      Text(
                        controller.isLoading.value ? "Loading..." : "Load More",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  // --- COMPACT ROW ---
  Widget _buildCompactDayRow(DailyAttendanceModel day) {
    String formattedDate = DateFormat('EEE, dd MMM yyyy').format(day.date.toDate());
    double presentPercent = day.totalExpected > 0 ? (day.presentCount / day.totalExpected) * 100 : 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          // Date Icon Badge
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text(
                  DateFormat('dd').format(day.date.toDate()),
                  style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 16, fontWeight: FontWeight.w900),
                ),
                Text(
                  DateFormat('MMM').format(day.date.toDate()),
                  style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 10, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(formattedDate, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: day.isClosed ? Colors.red.withOpacity(0.1) : Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        day.isClosed ? 'Closed' : 'Accepting Scans',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: day.isClosed ? Colors.red : Colors.green),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _miniStat('Expected', day.totalExpected.toString(), EvaIcons.peopleOutline, Colors.blueGrey),
                    const SizedBox(width: 12),
                    _miniStat('Present', day.presentCount.toString(), EvaIcons.checkmarkCircle2Outline, Colors.green),
                    const SizedBox(width: 12),
                    _miniStat('Late', day.lateCount.toString(), EvaIcons.clockOutline, Colors.orange),
                    const SizedBox(width: 12),
                    Text(
                      '${presentPercent.toStringAsFixed(1)}% Rate',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Menu Actions
          PopupMenuButton<String>(
            icon: Icon(EvaIcons.moreVerticalOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 4,
            offset: const Offset(0, 40),
            onSelected: (value) {
              if (value == 'view') {
                // TODO: Navigate to detail view (Attendance records for this day)
              } else if (value == 'toggle') {
                AppDialog.show(
                  context: context,
                  title: day.isClosed ? 'Reopen Attendance' : 'Close Attendance',
                  content: day.isClosed ? 'Are you sure you want to reopen attendance for $formattedDate? Students and teachers will be able to check in again.' : 'Are you sure you want to close attendance for $formattedDate? This prevents any new check-ins.',
                  confirmText: 'Yes, Confirm',
                  cancelText: 'Cancel',
                  onConfirm: () async {
                    await controller.toggleDayStatus(day);
                  },
                );
              }
            },
            itemBuilder: (BuildContext context) => [
              PopupMenuItem<String>(
                value: 'view',
                child: Row(
                  children: [
                    Icon(EvaIcons.eyeOutline, size: 18, color: Theme.of(context).primaryColor),
                    const SizedBox(width: 12),
                    const Text('View Detailed Logs', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'toggle',
                child: Row(
                  children: [
                    Icon(day.isClosed ? EvaIcons.unlockOutline : EvaIcons.lockOutline, size: 18, color: day.isClosed ? Colors.green : Colors.redAccent),
                    const SizedBox(width: 12),
                    Text(
                      day.isClosed ? 'Reopen Check-ins' : 'Close Check-ins',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: day.isClosed ? Colors.green : Colors.redAccent),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value, IconData icon, Color color) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          '$label: $value',
          style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7), fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}
