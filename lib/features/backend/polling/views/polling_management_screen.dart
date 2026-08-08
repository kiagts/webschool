import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../models/polling/polling_model.dart';
import '../controllers/polling_management_controller.dart';
import 'polling_detail_screen.dart';
import 'polling_form_screen.dart';

class PollingManagementScreen extends StatefulWidget {
  const PollingManagementScreen({super.key});

  @override
  State<PollingManagementScreen> createState() => _PollingManagementScreenState();
}

class _PollingManagementScreenState extends State<PollingManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late PollingManagementController controller;

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(PollingManagementController(context: context));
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
    Get.delete<PollingManagementController>();
    super.dispose();
  }

  Color _getStatusColor(PollingStatus? status) {
    switch (status) {
      case PollingStatus.active:
        return Colors.green;
      case PollingStatus.completed:
        return Colors.blue;
      case PollingStatus.cancelled:
        return Colors.redAccent;
      case PollingStatus.draft:
        return Colors.orange;
      default:
        return Colors.grey;
    }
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
        title: const Text("Polling & Elections", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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

  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Polling & Elections", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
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
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Manage Elections",
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
                            ),
                            const SizedBox(height: 4),
                            Obx(
                              () => Text(
                                "Showing ${controller.totalPollings.value} active polls",
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                              ),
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
    height: 40,
    child: TextField(
      controller: _searchTextController,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        hintText: 'Search here...',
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
      ),
    ),
  );

  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;

    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(child: const PollingFormScreen());
            if (result != null) await controller.refreshData();
          },
          backgroundColor: primary,
          borderRadius: BorderRadius.circular(12),
          minimumSize: const Size(45, 45),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 18),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                const Text(
                  "Create Poll",
                  style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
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
      if (controller.firstLoading.value) return const Center(child: LoadingAnimationWidget());
      if (controller.displayItems.isEmpty) return const Center(child: Text("No pollings found."));

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(kSpacing, 16, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            ...controller.displayItems.map((poll) {
              final statusColor = _getStatusColor(poll.status);
              final String statusStr = PollingModel.pollingStatusString(poll.status) ?? 'unknown';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
                ),
                child: Row(
                  children: [
                    // --- Menggunakan ImageWidget untuk Polling Banner ---
                    ImageWidget(
                      imageUrl: poll.bannerImage,
                      initial: AppHelper.getInitials(poll.title ?? 'PL'),
                      width: 52,
                      height: 52,
                      borderRadius: 12,
                      bgColor: AppHelper.getBgImageColor(poll.id ?? ''),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(poll.title ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          const SizedBox(height: 4),
                          Text(
                            "${poll.options?.length ?? 0} Candidates",
                            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        statusStr.toUpperCase(),
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: statusColor),
                      ),
                    ),
                    const SizedBox(width: 16),

                    // --- Popup Menu Button yang sudah diperbarui ---
                    PopupMenuButton<String>(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onSelected: (val) async {
                        if (val == 'view') {
                          if (poll.id != null) {
                            await AppRoutes.pushGlobalScreen(
                              child: PollingDetailScreen(pollingId: poll.id!),
                            );
                            await controller.refreshData();
                          }
                        } else if (val == 'edit') {
                          final result = await AppRoutes.pushGlobalScreen(child: PollingFormScreen(polling: poll));
                          if (result != null) await controller.refreshData();
                        } else if (val == 'delete') {
                          AppDialog.show(
                            context: context,
                            title: 'Delete Polling',
                            content: 'Apakah Anda yakin ingin menghapus polling ini secara permanen?',
                            confirmText: 'Hapus',
                            cancelText: 'Batal',
                            onConfirm: () async {
                              bool success = await controller.deleteData(data: poll, context: context);
                              if (success) {
                                AppSnackbar.success(context, 'Berhasil dihapus');
                                await controller.refreshData();
                              }
                            },
                          );
                        }
                      },
                      itemBuilder: (ctx) => [
                        PopupMenuItem(
                          value: 'view',
                          child: Row(
                            children: [
                              Icon(EvaIcons.eyeOutline, size: 18, color: Theme.of(context).primaryColor),
                              const SizedBox(width: 10),
                              const Text('View Detail', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: const [
                              Icon(EvaIcons.edit2Outline, size: 18, color: Colors.orange),
                              SizedBox(width: 10),
                              Text('Edit Polling', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: const [
                              Icon(EvaIcons.trash2Outline, size: 18, color: Colors.redAccent),
                              SizedBox(width: 10),
                              Text(
                                'Delete',
                                style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ],
                      icon: Icon(EvaIcons.moreVerticalOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                    ),
                  ],
                ),
              );
            }).toList(),

            // --- Tombol Load More untuk Paginasi ---
            if (controller.hasMorePages.value)
              DynamicButton(
                onTap: () => SchedulerBinding.instance.addPostFrameCallback((_) => controller.loadMore()),
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(20),
                builder: (isHovered) => Text("Load More", style: TextStyle(color: Theme.of(context).primaryColor)),
              ),
          ],
        ),
      );
    });
  }
}
