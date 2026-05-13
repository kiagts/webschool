import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/learning_center/views/learning_center_form_screen.dart';
import 'package:skulhub/features/backend/learning_center/views/learning_center_manage_admin_screen.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:badges/badges.dart' as badges;
import '../controllers/learning_center_list_controller.dart';

class LearningCenterManagementScreen extends StatefulWidget {
  const LearningCenterManagementScreen({super.key});

  @override
  State<LearningCenterManagementScreen> createState() => _LearningCenterManagementScreenState();
}

class _LearningCenterManagementScreenState extends State<LearningCenterManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late LearningCenterListController controller;

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(LearningCenterListController(context: context));
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.searchText.text = text;
      controller.currentPage.value = 1;
      controller.lastDocument = null;
      controller.getData();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<LearningCenterListController>();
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
        title: Text(
          AppHelper.translate('learning_centers').toTitleCase(),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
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
              child: Row(
                children: [
                  Expanded(child: searchWidget()),
                  const SizedBox(width: 8),
                  topMenu(isMobile: true),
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
        title: Text(
          AppHelper.translate('learning_centers').toTitleCase(),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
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
                  // Desktop Header
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('learning_centers_overview').toTitleCase(),
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppHelper.translate('manage_learning_centers').toSentenceCase(),
                              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            SizedBox(width: 260, child: searchWidget()),
                            const SizedBox(width: 16),
                            topMenu(),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),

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

  // --- MODERN SEARCH WIDGET ---
  Widget searchWidget() => SizedBox(
    height: 40,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        hintText: AppHelper.translate('search_here').toSentenceCase(),
        hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 13),
        prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        filled: true,
        fillColor: Theme.of(context).scaffoldBackgroundColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.5)),
        ),
        suffixIcon: _searchTextController.text.isNotEmpty
            ? IconButton(
                icon: Icon(EvaIcons.closeCircle, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                onPressed: () {
                  _searchTextController.clear();
                  controller.searchText.text = '';
                  controller.refreshData();
                },
              )
            : null,
      ),
    ),
  );

  // --- TOP MENU BUTTONS ---
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: const LearningCenterFormScreen());
            controller.refreshData();
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
          borderRadius: BorderRadius.circular(12),
          minimumSize: const Size(45, 45),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 18),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                Text(
                  AppHelper.translate('add_new').toTitleCase(),
                  style: body?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ],
            ],
          ),
        ),
        Obx(
          () => PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'visibility') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => VisibilityPickerDialog(
                    selectedVisibility: controller.selectedVisibility,
                    onVisibilitySelected: (visibility) {
                      controller.selectedVisibility.value = visibility;
                      controller.refreshData();
                    },
                  ),
                );
              } else if (value == 'reset') {
                if (controller.selectedVisibility.value != null) {
                  controller.selectedVisibility.value = null;
                  controller.refreshData();
                }
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'visibility',
                child: Obx(
                  () => Row(
                    children: [
                      Icon(Remix.eye_line, size: 20, color: controller.selectedVisibility.value != null ? primary : null),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('select_visibility').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: controller.selectedVisibility.value != null ? primary : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    const Icon(Remix.refresh_line, size: 20),
                    const SizedBox(width: 8),
                    Text(AppHelper.translate('reset').toSentenceCase()),
                  ],
                ),
              ),
            ],
            icon: badges.Badge(
              showBadge: controller.selectedVisibility.value != null,
              badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: primary),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                ),
                child: Icon(EvaIcons.funnelOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --- MAIN CONTENT AREA ---
  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.firstLoading.value) {
        return SizedBox(height: 300, child: const Center(child: LoadingAnimationWidget()));
      }

      if (controller.displayItems.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.05),
                  shape: BoxShape.circle,
                ),
                child: Icon(EvaIcons.bookOpenOutline, size: 48, color: Theme.of(context).primaryColor.withOpacity(0.5)),
              ),
              const SizedBox(height: 16),
              Text(
                AppHelper.translate('no_learning_centers_found').toSentenceCase(),
                style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            if (isDesktop) const SizedBox(height: 16),
            _buildLearningCenterList(),

            const SizedBox(height: 24),

            // INFINITE PAGINATION LOAD MORE BUTTON
            if (controller.hasMorePages.value)
              Center(
                child: DynamicButton(
                  onTap: controller.isLoading.value
                      ? null
                      : () {
                          SchedulerBinding.instance.addPostFrameCallback((_) {
                            controller.loadMore();
                          });
                        },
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

  Widget _buildLearningCenterList() {
    return ListView.separated(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: controller.displayItems.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final learningCenter = controller.displayItems[index];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppHelper.getBgImageColor(learningCenter.id ?? ''),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    AppHelper.getInitials(learningCenter.name ?? ''),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      learningCenter.name ?? AppHelper.translate('unknown'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      learningCenter.description ?? AppHelper.translate('unknown'),
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        learningCenter.visibility?.toUpperCase() ?? AppHelper.translate('unknown').toUpperCase(),
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).primaryColor,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) async {
                  if (value == 'edit') {
                    await AppRoutes.pushGlobalScreen(child: LearningCenterFormScreen(learningCenter: learningCenter));
                    await controller.refreshData();
                  } else if (value == 'delete') {
                    AppDialog.show(
                      context: context,
                      title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                      content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                      confirmText: AppHelper.translate('yes').toSentenceCase(),
                      cancelText: AppHelper.translate('cancel').toSentenceCase(),
                      onConfirm: () async {
                        bool success = await controller.deleteData(data: learningCenter, context: context);
                        if (success) {
                          AppSnackbar.success(context, AppHelper.translate('learning_center_deleted').toSentenceCase());
                          await controller.refreshData();
                        } else {
                          AppSnackbar.error(context, AppHelper.translate('error_deleting_learning_center').toSentenceCase());
                        }
                      },
                    );
                  } else if (value == 'manage_admins') {
                    await AppRoutes.pushGlobalScreen(child: LearningCenterManageAdminScreen(learningCenter: learningCenter));
                    await controller.refreshData();
                  }
                },
                itemBuilder: (context) {
                  final currentUser = Get.find<UserController>().userData.value;
                  List<PopupMenuItem<String>> items = [];
                  if (currentUser?.role == 'admin') {
                    items.addAll([
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            const Icon(Remix.pencil_line, size: 20, color: Colors.orange),
                            const SizedBox(width: 12),
                            Text(AppHelper.translate('edit').toSentenceCase(), style: const TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'manage_admins',
                        child: Row(
                          children: [
                            const Icon(Remix.user_settings_line, size: 20),
                            const SizedBox(width: 12),
                            Text(AppHelper.translate('manage_admins').toSentenceCase(), style: const TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        enabled: false,
                        height: 10,
                        padding: EdgeInsets.zero,
                        child: Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            const Icon(Remix.delete_bin_4_line, size: 20, color: Colors.redAccent),
                            const SizedBox(width: 12),
                            Text(
                              AppHelper.translate('delete').toSentenceCase(),
                              style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.redAccent),
                            ),
                          ],
                        ),
                      ),
                    ]);
                  }
                  return items;
                },
                icon: Icon(EvaIcons.moreVerticalOutline, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 4,
                offset: const Offset(0, 30),
              ),
            ],
          ),
        );
      },
    );
  }
}

