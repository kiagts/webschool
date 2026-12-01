import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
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
        title: Text(AppHelper.translate("polling_elections"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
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
        title: Text(AppHelper.translate("polling_elections"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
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
                              AppHelper.translate("manage_elections"),
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 18),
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
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.1)),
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
                Text(
                  AppHelper.translate("create_poll"),
                  style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // --- DIALOG UBAH STATUS & TABULASI ---
  void _showStatusDialog(PollingModel poll) {
    PollingStatus selectedStatus = poll.status ?? PollingStatus.draft;
    DateTime? selectedCountedAt = poll.countedAt?.toDate();

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black.withOpacity(0.5),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, anim1, anim2) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: StatefulBuilder(
              builder: (context, setState) {
                final isDark = Theme.of(context).brightness == Brightness.dark;
                final textMain = Theme.of(context).colorScheme.onSurface;
                final textSub = Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
                final borderColor = isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);

                return Container(
                  width: 400,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: borderColor),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 40, spreadRadius: 5)],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: Colors.blueAccent.withOpacity(0.1), shape: BoxShape.circle),
                            child: const Icon(EvaIcons.swapOutline, color: Colors.blueAccent, size: 24),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate("change_status"),
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textMain),
                                ),
                                Text(AppHelper.translate("manage_polling_status"), style: TextStyle(fontSize: 12, color: textSub)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      Text(
                        AppHelper.translate("choose_new_status"),
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.0),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<PollingStatus>(
                            value: selectedStatus,
                            isExpanded: true,
                            icon: Icon(Remix.arrow_down_s_line, color: textSub),
                            items: PollingStatus.values.map((s) {
                              return DropdownMenuItem(
                                value: s,
                                child: Text(
                                  s.name.toUpperCase(),
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textMain),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => selectedStatus = val);
                              }
                            },
                          ),
                        ),
                      ),

                      AnimatedSize(
                        duration: const Duration(milliseconds: 300),
                        child: selectedStatus == PollingStatus.completed
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 16),
                                  Text(
                                    AppHelper.translate("start_tabulation_counted_at"),
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.0),
                                  ),
                                  const SizedBox(height: 8),
                                  InkWell(
                                    onTap: () async {
                                      DateTime? date = await showDatePicker(
                                        context: context,
                                        initialDate: selectedCountedAt ?? DateTime.now(),
                                        firstDate: DateTime(2000),
                                        lastDate: DateTime(2100),
                                      );
                                      if (date != null) {
                                        if (!context.mounted) return;
                                        TimeOfDay? time = await showTimePicker(
                                          context: context,
                                          initialTime: TimeOfDay.fromDateTime(selectedCountedAt ?? DateTime.now()),
                                        );
                                        if (time != null) {
                                          setState(() {
                                            selectedCountedAt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
                                          });
                                        }
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).scaffoldBackgroundColor,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            selectedCountedAt != null ? DateFormat("dd MMM yyyy HH:mm").format(selectedCountedAt!) : "Otomatis (Sekarang)",
                                            style: TextStyle(fontSize: 13, color: textMain, fontWeight: FontWeight.w500),
                                          ),
                                          if (selectedCountedAt != null)
                                            InkWell(
                                              onTap: () => setState(() => selectedCountedAt = null),
                                              child: const Icon(Remix.close_circle_fill, color: Colors.redAccent, size: 18),
                                            )
                                          else
                                            Icon(Remix.calendar_event_line, color: textSub, size: 18),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(AppHelper.translate("leave_blank_for_auto_count"), style: TextStyle(fontSize: 10, color: textSub)),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),

                      const SizedBox(height: 32),
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                              child: Text(
                                AppHelper.translate("cancel_id"),
                                style: TextStyle(color: textSub, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                controller.changeStatus(poll, selectedStatus, selectedCountedAt, context);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Theme.of(context).primaryColor,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: Text(
                                AppHelper.translate("save_id"),
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.firstLoading.value) return const Center(child: LoadingAnimationWidget());
      if (controller.displayItems.isEmpty) return Center(child: Text(AppHelper.translate("no_pollings_found")));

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
                          Text(poll.title ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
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

                    // --- Popup Menu Button ---
                    PopupMenuButton<String>(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onSelected: (val) async {
                        if (val == 'view') {
                          if (poll.id != null) {
                            context.push('/polling/${poll.id}');
                          }
                        } else if (val == 'status') {
                          _showStatusDialog(poll);
                        } else if (val == 'edit') {
                          final result = await AppRoutes.pushGlobalScreen(child: PollingFormScreen(polling: poll));
                          if (result != null) await controller.refreshData();
                        } else if (val == 'delete') {
                          AppDialog.show(
                            context: context,
                            title: AppHelper.translate("delete_polling"),
                            content: AppHelper.translate("confirm_delete_polling"),
                            confirmText: AppHelper.translate("delete_id"),
                            cancelText: 'Batal',
                            onConfirm: () async {
                              bool success = await controller.deleteData(data: poll, context: context);
                              if (success) {
                                AppSnackbar.success(context, AppHelper.translate("successfully_deleted"));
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
                              Icon(EvaIcons.eyeOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                              const SizedBox(width: 10),
                              Text(AppHelper.translate("view_detail"), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                            ],
                          ),
                        ),
                        // Soft Divider Custom
                        PopupMenuItem(
                          height: 8,
                          enabled: false,
                          child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.1), height: 1),
                        ),
                        PopupMenuItem(
                          value: 'status',
                          child: Row(
                            children: [
                              Icon(EvaIcons.swapOutline, size: 18, color: Colors.blueAccent),
                              SizedBox(width: 10),
                              Text(AppHelper.translate("change_status"), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(EvaIcons.edit2Outline, size: 18, color: Colors.orange),
                              SizedBox(width: 10),
                              Text(AppHelper.translate("edit_polling"), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          height: 8,
                          enabled: false,
                          child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.1), height: 1),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(EvaIcons.trash2Outline, size: 18, color: Colors.redAccent),
                              SizedBox(width: 10),
                              Text(
                                AppHelper.translate("delete_label"),
                                style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w500, fontSize: 13),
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

            if (controller.hasMorePages.value)
              DynamicButton(
                onTap: () => SchedulerBinding.instance.addPostFrameCallback((_) => controller.loadMore()),
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(20),
                builder: (isHovered) => Text(AppHelper.translate("load_more"), style: TextStyle(color: Theme.of(context).primaryColor)),
              ),
          ],
        ),
      );
    });
  }
}
