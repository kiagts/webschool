import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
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

import '../controllers/event_management_controller.dart';
import 'event_form_screen.dart';

class EventManagementScreen extends StatefulWidget {
  const EventManagementScreen({super.key});

  @override
  State<EventManagementScreen> createState() => _EventManagementScreenState();
}

class _EventManagementScreenState extends State<EventManagementScreen> with AutomaticKeepAliveClientMixin {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late EventManagementController controller;
  UserModel? user = Get.find<UserController>().userData.value;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(EventManagementController(context: context));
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
    Get.delete<EventManagementController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget mobileBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 180, child: searchWidget()),
              topMenu(isMobile: true),
            ],
          ),
        ),
        Obx(
          () => controller.firstLoading.value
              ? SizedBox(height: 200, child: LoadingAnimationWidget())
              : controller.displayItems.isEmpty
              ? SizedBox(
                  height: 200,
                  child: Center(
                    child: Text(
                      AppHelper.translate('no_events_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(kSpacing),
                      child: _buildEventList(),
                    ),
                    SafeArea(top: false, child: _buildPagination()),
                  ],
                ),
        ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 240, child: searchWidget()),
              topMenu(),
            ],
          ),
        ),
        Expanded(
          child: Obx(
            () => controller.firstLoading.value
                ? LoadingAnimationWidget()
                : controller.displayItems.isEmpty
                ? Center(
                    child: Text(
                      AppHelper.translate('no_events_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : SingleChildScrollView(
                    padding: EdgeInsets.all(kSpacing),
                    child: Column(
                      children: [
                        _buildEventList(),
                        _buildPagination(),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: _searchTextController,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).canvasColor,
        hintText: AppHelper.translate('search_here').toSentenceCase(),
        borderRadius: 30,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: IconButton(
          onPressed: () {
            _searchTextController.clear();
            controller.refreshData();
          },
          icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
      ),
    ),
  );

  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodyMedium;

    return Wrap(
      spacing: kSpacing,
      children: [
        if (user?.role == 'admin')
          DynamicButton(
            onTap: () async {
              final result = await AppRoutes.pushGlobalScreen(
                child: const EventFormScreen(),
              );
              if (result != null) await controller.refreshData();
            },
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EvaIcons.plus, color: Colors.white),
                if (!isMobile) ...[
                  SizedBox(width: 4),
                  Text(AppHelper.translate('add_new').toTitleCase(), style: body?.copyWith(color: Colors.white, fontSize: 13)),
                ],
              ],
            ),
            backgroundColor: primary,
            hoverColor: primary.withOpacity(0.8),
          ),
        // Obx(
        //   () => DynamicButton(
        //     isLoading: controller.exporting.value,
        //     onTap: () => controller.exportToExcel(context),
        //     builder: (isHovered) => Row(
        //       mainAxisSize: MainAxisSize.min,
        //       children: [
        //         Icon(Remix.file_excel_2_line, color: Colors.white),
        //         if (!isMobile) ...[
        //           SizedBox(width: 4),
        //           Text(AppHelper.translate('export_to_excel').toTitleCase(), style: body?.copyWith(color: Colors.white, fontSize: 13)),
        //         ],
        //       ],
        //     ),
        //     backgroundColor: Colors.blueAccent,
        //     hoverColor: Colors.blueAccent.withOpacity(0.8),
        //   ),
        // ),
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
                      Icon(Remix.user_settings_line, size: 20, color: controller.selectedStatus.value != null ? Theme.of(context).colorScheme.primary : null),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('select_status').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: controller.selectedStatus.value != null ? Theme.of(context).colorScheme.primary : null,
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
              badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: Theme.of(context).colorScheme.primary),
              child: Icon(EvaIcons.funnelOutline, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEventList() {
    return Obx(
      () => Column(
        children: controller.displayItems.asMap().entries.map((entry) {
          final event = entry.value;
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ImageWidget(
                  imageUrl: event.image,
                  initial: AppHelper.getInitials(event.title),
                  width: 45,
                  height: 45,
                  borderRadius: 45,
                  bgColor: AppHelper.getBgImageColor(event.id ?? ''),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title ?? '',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${AppHelper.dateFormat(timestamp: event.startAt, format: 'dd MMM yyyy HH:mm')} - ${AppHelper.dateFormat(timestamp: event.endAt, format: 'dd MMM yyyy HH:mm')}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        ),
                      ),
                      Text(
                        AppHelper.translate(event.status ?? ''),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                if (user?.role == 'admin')
                  PopupMenuButton<String>(
                    onSelected: (value) async {
                      if (value == 'edit') {
                        final result = await AppRoutes.pushGlobalScreen(child: EventFormScreen(event: event));
                        if (result != null) await controller.refreshData();
                      } else if (value == 'delete') {
                        AppDialog.show(
                          context: context,
                          title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                          content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                          confirmText: AppHelper.translate('yes').toSentenceCase(),
                          cancelText: AppHelper.translate('cancel').toSentenceCase(),
                          onConfirm: () async {
                            bool success = await controller.deleteData(data: event, context: context);
                            if (success) {
                              AppSnackbar.success(context, AppHelper.translate('event_deleted').toSentenceCase());
                              await controller.refreshData();
                            } else {
                              AppSnackbar.error(context, AppHelper.translate('error_deleting_event').toSentenceCase());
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
                            const Icon(Remix.pencil_line, size: 20, color: Colors.blue),
                            const SizedBox(width: 8),
                            Text(AppHelper.translate('edit').toSentenceCase()),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            const Icon(Remix.delete_bin_4_line, size: 20, color: Colors.red),
                            const SizedBox(width: 8),
                            Text(AppHelper.translate('delete').toSentenceCase()),
                          ],
                        ),
                      ),
                    ],
                    icon: Icon(EvaIcons.moreVertical, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                  ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildPagination() {
    return Obx(
      () => Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              AppHelper.translate(
                'showing_entries',
                args: [
                  ((controller.currentPage.value - 1) * controller.pageSize + 1).toString(),
                  (controller.currentPage.value * controller.pageSize).clamp(0, controller.totalEvents.value).toString(),
                  controller.totalEvents.value.toString(),
                ],
              ).toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
            ),
            Row(
              children: [
                DynamicButton(
                  onTap: controller.currentPage.value > 1 ? () => controller.previousPage() : null,
                  builder: (isHovered) => Icon(
                    Remix.arrow_left_s_line,
                    color: Colors.white,
                  ),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                ),
                const SizedBox(width: 8),
                Text(
                  '${controller.currentPage.value}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                ),
                const SizedBox(width: 8),
                DynamicButton(
                  onTap: controller.hasMorePages.value ? () => controller.nextPage() : null,
                  builder: (isHovered) => Icon(
                    Remix.arrow_right_s_line,
                    color: Colors.white,
                  ),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                ),
              ],
            ),
          ],
        ),
      ),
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
    final statuses = [null, 'active', 'cancelled', 'completed'];
    return Container(
      constraints: BoxConstraints(maxWidth: 600),
      margin: EdgeInsets.all(kSpacing),
      padding: EdgeInsets.all(kSpacing * 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kBorderRadius),
        color: Theme.of(context).cardColor,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('select_status').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: 300),
            child: ListView.separated(
              itemCount: statuses.length,
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
              ),
              itemBuilder: (context, index) {
                final status = statuses[index];
                final isSelected = selectedStatus.value == status;
                return ListTile(
                  title: Text(
                    status == null ? AppHelper.translate('all').toSentenceCase() : AppHelper.translate(status).toSentenceCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Theme.of(context).colorScheme.primary : null,
                    ),
                  ),
                  trailing: Radio<String?>(
                    value: status,
                    groupValue: selectedStatus.value,
                    onChanged: (value) {
                      onStatusSelected(value);
                      Navigator.pop(context);
                    },
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                AppHelper.translate('done').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