class VisibilityPickerDialog extends StatelessWidget {
  final RxnString selectedVisibility;
  final Function(String?) onVisibilitySelected;

  const VisibilityPickerDialog({
    super.key,
    required this.selectedVisibility,
    required this.onVisibilitySelected,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        AppHelper.translate('select_visibility').toSentenceCase(),
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
      ),
      content: Obx(
        () => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<String?>(
              title: Text(AppHelper.translate('all').toSentenceCase()),
              value: null,
              groupValue: selectedVisibility.value,
              activeColor: Theme.of(context).primaryColor,
              onChanged: (value) {
                onVisibilitySelected(value);
                Navigator.pop(context);
              },
            ),
            RadioListTile<String>(
              title: Text(AppHelper.translate('public').toSentenceCase()),
              value: 'public',
              groupValue: selectedVisibility.value,
              activeColor: Theme.of(context).primaryColor,
              onChanged: (value) {
                onVisibilitySelected(value);
                Navigator.pop(context);
              },
            ),
            RadioListTile<String>(
              title: Text(AppHelper.translate('private').toSentenceCase()),
              value: 'private',
              groupValue: selectedVisibility.value,
              activeColor: Theme.of(context).primaryColor,
              onChanged: (value) {
                onVisibilitySelected(value);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            AppHelper.translate('cancel').toSentenceCase(),
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
          ),
        ),
      ],
    );
  }
}
