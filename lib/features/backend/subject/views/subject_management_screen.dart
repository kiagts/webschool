import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/subject/views/subject_form_screen.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/subject_list_controller.dart';

class SubjectManagementScreen extends StatefulWidget {
  const SubjectManagementScreen({super.key});

  @override
  State<SubjectManagementScreen> createState() => _SubjectManagementScreenState();
}

class _SubjectManagementScreenState extends State<SubjectManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late SubjectListController controller;

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(SubjectListController(context: context));
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      controller.searchText.text = text;
      controller.updateDisplayItems();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<SubjectListController>();
    super.dispose();
  }

  void _showDuplicateDialog() {
    String? targetYear;
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppHelper.translate("duplicate_subject"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(
                    'Pilih tahun ajaran tujuan untuk ${controller.selectedSubjects.length} subject terpilih.',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12),
                  ),
                  const SizedBox(height: 20),

                  Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.15)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        hint: Text(AppHelper.translate("select_target_academic_year"), style: TextStyle(fontSize: 13)),
                        value: targetYear,
                        icon: Icon(EvaIcons.chevronDown, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                        items: controller.runningYears.map((year) {
                          return DropdownMenuItem(
                            value: year,
                            child: Text(year, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => targetYear = val),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                      onPressed: () {
                        if (targetYear == null) {
                          AppSnackbar.warning(context, 'Tahun ajaran target harus dipilih.');
                          return;
                        }
                        Navigator.pop(context);
                        controller.duplicateToYear(targetYear!);
                      },
                      child: Text(
                        AppHelper.translate("run_duplication"),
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

  // --- MOBILE LAYOUT ---
  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(AppHelper.translate("subjects_label"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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
                      "${controller.displayItems.length} Mapel • Thn ${controller.selectedRunningYear.value}",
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
                            value: controller.selectedSubjects.length == controller.displayItems.length && controller.displayItems.isNotEmpty,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                            activeColor: Theme.of(context).primaryColor,
                            onChanged: (bool? value) => controller.toggleSelectAll(value ?? false),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: searchWidget()),
                      const SizedBox(width: 8),
                      topMenu(isMobile: true),
                    ],
                  ),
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
        title: Text(AppHelper.translate("subject_management"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100), // Compact Width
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
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate("subjects_overview"),
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            const SizedBox(height: 2),
                            Obx(
                              () => Text(
                                "Tahun Ajaran: ${controller.selectedRunningYear.value}  •  ${controller.displayItems.length} Subject",
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Obx(
                              () => Checkbox(
                                value: controller.selectedSubjects.length == controller.displayItems.length && controller.displayItems.isNotEmpty,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                activeColor: Theme.of(context).primaryColor,
                                onChanged: (bool? value) => controller.toggleSelectAll(value ?? false),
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

  // --- MODERN COMPACT SEARCH WIDGET ---
  Widget searchWidget() => SizedBox(
    height: 38, // Compact height
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: const TextStyle(fontSize: 12),
      decoration: InputDecoration(
        hintText: "Search subject...",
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
                  controller.searchText.text = '';
                  controller.updateDisplayItems();
                },
              )
            : null,
      ),
    ),
  );

  // --- TOP MENU BUTTONS ---
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;

    return Wrap(
      spacing: 6,
      children: [
        Obx(
          () => controller.selectedSubjects.isNotEmpty
              ? DynamicButton(
                  isLoading: controller.isDuplicating.value,
                  onTap: _showDuplicateDialog,
                  backgroundColor: const Color(0xFF10B981), // Soft green background
                  hoverColor: const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(10),
                  minimumSize: const Size(38, 45),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.file_copy_2_line, color: Colors.white, size: 16),
                      if (!isMobile) ...[
                        const SizedBox(width: 6),
                        Text(
                          'Copy (${controller.selectedSubjects.length})',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // Filter Tahun Ajaran Dropdown
        PopupMenuButton<String>(
          color: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 6,
          offset: const Offset(0, 42),
          onSelected: (year) {
            controller.selectedRunningYear.value = year;
          },
          itemBuilder: (context) {
            return controller.runningYears.map((year) {
              final isSelected = controller.selectedRunningYear.value == year;
              return PopupMenuItem<String>(
                value: year,
                height: 38,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      year,
                      style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 12, color: isSelected ? primary : null),
                    ),
                    if (isSelected) Icon(EvaIcons.checkmarkCircle2, color: primary, size: 16),
                  ],
                ),
              );
            }).toList();
          },
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.calendar_line, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                if (!isMobile) ...[
                  const SizedBox(width: 6),
                  Obx(
                    () => Text(
                      controller.selectedRunningYear.value ?? 'Year',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                Icon(EvaIcons.chevronDown, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              ],
            ),
          ),
        ),

        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(child: const SubjectFormScreen());
            if (result != null) await controller.refreshData();
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
          borderRadius: BorderRadius.circular(10),
          minimumSize: const Size(38, 45),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 16),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                Text(
                  AppHelper.translate("add_subject"),
                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // --- MAIN CONTENT AREA (FLAT LIST) ---
  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.firstLoading.value) {
        return const Center(
          child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
        );
      }

      if (controller.displayItems.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(Remix.book_read_line, size: 40, color: Theme.of(context).dividerColor.withOpacity(0.4)),
              const SizedBox(height: 12),
              Text(
                'Tidak ada mata pelajaran di tahun ${controller.selectedRunningYear.value}',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(kSpacing, isDesktop ? 16 : 8, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: controller.displayItems.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8), // Compact gap
          itemBuilder: (context, index) {
            final subject = controller.displayItems[index];
            return _buildCompactSubjectRow(subject);
          },
        ),
      );
    });
  }

  // --- COMPACT SUBJECT ROW ---
  Widget _buildCompactSubjectRow(subject) {
    return Obx(() {
      final isSelected = controller.selectedSubjects.contains(subject.id);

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
                onChanged: (v) => controller.toggleSelection(subject.id!),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1.5),
                activeColor: Theme.of(context).primaryColor,
              ),
            ),
            const SizedBox(width: 12),
            ImageWidget(
              imageUrl: subject.image,
              height: 40, // Smaller avatar
              width: 40,
              borderRadius: 40,
              initial: AppHelper.getInitials(subject.name ?? ''),
              bgColor: AppHelper.getBgImageColor(subject.id ?? ''),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          subject.name ?? 'Unknown',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.04),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                        ),
                        child: Text(
                          subject.code ?? '-',
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                        decoration: BoxDecoration(
                          color: Theme.of(context).primaryColor.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.08)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(EvaIcons.calendarOutline, size: 10, color: Theme.of(context).primaryColor),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                "Year: ${subject.runningYear ?? '-'}",
                                style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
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
                PopupMenuButton<String>(
                  icon: Icon(EvaIcons.moreHorizontalOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 6,
                  offset: const Offset(0, 30),
                  onSelected: (value) async {
                    if (value == 'edit') {
                      final result = await AppRoutes.pushGlobalScreen(child: SubjectFormScreen(subject: subject));
                      if (result != null) await controller.refreshData();
                    } else if (value == 'delete') {
                      AppDialog.show(
                        context: context,
                        title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                        content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                        confirmText: AppHelper.translate('yes').toSentenceCase(),
                        cancelText: AppHelper.translate('cancel').toSentenceCase(),
                        onConfirm: () async {
                          bool success = await controller.deleteData(data: subject, context: context);
                          if (success) {
                            AppSnackbar.success(context, AppHelper.translate('subject_deleted').toSentenceCase());
                            await controller.refreshData();
                          } else {
                            AppSnackbar.error(context, AppHelper.translate('error_deleting_subject').toSentenceCase());
                          }
                        },
                      );
                    }
                  },
                  itemBuilder: (context) {
                    final currentUser = Get.find<UserController>().userData.value;
                    List<PopupMenuItem<String>> menuItems = [];
                    if (currentUser?.role == 'admin') {
                      menuItems.addAll([
                        PopupMenuItem(
                          value: 'edit',
                          height: 38,
                          child: Row(
                            children: [
                              const Icon(EvaIcons.editOutline, size: 16, color: Colors.orange),
                              const SizedBox(width: 10),
                              Text(AppHelper.translate("edit"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          height: 38,
                          child: Row(
                            children: [
                              const Icon(EvaIcons.trashOutline, size: 16, color: Colors.redAccent),
                              const SizedBox(width: 10),
                              Text(
                                AppHelper.translate("delete_label"),
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.redAccent),
                              ),
                            ],
                          ),
                        ),
                      ]);
                    }
                    return menuItems;
                  },
                ),
              ],
            ),
          ],
        ),
      );
    });
  }
}
