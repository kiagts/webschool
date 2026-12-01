import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:badges/badges.dart' as badges;

import '../components/classroom_picker_dialog.dart';
import '../controllers/student_graduation_list_controller.dart';

class GraduationManagementScreen extends StatefulWidget {
  const GraduationManagementScreen({super.key});

  @override
  State<GraduationManagementScreen> createState() => _GraduationManagementScreenState();
}

class _GraduationManagementScreenState extends State<GraduationManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late GraduationListController controller;

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(GraduationListController(context: context));
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.searchQuery.value = text;
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<GraduationListController>();
    super.dispose();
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
        title: Text(AppHelper.translate("student_graduation"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)), // Diperhalus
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
                  _buildTabToggle(),
                  const SizedBox(height: 12), // Compact spacing
                  Obx(
                    () => Text(
                      "Total ${controller.totalStudents.value} ${controller.currentTab.value == 'active' ? 'Active' : 'Graduated'} Students",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                  ),
                  const SizedBox(height: 12), // Compact spacing
                  Row(
                    children: [
                      // Master Checkbox
                      Obx(
                        () => controller.currentTab.value == 'active'
                            ? Padding(
                                padding: const EdgeInsets.only(right: 8.0),
                                child: Checkbox(
                                  value: controller.selectedStudents.length == controller.displayItems.length && controller.displayItems.isNotEmpty,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                  activeColor: Theme.of(context).primaryColor,
                                  visualDensity: VisualDensity.compact,
                                  onChanged: (bool? value) {
                                    if (value != null) controller.toggleSelectAll(value);
                                  },
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      Expanded(child: searchWidget()),
                      const SizedBox(width: 8),
                      topMenu(isMobile: true),
                    ],
                  ),
                  _buildActiveFilterChips(),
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
        title: Text(AppHelper.translate("student_graduation"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)), // Diperhalus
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
                borderRadius: BorderRadius.circular(16), // Radius dikurangi agar compact
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 20, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  // Desktop Header
                  Padding(
                    padding: const EdgeInsets.all(20), // Padding dikurangi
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
                                  AppHelper.translate("graduation_management"),
                                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 18), // Font soft, ukuran proporsional
                                ),
                                const SizedBox(height: 4),
                                Obx(
                                  () => Text(
                                    "Total ${controller.totalStudents.value} ${controller.currentTab.value == 'active' ? 'active students eligible for graduation' : 'alumni who have graduated'}",
                                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            _buildTabToggle(),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Obx(
                              () => controller.currentTab.value == 'active'
                                  ? Padding(
                                      padding: const EdgeInsets.only(right: 8.0),
                                      child: Checkbox(
                                        value: controller.selectedStudents.length == controller.displayItems.length && controller.displayItems.isNotEmpty,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                        activeColor: Theme.of(context).primaryColor,
                                        visualDensity: VisualDensity.compact,
                                        onChanged: (bool? value) {
                                          if (value != null) controller.toggleSelectAll(value);
                                        },
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            SizedBox(width: 240, child: searchWidget()), // Sedikit lebih compact
                            const SizedBox(width: 12),
                            topMenu(),
                          ],
                        ),
                        _buildActiveFilterChips(),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),

                  Expanded(child: _buildMainContent(isDesktop: true)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- TAB TOGGLE ---
  Widget _buildTabToggle() {
    return Obx(() {
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(10), // Radius lebih compact
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
        ),
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildTabButton('active', 'Eligible', EvaIcons.peopleOutline),
            _buildTabButton('graduated', 'Alumni', EvaIcons.awardOutline),
          ],
        ),
      );
    });
  }

  Widget _buildTabButton(String tabValue, String label, IconData icon) {
    bool isSelected = controller.currentTab.value == tabValue;
    Color primary = Theme.of(context).colorScheme.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => controller.switchTab(tabValue),
        borderRadius: BorderRadius.circular(6), // Selaras dengan container luar
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? primary.withOpacity(0.08) : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: isSelected ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, // Dari bold ke w600/w500
                  color: isSelected ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- MODERN SEARCH WIDGET (Optimized) ---
  Widget searchWidget() => SizedBox(
    height: 40,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context)?.copyWith(fontSize: 12),
      decoration:
          AppDecoration.customInputDecoration(
            context,
            hintText: "Search student, class...",
            bgColor: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: 10,
            prefixIcon: Icon(EvaIcons.searchOutline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchTextController,
              builder: (context, value, child) {
                return value.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(EvaIcons.closeCircle, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                        onPressed: () {
                          _searchTextController.clear();
                          controller.searchQuery.value = '';
                          controller.refreshData(reset: true);
                        },
                      )
                    : const SizedBox.shrink();
              },
            ),
          ).copyWith(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
            hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12),
          ),
    ),
  );

  // --- ACTIVE FILTER CHIPS ---
  Widget _buildActiveFilterChips() {
    return Obx(() {
      List<Widget> chips = [];

      if (controller.selectedClassroom.value != null) {
        chips.add(
          _filterChip('Class: ${controller.selectedClassroom.value!.name}', () {
            controller.selectedClassroom.value = null;
            controller.refreshData();
          }),
        );
      }
      if (controller.selectedRunningYear.value != null) {
        chips.add(
          _filterChip('Year: ${controller.selectedRunningYear.value}', () {
            controller.selectedRunningYear.value = null;
            controller.refreshData();
          }),
        );
      }

      if (chips.isEmpty) return const SizedBox.shrink();

      return Padding(
        padding: const EdgeInsets.only(top: 12), // Dikurangi dari 16
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: chips,
        ),
      );
    });
  }

  Widget _filterChip(String label, VoidCallback onRemove) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), // Compact padding
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8), // Pill diganti ke rounded box
        border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor), // Dari bold ke w600
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: onRemove,
            child: Icon(EvaIcons.closeCircle, size: 14, color: Theme.of(context).primaryColor),
          ),
        ],
      ),
    );
  }

  // --- TOP MENU BUTTONS & SOFT FILTER POPUP ---
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;

    return Wrap(
      spacing: 8,
      children: [
        Obx(
          () => controller.currentTab.value == 'active' && controller.selectedStudents.isNotEmpty
              ? DynamicButton(
                  isLoading: controller.isLoading.value,
                  onTap: () => _showConfirmationDialog(context),
                  backgroundColor: Colors.green,
                  hoverColor: Colors.green.shade600,
                  borderRadius: BorderRadius.circular(10), // Lebih compact
                  minimumSize: const Size(36, 45),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.graduation_cap_line, color: Colors.white, size: 16),
                      if (!isMobile) ...[
                        const SizedBox(width: 6),
                        Text(
                          'Graduate (${controller.selectedStudents.length})',
                          style: body?.copyWith(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600), // Bold diturunkan
                        ),
                      ],
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        Obx(
          () => PopupMenuButton<String>(
            color: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), // Lebih membulat soft
            elevation: 8,
            shadowColor: Colors.black.withOpacity(0.05),
            offset: const Offset(0, 45),
            onSelected: (value) async {
              if (value == 'classroom') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => ClassroomPickerDialog(
                    selectedClassroom: controller.selectedClassroom,
                    onClassroomSelected: (classroom) {
                      controller.selectedClassroom.value = classroom;
                      controller.refreshData();
                    },
                  ),
                );
              } else if (value == 'running_year') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => _RunningYearPickerDialog(
                    selectedRunningYear: controller.selectedRunningYear,
                    runningYears: controller.runningYears,
                    onRunningYearSelected: (year) {
                      controller.selectedRunningYear.value = year;
                      controller.refreshData();
                    },
                  ),
                );
              } else if (value == 'reset') {
                controller.selectedClassroom.value = null;
                controller.selectedRunningYear.value = null;
                controller.refreshData(reset: true);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'classroom',
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Obx(
                  () => Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                        child: Icon(EvaIcons.inboxOutline, size: 16, color: controller.selectedClassroom.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        AppHelper.translate('select_classroom').toSentenceCase(),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: controller.selectedClassroom.value != null ? primary : Theme.of(context).colorScheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'running_year',
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Obx(
                  () => Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                        child: Icon(Remix.calendar_line, size: 16, color: controller.selectedRunningYear.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        AppHelper.translate('select_running_year').toSentenceCase(),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: controller.selectedRunningYear.value != null ? primary : Theme.of(context).colorScheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuDivider(
                color: Theme.of(context).dividerColor,
              ),
              PopupMenuItem(
                value: 'reset',
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Remix.refresh_line, size: 16, color: Colors.redAccent),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      AppHelper.translate("reset_filters"),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.redAccent),
                    ),
                  ],
                ),
              ),
            ],
            child: badges.Badge(
              showBadge: controller.selectedClassroom.value != null || controller.selectedRunningYear.value != null,
              badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: primary),
              child: Container(
                width: 40, // Disamakan tingginya dengan searchWidget (40)
                height: 40,
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(10), // Radius direduksi
                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                ),
                child: Icon(EvaIcons.funnelOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --- MAIN CONTENT AREA (FLAT LIST) ---
  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.firstLoading.value) {
        return const Center(child: LoadingAnimationWidget());
      }

      if (controller.displayItems.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(controller.currentTab.value == 'active' ? EvaIcons.peopleOutline : EvaIcons.awardOutline, size: 42, color: Theme.of(context).dividerColor),
              const SizedBox(height: 12),
              Text(controller.currentTab.value == 'active' ? "No active students found." : "No graduated alumni found.", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12)),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(kSpacing, isDesktop ? 20 : kSpacing, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: controller.displayItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6), // Rapat
              itemBuilder: (context, index) {
                final student = controller.displayItems[index];
                return _buildCompactStudentRow(student);
              },
            ),
            const SizedBox(height: 20),

            // INFINITE PAGINATION LOAD MORE BUTTON
            if (controller.hasMorePages.value)
              Center(
                child: DynamicButton(
                  onTap: controller.isLoading.value ? null : () => controller.loadMore(),
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(16),
                  minimumSize: const Size(120, 45),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.isLoading.value)
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: LoadingAnimationWidget(),
                        )
                      else
                        Icon(EvaIcons.arrowDownwardOutline, size: 16, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 6),
                      Text(
                        controller.isLoading.value ? "Loading..." : "Load More",
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor),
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

  // --- COMPACT STUDENT ROW ---
  Widget _buildCompactStudentRow(item) {
    return Obx(() {
      final isSelected = controller.selectedStudents.contains(item.id);
      final isActive = controller.currentTab.value == 'active';

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), // Padding tipis (compact)
        decoration: BoxDecoration(
          color: isSelected ? Colors.green.withOpacity(0.04) : Theme.of(context).scaffoldBackgroundColor, // Soft selection bg
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? Colors.green.withOpacity(0.2) : Theme.of(context).dividerColor.withOpacity(0.04)),
        ),
        child: Row(
          children: [
            if (isActive)
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: isSelected,
                  onChanged: (v) => controller.toggleSelection(item.id!),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                  side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1.2),
                  activeColor: Colors.green,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            if (isActive) const SizedBox(width: 12),

            ImageWidget(
              imageUrl: null,
              initial: AppHelper.getInitials(item.name ?? 'US'),
              bgColor: AppHelper.getBgImageColor(item.id ?? ''),
              width: 38, // Dirampingkan
              height: 38,
              borderRadius: 38,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name ?? 'Unknown Student',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13), // Dari w700/size 14
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Theme.of(context).primaryColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(EvaIcons.inboxOutline, size: 12, color: Theme.of(context).primaryColor),
                            const SizedBox(width: 4),
                            Text(
                              item.className ?? 'No Class',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Theme.of(context).primaryColor), // Lebih soft
                            ),
                          ],
                        ),
                      ),
                      if (!isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            AppHelper.translate("alumni_caps"),
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Colors.blue),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  item.runningYear ?? '',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)), // Diturunkan dari w800
                ),
                if (!isActive) ...[
                  const SizedBox(height: 2),
                  PopupMenuButton<String>(
                    icon: Icon(EvaIcons.moreHorizontalOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 4,
                    offset: const Offset(0, 30),
                    onSelected: (value) async {
                      if (value == 'revert') {
                        AppDialog.show(
                          context: context,
                          title: 'Revert Graduation',
                          content: AppHelper.translate("confirm_revert_student_active"),
                          confirmText: 'Revert to Active',
                          cancelText: 'Cancel',
                          onConfirm: () async {
                            await controller.revertToActive(item.id!, context);
                          },
                        );
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'revert',
                        child: Row(
                          children: [
                            const Icon(Remix.arrow_go_back_line, size: 16, color: Colors.orange),
                            const SizedBox(width: 10),
                            Text(
                              AppHelper.translate("revert_to_active"),
                              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: Colors.orange),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    });
  }

  void _showConfirmationDialog(BuildContext context) {
    AppDialog.show(
      context: context,
      title: AppHelper.translate('confirm_graduation').toTitleCase(),
      content: AppHelper.translate('confirm_graduation_message', args: [controller.selectedStudents.length.toString()]).toSentenceCase(),
      confirmText: AppHelper.translate('graduate').toTitleCase(),
      cancelText: AppHelper.translate('cancel').toTitleCase(),
      onConfirm: () async {
        await controller.graduateSelectedStudents(context);
      },
    );
  }
}

class _RunningYearPickerDialog extends StatelessWidget {
  final Rxn<String> selectedRunningYear;
  final List<String> runningYears;
  final Function(String?) onRunningYearSelected;

  const _RunningYearPickerDialog({
    required this.selectedRunningYear,
    required this.runningYears,
    required this.onRunningYearSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 350), // Dialog lebih compact
      margin: const EdgeInsets.all(kSpacing),
      padding: const EdgeInsets.all(20), // Padding dikurangi
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16), // Radius diturunkan (24 -> 16)
        color: Theme.of(context).cardColor,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('select_running_year').toTitleCase(),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 15), // Soft font
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: ListView.separated(
              itemCount: runningYears.length + 1,
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              separatorBuilder: (context, index) => Divider(height: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
              itemBuilder: (context, index) {
                if (index == 0) {
                  final isSelected = selectedRunningYear.value == null;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    title: Text(
                      AppHelper.translate("all_years"),
                      style: TextStyle(fontSize: 13, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? Theme.of(context).primaryColor : null),
                    ),
                    trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, size: 20, color: Theme.of(context).primaryColor) : null,
                    onTap: () {
                      onRunningYearSelected(null);
                      Navigator.pop(context);
                    },
                  );
                }
                final year = runningYears[index - 1];
                final isSelected = selectedRunningYear.value == year;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: Text(
                    year,
                    style: TextStyle(fontSize: 13, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? Theme.of(context).primaryColor : null),
                  ),
                  trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, size: 20, color: Theme.of(context).primaryColor) : null,
                  onTap: () {
                    onRunningYearSelected(year);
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
