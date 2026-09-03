// institution_attendance_report_screen.dart
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';

import '../controllers/institution_attendance_report_controller.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';

class InstitutionAttendanceReportScreen extends StatefulWidget {
  const InstitutionAttendanceReportScreen({super.key});

  @override
  State<InstitutionAttendanceReportScreen> createState() => _InstitutionAttendanceReportScreenState();
}

class _InstitutionAttendanceReportScreenState extends State<InstitutionAttendanceReportScreen> with TickerProviderStateMixin {
  late final InstitutionAttendanceReportController controller;
  late TextEditingController _searchCtrl;

  TabController? _tabController;
  List<String> _classTabs = [];
  bool _isTabsLoaded = false;

  final RxBool _isSearchExpanded = false.obs;
  final ValueNotifier<bool> _isFabVisible = ValueNotifier(true);

  // TOGGLE UNTUK GLOBAL VS SLOT STATS DI GRID
  final RxBool _isSlotMode = false.obs;

  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _successSoft = const Color(0xFF23C16B);
  final Color _dangerSoft = const Color(0xFFE56A63);
  final Color _warningSoft = const Color(0xFFF6C23E);
  final Color _infoSoft = const Color(0xFF8B5CF6);
  final Color _lateEarlySoft = Colors.deepOrange;
  final Color _borderColor = const Color(0xFFE8EEF5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(InstitutionAttendanceReportController(context: context));
    _searchCtrl = TextEditingController(text: controller.searchQuery.value);
    _loadClassrooms();
  }

