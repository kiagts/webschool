import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:badges/badges.dart' as badges;

import '../components/classroom_picker_dialog.dart';
import '../controllers/student_admission_list_controller.dart';
import 'student_admission_form_screen.dart';

class StudentAdmissionManagementScreen extends StatefulWidget {
  const StudentAdmissionManagementScreen({super.key});

  @override
  State<StudentAdmissionManagementScreen> createState() => _StudentAdmissionManagementScreenState();
}

class _StudentAdmissionManagementScreenState extends State<StudentAdmissionManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late StudentAdmissionListController controller;

  final GlobalKey<PopupMenuButtonState<String>> _filterMenuKey = GlobalKey<PopupMenuButtonState<String>>();

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(StudentAdmissionListController(context: context));
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      controller.searchQuery.value = text;
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<StudentAdmissionListController>();
    super.dispose();
  }

  void _showSyncBottomSheet(BuildContext context) {
    if (controller.selectedAdmissions.isEmpty) {
      AppSnackbar.warning(context, 'Pilih (centang) minimal satu siswa terlebih dahulu.');
      return;
    }

    bool syncName = true;
    bool syncImage = true;
    bool syncClass = true;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppHelper.translate("data_sync"), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 6),
                  Text(
                    'Perbarui data untuk ${controller.selectedAdmissions.length} siswa.',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12),
                  ),
                  const SizedBox(height: 16),

                  CheckboxListTile(
                    title: Text(AppHelper.translate("name_search_index"), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    value: syncName,
                    onChanged: (v) => setState(() => syncName = v ?? true),
                    activeColor: Theme.of(context).primaryColor,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    visualDensity: VisualDensity.compact,
                  ),
                  CheckboxListTile(
                    title: Text(AppHelper.translate("profile_avatar"), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    value: syncImage,
                    onChanged: (v) => setState(() => syncImage = v ?? true),
                    activeColor: Theme.of(context).primaryColor,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    visualDensity: VisualDensity.compact,
                  ),
                  CheckboxListTile(
                    title: Text(AppHelper.translate("class_name"), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    value: syncClass,
                    onChanged: (v) => setState(() => syncClass = v ?? true),
                    activeColor: Theme.of(context).primaryColor,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    visualDensity: VisualDensity.compact,
                  ),

                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).primaryColor,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                      onPressed: () {
                        if (!syncName && !syncImage && !syncClass) {
                          AppSnackbar.warning(context, 'Pilih minimal satu opsi data.');
                          return;
                        }
                        Navigator.pop(context);
                        controller.syncSelectedRecords(syncName: syncName, syncImage: syncImage, syncClass: syncClass);
                      },
                      child: Text(
                        AppHelper.translate("start_sync"),
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildMobileLayout(),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(),
    );
  }

  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(AppHelper.translate("admissions_label"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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
              padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Obx(
                    () => Text(
                      "${controller.totalAdmissions.value} Records",
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Obx(
                        () => SizedBox(
                          width: 24,
                          height: 24,
                          child: Checkbox(
                            value: controller.selectedAdmissions.length == controller.displayItems.length && controller.displayItems.isNotEmpty,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                            activeColor: Theme.of(context).primaryColor,
                            onChanged: (bool? value) {
                              if (value != null) controller.toggleSelectAll(value);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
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

  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(AppHelper.translate("student_admissions"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 16, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
                                  AppHelper.translate("admission_records"),
                                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                                const SizedBox(height: 2),
                                Obx(
                                  () => Text(
                                    "Showing ${controller.totalAdmissions.value} student admissions",
                                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Obx(
                                  () => Checkbox(
                                    value: controller.selectedAdmissions.length == controller.displayItems.length && controller.displayItems.isNotEmpty,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                    activeColor: Theme.of(context).primaryColor,
                                    onChanged: (bool? value) {
                                      if (value != null) controller.toggleSelectAll(value);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(width: 220, child: searchWidget()),
                                const SizedBox(width: 12),
                                topMenu(),
                              ],
                            ),
                          ],
                        ),
                        _buildActiveFilterChips(),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.06)),
                  Expanded(child: _buildMainContent(isDesktop: true)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: const TextStyle(fontSize: 12),
      decoration: InputDecoration(
        hintText: "Search student...",
        hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12),
        prefixIcon: Icon(EvaIcons.searchOutline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        filled: true,
        fillColor: Theme.of(context).scaffoldBackgroundColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.3)),
        ),
        suffixIcon: _searchTextController.text.isNotEmpty
            ? IconButton(
                icon: Icon(EvaIcons.closeCircle, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                onPressed: () {
                  _searchTextController.clear();
                  controller.searchQuery.value = '';
                  controller.refreshData(reset: true);
                },
              )
            : null,
      ),
    ),
  );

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
      if (controller.selectedAdmissionStatus.value != null) {
        chips.add(
          _filterChip('Status: ${controller.selectedAdmissionStatus.value!.toSentenceCase()}', () {
            controller.selectedAdmissionStatus.value = null;
            controller.refreshData();
          }),
        );
      }
      if (chips.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Wrap(spacing: 6, runSpacing: 6, children: chips),
      );
    });
  }

  Widget _filterChip(String label, VoidCallback onRemove) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Theme.of(context).primaryColor),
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

  // ==========================================
  // MODERN TOP MENU BUTTONS
  // ==========================================
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;

    return Wrap(
      spacing: 6,
      children: [
        Obx(
          () => controller.selectedAdmissions.isNotEmpty
              ? DynamicButton(
                  isLoading: controller.isBulkDeleting.value,
                  onTap: () => _showBulkDeleteDialog(context),
                  backgroundColor: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(10),
                  minimumSize: const Size(38, 45),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.delete_bin_4_line, color: Colors.white, size: 16),
                      if (!isMobile) ...[
                        const SizedBox(width: 6),
                        Text(
                          '${controller.selectedAdmissions.length}',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        Obx(
          () => DynamicButton(
            isLoading: controller.exporting.value,
            onTap: () => controller.exportToExcel(context),
            backgroundColor: const Color(0xFF3B82F6),
            borderRadius: BorderRadius.circular(10),
            minimumSize: const Size(38, 45),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Remix.file_excel_2_line, color: Colors.white, size: 16),
                if (!isMobile) ...[
                  const SizedBox(width: 6),
                  Text(
                    AppHelper.translate("export_label"),
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ],
            ),
          ),
        ),

        // FILTER MENU DENGAN SOFT DESIGN & EVA ICONS
        Obx(
          () => badges.Badge(
            showBadge: controller.selectedClassroom.value != null || controller.selectedRunningYear.value != null || controller.selectedAdmissionStatus.value != null,
            badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: primary, padding: const EdgeInsets.all(4)),
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                PopupMenuButton<String>(
                  key: _filterMenuKey,
                  color: Theme.of(context).cardColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 8,
                  offset: const Offset(0, 50),
                  onSelected: (value) async {
                    if (value == 'classroom') {
                      AppModal.show(
                        context: context,
                        builder: (ctx) => ClassroomPickerDialog(
                          selectedClassroom: controller.selectedClassroom,
                          onClassroomSelected: (c) {
                            controller.selectedClassroom.value = c;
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
                          onRunningYearSelected: (y) {
                            controller.selectedRunningYear.value = y;
                            controller.refreshData();
                          },
                        ),
                      );
                    } else if (value == 'status') {
                      AppModal.show(
                        context: context,
                        builder: (ctx) => _StatusPickerDialog(
                          selectedStatus: controller.selectedAdmissionStatus,
                          onStatusSelected: (s) {
                            controller.selectedAdmissionStatus.value = s;
                            controller.refreshData();
                          },
                        ),
                      );
                    } else if (value == 'sync_data') {
                      _showSyncBottomSheet(context);
                    } else if (value == 'reset') {
                      controller.selectedClassroom.value = null;
                      controller.selectedRunningYear.value = null;
                      controller.selectedAdmissionStatus.value = null;
                      controller.refreshData(reset: true);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'classroom',
                      height: 42,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: primary.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                            child: Icon(EvaIcons.layoutOutline, size: 16, color: controller.selectedClassroom.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            AppHelper.translate("filter_by_class"),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: controller.selectedClassroom.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'running_year',
                      height: 42,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: primary.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                            child: Icon(EvaIcons.calendarOutline, size: 16, color: controller.selectedRunningYear.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            AppHelper.translate("filter_by_year"),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: controller.selectedRunningYear.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'status',
                      height: 42,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: primary.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                            child: Icon(EvaIcons.options2Outline, size: 16, color: controller.selectedAdmissionStatus.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            AppHelper.translate("filter_by_status"),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: controller.selectedAdmissionStatus.value != null ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuDivider(
                      height: 1,
                      color: Theme.of(context).dividerColor,
                    ),
                    PopupMenuItem(
                      value: 'sync_data',
                      height: 42,
                      child: Obx(
                        () => Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(color: Colors.teal.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                              child: controller.isSyncing.value ? LoadingAnimationWidget() : const Icon(EvaIcons.syncOutline, size: 16, color: Colors.teal),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              controller.isSyncing.value ? "Syncing..." : "Sync User Info",
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.teal),
                            ),
                          ],
                        ),
                      ),
                    ),
                    PopupMenuDivider(height: 1, color: Theme.of(context).dividerColor),
                    PopupMenuItem(
                      value: 'reset',
                      height: 42,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                            child: const Icon(EvaIcons.refreshOutline, size: 16, color: Colors.redAccent),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            AppHelper.translate("reset_filters"),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.redAccent),
                          ),
                        ],
                      ),
                    ),
                  ],
                  child: const SizedBox(width: 1, height: 1), // Invisible trigger
                ),

                DynamicButton(
                  onTap: () {
                    _filterMenuKey.currentState?.showButtonMenu();
                  },
                  backgroundColor: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(10),
                  minimumSize: const Size(38, 45),
                  builder: (isHovered) => Icon(EvaIcons.funnelOutline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                ),
              ],
            ),
          ),
        ),

        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: const StudentAdmissionFormScreen());
            controller.refreshData();
          },
          backgroundColor: primary,
          borderRadius: BorderRadius.circular(10),
          minimumSize: const Size(38, 45),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 16),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                Text(
                  AppHelper.translate("add_record"),
                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.firstLoading.value) return const SizedBox(height: 300, child: Center(child: LoadingAnimationWidget()));

      if (controller.displayItems.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(Remix.inbox_line, size: 40, color: Theme.of(context).dividerColor.withOpacity(0.4)),
              const SizedBox(height: 12),
              Text(AppHelper.translate("no_student_records_found"), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12)),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(kSpacing, isDesktop ? 16 : 8, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.displayItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _buildCompactStudentRow(controller.displayItems[index]),
            ),
            const SizedBox(height: 14),
            if (controller.hasMorePages.value)
              Center(
                child: DynamicButton(
                  onTap: controller.isLoading.value ? null : () => controller.loadMore(),
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(14),
                  minimumSize: const Size(120, 36),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.isLoading.value) LoadingAnimationWidget() else Icon(EvaIcons.arrowDownwardOutline, size: 14, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 6),
                      Text(
                        controller.isLoading.value ? "Loading..." : "Load More",
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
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

  Widget _buildCompactStudentRow(item) {
    return Obx(() {
      final isSelected = controller.selectedAdmissions.contains(item.id);
      Color statusColor;
      switch (item.admissionStatus) {
        case 'active':
          statusColor = const Color(0xFF10B981);
          break;
        case 'graduated':
          statusColor = Colors.blueAccent;
          break;
        default:
          statusColor = Colors.redAccent;
      }

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.03) : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.2) : Theme.of(context).dividerColor.withOpacity(0.06)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: Checkbox(
                value: isSelected,
                onChanged: (v) => controller.toggleAdmissionSelection(item.id!),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1.5),
                activeColor: Theme.of(context).primaryColor,
              ),
            ),
            const SizedBox(width: 12),
            ImageWidget(
              imageUrl: item.studentImage,
              initial: AppHelper.getInitials(item.name ?? 'US'),
              bgColor: AppHelper.getBgImageColor(item.id ?? ''),
              width: 40,
              height: 40,
              borderRadius: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name ?? 'Unknown Student',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Theme.of(context).primaryColor.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.08)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(EvaIcons.inboxOutline, size: 10, color: Theme.of(context).primaryColor),
                            const SizedBox(width: 4),
                            Text(
                              item.className ?? 'No Class',
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: statusColor.withOpacity(0.08)),
                        ),
                        child: Text(
                          (item.admissionStatus ?? '').toUpperCase(),
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: statusColor),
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
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.35)),
                ),
                const SizedBox(height: 2),
                PopupMenuButton<String>(
                  icon: Icon(EvaIcons.moreHorizontalOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 6,
                  offset: const Offset(0, 30),
                  onSelected: (value) async {
                    if (value == 'delete') {
                      AppDialog.show(
                        context: context,
                        title: 'Hapus Data',
                        content: 'Apakah Anda yakin ingin menghapus data siswa ini?',
                        confirmText: 'Ya',
                        cancelText: 'Batal',
                        onConfirm: () async {
                          bool success = await controller.deleteData(data: item, context: context);
                          if (success) AppSnackbar.success(context, 'Data berhasil dihapus');
                        },
                      );
                    } else if (value == 'terminate') {
                      await controller.terminateStudent(item.id!, context);
                    } else if (value == 'activate') {
                      await controller.activateStudent(item.id!, context);
                    } else if (value == 'transfer') {
                      AppModal.show(
                        context: context,
                        builder: (ctx) => ClassroomPickerDialog(
                          selectedClassroom: Rxn<ClassroomModel>(),
                          onClassroomSelected: (c) async {
                            if (c != null) await controller.transferStudentClass(oldAdmission: item, targetClassroom: c);
                          },
                        ),
                      );
                    }
                  },
                  itemBuilder: (context) => [
                    if (item.admissionStatus == 'active')
                      PopupMenuItem(
                        value: 'transfer',
                        height: 38,
                        child: Row(
                          children: [
                            const Icon(Remix.arrow_left_right_line, size: 16, color: Colors.blueAccent),
                            const SizedBox(width: 10),
                            Text(
                              AppHelper.translate("transfer_class"),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.blueAccent),
                            ),
                          ],
                        ),
                      ),
                    PopupMenuItem(
                      value: 'delete',
                      height: 38,
                      child: Row(
                        children: [
                          Icon(EvaIcons.trashOutline, size: 16, color: Colors.redAccent),
                          SizedBox(width: 10),
                          Text(
                            AppHelper.translate("delete_label"),
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.redAccent),
                          ),
                        ],
                      ),
                    ),
                    if (item.admissionStatus == 'active')
                      PopupMenuItem(
                        value: 'terminate',
                        height: 38,
                        child: Row(
                          children: [
                            const Icon(Remix.forbid_line, size: 16, color: Colors.orange),
                            const SizedBox(width: 10),
                            Text(
                              AppHelper.translate("terminate_label"),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.orange),
                            ),
                          ],
                        ),
                      ),
                    if (item.admissionStatus != 'active')
                      PopupMenuItem(
                        value: 'activate',
                        height: 38,
                        child: Row(
                          children: [
                            const Icon(Remix.checkbox_circle_line, size: 16, color: Colors.green),
                            const SizedBox(width: 10),
                            Text(
                              AppHelper.translate("activate_label"),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.green),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  void _showBulkDeleteDialog(BuildContext ctx) {
    AppDialog.show(
      context: ctx,
      title: 'Hapus Terpilih',
      content: 'Apakah Anda yakin menghapus ${controller.selectedAdmissions.length} data yang dicentang?',
      confirmText: AppHelper.translate("delete_id"),
      cancelText: 'Batal',
      onConfirm: () async => await controller.bulkDeleteSelected(ctx),
    );
  }
}

// ==========================================
// SOFT & MODERN DIALOG COMPONENTS
// ==========================================

class _RunningYearPickerDialog extends StatelessWidget {
  final Rxn<String> selectedRunningYear;
  final List<String> runningYears;
  final Function(String?) onRunningYearSelected;

  const _RunningYearPickerDialog({required this.selectedRunningYear, required this.runningYears, required this.onRunningYearSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      margin: const EdgeInsets.all(kSpacing),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: Theme.of(context).cardColor),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate("select_academic_year"), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: ListView.separated(
              itemCount: runningYears.length + 1,
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              separatorBuilder: (context, index) => Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.04)),
              itemBuilder: (context, index) {
                final year = index == 0 ? null : runningYears[index - 1];
                final label = index == 0 ? "All Years" : year!;
                final isSelected = selectedRunningYear.value == year;

                return Container(
                  decoration: BoxDecoration(
                    color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.06) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    title: Text(
                      label,
                      style: TextStyle(fontSize: 13, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                    ),
                    trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, color: Theme.of(context).primaryColor, size: 18) : null,
                    onTap: () {
                      onRunningYearSelected(year);
                      Navigator.pop(context);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPickerDialog extends StatelessWidget {
  final Rxn<String> selectedStatus;
  final Function(String?) onStatusSelected;

  const _StatusPickerDialog({required this.selectedStatus, required this.onStatusSelected});

  @override
  Widget build(BuildContext context) {
    final statuses = [null, 'active', 'terminated', 'graduated'];
    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      margin: const EdgeInsets.all(kSpacing),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: Theme.of(context).cardColor),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate("select_status"), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: ListView.separated(
              itemCount: statuses.length,
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              separatorBuilder: (context, index) => Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.04)),
              itemBuilder: (context, index) {
                final status = statuses[index];
                final isSelected = selectedStatus.value == status;

                return Container(
                  decoration: BoxDecoration(
                    color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.06) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    title: Text(
                      status == null ? 'All Status' : status.toSentenceCase(),
                      style: TextStyle(fontSize: 13, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                    ),
                    trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, color: Theme.of(context).primaryColor, size: 18) : null,
                    onTap: () {
                      onStatusSelected(status);
                      Navigator.pop(context);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
