// teacher_dashboard_screen.dart

import 'dart:async'; // Ditambahkan untuk Live Clock
import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../../../../../utils/services/app_service.dart';
import '../../announcement_tile_component.dart';
import 'package:intl/intl.dart';

// --- IMPORT BARU UNTUK FITUR ABSENSI ---
import '../../../institution_attendance/components/scanner_launcher_bottom_sheet.dart';
import '../components/teacher_today_attendance_overview_card.dart';

import '../controllers/teacher_dashboard_controller.dart';
import 'package:skulhub/models/activity/activity.dart';

// --- TAMBAHAN IMPORT UNTUK KEAMANAN WAKTU SEKOLAH ---
import 'package:skulhub/controller/institution_setting_controller.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final controller = Get.put(TeacherDashboardController());

  // Controller pengaturan sekolah untuk mengambil GMT
  final InstitutionSettingController _settingController = Get.find<InstitutionSettingController>();

  // --- QUICK MENU STATE ---
  List<QuickMenuItem> _activeMenuOrder = [];
  bool _isLoadingMenus = true;
  Duration _timeOffset = Duration.zero;

  // Master list of all available menus (Filtered for Teachers based on sidebar.dart)
  final List<QuickMenuItem> _masterMenuList = [
    QuickMenuItem(id: 'classroom', translationKey: 'classroom', icon: EvaIcons.inboxOutline, color: const Color(0xFF6A82FB), route: AppUrl.classroom),
    QuickMenuItem(id: 'community', translationKey: 'community', icon: EvaIcons.bookOpenOutline, color: const Color(0xFF11998e), route: AppUrl.community),
    QuickMenuItem(id: 'forum', translationKey: 'forum', icon: EvaIcons.messageSquareOutline, color: const Color(0xFFFF9966), route: AppUrl.forum),
    QuickMenuItem(id: 'online_exam', translationKey: 'online_exam', icon: EvaIcons.smartphoneOutline, color: const Color(0xFF8360c3), route: AppUrl.onlineExamEvent),
    QuickMenuItem(id: 'support', translationKey: 'support', icon: EvaIcons.questionMarkCircleOutline, color: const Color(0xFF2ebf91), route: AppUrl.support),

    // Academic / Attendance
    QuickMenuItem(id: 'teacher_attendance', translationKey: 'teacher_attendance', icon: EvaIcons.personDoneOutline, color: const Color(0xFFF2994A), route: AppUrl.teacherAttendance),
    QuickMenuItem(id: 'subject_attendance_teacher_report', translationKey: 'subject_attendance_teacher_report', icon: EvaIcons.bookOutline, color: const Color(0xFF2D9CDB), route: AppUrl.subjectAttendanceTeacherReport),
    QuickMenuItem(id: 'subject_attendance_student_report', translationKey: 'subject_attendance_student_report', icon: EvaIcons.fileTextOutline, color: const Color(0xFF9B51E0), route: AppUrl.subjectAttendanceStudentReport),
    QuickMenuItem(id: 'student_marks', translationKey: 'student_marks', icon: EvaIcons.awardOutline, color: const Color(0xFFFFA000), route: AppUrl.studentMarksManagement),

    // Management
    QuickMenuItem(id: 'master_management', translationKey: 'master_management', icon: EvaIcons.gridOutline, color: const Color(0xFF5B8DEF), route: AppUrl.masterManagement),
  ];

  // ====================================================================
  // GETTER WAKTU ABSOLUT SEKOLAH
  // ====================================================================
  DateTime get _trueSchoolTime {
    final trueNowUtc = DateTime.now().toUtc().add(_timeOffset);
    final int schoolGmtOffset = _settingController.schoolSetting.value?.gmtOffset ?? 7;
    final shifted = trueNowUtc.add(Duration(hours: schoolGmtOffset));
    return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour, shifted.minute, shifted.second);
  }

  @override
  void initState() {
    super.initState();
    _loadMenuOrder();
    _syncTimeOffset();
  }

  Future<void> _syncTimeOffset() async {
    try {
      // Ambil UTC dari server
      final internetTimeUtc = await AppService.getInternetTime(returnUtc: true);
      if (internetTimeUtc != null) {
        if (mounted) {
          setState(() {
            // Hitung selisih waktu
            _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
          });
        }
      }
    } catch (e) {
      debugPrint("Gagal sync waktu internet di teacher dashboard: $e");
    }
  }

  Future<void> _loadMenuOrder() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? savedIds = prefs.getStringList('teacher_quick_menu_order');

    if (savedIds != null && savedIds.isNotEmpty) {
      _activeMenuOrder = savedIds.map((id) => _masterMenuList.firstWhere((item) => item.id == id, orElse: () => _masterMenuList.first)).toSet().toList();

      for (var item in _masterMenuList) {
        if (!_activeMenuOrder.any((active) => active.id == item.id)) {
          _activeMenuOrder.add(item);
        }
      }
    } else {
      _activeMenuOrder = List.from(_masterMenuList);
    }

    if (mounted) {
      setState(() {
        _isLoadingMenus = false;
      });
    }
  }

  Future<void> _saveMenuOrder() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String> idsToSave = _activeMenuOrder.map((item) => item.id).toList();
    await prefs.setStringList('teacher_quick_menu_order', idsToSave);
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<TeacherDashboardController>();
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
          // MobileSliverAppbar(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. LIVE CLOCK & CONDITIONAL SCANNER
                  _buildOperationalHeader(context),
                  const SizedBox(height: 24),

                  // 2. TODAY ATTENDANCE OVERVIEW (Versi Guru)
                  const TeacherTodayAttendanceOverviewCard(),
                  const SizedBox(height: 24),

                  _buildSummaryGrid(crossAxisCount: 2),
                  const SizedBox(height: 30),
                  AnnouncementTilePage(),
                  const SizedBox(height: kSpacing),
                  _buildQuickMenuGrid(context),
                  const SizedBox(height: kSpacing),
                  _buildActiveActivitiesSection(),
                  const SizedBox(height: kSpacing),
                  _buildTimelineSection(),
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
    return Column(
      children: [
        //const MobileAppbar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpacing * 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildOperationalHeader(context),
                const SizedBox(height: 24),
                const TeacherTodayAttendanceOverviewCard(),
                const SizedBox(height: 24),

                _buildSummaryGrid(crossAxisCount: 4),
                const SizedBox(height: 30),
                AnnouncementTilePage(),
                const SizedBox(height: kSpacing * 2),
                _buildQuickMenuGrid(context),
                const SizedBox(height: kSpacing * 2),

                _buildActiveActivitiesSection(),
                const SizedBox(height: kSpacing * 2),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 4, child: _buildTimelineSection()),
                    const SizedBox(width: kSpacing * 2),
                    Expanded(flex: 3, child: _buildCalendarSection()),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _desktopBuilder() {
    return Column(
      children: [
        //const DesktopAppBar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpacing * 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildOperationalHeader(context),
                const SizedBox(height: 24),
                const TeacherTodayAttendanceOverviewCard(),
                const SizedBox(height: 24),

                _buildSummaryGrid(crossAxisCount: 4),
                const SizedBox(height: 40),
                AnnouncementTilePage(),
                const SizedBox(height: kSpacing * 2),
                _buildQuickMenuGrid(context),
                const SizedBox(height: kSpacing * 2),

                _buildActiveActivitiesSection(),
                const SizedBox(height: kSpacing * 2),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 4, child: _buildTimelineSection()),
                    const SizedBox(width: kSpacing * 2),
                    Expanded(flex: 3, child: _buildCalendarSection()),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ====================================================================
  // --- KOMPONEN: OPERATIONAL HEADER (LIVE CLOCK + SCANNER BERSYARAT) ---
  // ====================================================================
  Widget _buildOperationalHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Theme.of(context).primaryColor, Theme.of(context).primaryColor.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).primaryColor.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ResponsiveBuilder(
        mobileBuilder: (context, constraints) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildLiveClockContent(),

              // --- KONDISI: TAMPILKAN TOMBOL HANYA JIKA GURU ADALAH PETUGAS ABSENSI ---
              Obx(() {
                if (controller.userController.isAttendanceOfficer) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: _buildScannerLauncherButton(isExpanded: true),
                  );
                }
                return const SizedBox.shrink(); // Sembunyikan jika bukan petugas
              }),
            ],
          );
        },
        tabletBuilder: (context, constraints) => _buildOperationalHeaderDesktop(),
        desktopBuilder: (context, constraints) => _buildOperationalHeaderDesktop(),
      ),
    );
  }

  Widget _buildOperationalHeaderDesktop() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildLiveClockContent(),

        // --- KONDISI PADA DESKTOP ---
        Obx(() {
          if (controller.userController.isAttendanceOfficer) {
            return _buildScannerLauncherButton(isExpanded: false);
          }
          return const SizedBox.shrink();
        }),
      ],
    );
  }

  Widget _buildLiveClockContent() {
    return StreamBuilder(
      stream: Stream.periodic(const Duration(seconds: 1)),
      builder: (context, snapshot) {
        // PENTING: Gunakan Waktu Sekolah, bukan UTC.toLocal()
        final timeNow = _trueSchoolTime;

        final timeString = DateFormat('HH:mm:ss').format(timeNow);
        final dateString = DateFormat('EEEE, dd MMMM yyyy').format(timeNow);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    "WAKTU SISTEM",
                    style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.0),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              timeString,
              style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 2.0, height: 1.0),
            ),
            const SizedBox(height: 6),
            Text(
              dateString,
              style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 13, fontWeight: FontWeight.w500, letterSpacing: 0.5),
            ),
          ],
        );
      },
    );
  }

  Widget _buildScannerLauncherButton({required bool isExpanded}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          ScannerLauncher.showOptions(context);
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: isExpanded ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              const Text(
                "Buka Scanner",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  letterSpacing: 0.5,
                ),
              ),
              if (!isExpanded) ...[
                const SizedBox(width: 12),
                const Icon(EvaIcons.arrowIosForwardOutline, color: Colors.white, size: 16),
              ],
            ],
          ),
        ),
      ),
    );
  }
  // ====================================================================

  // --- Quick Menu Components ---
  Widget _buildQuickMenuGrid(BuildContext context) {
    if (_isLoadingMenus) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        bool isDesktop = ResponsiveBuilder.isDesktop(context);
        bool isTablet = ResponsiveBuilder.isTablet(context);
        bool isMobile = ResponsiveBuilder.isMobile(context);

        int limit = isDesktop ? 5 : (isTablet ? 7 : 8);
        int crossAxisCount = isDesktop ? 6 : (isTablet ? 4 : 3);
        double gridSpacing = isMobile ? 8.0 : 12.0;

        double totalSpacing = gridSpacing * (crossAxisCount - 1);
        double itemWidth = (constraints.maxWidth - totalSpacing) / crossAxisCount;

        List<QuickMenuItem> displayMenus = _activeMenuOrder.take(limit).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('quick_menu').toTitleCase(),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: isMobile ? 10 : 15),
            Wrap(
              spacing: gridSpacing,
              runSpacing: gridSpacing,
              children: [
                ...displayMenus.map(
                  (item) => _buildMenuCard(
                    title: AppHelper.translate(item.translationKey).toTitleCase(),
                    icon: item.icon,
                    color: item.color,
                    width: itemWidth,
                    onTap: () => context.go(item.route),
                  ),
                ),
                _buildMenuCard(
                  title: AppHelper.translate("more").toTitleCase(),
                  icon: EvaIcons.gridOutline,
                  color: Theme.of(context).iconTheme.color?.withOpacity(0.5) ?? Colors.grey.shade500,
                  width: itemWidth,
                  onTap: () => _showMoreMenuBottomSheet(context),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildMenuCard({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    double? width,
  }) {
    bool isMobile = ResponsiveBuilder.isMobile(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          padding: EdgeInsets.symmetric(vertical: isMobile ? 12 : 16, horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: color,
                size: isMobile ? 26 : 32,
              ),
              SizedBox(height: isMobile ? 8 : 12),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: isMobile ? 10 : 12,
                  height: 1.2,
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMoreMenuBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return _MoreMenuSheet(
          menus: _activeMenuOrder,
          onReorder: (oldIndex, newIndex) {
            setState(() {
              if (newIndex > oldIndex) newIndex -= 1;
              final item = _activeMenuOrder.removeAt(oldIndex);
              _activeMenuOrder.insert(newIndex, item);
              _saveMenuOrder();
            });
          },
          onMenuTap: (route) {
            Navigator.pop(context);
            context.go(route);
          },
        );
      },
    );
  }

  // --- Components ---

  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final selectedDate = controller.selectedDate.value;
      final dayName = DateFormat('EEE', 'en_US').format(selectedDate);

      final stats = [
        _StatData(
          '${AppHelper.translate('sessions')} $dayName',
          controller.totalClassesSelectedDay.value.toString(),
          EvaIcons.bellOutline,
          const Color(0xFFD6DFFF),
          const Color(0xFF6A82FB),
        ),
        _StatData(
          AppHelper.translate('remaining'),
          controller.pendingClassesSelectedDay.value.toString(),
          EvaIcons.clockOutline,
          const Color(0xFFC7F0E6),
          const Color(0xFF1CB59C),
        ),
        _StatData(
          AppHelper.translate('my_subjects'),
          controller.totalSubjects.value.toString(),
          EvaIcons.bookOpenOutline,
          const Color(0xFFFFD6E0),
          const Color(0xFFF05A7E),
        ),
        _StatData(
          AppHelper.translate('classrooms'),
          controller.totalClassrooms.value.toString(),
          EvaIcons.gridOutline,
          const Color(0xFFFFE8B3),
          const Color(0xFFF59E0B),
        ),
      ];

      return LayoutBuilder(
        builder: (context, constraints) {
          double width = (constraints.maxWidth - (kSpacing * (crossAxisCount - 1))) / crossAxisCount;
          double itemWidth = (width > 120) ? width : constraints.maxWidth;

          return Wrap(
            spacing: kSpacing,
            runSpacing: kSpacing,
            children: stats.map((stat) {
              return Container(
                width: itemWidth,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: stat.backgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: stat.accentColor.withOpacity(0.4),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(stat.icon, color: stat.accentColor, size: 22),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: stat.accentColor.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            AppHelper.translate('active'),
                            style: TextStyle(color: stat.accentColor, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      stat.value,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: stat.accentColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      stat.title,
                      style: TextStyle(
                        color: stat.accentColor.withOpacity(0.8),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            }).toList(),
          );
        },
      );
    });
  }

  // --- Timeline Section ---
  Widget _buildTimelineSection() {
    return Container(
      height: 550,
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final dateString = DateFormat('EEE, dd MMM yyyy').format(controller.selectedDate.value);
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(AppHelper.translate('my_schedule'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                TextButton.icon(
                  icon: const Icon(EvaIcons.calendarOutline, size: 16),
                  label: Text(
                    dateString,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () => _pickDate(context),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            );
          }),

          const SizedBox(height: 15),

          Expanded(
            child: Obx(() {
              if ((controller.isLoading.value && controller.scheduleSlots.isEmpty) || controller.updatingDate.value) {
                return const LoadingAnimationWidget();
              }
              if (controller.scheduleSlots.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Symbols.coffee_rounded, size: 48, color: Colors.grey.shade300),
                      const SizedBox(height: 10),
                      Text(AppHelper.translate('no_classes'), style: TextStyle(color: Colors.grey.shade500)),
                    ],
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.only(top: 5, bottom: 20),
                itemCount: controller.scheduleSlots.length,
                itemBuilder: (context, index) {
                  final slot = controller.scheduleSlots[index];
                  final isLast = index == controller.scheduleSlots.length - 1;
                  return _buildTimelineItem(slot, isLast);
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      controller.updateSelectedDate(picked);
    }
  }

  Widget _buildTimelineItem(TeacherScheduleSlotData slot, bool isLast) {
    Color accentColor;
    Color badgeBgColor;
    Color badgeTextColor;
    String statusText;
    IconData statusIcon;

    if (slot.status == ScheduleStatus.inProgress) {
      accentColor = const Color(0xFF00B4DB);
      badgeBgColor = const Color(0xFFE1F5FE);
      badgeTextColor = const Color(0xFF0288D1);
      statusText = AppHelper.translate('happening_now');
      statusIcon = EvaIcons.radioButtonOn;
    } else if (slot.isAttendanceTaken) {
      accentColor = const Color(0xFF00C853);
      badgeBgColor = const Color(0xFFE8F5E9);
      badgeTextColor = const Color(0xFF2E7D32);
      statusText = AppHelper.translate('attendance_submitted');
      statusIcon = EvaIcons.checkmarkCircle2;
    } else if (slot.status == ScheduleStatus.passed && !slot.isAttendanceTaken) {
      accentColor = const Color(0xFFFF9800);
      badgeBgColor = const Color(0xFFFFF3E0);
      badgeTextColor = const Color(0xFFEF6C00);
      statusText = AppHelper.translate('attendance_missing');
      statusIcon = EvaIcons.alertTriangleOutline;
    } else {
      accentColor = const Color(0xFF9E9E9E);
      badgeBgColor = const Color(0xFFF5F5F5);
      badgeTextColor = const Color(0xFF616161);
      statusText = AppHelper.translate('upcoming');
      statusIcon = EvaIcons.clockOutline;
    }

    final double cardOpacity = (slot.status == ScheduleStatus.passed && slot.isAttendanceTaken) ? 0.8 : 1.0;

    return IntrinsicHeight(
      child: Opacity(
        opacity: cardOpacity,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 70,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    slot.timeRange.startTime.format(context),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: slot.status == ScheduleStatus.inProgress ? accentColor : Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                  Text(
                    slot.timeRange.endTime.format(context),
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 2),
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(
                      color: slot.status == ScheduleStatus.inProgress ? accentColor : Colors.grey.shade300,
                      width: slot.status == ScheduleStatus.inProgress ? 3 : 2,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: Colors.grey.shade200,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20.0),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.withOpacity(0.15)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Container(width: 4, color: accentColor),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  slot.subjectName,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(EvaIcons.mapOutline, size: 14, color: Colors.grey.shade500),
                                    const SizedBox(width: 4),
                                    Text(
                                      slot.classroomName,
                                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: badgeBgColor,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(statusIcon, size: 14, color: badgeTextColor),
                                      const SizedBox(width: 6),
                                      Text(
                                        statusText.toUpperCase(),
                                        style: TextStyle(
                                          color: badgeTextColor,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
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
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveActivitiesSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('active_quizzes_tasks'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Icon(EvaIcons.listOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          Obx(() {
            if (controller.isLoading.value && controller.activeActivities.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(20.0),
                  child: LoadingAnimationWidget(),
                ),
              );
            }
            if (controller.activeActivities.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Text(
                    AppHelper.translate('no_active_activities'),
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ),
              );
            }
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Row(
                spacing: kSpacing,
                children: controller.activeActivities.map((activity) => _buildActivityInsightCard(activity)).toList(),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildActivityInsightCard(TeacherActivityInsight activity) {
    final isQuiz = activity.type == ActivityType.quiz;
    final LinearGradient typeGradient = isQuiz ? const LinearGradient(colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)]) : const LinearGradient(colors: [Color(0xFF00B4DB), Color(0xFF0083B0)]);

    final Color typeColor = isQuiz ? const Color(0xFF4A00E0) : const Color(0xFF0083B0);
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;

    Color statusColor = Colors.grey.shade600;
    String statusText = AppHelper.translate('due_date_arg', args: [DateFormat('MMM dd').format(activity.dueDate)]);

    if (activity.status == ActivityDueStatus.dueToday) {
      statusColor = const Color(0xFFFC5C7D);
      statusText = AppHelper.translate('due_today_arg', args: [DateFormat.Hm().format(activity.dueDate)]);
    } else if (activity.status == ActivityDueStatus.nearDue) {
      statusColor = const Color(0xFFFF9966);
    }

    double cardWidth = ResponsiveBuilder.isDesktop(context) ? (MediaQuery.of(context).size.width * 0.9 - kSpacing * 10) / 4 : (ResponsiveBuilder.isTablet(context) ? (MediaQuery.of(context).size.width * 0.9 - kSpacing * 10) / 2 : MediaQuery.of(context).size.width * 0.9 - kSpacing * 6);

    return InkWell(
      splashColor: Colors.transparent,
      hoverColor: Colors.transparent,
      onTap: () => context.push('${AppUrl.classroom}/${activity.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.activityId}'),
      child: Container(
        width: cardWidth,
        constraints: BoxConstraints(minWidth: 150, maxWidth: cardWidth),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: typeColor.withOpacity(0.1),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
          border: Border.all(color: Colors.grey.withOpacity(0.1)),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: typeGradient,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [BoxShadow(color: typeColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
                      ),
                      child: Icon(typeIcon, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Activity.activityTypeString(activity.type)?.toUpperCase() ?? AppHelper.translate('activity_fallback'),
                            style: TextStyle(color: typeColor, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            statusText,
                            style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  activity.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(EvaIcons.bookOpenOutline, size: 14, color: Colors.grey.shade500),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Obx(
                        () => Text(
                          '${activity.classroomName} • ${activity.subjectName.value}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Obx(() {
                  final isLoadingCounts = !activity.isCountsLoaded;
                  final double percentage = activity.progress;
                  LinearGradient progressGradient;
                  if (percentage < 0.3) {
                    progressGradient = const LinearGradient(colors: [Color(0xFFFF5F6D), Color(0xFFFFC371)]);
                  } else if (percentage < 0.7) {
                    progressGradient = const LinearGradient(colors: [Color(0xFFF2994A), Color(0xFFF2C94C)]);
                  } else {
                    progressGradient = const LinearGradient(colors: [Color(0xFF11998e), Color(0xFF38ef7d)]);
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppHelper.translate('submission_progress'),
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.w600),
                          ),
                          isLoadingCounts
                              ? SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.grey.shade300))
                              : RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: "${activity.submittedCount.value}",
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                                      ),
                                      TextSpan(
                                        text: "/${activity.totalStudents.value}",
                                        style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Stack(
                        children: [
                          Container(
                            height: 8,
                            width: double.infinity,
                            decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)),
                          ),
                          if (!isLoadingCounts)
                            LayoutBuilder(
                              builder: (context, constraints) {
                                return Container(
                                  height: 8,
                                  width: constraints.maxWidth * percentage,
                                  decoration: BoxDecoration(
                                    gradient: progressGradient,
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: [BoxShadow(color: progressGradient.colors.first.withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2))],
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                  );
                }),
              ],
            ),
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: activity.status == ActivityDueStatus.dueToday ? Colors.red : Colors.transparent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Calendar Section ---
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
              Text(AppHelper.translate('academic_calendar'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Icon(EvaIcons.calendarOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          CalendarComponent(),
        ],
      ),
    );
  }

  // --- Semi-Transparent Card Theme ---
  BoxDecoration _cardDecoration(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).cardColor.withOpacity(0.5),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1),
    );
  }
}

// --- DATA MODEL ---
class _StatData {
  final String title;
  final String value;
  final IconData icon;
  final Color backgroundColor;
  final Color accentColor;

  _StatData(this.title, this.value, this.icon, this.backgroundColor, this.accentColor);
}

class QuickMenuItem {
  final String id;
  final String translationKey;
  final IconData icon;
  final Color color;
  final String route;

  QuickMenuItem({
    required this.id,
    required this.translationKey,
    required this.icon,
    required this.color,
    required this.route,
  });
}

// --- BOTTOM SHEET WIDGET ---
class _MoreMenuSheet extends StatefulWidget {
  final List<QuickMenuItem> menus;
  final Function(int, int) onReorder;
  final Function(String) onMenuTap;

  const _MoreMenuSheet({required this.menus, required this.onReorder, required this.onMenuTap});

  @override
  State<_MoreMenuSheet> createState() => _MoreMenuSheetState();
}

class _MoreMenuSheetState extends State<_MoreMenuSheet> {
  bool isEditing = false;
  late List<QuickMenuItem> localMenus;

  @override
  void initState() {
    super.initState();
    localMenus = List.from(widget.menus);
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    bool isTablet = ResponsiveBuilder.isTablet(context);

    int limit = isDesktop ? 5 : (isTablet ? 7 : 8);

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate('all_menus'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              TextButton.icon(
                onPressed: () {
                  setState(() => isEditing = !isEditing);
                },
                icon: Icon(isEditing ? EvaIcons.checkmark : EvaIcons.editOutline),
                label: Text(isEditing ? AppHelper.translate('done') : AppHelper.translate('edit')),
                style: TextButton.styleFrom(
                  foregroundColor: isEditing ? Colors.green : Theme.of(context).primaryColor,
                ),
              ),
            ],
          ),
          if (isEditing)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                AppHelper.translate('drag_items_rearrange_arg', args: [limit.toString()]),
                style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color, fontSize: 12),
              ),
            ),
          Divider(color: Theme.of(context).dividerColor, thickness: 0.5, height: 24),
          Expanded(
            child: isEditing ? _buildReorderableList(limit) : _buildAllGrid(),
          ),
        ],
      ),
    );
  }

  Widget _buildAllGrid() {
    bool isMobile = ResponsiveBuilder.isMobile(context);
    return GridView.builder(
      padding: const EdgeInsets.only(top: 10),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isMobile ? 4 : 5,
        crossAxisSpacing: 8,
        mainAxisSpacing: 16,
        childAspectRatio: isMobile ? 1 : 1,
      ),
      itemCount: localMenus.length,
      itemBuilder: (context, index) {
        final item = localMenus[index];
        return InkWell(
          hoverColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: () => widget.onMenuTap(item.route),
          borderRadius: BorderRadius.circular(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Icon(item.icon, color: item.color, size: isMobile ? 26 : 30),
              const SizedBox(height: 8),
              Text(
                AppHelper.translate(item.translationKey).toTitleCase(),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: isMobile ? 10 : 11, height: 1.2),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReorderableList(int limit) {
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: localMenus.length,
      onReorder: (oldIndex, newIndex) {
        setState(() {
          if (newIndex > oldIndex) newIndex -= 1;
          final item = localMenus.removeAt(oldIndex);
          localMenus.insert(newIndex, item);
        });
        widget.onReorder(oldIndex, newIndex);
      },
      itemBuilder: (context, index) {
        final item = localMenus[index];
        final isInQuickMenu = index < limit;

        return Container(
          key: ValueKey(item.id),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5), width: 0.5)),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: item.color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(item.icon, color: item.color, size: 20),
            ),
            title: Text(AppHelper.translate(item.translationKey).toTitleCase(), style: const TextStyle(fontSize: 13)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isInQuickMenu)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Colors.green.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      AppHelper.translate('visible'),
                      style: const TextStyle(color: Colors.green, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                const SizedBox(width: 15),
                ReorderableDragStartListener(
                  index: index,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Icon(EvaIcons.menu, color: Theme.of(context).iconTheme.color?.withOpacity(0.4) ?? Colors.grey),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
