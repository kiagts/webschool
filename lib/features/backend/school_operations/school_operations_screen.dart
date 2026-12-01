// school_operations_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

// Screens
import 'package:skulhub/features/backend/schedule/views/schedule_management_screen.dart';
import 'package:skulhub/features/backend/learning_center/views/learning_center_management_screen.dart';

// import 'package:skulhub/features/backend/attendance/views/attendance_management_screen.dart';

class SchoolOperationsScreen extends StatefulWidget {
  const SchoolOperationsScreen({super.key});

  @override
  State<SchoolOperationsScreen> createState() => _SchoolOperationsScreenState();
}

class _SchoolOperationsScreenState extends State<SchoolOperationsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final List<String> _tabKeys = ['timetable', 'community', 'attendance'];

  // Pastel Color Palette Harmony matching PackageListPage
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _tableHeaderBg = const Color(0xFFF1F4F8);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabKeys.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent, // Fluid integration with BackendWrapper
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),

          // === HEADER ===
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _buildHeader(),
          ),
          const SizedBox(height: 20),

          // === MAIN CONTENT CARD ===
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.015),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Tab Bar as Card Header
                    _buildCardTabBar(),

                    // Tab Content Views
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10.5)),
                        child: TabBarView(
                          controller: _tabController,
                          children: _getViews(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("school_operations"),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          AppHelper.translate("manage_timetable_community_attendance"),
          style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
        ),
      ],
    );
  }

  Widget _buildCardTabBar() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: _tableHeaderBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(10.5)),
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorColor: _primarySoft,
        indicatorWeight: 3,
        dividerColor: Colors.transparent,
        labelColor: _primarySoft,
        unselectedLabelColor: Colors.grey.shade600,
        labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
        tabs: _tabKeys
            .map(
              (key) => Tab(
                height: 45,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(AppHelper.translate(key).toTitleCase()),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  List<Widget> _getViews() {
    return [
      const ScheduleManagementScreen(),
      const LearningCenterManagementScreen(),
      Container(
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.construction_rounded, size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate("attendance_module_coming_soon"),
              style: TextStyle(color: Colors.grey.shade400, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
      // const AttendanceManagementScreen(),
    ];
  }
}
