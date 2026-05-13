import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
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
import 'package:skulhub/models/user/user_model.dart';

import '../controllers/noticeboard_management_controller.dart';
import 'noticeboard_form_screen.dart';

class NoticeboardManagementScreen extends StatefulWidget {
  const NoticeboardManagementScreen({super.key});

  @override
  State<NoticeboardManagementScreen> createState() => _NoticeboardManagementScreenState();
}

class _NoticeboardManagementScreenState extends State<NoticeboardManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late NoticeboardManagementController controller;
  UserModel? user = Get.find<UserController>().userData.value;

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(NoticeboardManagementController(context: context));
    _searchTextController.addListener(() {
      if (_searchTextController.text.isEmpty || _searchTextController.text.length >= 3) {
        _onSearchTextChanged(_searchTextController.text);
      }
    });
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
    Get.delete<NoticeboardManagementController>();
    super.dispose();
  }

  Color _getStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'active':
        return Colors.green;
      case 'archived':
        return Colors.orange;
      default:
        return Colors.blue;
    }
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
          AppHelper.translate('noticeboard').toTitleCase(),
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
          AppHelper.translate('noticeboard').toTitleCase(),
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
                              AppHelper.translate('noticeboard_overview').toTitleCase(),
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppHelper.translate('manage_notices').toSentenceCase(),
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
                  controller.searchQuery.value = '';
                  controller.refreshData();
                },
              )
            : IconButton(
                onPressed: () {
                  controller.refreshData();
                },
                icon: Icon(EvaIcons.refreshOutline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              ),
      ),
    ),
  );

  // --- TOP MENU BUTTONS ---
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;

    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center, // Alignment center diaktifkan
      children: [
        if (user?.role == 'admin')
          DynamicButton(
            onTap: () async {
              final result = await AppRoutes.pushGlobalScreen(
                child: const NoticeboardFormScreen(),
              );
              if (result != null) await controller.refreshData();
            },
            backgroundColor: primary,
            hoverColor: primary.withOpacity(0.8),
            borderRadius: BorderRadius.circular(12),
            minimumSize: const Size(45, 45), // Minimum size diperbarui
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
          () => DynamicButton(
            isLoading: controller.exporting.value,
            onTap: () => controller.exportToExcel(context),
            backgroundColor: Colors.blueAccent,
            hoverColor: Colors.blueAccent.withOpacity(0.8),
            borderRadius: BorderRadius.circular(12),
            minimumSize: const Size(45, 45), // Disamakan agar selaras
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Remix.file_excel_2_line, color: Colors.white, size: 18),
                if (!isMobile) ...[
                  const SizedBox(width: 6),
                  Text(
                    AppHelper.translate('export').toTitleCase(),
                    style: body?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ],
              ],
            ),
          ),
        ),
        Obx(
          () => PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'status') {
                AppModal.show(
                  context: context,
                  builder: (ctx) => _StatusPickerDialog(
                    selectedStatus: controller.selectedStatus,
                    onStatusSelected: (status) {
                      controller.selectedStatus.value = status;
                      controller.refreshData();
                    },
                  ),
                );
              } else if (value == 'reset') {
                if (controller.selectedStatus.value != null) {
                  controller.selectedStatus.value = null;
                  controller.refreshData(reset: true);
                }
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'status',
                child: Obx(
                  () => Row(
                    children: [
                      Icon(Remix.user_settings_line, size: 20, color: controller.selectedStatus.value != null ? primary : null),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('select_status').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: controller.selectedStatus.value != null ? primary : null,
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
              showBadge: controller.selectedStatus.value != null,
              badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: primary),
              child: Container(
                padding: const EdgeInsets.all(10), // Padding disesuaikan dengan tinggi elemen sebelah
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
        return const Center(child: LoadingAnimationWidget());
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
                child: Icon(EvaIcons.fileTextOutline, size: 48, color: Theme.of(context).primaryColor.withOpacity(0.5)),
              ),
              const SizedBox(height: 16),
              Text(
                AppHelper.translate('no_notices_found').toSentenceCase(),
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
            _buildNoticeboardList(),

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

  Widget _buildNoticeboardList() {
    return Column(
      children: controller.displayItems.asMap().entries.map((entry) {
        final notice = entry.value;
        final statusColor = _getStatusColor(notice.status);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ImageWidget(
                imageUrl: notice.image,
                initial: AppHelper.getInitials(notice.title),
                width: 52,
                height: 52,
                borderRadius: 16,
                bgColor: AppHelper.getBgImageColor(notice.id ?? ''),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notice.title ?? '',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(EvaIcons.clockOutline, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            AppHelper.dateFormat(timestamp: notice.createdAt, format: 'dd MMM yyyy HH:mm'),
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 11,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        AppHelper.translate(notice.status ?? '').toUpperCase(),
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (user?.role == 'admin')
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'edit') {
                      final result = await AppRoutes.pushGlobalScreen(child: NoticeboardFormScreen(noticeboard: notice));
                      if (result != null) await controller.refreshData();
                    } else if (value == 'delete') {
                      AppDialog.show(
                        context: context,
                        title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                        content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                        confirmText: AppHelper.translate('yes').toSentenceCase(),
                        cancelText: AppHelper.translate('cancel').toSentenceCase(),
                        onConfirm: () async {
                          bool success = await controller.deleteData(data: notice, context: context);
                          if (success) {
                            AppSnackbar.success(context, AppHelper.translate('notice_deleted').toSentenceCase());
                            await controller.refreshData();
                          } else {
                            AppSnackbar.error(context, AppHelper.translate('error_deleting_notice').toSentenceCase());
                          }
                        },
                      );
                    }
                  },
                  itemBuilder: (context) => [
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
                  ],
                  icon: Icon(EvaIcons.moreVerticalOutline, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 4,
                  offset: const Offset(0, 30),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _StatusPickerDialog extends StatelessWidget {
  final Rxn<String> selectedStatus;
  final Function(String?) onStatusSelected;

  const _StatusPickerDialog({
    required this.selectedStatus,
    required this.onStatusSelected,
  });

  @override
  Widget build(BuildContext context) {
    final statuses = [null, 'active', 'archived'];
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 400),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Theme.of(context).cardColor,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('select_status').toTitleCase(),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: ListView.separated(
                itemCount: statuses.length,
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  color: Theme.of(context).dividerColor.withOpacity(0.1),
                ),
                itemBuilder: (context, index) {
                  final status = statuses[index];
                  final isSelected = selectedStatus.value == status;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      status == null ? AppHelper.translate('all').toSentenceCase() : AppHelper.translate(status).toSentenceCase(),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Theme.of(context).colorScheme.primary : null,
                      ),
                    ),
                    trailing: Radio<String?>(
                      value: status,
                      groupValue: selectedStatus.value,
                      activeColor: Theme.of(context).primaryColor,
                      onChanged: (value) {
                        onStatusSelected(value);
                        Navigator.pop(context);
                      },
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(
                  AppHelper.translate('done').toTitleCase(),
                  style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
