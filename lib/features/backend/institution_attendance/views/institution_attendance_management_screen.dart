import 'package:material_ui/material_ui.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
// Import AppRoutes
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart'; // Tambahkan ini untuk snackbar placeholder

// --- Import Target Screens ---
import 'attendance_device_setting_screen.dart';
import 'attendance_officer_list_screen.dart';
import 'custom_attendance_list_screen.dart';
import 'institution_attendance_setting_screen.dart';
import 'special_case_list_screen.dart';

class InstitutionAttendanceManagementScreen extends StatelessWidget {
  const InstitutionAttendanceManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildMobile(context),
      desktopBuilder: (context, constraints) => _buildDesktop(context),
    );
  }

  // --- MOBILE LAYOUT ---
  Widget _buildMobile(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(AppHelper.translate("attendance_settings"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(kSpacing),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildHeader(context),
                const SizedBox(height: 24),
                _buildMenuGrid(context, isMobile: true),
                const SizedBox(height: 100),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktop(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(AppHelper.translate("attendance_settings"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000), // Diubah menjadi 1000
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                color: Theme.of(context).cardColor,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _buildHeader(context),
                        const SizedBox(height: 32),
                        _buildMenuGrid(context, isMobile: false),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("attendance_settings_id"),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        const SizedBox(height: 6),
        Text(
          AppHelper.translate("manage_attendance_rules"),
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildMenuGrid(BuildContext context, {required bool isMobile}) {
    // Soft Colorful Palette
    const Color blueSoft = Color(0xFF6C91F2);
    const Color tealSoft = Color(0xFF38B2AC);
    const Color orangeSoft = Color(0xFFF9AC53);
    const Color purpleSoft = Color(0xFFA17AF2);
    const Color pinkSoft = Color(0xFFF48FB1);

    // Menu Data dengan Remix Icons & Warna Baru
    final List<Map<String, dynamic>> menus = [
      {
        'title': AppHelper.translate("rules_working_hours"),
        'subtitle': AppHelper.translate("set_in_out_late_tolerance"),
        'icon': Remix.settings_3_line,
        'color': blueSoft,
        'onTap': () => AppRoutes.pushGlobalScreen(
          child: const InstitutionAttendanceSettingScreen(),
          type: TransitionType.slideFromRight,
        ),
      },
      {
        'title': AppHelper.translate("methods_and_devices"),
        'subtitle': AppHelper.translate("set_attendance_scanners"),
        'icon': Remix.smartphone_line,
        'color': tealSoft,
        'onTap': () {
          AppRoutes.pushGlobalScreen(child: const AttendanceDeviceSettingScreen(), type: TransitionType.slideFromRight);
        },
      },
      {
        'title': AppHelper.translate("special_cases_holidays"),
        'subtitle': AppHelper.translate("manage_holidays_exceptions"),
        'icon': Remix.calendar_event_line,
        'color': orangeSoft,
        'onTap': () => AppRoutes.pushGlobalScreen(
          child: const SpecialCaseListScreen(),
          type: TransitionType.slideFromRight,
        ),
      },
      {
        'title': AppHelper.translate("event_attendance"),
        'subtitle': AppHelper.translate("create_custom_attendance_desc"),
        'icon': Remix.star_line,
        'color': purpleSoft,
        'onTap': () {
          return AppRoutes.pushGlobalScreen(child: const CustomAttendanceListScreen(), type: TransitionType.slideFromRight);
        },
      },
      {
        'title': AppHelper.translate("attendance_officers"),
        'subtitle': AppHelper.translate("assign_attendance_scanners"),
        'icon': Remix.group_line,
        'color': pinkSoft,
        'onTap': () => AppRoutes.pushGlobalScreen(
          child: const AttendanceOfficerListScreen(),
          type: TransitionType.slideFromRight,
        ),
      },
    ];

    if (isMobile) {
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: menus.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _InteractiveMenuCard(item: menus[index]),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        // Gunakan 2 kolom di desktop agar tata letak horizontal proporsional
        final int columnCount = width > 700 ? 2 : 1;
        const double spacing = 16.0;
        final double itemWidth = (width - (spacing * (columnCount - 1))) / columnCount;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: menus.map((menu) {
            return SizedBox(
              width: itemWidth,
              child: _InteractiveMenuCard(item: menu),
            );
          }).toList(),
        );
      },
    );
  }
}

// === CARD COMPONENT (QUICK MENU STYLE DENGAN ANIMASI HOVER) ===
class _InteractiveMenuCard extends StatefulWidget {
  final Map<String, dynamic> item;
  const _InteractiveMenuCard({required this.item});

  @override
  State<_InteractiveMenuCard> createState() => _InteractiveMenuCardState();
}

class _InteractiveMenuCardState extends State<_InteractiveMenuCard> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurfaceColor = theme.colorScheme.onSurface;
    final Color color = widget.item['color'];

    double scale = _isPressed ? 0.97 : (_isHovered ? 1.02 : 1.0);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) {
          setState(() => _isPressed = false);
          if (widget.item['onTap'] != null) {
            widget.item['onTap']();
          }
        },
        onTapCancel: () => setState(() => _isPressed = false),
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
            decoration: BoxDecoration(
              color: _isHovered ? color.withOpacity(0.12) : color.withOpacity(0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withOpacity(0.15), width: 1.0),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Ikon di kiri
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(color: color.withOpacity(0.25), blurRadius: 8, offset: const Offset(0, 3)),
                    ],
                  ),
                  child: Icon(widget.item['icon'], color: color, size: 24),
                ),
                const SizedBox(width: 16),

                // Teks Title & Subtitle di Kanan
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.item['title'],
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: onSurfaceColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.item['subtitle'],
                        style: TextStyle(
                          fontSize: 11,
                          color: onSurfaceColor.withOpacity(0.6),
                          height: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
