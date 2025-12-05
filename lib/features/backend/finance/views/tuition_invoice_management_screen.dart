// screens/finance/tuition_invoice_management_screen.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/finance/views/tuition_invoices_form_screen.dart';
import 'package:skulhub/models/finance/invoice_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:badges/badges.dart' as badges;

import '../components/classroom_picker_dialog.dart';
import '../controllers/tuition_invoice_list_controller.dart';
import 'package:skulhub/utils/ui/app_dialog.dart'; // Import for AppDialog
import 'package:skulhub/utils/ui/app_snackbar.dart'; // Import for AppSnackbar

class TuitionInvoiceManagementScreen extends StatefulWidget {
  const TuitionInvoiceManagementScreen({super.key});

  @override
  State<TuitionInvoiceManagementScreen> createState() => _TuitionInvoiceManagementScreenState();
}

class _TuitionInvoiceManagementScreenState extends State<TuitionInvoiceManagementScreen> {
  late TextEditingController _searchController;
  late TuitionInvoiceListController controller;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    controller = Get.put(TuitionInvoiceListController(context: context));

    // Manual search handling — no listener
    _searchController.addListener(() {
      controller.onSearchChanged(_searchController.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    Get.delete<TuitionInvoiceListController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileView(),
      desktopBuilder: (context, constraints) => desktopView(),
    );
  }

  Widget mobileView() {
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
        Expanded(
          child: Obx(
            () => controller.firstLoading.value
                ? const LoadingAnimationWidget()
                : controller.displayItems.isEmpty
                ? Center(child: Text(AppHelper.translate('no_invoices_found').toSentenceCase()))
                : ListView.builder(
                    padding: const EdgeInsets.all(kSpacing),
                    itemCount: controller.displayItems.length,
                    itemBuilder: (_, i) => invoiceCard(controller.displayItems[i]),
                  ),
          ),
        ),
        _paginationBar(),
      ],
    );
  }

  Widget desktopView() {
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
                ? const LoadingAnimationWidget()
                : controller.displayItems.isEmpty
                ? Center(child: Text(AppHelper.translate('no_invoices_found').toSentenceCase()))
                : ListView.builder(
                    padding: const EdgeInsets.all(kSpacing),
                    itemCount: controller.displayItems.length,
                    itemBuilder: (_, i) => invoiceCard(controller.displayItems[i]),
                  ),
          ),
        ),
        _paginationBar(),
      ],
    );
  }

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: _searchController,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).canvasColor,
        hintText: AppHelper.translate('search_invoices').toSentenceCase(),
        borderRadius: 30,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: IconButton(
          onPressed: () {
            _searchController.clear();
            // This still calls the controller method to update the search query and trigger the filter
            controller.onSearchChanged('');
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
        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: TuitionInvoicesFormScreen());
            controller.refreshData();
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
        Obx(
          () => PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'classroom') {
                AppModal.show(
                  context: context,
                  builder: (_) => ClassroomPickerDialog(
                    selectedClassroom: controller.selectedClassroom,
                    onClassroomSelected: (classroom) {
                      // Calls controller method which handles internal reset/update
                      controller.onClassroomChanged(classroom);
                    },
                  ),
                );
              } else if (value == 'running_year') {
                AppModal.show(
                  context: context,
                  builder: (_) => _RunningYearPickerDialog(
                    selectedRunningYear: controller.selectedRunningYear,
                    runningYears: controller.runningYears,
                    onRunningYearSelected: (year) {
                      // Calls controller method which handles internal reset/update
                      controller.onRunningYearChanged(year);
                    },
                  ),
                );
              } else if (value == 'reset') {
                // FIX: Use the controller's self-contained refreshData method
                controller.refreshData();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'classroom',
                child: Obx(
                  () => Row(
                    children: [
                      Icon(Remix.building_2_line, size: 20, color: controller.selectedClassroom.value != null ? Theme.of(context).colorScheme.primary : null),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('select_classroom').toSentenceCase(),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: controller.selectedClassroom.value != null ? Theme.of(context).colorScheme.primary : null),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'running_year',
                child: Obx(
                  () => Row(
                    children: [
                      Icon(Remix.calendar_line, size: 20, color: controller.selectedRunningYear.value != null ? Theme.of(context).colorScheme.primary : null),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('select_running_year').toSentenceCase(),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: controller.selectedRunningYear.value != null ? Theme.of(context).colorScheme.primary : null),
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
              showBadge: controller.selectedClassroom.value != null || controller.selectedRunningYear.value != null,
              badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: Theme.of(context).colorScheme.primary),
              child: Icon(EvaIcons.funnelOutline, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
            ),
          ),
        ),
      ],
    );
  }

  Widget invoiceCard(TuitionInvoiceModel invoice) {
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(invoice.title, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  invoice.description.isEmpty ? 'No description' : invoice.description,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(AppHelper.formatCurrency(invoice.amount, invoice.currency), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 20)),
                Text(
                  '${AppHelper.translate('issued_at').toTitleCase()} : ${AppHelper.dateFormat(timestamp: invoice.issuedAt, format: 'dd MMM yyyy')}',
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${AppHelper.translate('due_at').toTitleCase()} : ${AppHelper.dateFormat(timestamp: invoice.dueDate, format: 'dd MMM yyyy')}',
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${AppHelper.translate('running_year').toTitleCase()} : ${invoice.runningYear}',
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontStyle: FontStyle.italic),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  children: [
                    if (invoice.isGlobal) Text(AppHelper.translate('all_students'), style: TextStyle(fontSize: 12, color: Colors.blue)),
                    if (invoice.targetClassroomIds.isNotEmpty)
                      Obx(() {
                        final classroomNames = invoice.targetClassroomIds.map((id) => controller.classroomMap[id]?.name ?? 'Unknown').join(', ');

                        return Text(classroomNames, style: TextStyle(fontSize: 12, color: Colors.teal));
                      }),
                  ],
                ),
              ],
            ),
          ),
          // Add PopupMenuButton here
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'report') {
                // Implement report functionality (e.g., show a dialog, navigate to report screen)
                AppSnackbar.info(context, 'Report functionality is not yet implemented.'.toSentenceCase());
              } else if (value == 'edit') {
                await AppRoutes.pushGlobalScreen(child: TuitionInvoicesFormScreen(invoiceData: invoice));
                await controller.refreshData(); // Refresh after potential edit
              } else if (value == 'delete') {
                AppDialog.show(
                  context: context,
                  title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                  content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                  confirmText: AppHelper.translate('yes').toSentenceCase(),
                  cancelText: AppHelper.translate('cancel').toSentenceCase(),
                  onConfirm: () async {
                    // Assuming controller.deleteData is available or using a similar method
                    // Since it's not in TuitionInvoiceListController, we'll simulate the call
                    // In a real app, you would implement deleteInvoice in the controller
                    bool success = await controller.deleteInvoice(data: invoice); // Placeholder for actual delete call
                    if (success) {
                      AppSnackbar.success(context, AppHelper.translate('invoice_deleted').toSentenceCase());
                      await controller.refreshData();
                    } else {
                      AppSnackbar.error(context, AppHelper.translate('error_deleting_invoice').toSentenceCase());
                    }
                  },
                );
              }
            },
            itemBuilder: (context) {
              // Note: Role check is not implemented here but can be added as in classroom_management_screen
              return [
                PopupMenuItem(
                  value: 'report',
                  child: Row(
                    children: [
                      const Icon(Remix.file_text_line, size: 20, color: Colors.indigo),
                      const SizedBox(width: 8),
                      Text(AppHelper.translate('report').toSentenceCase()),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      const Icon(Remix.pencil_line, size: 20, color: Colors.orange),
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
              ];
            },
            icon: Icon(EvaIcons.moreVertical, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
          ),
        ],
      ),
    );
  }

  Widget _paginationBar() {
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
                  (controller.currentPage.value * controller.pageSize).clamp(0, controller.totalInvoices.value).toString(),
                  controller.totalInvoices.value.toString(),
                ],
              ).toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
            ),
            Row(
              children: [
                DynamicButton(
                  onTap: controller.currentPage.value > 1 ? controller.previousPage : null,
                  builder: (_) => const Icon(Remix.arrow_left_s_line, color: Colors.white),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text('${controller.currentPage.value}', style: const TextStyle(fontSize: 13)),
                const SizedBox(width: 8),
                DynamicButton(
                  onTap: controller.hasMorePages.value ? controller.nextPage : null,
                  builder: (_) => const Icon(Remix.arrow_right_s_line, color: Colors.white),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
          ],
        ),
      ),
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
            AppHelper.translate('select_running_year').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: 300),
            child: ListView.separated(
              itemCount: runningYears.length + 1,
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
              ),
              itemBuilder: (ctx, index) {
                if (index == 0) {
                  final isSelected = selectedRunningYear.value == null;
                  return ListTile(
                    title: Text(
                      AppHelper.translate('all').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Theme.of(context).colorScheme.primary : null,
                      ),
                    ),
                    trailing: Radio<String?>(
                      value: null,
                      groupValue: selectedRunningYear.value,
                      onChanged: (value) {
                        onRunningYearSelected(value);
                        Navigator.pop(context);
                      },
                    ),
                  );
                }
                final year = runningYears[index - 1];
                final isSelected = selectedRunningYear.value == year;
                return ListTile(
                  title: Text(
                    year,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Theme.of(context).colorScheme.primary : null,
                    ),
                  ),
                  trailing: Radio<String?>(
                    value: year,
                    groupValue: selectedRunningYear.value,
                    onChanged: (value) {
                      onRunningYearSelected(value);
                      Navigator.pop(ctx);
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
