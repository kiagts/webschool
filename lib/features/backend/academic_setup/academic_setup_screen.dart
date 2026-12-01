import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

// Screens
import 'package:skulhub/features/backend/classroom/views/classroom_management_screen.dart';
import 'package:skulhub/features/backend/department/views/department_management_screen.dart';
import 'package:skulhub/features/backend/faculty/views/faculty_management_screen.dart';
import 'package:skulhub/features/backend/study_year/views/study_year_management_screen.dart';
import 'package:skulhub/features/backend/section/views/section_management_screen.dart';
import 'package:skulhub/features/backend/subject/views/subject_management_screen.dart';
import 'package:skulhub/features/backend/track_major/views/track_major_management_screen.dart';

class AcademicSetupScreen extends StatefulWidget {
  const AcademicSetupScreen({super.key});

  @override
  State<AcademicSetupScreen> createState() => _AcademicSetupScreenState();
}

class _AcademicSetupScreenState extends State<AcademicSetupScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final InstitutionSettingController _institutionController = Get.find<InstitutionSettingController>();

  List<String> get _tabKeys {
    final isUniversity = _institutionController.schoolSetting.value?.type == 'university';
    final baseTabs = ['major', 'study_year', 'section', 'classroom', 'subject'];
    return isUniversity ? ['faculty', 'department', ...baseTabs] : baseTabs;
  }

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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;

    return Scaffold(
      // Background transparan agar menyatu dengan background dari BackendWrapper
      backgroundColor: Colors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // === HEADER ===
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("academic_setup"),
                  style: TextStyle(
                    fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppHelper.translate("manage_academic_structures"),
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).disabledColor,
                  ),
                ),
              ],
            ),
          ),

          // === MAIN CONTENT CARD (TABS + VIEW) ===
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: primaryColor.withOpacity(0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTabBar(primaryColor, isDark),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      physics: const BouncingScrollPhysics(),
                      children: _getViews(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Desain TabBar yang Clean & Compact
  Widget _buildTabBar(Color primaryColor, bool isDark) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: isDark ? Colors.white10 : Colors.grey.shade100,
            width: 1.5,
          ),
        ),
      ),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        labelColor: primaryColor,
        unselectedLabelColor: Theme.of(context).disabledColor,
        indicatorColor: primaryColor,
        indicatorWeight: 3,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent, // Menghilangkan garis default Material 3
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        tabs: _tabKeys
            .map(
              (key) => Tab(
                text: AppHelper.translate(key).toTitleCase(),
              ),
            )
            .toList(),
      ),
    );
  }

  List<Widget> _getViews() {
    return _tabKeys.map((key) {
      return {
        'faculty': const FacultyManagementScreen(),
        'department': const DepartmentManagementScreen(),
        'major': const TrackMajorManagementScreen(),
        'study_year': const StudyYearManagementScreen(),
        'section': const SectionManagementScreen(),
        'classroom': const ClassroomManagementScreen(),
        'subject': const SubjectManagementScreen(),
      }[key]!;
    }).toList();
  }
}