  Future<void> _loadClassrooms() async {
    try {
      List<ClassroomModel> classrooms = await AcademyService.getClassroom();
      classrooms.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

      final tabs = ['All', ...classrooms.map((c) => c.name ?? '').where((name) => name.isNotEmpty)];

      _tabController = TabController(length: tabs.length, vsync: this);
      _tabController!.addListener(() {
        if (!_tabController!.indexIsChanging) {
          final selectedTabName = tabs[_tabController!.index];
          controller.updateClassFilter(selectedTabName == AppHelper.translate("all_classes") ? 'Semua Kelas' : selectedTabName);
        }
      });

      if (mounted) {
        setState(() {
          _classTabs = tabs;
          _isTabsLoaded = true;
        });
      }
    } catch (e) {
      debugPrint("Error loading classroom tabs: $e");
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _tabController?.dispose();
    _isFabVisible.dispose();
    Get.delete<InstitutionAttendanceReportController>();
    super.dispose();
  }

  Future<void> _showDateRangePicker() async {
    final initial =
        controller.selectedDateRange.value ??
        drp.DateRange(
          DateTime.now(),
          DateTime.now(),
        );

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

    if (picked != null) controller.updateDateRange(picked);
  }

  String _formatDateRange(DateRange? range) {
    if (range == null) return "Select Date";
    return "${DateFormat('d MMM').format(range.start)} - ${DateFormat('d MMM yyyy').format(range.end)}";
  }

  void _showSessionsBottomSheet() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 16, bottom: 24),
                  decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppHelper.translate("attendance_sheets"),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: theme.colorScheme.onSurface),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(ctx),
                      borderRadius: BorderRadius.circular(20),
                      child: Icon(Remix.close_circle_fill, color: theme.disabledColor, size: 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  itemCount: controller.summarizedSessions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final s = controller.summarizedSessions[index];
                    final stats = s['stats'] as Map<String, dynamic>;
                    final slotStats = s['slot_stats'] as Map<String, dynamic>;
                    final isEvent = s['type'] == 'event';

                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(color: isEvent ? _infoSoft.withOpacity(0.1) : _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                                child: Icon(isEvent ? Remix.calendar_event_line : Remix.calendar_check_line, size: 16, color: isEvent ? _infoSoft : _primarySoft),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s['title'], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                    const SizedBox(height: 2),
                                    Text(s['date'], style: TextStyle(color: theme.disabledColor, fontSize: 11)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // GLOBAL STATS
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 50,
                                child: Text(
                                  AppHelper.translate("global_label"),
                                  style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.bold),
                                ),
                              ),
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    if (stats['present'] > 0) _buildMicroBadge("Hadir", stats['present'], _successSoft),
                                    if (stats['early'] > 0) _buildMicroBadge("Cepat", stats['early'], _primarySoft),
                                    if (stats['late'] > 0) _buildMicroBadge("Telat", stats['late'], _warningSoft),
                                    if (stats['late_and_early'] > 0) _buildMicroBadge("T&C", stats['late_and_early'], _lateEarlySoft),
                                    if (stats['permission'] > 0) _buildMicroBadge("Izin", stats['permission'], _infoSoft),
                                    if (stats['sick'] > 0) _buildMicroBadge("Sakit", stats['sick'], Colors.amber),
                                    if (stats['absent'] > 0) _buildMicroBadge("Alpa", stats['absent'], _dangerSoft),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          // SLOT STATS
                          if (slotStats['present'] > 0 || slotStats['sick'] > 0 || slotStats['permission'] > 0 || slotStats['absent'] > 0) ...[
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 50,
                                  child: Text(
                                    AppHelper.translate("slot_label"),
                                    style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                Expanded(
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      if (slotStats['present'] > 0) _buildMicroBadge("Slot Hadir", slotStats['present'], _successSoft),
                                      if (slotStats['permission'] > 0) _buildMicroBadge("Slot Izin", slotStats['permission'], _infoSoft),
                                      if (slotStats['sick'] > 0) _buildMicroBadge("Slot Sakit", slotStats['sick'], Colors.amber),
                                      if (slotStats['absent'] > 0) _buildMicroBadge("Slot Alpa", slotStats['absent'], _dangerSoft),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: (isMobile)
          ? ValueListenableBuilder<bool>(
              valueListenable: _isFabVisible,
              builder: (context, isVisible, child) {
                return AnimatedSlide(
                  offset: isVisible ? Offset.zero : const Offset(0, 2.5),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 20.0),
                    child: Obx(
                      () => controller.isExporting.value
                          ? FloatingActionButton(
                              onPressed: null,
                              backgroundColor: _successSoft,
                              child: const LoadingAnimationWidget(),
                            )
                          : FloatingActionButton(
                              onPressed: () => controller.exportToExcel(),
                              backgroundColor: _successSoft,
                              foregroundColor: Colors.white,
                              elevation: 4,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                              child: const Icon(Remix.file_excel_2_line, size: 20),
                            ),
                    ),
                  ),
                );
              },
            )
          : null,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: isMobile ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, -2))],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: NotificationListener<UserScrollNotification>(
              onNotification: (notification) {
                if (notification.direction == ScrollDirection.reverse) {
                  if (_isFabVisible.value) _isFabVisible.value = false;
                } else if (notification.direction == ScrollDirection.forward) {
                  if (!_isFabVisible.value) _isFabVisible.value = true;
                }
                return false;
              },
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 16, isMobile ? 16 : 24, 16),
                      child: Column(
                        children: [
                          isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
                          const SizedBox(height: 24),
                          // --- PANEL STATISTIK (DENGAN TOGGLE MODE) ---
                          _buildGlobalStatsGrid(isMobile),
                        ],
                      ),
                    ),
                  ),

                  if (_isTabsLoaded && _classTabs.isNotEmpty)
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _StickyHeaderDelegate(
                        height: 48.0,
                        child: ClipRRect(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                            child: Container(
                              color: theme.cardColor.withOpacity(0.9),
                              width: double.infinity,
                              child: _buildClassTabBar(),
                            ),
                          ),
                        ),
                      ),
                    ),

                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 16, isMobile ? 16 : 24, 16),
                      child: _buildActiveRangeIndicator(),
                    ),
                  ),

                  _buildStudentList(isMobile),
                  SliverToBoxAdapter(child: SizedBox(height: isMobile ? 80 : 40)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // HEADERS WITH FLOATING MOBILE SEARCH BAR
  // ==========================================
  Widget _buildDesktopHeader() {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("attendance_report_label"),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 4),
              Text(AppHelper.translate("monitor_export_attendance"), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Row(
          children: [
            _buildSearchField(),
            const SizedBox(width: 8),
            _buildHeaderIconButton(icon: Remix.calendar_line, onTap: _showDateRangePicker, tooltip: AppHelper.translate("filter_date")),
            const SizedBox(width: 8),
            _buildHeaderIconButton(icon: Remix.file_list_3_line, onTap: _showSessionsBottomSheet, tooltip: AppHelper.translate("attendance_sheets")),
            const SizedBox(width: 8),
            _buildExportButton(isMobile: false),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileHeader() {
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;

    return SizedBox(
      height: 42,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  AppHelper.translate("attendance_report_label"),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                ),
              ),
              Row(
                children: [
                  _buildHeaderIconButton(icon: Remix.search_line, onTap: () => _isSearchExpanded.value = true),
                  const SizedBox(width: 6),
                  _buildHeaderIconButton(icon: Remix.calendar_line, onTap: _showDateRangePicker),
                  const SizedBox(width: 6),
                  _buildHeaderIconButton(icon: Remix.file_list_3_line, onTap: _showSessionsBottomSheet),
                ],
              ),
            ],
          ),
          Obx(() {
            final isExpanded = _isSearchExpanded.value;
            return AnimatedPositioned(
              duration: const Duration(milliseconds: 300),
              curve: Curves.fastOutSlowIn,
              top: -4,
              bottom: -4,
              left: isExpanded ? -4 : screenWidth,
              right: isExpanded ? -4 : -screenWidth,
              child: Container(
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.primaryColor.withOpacity(0.2)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Icon(Remix.search_line, size: 16, color: theme.primaryColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: IgnorePointer(
                        ignoring: !isExpanded,
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (val) => controller.searchQuery.value = val,
                          decoration: InputDecoration(
                            hintText: "Search student here...",
                            border: InputBorder.none,
                            isDense: true,
                            hintStyle: TextStyle(fontSize: 12, color: theme.disabledColor),
                          ),
                          style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                        ),
                      ),
                    ),
                    if (_searchCtrl.text.isNotEmpty)
                      InkWell(
                        onTap: () {
                          _searchCtrl.clear();
                          controller.searchQuery.value = '';
                        },
                        child: Icon(Remix.close_circle_fill, size: 16, color: theme.disabledColor),
                      ),
                    const SizedBox(width: 12),
                    InkWell(
                      onTap: () {
                        _isSearchExpanded.value = false;
                        FocusScope.of(context).unfocus();
                      },
                      child: Text(
                        AppHelper.translate("cancel"),
                        style: TextStyle(color: theme.primaryColor, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildClassTabBar() {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.06), width: 1.5)),
      ),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        labelColor: theme.primaryColor,
        unselectedLabelColor: theme.disabledColor,
        indicatorColor: theme.primaryColor,
        indicatorWeight: 2.5,
        dividerColor: Colors.transparent,
        physics: const BouncingScrollPhysics(),
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        tabs: _classTabs.map((className) => Tab(text: className)).toList(),
      ),
    );
  }

  Widget _buildSearchField() {
    final theme = Theme.of(context);
    return SizedBox(
      width: 200,
      height: 36,
      child: TextField(
        controller: _searchCtrl,
        onChanged: (val) => controller.searchQuery.value = val,
        style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 12),
        decoration:
            AppDecoration.customInputDecoration(
              context,
              hintText: "Search student...",
              prefixIcon: Icon(Remix.search_line, color: theme.disabledColor, size: 15),
              borderRadius: 10,
            ).copyWith(
              isDense: true,
              suffixIcon: Obx(
                () => controller.searchQuery.value.isNotEmpty
                    ? IconButton(
                        iconSize: 14,
                        splashRadius: 18,
                        onPressed: () {
                          _searchCtrl.clear();
                          controller.searchQuery.value = '';
                        },
                        icon: Icon(Remix.close_circle_fill, color: theme.disabledColor),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
      ),
    );
  }

  Widget _buildHeaderIconButton({required IconData icon, required VoidCallback onTap, String? tooltip}) {
    final theme = Theme.of(context);
    Widget btn = Container(
      height: 36,
      width: 36,
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.6),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: IconButton(
        onPressed: onTap,
        icon: Icon(icon, color: theme.colorScheme.onSurface.withOpacity(0.8), size: 16),
        splashRadius: 20,
        padding: EdgeInsets.zero,
      ),
    );

    return tooltip != null ? Tooltip(message: tooltip, child: btn) : btn;
  }

  Widget _buildExportButton({required bool isMobile}) {
    return Obx(
      () => controller.isExporting.value
          ? const SizedBox(
              height: 36,
              width: 36,
              child: Padding(padding: EdgeInsets.all(8.0), child: LoadingAnimationWidget()),
            )
          : SizedBox(
              height: 36,
              child: DynamicButton(
                onTap: () => controller.exportToExcel(),
                backgroundColor: _successSoft,
                borderRadius: BorderRadius.circular(10),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                builder: (_) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Remix.file_excel_2_line, color: Colors.white, size: 16),
                    if (!isMobile) ...[
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate("export_label"),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildActiveRangeIndicator() {
    final theme = Theme.of(context);

    return Obx(() {
      final range = controller.selectedDateRange.value;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.4),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(Remix.time_line, size: 12, color: theme.disabledColor),
            const SizedBox(width: 6),
            Text(
              "Active Range: ${_formatDateRange(range)}",
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: theme.disabledColor.withOpacity(0.9)),
            ),
          ],
        ),
      );
    });
  }

  // ==========================================
  // GRID PANEL STATISTIK + TOGGLE TAB
  // ==========================================
  Widget _buildGlobalStatsGrid(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // -> TOGGLE SWITCH
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _borderColor),
          ),
          child: Obx(
            () => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildToggleTab(AppHelper.translate("global_daily"), false),
                _buildToggleTab("Per-Slot Mapel", true),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // -> GRID CONTENT
        LayoutBuilder(
          builder: (context, constraints) {
            if (isMobile) {
              return Obx(
                () => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: _isSlotMode.value
                        ? [
                            _buildStatBox(110, "Slot Hadir", controller.totalSlotPresent.value, _successSoft, Remix.check_line, 'slot_present'),
                            const SizedBox(width: 10),
                            _buildStatBox(110, "Slot Izin", controller.totalSlotPermission.value, _infoSoft, Remix.file_paper_2_line, 'slot_permission'),
                            const SizedBox(width: 10),
                            _buildStatBox(110, "Slot Sakit", controller.totalSlotSick.value, Colors.amber, Remix.stethoscope_line, 'slot_sick'),
                            const SizedBox(width: 10),
                            _buildStatBox(110, "Slot Alpa", controller.totalSlotAbsent.value, _dangerSoft, Remix.close_line, 'slot_absent'),
                          ]
                        : [
                            _buildStatBox(110, "Present", controller.totalPresent.value, _successSoft, Remix.check_line, 'present'),
                            const SizedBox(width: 10),
                            _buildStatBox(110, "Early", controller.totalEarly.value, _primarySoft, Remix.timer_flash_line, 'early'),
                            const SizedBox(width: 10),
                            _buildStatBox(110, "Late", controller.totalLate.value, _warningSoft, Remix.time_line, 'late'),
                            const SizedBox(width: 10),
                            _buildStatBox(110, "Late & Early", controller.totalLateAndEarly.value, _lateEarlySoft, Remix.history_line, 'late_and_early'),
                            const SizedBox(width: 10),
                            _buildStatBox(110, "Permit", controller.totalPermission.value, _infoSoft, Remix.file_paper_2_line, 'permission'),
                            const SizedBox(width: 10),
                            _buildStatBox(110, "Sick", controller.totalSick.value, Colors.amber, Remix.stethoscope_line, 'sick'),
                            const SizedBox(width: 10),
                            _buildStatBox(110, "Absent", controller.totalAbsent.value, _dangerSoft, Remix.close_line, 'absent'),
                          ],
                  ),
                ),
              );
            }

            final double spacing = 10.0;
            return Obx(() {
              if (_isSlotMode.value) {
                final int crossAxisCount = 4;
                final width = (constraints.maxWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    _buildStatBox(width, "Slot Hadir", controller.totalSlotPresent.value, _successSoft, Remix.check_line, 'slot_present'),
                    _buildStatBox(width, "Slot Izin", controller.totalSlotPermission.value, _infoSoft, Remix.file_paper_2_line, 'slot_permission'),
                    _buildStatBox(width, "Slot Sakit", controller.totalSlotSick.value, Colors.amber, Remix.stethoscope_line, 'slot_sick'),
                    _buildStatBox(width, "Slot Alpa", controller.totalSlotAbsent.value, _dangerSoft, Remix.close_line, 'slot_absent'),
                  ],
                );
              } else {
                final int crossAxisCount = 7;
                final width = (constraints.maxWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    _buildStatBox(width, "Present", controller.totalPresent.value, _successSoft, Remix.check_line, 'present'),
                    _buildStatBox(width, "Early", controller.totalEarly.value, _primarySoft, Remix.timer_flash_line, 'early'),
                    _buildStatBox(width, "Late", controller.totalLate.value, _warningSoft, Remix.time_line, 'late'),
                    _buildStatBox(width, "Telat & Cepat", controller.totalLateAndEarly.value, _lateEarlySoft, Remix.history_line, 'late_and_early'),
                    _buildStatBox(width, "Permit", controller.totalPermission.value, _infoSoft, Remix.file_paper_2_line, 'permission'),
                    _buildStatBox(width, "Sick", controller.totalSick.value, Colors.amber, Remix.stethoscope_line, 'sick'),
                    _buildStatBox(width, "Absent", controller.totalAbsent.value, _dangerSoft, Remix.close_line, 'absent'),
                  ],
                );
              }
            });
          },
        ),
      ],
    );
  }

  Widget _buildToggleTab(String title, bool isSlotTab) {
    final isActive = _isSlotMode.value == isSlotTab;
    return GestureDetector(
      onTap: () {
        _isSlotMode.value = isSlotTab;
        // Bersihkan filter ketika berpindah mode agar UX rapi
        controller.activeFilters.clear();
        controller.applyFilters();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? _primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
            color: isActive ? Colors.white : Theme.of(context).disabledColor,
          ),
        ),
      ),
    );
  }

  Widget _buildStatBox(double width, String label, int value, Color color, IconData icon, String filterKey) {
    final theme = Theme.of(context);

    return Obx(() {
      final isSelected = controller.activeFilters.contains(filterKey);

      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => controller.toggleFilter(filterKey),
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: width,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isSelected ? color.withOpacity(0.08) : color.withOpacity(0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: isSelected ? color : color.withOpacity(0.08), width: isSelected ? 1.5 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value.toString(),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
                    ),
                    Icon(icon, size: 13, color: color.withOpacity(0.4)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(fontSize: 10, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600, color: isSelected ? color : theme.colorScheme.onSurface.withOpacity(0.5)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildStudentList(bool isMobile) {
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
      sliver: Obx(() {
        if (controller.isLoading.value) {
          return const SliverToBoxAdapter(
            child: Center(
              child: Padding(padding: EdgeInsets.all(40.0), child: LoadingAnimationWidget()),
            ),
          );
        }
        if (controller.filteredStudentDetails.isEmpty) {
          return SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(color: _primarySoft.withOpacity(0.05), shape: BoxShape.circle),
                      child: Icon(Remix.folder_user_line, size: 40, color: _primarySoft.withOpacity(0.5)),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppHelper.translate("no_students_found_2"),
                      style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final entry = controller.filteredStudentDetails[index];
              return _StudentCompactCard(
                student: entry.key,
                stats: entry.value,
                isMobile: isMobile,
                borderColor: _borderColor,
                primaryColor: _primarySoft,
                lateEarlyColor: _lateEarlySoft,
              );
            },
            childCount: controller.filteredStudentDetails.length,
          ),
        );
      }),
    );
  }

  static Widget _buildMicroBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: color),
          ),
          const SizedBox(width: 4),
          Text(
            count.toString(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// COMPACT STUDENT CARD WIDGET
// ============================================================================
class _StudentCompactCard extends StatefulWidget {
  final StudentAdmissionModel student;
  final StudentInstStats stats;
  final bool isMobile;
  final Color borderColor;
  final Color primaryColor;
  final Color lateEarlyColor;

  const _StudentCompactCard({
    required this.student,
    required this.stats,
    required this.isMobile,
    required this.borderColor,
    required this.primaryColor,
    required this.lateEarlyColor,
  });

  @override
  State<_StudentCompactCard> createState() => _StudentCompactCardState();
}

class _StudentCompactCardState extends State<_StudentCompactCard> {
  bool isHovered = false;

  void _showHistoryBottomSheet(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 16, bottom: 20),
                  decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: widget.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        widget.student.name?.isNotEmpty == true ? widget.student.name![0].toUpperCase() : '?',
                        style: TextStyle(color: widget.primaryColor, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.student.name ?? 'Unknown',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(widget.student.className ?? '-', style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(ctx),
                      borderRadius: BorderRadius.circular(20),
                      child: Icon(Remix.close_circle_fill, color: theme.disabledColor, size: 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // GLOBAL STATS IN BOTTOM SHEET
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 50,
                      child: Text(
                        AppHelper.translate("global_label"),
                        style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (widget.stats.present > 0) _buildCardMicroBadge("H", widget.stats.present, const Color(0xFF23C16B)),
                          if (widget.stats.early > 0) _buildCardMicroBadge("C", widget.stats.early, const Color(0xFF5B8DEF)),
                          if (widget.stats.late > 0) _buildCardMicroBadge("T", widget.stats.late, const Color(0xFFF6C23E)),
                          if (widget.stats.lateAndEarly > 0) _buildCardMicroBadge("T&C", widget.stats.lateAndEarly, widget.lateEarlyColor),
                          if (widget.stats.permit > 0) _buildCardMicroBadge("I", widget.stats.permit, const Color(0xFF8B5CF6)),
                          if (widget.stats.sick > 0) _buildCardMicroBadge("S", widget.stats.sick, Colors.amber),
                          if (widget.stats.absent > 0) _buildCardMicroBadge("A", widget.stats.absent, const Color(0xFFE56A63)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // SLOT STATS IN BOTTOM SHEET
              if (widget.stats.slotPresent > 0 || widget.stats.slotSick > 0 || widget.stats.slotPermit > 0 || widget.stats.slotAbsent > 0) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 50,
                        child: Text(
                          AppHelper.translate("slot_label"),
                          style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.bold),
                        ),
                      ),
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (widget.stats.slotPresent > 0) _buildCardMicroBadge("Slot H", widget.stats.slotPresent, const Color(0xFF23C16B)),
                            if (widget.stats.slotPermit > 0) _buildCardMicroBadge("Slot I", widget.stats.slotPermit, const Color(0xFF8B5CF6)),
                            if (widget.stats.slotSick > 0) _buildCardMicroBadge("Slot S", widget.stats.slotSick, Colors.amber),
                            if (widget.stats.slotAbsent > 0) _buildCardMicroBadge("Slot A", widget.stats.slotAbsent, const Color(0xFFE56A63)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              Divider(height: 32, color: theme.dividerColor.withOpacity(0.05)),
              Flexible(
                child: widget.stats.history.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        child: Center(
                          child: Text(AppHelper.translate("no_attendance_history"), style: TextStyle(color: theme.disabledColor, fontSize: 12)),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        itemCount: widget.stats.history.length,
                        itemBuilder: (context, index) => _buildHistoryRow(context, widget.stats.history[index]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardMicroBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
          ),
          const SizedBox(width: 4),
          Text(
            count.toString(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryRow(BuildContext context, SessionAttendanceDetail detail) {
    final theme = Theme.of(context);
    Color statusColor = const Color(0xFFE56A63);
    String statusText = "Alpa";

    if (detail.finalStatus == 'present') {
      statusColor = const Color(0xFF23C16B);
      statusText = "Hadir";
    } else if (detail.finalStatus == 'late') {
      statusColor = const Color(0xFFF6C23E);
      statusText = "Telat";
    } else if (detail.finalStatus == 'early') {
      statusColor = const Color(0xFF5B8DEF);
      statusText = "Cepat";
    } else if (detail.finalStatus == 'late_and_early') {
      statusColor = widget.lateEarlyColor;
      statusText = "T & C";
    } else if (detail.finalStatus == 'permission') {
      statusColor = const Color(0xFF8B5CF6);
      statusText = "Izin";
    } else if (detail.finalStatus == 'sick') {
      statusColor = Colors.amber;
      statusText = "Sakit";
    }

    final dateStr = DateFormat('dd MMM yyyy').format(detail.date);
    final inStr = detail.inTime != null ? DateFormat('HH:mm').format(detail.inTime!) : '--:--';
    final outStr = detail.outTime != null ? DateFormat('HH:mm').format(detail.outTime!) : '--:--';

    List<SlotAttendanceDetail> sortedSlots = [];
    if (detail.slots != null && detail.slots!.isNotEmpty) {
      sortedSlots = detail.slots!.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: widget.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(detail.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(
                      AppHelper.translate("attendance_in_out_format", args: [dateStr.toString(), inStr.toString(), outStr.toString()]),
                      style: TextStyle(fontSize: 11, color: theme.disabledColor),
                    ),
                    if (detail.notes != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          "📝 ${detail.notes}",
                          style: const TextStyle(fontSize: 10, color: Color(0xFF8B5CF6), fontWeight: FontWeight.w500),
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

          if (sortedSlots.isNotEmpty) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: theme.dividerColor.withOpacity(0.3)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: sortedSlots.map((slotDetail) {
                Color slotColor = theme.disabledColor;
                IconData slotIcon = Remix.subtract_line;
                bool isSet = true;

                if (slotDetail.status == 'present') {
                  slotColor = const Color(0xFF23C16B);
                  slotIcon = Remix.check_line;
                } else if (slotDetail.status == 'absent') {
                  slotColor = const Color(0xFFE56A63);
                  slotIcon = Remix.close_line;
                } else if (slotDetail.status == 'permission') {
                  slotColor = const Color(0xFF8B5CF6);
                  slotIcon = Remix.information_line;
                } else if (slotDetail.status == 'sick') {
                  slotColor = Colors.amber;
                  slotIcon = Remix.capsule_line;
                } else {
                  isSet = false;
                }

                final meta = detail.slotMetadata?[slotDetail.slotNumber.toString()];
                final subjName = meta?.subjectName ?? '-';

                return Opacity(
                  opacity: isSet ? 1.0 : 0.5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: isSet ? slotColor.withOpacity(0.08) : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: isSet ? slotColor.withOpacity(0.3) : widget.borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(slotIcon, size: 10, color: isSet ? slotColor : theme.disabledColor),
                        const SizedBox(width: 4),
                        Text(
                          "$subjName (Slot ${slotDetail.slotNumber})",
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: isSet ? slotColor : theme.disabledColor),
                        ),
                        if (slotDetail.isManualOverride) ...[
                          const SizedBox(width: 4),
                          Icon(Remix.edit_2_fill, size: 8, color: slotColor.withOpacity(0.8)),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return MouseRegion(
      onEnter: (_) => setState(() => isHovered = true),
      onExit: (_) => setState(() => isHovered = false),
      child: GestureDetector(
        onTap: () => _showHistoryBottomSheet(context),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: isHovered ? widget.primaryColor.withOpacity(0.3) : widget.borderColor),
            boxShadow: isHovered ? [BoxShadow(color: widget.primaryColor.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))] : [],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: widget.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                child: Text(
                  widget.student.name?.isNotEmpty == true ? widget.student.name![0].toUpperCase() : '?',
                  style: TextStyle(color: widget.primaryColor, fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.student.name ?? 'Unknown',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(widget.student.className ?? '-', style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                    const SizedBox(height: 8),

                    // DAFTAR BADGE GLOBAL
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (widget.stats.present > 0) _buildMicroBadge("H", widget.stats.present, const Color(0xFF23C16B)),
                        if (widget.stats.early > 0) _buildMicroBadge("C", widget.stats.early, const Color(0xFF5B8DEF)),
                        if (widget.stats.late > 0) _buildMicroBadge("T", widget.stats.late, const Color(0xFFF6C23E)),
                        if (widget.stats.lateAndEarly > 0) _buildMicroBadge("T&C", widget.stats.lateAndEarly, widget.lateEarlyColor),
                        if (widget.stats.permit > 0) _buildMicroBadge("I", widget.stats.permit, const Color(0xFF8B5CF6)),
                        if (widget.stats.sick > 0) _buildMicroBadge("S", widget.stats.sick, Colors.amber),
                        if (widget.stats.absent > 0) _buildMicroBadge("A", widget.stats.absent, const Color(0xFFE56A63)),
                      ],
                    ),

                    // DAFTAR BADGE SLOT (HANYA MUNCUL JIKA ADA)
                    if (widget.stats.slotPresent > 0 || widget.stats.slotSick > 0 || widget.stats.slotPermit > 0 || widget.stats.slotAbsent > 0) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (widget.stats.slotPresent > 0) _buildMicroBadge("Slot H", widget.stats.slotPresent, const Color(0xFF23C16B)),
                          if (widget.stats.slotPermit > 0) _buildMicroBadge("Slot I", widget.stats.slotPermit, const Color(0xFF8B5CF6)),
                          if (widget.stats.slotSick > 0) _buildMicroBadge("Slot S", widget.stats.slotSick, Colors.amber),
                          if (widget.stats.slotAbsent > 0) _buildMicroBadge("Slot A", widget.stats.slotAbsent, const Color(0xFFE56A63)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _PercentBadge(percent: widget.stats.percent),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMicroBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: color),
          ),
          const SizedBox(width: 4),
          Text(
            count.toString(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}

class _PercentBadge extends StatelessWidget {
  final double percent;
  const _PercentBadge({required this.percent});

  @override
  Widget build(BuildContext context) {
    Color c = percent >= 80 ? const Color(0xFF23C16B) : (percent >= 50 ? const Color(0xFFF6C23E) : const Color(0xFFE56A63));
    Color bg = percent >= 80 ? const Color(0xFF23C16B).withOpacity(0.1) : (percent >= 50 ? const Color(0xFFF6C23E).withOpacity(0.1) : const Color(0xFFE56A63).withOpacity(0.1));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(
        "${percent.toStringAsFixed(0)}%",
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: c),
      ),
    );
  }
}

// =============================================================================
// DELEGATE UNTUK NATIVE STICKY HEADER
// =============================================================================
class _StickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyHeaderDelegate({
    required this.child,
    this.height = 48.0,
  });

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(child: child);
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _StickyHeaderDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}
