import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/section_list_controller.dart';
import 'section_form_screen.dart';

class SectionManagementScreen extends StatefulWidget {
  const SectionManagementScreen({super.key});

  @override
  State<SectionManagementScreen> createState() => _SectionManagementScreenState();
}

class _SectionManagementScreenState extends State<SectionManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late SectionListController controller;
  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(SectionListController(context: context));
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
    Get.delete<SectionListController>();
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
        title: Text(AppHelper.translate("section_management"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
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
                  Obx(
                    () => Text(
                      "Total ${controller.displayItems.length} Sections",
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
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
        title: Text(AppHelper.translate("section_management"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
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
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 20, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  // Desktop Header
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Sections Overview",
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 18),
                            ),
                            const SizedBox(height: 4),
                            Obx(
                              () => Text(
                                "Total ${controller.displayItems.length} active sections/cohorts",
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            SizedBox(width: 240, child: searchWidget()),
                            const SizedBox(width: 12),
                            topMenu(),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),

                  // Main Content
                  Expanded(child: _buildMainContent(isDesktop: true)),
                ],
              ),
            ),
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
            hintText: "Search section...",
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
                          controller.searchText.text = '';
                          controller.updateDisplayItems();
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

  // --- TOP MENU BUTTONS ---
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;

    return Wrap(
      spacing: 8,
      children: [
        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: const SectionFormScreen());
            controller.refreshData();
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
          borderRadius: BorderRadius.circular(10),
          minimumSize: const Size(40, 45),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 16),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                Text(
                  AppHelper.translate("add_section"),
                  style: body?.copyWith(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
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
        return const Center(child: LoadingAnimationWidget());
      }

      if (controller.displayItems.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(EvaIcons.keypadOutline, size: 42, color: Theme.of(context).dividerColor),
              const SizedBox(height: 12),
              Text(
                AppHelper.translate('no_sections_found').toSentenceCase(),
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(kSpacing, isDesktop ? 20 : kSpacing, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: controller.displayItems.length,
          separatorBuilder: (_, __) => const SizedBox(height: 6),
          itemBuilder: (context, index) {
            final section = controller.displayItems[index];
            return _buildCompactSectionRow(section);
          },
        ),
      );
    });
  }

  // --- COMPACT SECTION ROW ---
  Widget _buildCompactSectionRow(SectionModel section) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppHelper.getBgImageColor(section.id ?? ''),
              borderRadius: BorderRadius.circular(38),
            ),
            child: Center(
              child: Text(
                AppHelper.getInitials(section.name),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  section.name ?? 'Unknown',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (institutionController.schoolSetting.value?.type == 'university')
                      Obx(() {
                        FacultyModel? faculty = controller.faculties.firstWhereOrNull((e) => e.id == section.facultyId);
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Theme.of(context).primaryColor.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Remix.building_2_line, size: 12, color: Theme.of(context).primaryColor),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  faculty?.name ?? 'No Faculty',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Theme.of(context).primaryColor),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    if (institutionController.schoolSetting.value?.type == 'university')
                      Obx(() {
                        DepartmentModel? department = controller.departments.firstWhereOrNull((e) => e.id == section.departmentId);
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Remix.hotel_line, size: 12, color: Colors.orange.shade700),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  department?.name ?? 'No Department',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Colors.orange.shade700),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    Obx(() {
                      TrackMajorModel? trackMajor = controller.trackMajors.firstWhereOrNull((e) => e.id == section.trackMajorId);
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(EvaIcons.bookmarkOutline, size: 12, color: Colors.blue.shade700),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                trackMajor?.name ?? 'No Track/Major',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Colors.blue.shade700),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              PopupMenuButton<String>(
                icon: Icon(EvaIcons.moreHorizontalOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 4,
                offset: const Offset(0, 30),
                onSelected: (value) async {
                  if (value == 'edit') {
                    await AppRoutes.pushGlobalScreen(child: SectionFormScreen(section: section));
                    await controller.refreshData();
                  } else if (value == 'delete') {
                    AppDialog.show(
                      context: context,
                      title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                      content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                      confirmText: AppHelper.translate('yes').toSentenceCase(),
                      cancelText: AppHelper.translate('cancel').toSentenceCase(),
                      onConfirm: () async {
                        bool success = await controller.deleteData(data: section, context: context);
                        if (success) {
                          AppSnackbar.success(context, AppHelper.translate('section_deleted').toSentenceCase());
                          await controller.refreshData();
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
                        child: Row(
                          children: [
                            const Icon(EvaIcons.editOutline, size: 16, color: Colors.orange),
                            const SizedBox(width: 10),
                            Text(AppHelper.translate("edit"), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            const Icon(EvaIcons.trashOutline, size: 16, color: Colors.redAccent),
                            const SizedBox(width: 10),
                            Text(
                              AppHelper.translate("delete_label"),
                              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: Colors.redAccent),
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
  }
}
