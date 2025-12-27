// screens/finance/institution_invoice_management_screen.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/finance/views/institution_invoice_form_screen.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:badges/badges.dart' as badges;

import '../components/classroom_picker_dialog.dart';
import '../controllers/institution_invoice_list_controller.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class InstitutionInvoiceManagementScreen extends StatefulWidget {
  const InstitutionInvoiceManagementScreen({super.key});

  @override
  State<InstitutionInvoiceManagementScreen> createState() => _InstitutionInvoiceManagementScreenState();
}

class _InstitutionInvoiceManagementScreenState extends State<InstitutionInvoiceManagementScreen> {
  late TextEditingController _searchController;
  late InstitutionInvoiceListController controller;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    controller = Get.put(InstitutionInvoiceListController(context: context));

    _searchController.addListener(() {
      controller.onSearchChanged(_searchController.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    Get.delete<InstitutionInvoiceListController>();
    super.dispose();
  }

  /// Determines grid columns based on screen width
  int _getCrossAxisCount(BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    if (width >= 1200) return 3; // Desktop
    if (width >= 700) return 2; // Tablet
    return 1; // Mobile
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final gridCount = _getCrossAxisCount(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // --- Top Bar (Search + Actions) ---
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(
                width: isDesktop ? 300 : 200,
                child: _searchWidget(),
              ),
              _topMenu(isMobile: !isDesktop),
            ],
          ),
        ),

        // --- Grid Content ---
        Obx(
          () {
            if (controller.firstLoading.value) {
              return isDesktop ? Expanded(child: LoadingAnimationWidget()) : SizedBox(height: 150, child: const LoadingAnimationWidget());
            }

            if (controller.displayItems.isEmpty) {
              return isDesktop
                  ? Expanded(child: _emptyState())
                  : SizedBox(
                      height: MediaQuery.of(context).size.height - 400,
                      child: _emptyState(),
                    );
            }

            Widget content = SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: kSpacing / 2),
              child: StaggeredGrid.count(
                crossAxisCount: gridCount,
                mainAxisSpacing: kSpacing,
                crossAxisSpacing: kSpacing,
                children: List.generate(
                  controller.displayItems.length,
                  (index) => invoiceCard(controller.displayItems[index], index),
                ),
              ),
            );

            return isDesktop ? Expanded(child: content) : content;
          },
        ),

        // --- Pagination ---
        _paginationBar(),
        if (!isDesktop) SafeArea(top: false, child: SizedBox()),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // UI COMPONENTS
  // ---------------------------------------------------------------------------

  Widget _searchWidget() => SizedBox(
    height: 44,
    child: TextField(
      controller: _searchController,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).cardColor,
        hintText: AppHelper.translate('search_invoices').toSentenceCase(),
        borderRadius: 14,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.primary),
        suffixIcon: IconButton(
          onPressed: () {
            _searchController.clear();
            controller.onSearchChanged('');
          },
          icon: Icon(EvaIcons.closeCircleOutline, size: 18, color: Theme.of(context).hintColor),
        ),
      ),
    ),
  );

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.all(30),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).dividerColor.withOpacity(0.1),
              ),
              child: Icon(EvaIcons.fileTextOutline, size: 40, color: Colors.grey[400]),
            ),
            const SizedBox(height: 16),
            Text(
              AppHelper.translate('no_invoices_found').toSentenceCase(),
              style: TextStyle(color: Colors.grey[500], fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodyMedium;

    return Wrap(
      spacing: kSpacing,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // Add Button
        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: InstitutionInvoiceFormScreen());
            controller.refreshData();
          },
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 20),
              if (!isMobile) ...[
                const SizedBox(width: 8),
                Text(
                  AppHelper.translate('add_new').toTitleCase(),
                  style: body?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.9),
          borderRadius: BorderRadius.circular(14),
        ),

        // Filter Dropdown
        Obx(
          () => PopupMenuButton<String>(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onSelected: (value) async {
              if (value == 'classroom') {
                AppModal.show(
                  context: context,
                  builder: (_) => ClassroomPickerDialog(
                    selectedClassroom: controller.selectedClassroom,
                    onClassroomSelected: controller.onClassroomChanged,
                  ),
                );
              } else if (value == 'running_year') {
                AppModal.show(
                  context: context,
                  builder: (_) => _RunningYearPickerDialog(
                    selectedRunningYear: controller.selectedRunningYear,
                    runningYears: controller.runningYears,
                    onRunningYearSelected: controller.onRunningYearChanged,
                  ),
                );
              } else if (value == 'reset') {
                controller.refreshData();
              }
            },
            itemBuilder: (_) => [
              _buildPopupMenuItem('classroom', Remix.building_2_line, 'select_classroom', isActive: controller.selectedClassroom.value != null),
              _buildPopupMenuItem('running_year', Remix.calendar_line, 'select_running_year', isActive: controller.selectedRunningYear.value != null),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    const Icon(Remix.refresh_line, size: 18),
                    const SizedBox(width: 10),
                    Text(AppHelper.translate('reset').toSentenceCase(), style: const TextStyle(fontSize: 13)),
                  ],
                ),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
              ),
              child: badges.Badge(
                showBadge: controller.selectedClassroom.value != null || controller.selectedRunningYear.value != null,
                position: badges.BadgePosition.topEnd(top: -2, end: -2),
                badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: primary, padding: const EdgeInsets.all(4)),
                child: Icon(EvaIcons.funnelOutline, size: 20, color: Theme.of(context).textTheme.bodyMedium?.color),
              ),
            ),
          ),
        ),
      ],
    );
  }

  PopupMenuItem<String> _buildPopupMenuItem(String value, IconData icon, String labelKey, {bool isActive = false}) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: isActive ? Theme.of(context).colorScheme.primary : null),
          const SizedBox(width: 10),
          Text(
            AppHelper.translate(labelKey).toSentenceCase(),
            style: TextStyle(fontSize: 13, fontWeight: isActive ? FontWeight.w600 : FontWeight.normal, color: isActive ? Theme.of(context).colorScheme.primary : null),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // INVOICE ITEM CARD
  // ---------------------------------------------------------------------------

  Widget invoiceCard(InstitutionInvoiceModel invoice, int index) {
    // 1. Determine Color Palette
    final List<Color> palette = [
      const Color(0xFF6B4EFF), // Soft Purple
      const Color(0xFFFF8F6B), // Soft Orange
      const Color(0xFF4E9FFF), // Soft Blue
      const Color(0xFF00C48C), // Soft Green
      const Color(0xFFFF4E7E), // Soft Pink
      const Color(0xFF1CB0F6), // Sky Blue
    ];
    final Color accentColor = palette[index % palette.length];

    // 2. Determine Status
    final bool isDraft = !invoice.isPublished;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF909090).withOpacity(0.06),
            offset: const Offset(0, 8),
            blurRadius: 24,
            spreadRadius: -4,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            // Future: Navigate to details if needed
          },
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- Top: Icon, Status, Menu ---
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 50,
                      width: 50,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            accentColor.withOpacity(0.2),
                            accentColor.withOpacity(0.05),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(isDraft ? Remix.edit_circle_line : Remix.file_list_3_fill, color: accentColor, size: 24),
                    ),
                    const Spacer(),

                    // Status Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDraft ? Colors.grey.withOpacity(0.1) : const Color(0xFF00C48C).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isDraft ? Remix.draft_line : Remix.checkbox_circle_line,
                            size: 12,
                            color: isDraft ? Colors.grey : const Color(0xFF00C48C),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isDraft ? 'DRAFT' : 'ACTIVE',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isDraft ? Colors.grey : const Color(0xFF00C48C),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    _buildCardMenu(invoice),
                  ],
                ),

                const SizedBox(height: 18),

                // --- Middle: Amount & Title ---
                Text(
                  AppHelper.formatCurrency(invoice.amount, invoice.currency),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  invoice.title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                    color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.8),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),

                // SPACER INSTEAD OF DIVIDER
                const SizedBox(height: 24),

                // --- Bottom: Details (Target Pill + Dates) ---
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Target Pill
                    _buildTargetPill(invoice),

                    const SizedBox(height: 12),

                    // Dates Row (Issued & Due)
                    Row(
                      children: [
                        // Issued Date
                        Icon(Remix.calendar_2_line, size: 14, color: Theme.of(context).hintColor),
                        const SizedBox(width: 4),
                        Text(
                          AppHelper.dateFormat(timestamp: invoice.issuedAt, format: 'dd MMM yyyy'),
                          style: TextStyle(fontSize: 12, color: Theme.of(context).textTheme.bodySmall?.color),
                        ),

                        const Spacer(),

                        // Due Date
                        Icon(Remix.time_line, size: 14, color: Theme.of(context).hintColor),
                        const SizedBox(width: 4),
                        Text(
                          invoice.dueDate != null ? AppHelper.dateFormat(timestamp: invoice.dueDate, format: 'dd MMM yyyy') : "No Date",
                          style: TextStyle(color: _getDueDateColor(invoice.dueDate), fontWeight: FontWeight.w600, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- Target Pill Logic ---
  Widget _buildTargetPill(InstitutionInvoiceModel invoice) {
    Color pillColor;
    IconData icon;
    String label;
    bool isInteractive = false;

    switch (invoice.targetType) {
      case InvoiceTargetType.allStudents:
        pillColor = Colors.blue;
        icon = Remix.earth_line;
        label = AppHelper.translate('all_students');
        break;
      case InvoiceTargetType.byClassroom:
        pillColor = Colors.purple;
        icon = Remix.building_4_line;
        label = "By Classrooms";
        isInteractive = true;
        break;
      case InvoiceTargetType.byStudent:
        pillColor = Colors.teal;
        icon = Remix.user_smile_line;
        label = "By Students";
        isInteractive = true;
        break;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isInteractive ? () => _showTargetDetails(invoice) : null,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: pillColor.withOpacity(0.1),
            border: Border.all(color: pillColor.withOpacity(0.3)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: pillColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: pillColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTargetDetails(InstitutionInvoiceModel invoice) {
    String title = "";
    Widget content;

    if (invoice.targetType == InvoiceTargetType.byClassroom) {
      title = AppHelper.translate('target_classrooms');

      // 1. Wrap of Classrooms (Soft Pills)
      content = SingleChildScrollView(
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: invoice.targetClassroomIds.map((id) {
            final name = controller.classroomMap[id]?.name ?? 'Unknown';
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.purple.withOpacity(0.08),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.purple.withOpacity(0.2)),
              ),
              child: Text(
                name,
                style: const TextStyle(
                  color: Colors.purple,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            );
          }).toList(),
        ),
      );
    } else if (invoice.targetType == InvoiceTargetType.byStudent) {
      title = AppHelper.translate('target_students');

      // 2. List of Students (Image, Name, ID)
      content = ListView.separated(
        shrinkWrap: true,
        itemCount: invoice.targetStudentIds.length,
        separatorBuilder: (context, index) => Divider(
          color: Theme.of(context).dividerColor.withOpacity(0.5),
          height: 1,
        ),
        itemBuilder: (context, index) {
          final id = invoice.targetStudentIds[index];
          final student = controller.studentMap[id];

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Row(
              children: [
                // Avatar
                ImageWidget(
                  imageUrl: student?.image,
                  width: 40,
                  height: 40,
                  borderRadius: 40,
                  bgColor: AppHelper.getBgImageColor(student?.id),
                  initial: AppHelper.getInitials(student?.name),
                ),
                const SizedBox(width: 12),
                // Text Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student?.name ?? "Unknown Student",
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ID: ${student?.regId}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).hintColor,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
    } else {
      content = const SizedBox();
    }

    AppModal.show(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
        ),
        width: 450, // Slightly wider for better student list view
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title.toTitleCase(),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(EvaIcons.close),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Flexible(child: content),
          ],
        ),
      ),
    );
  }

  // Helper: Card Menu
  Widget _buildCardMenu(InstitutionInvoiceModel invoice) {
    return SizedBox(
      height: 30,
      width: 30,
      child: PopupMenuButton<String>(
        padding: EdgeInsets.zero,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onSelected: (value) async {
          if (value == 'edit') {
            await AppRoutes.pushGlobalScreen(child: InstitutionInvoiceFormScreen(invoiceData: invoice));
            await controller.refreshData();
          } else if (value == 'delete') {
            AppDialog.show(
              context: context,
              title: AppHelper.translate('delete_confirmation').toSentenceCase(),
              content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
              confirmText: AppHelper.translate('yes').toSentenceCase(),
              cancelText: AppHelper.translate('cancel').toSentenceCase(),
              onConfirm: () async {
                bool success = await controller.deleteInvoice(data: invoice);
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
          return [
            PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  const Icon(Remix.pencil_line, size: 18, color: Colors.orange),
                  const SizedBox(width: 10),
                  Text(AppHelper.translate('edit').toSentenceCase()),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  const Icon(Remix.delete_bin_line, size: 18, color: Colors.redAccent),
                  const SizedBox(width: 10),
                  Text(AppHelper.translate('delete').toSentenceCase()),
                ],
              ),
            ),
          ];
        },
        icon: Icon(EvaIcons.moreVertical, size: 20, color: Theme.of(context).hintColor),
      ),
    );
  }

  // Helper: Due Date Color Logic
  Color _getDueDateColor(dynamic dueDate) {
    if (dueDate == null) return Theme.of(context).textTheme.bodyMedium!.color!;
    DateTime date;
    if (dueDate is DateTime) {
      date = dueDate;
    } else {
      date = dueDate.toDate();
    }
    final now = DateTime.now();
    final diff = date.difference(now).inDays;

    if (diff < 0) return Colors.redAccent;
    if (diff <= 3) return Colors.orange;
    return Theme.of(context).textTheme.bodyMedium!.color!;
  }

  Widget _paginationBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Obx(
        () => Row(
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
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Row(
              children: [
                _pageBtn(
                  icon: Remix.arrow_left_s_line,
                  onTap: controller.currentPage.value > 1 ? controller.previousPage : null,
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('${controller.currentPage.value}', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                _pageBtn(
                  icon: Remix.arrow_right_s_line,
                  onTap: controller.hasMorePages.value ? controller.nextPage : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _pageBtn({required IconData icon, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: onTap != null ? Theme.of(context).colorScheme.primary.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 18, color: onTap != null ? Theme.of(context).colorScheme.primary : Colors.grey),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// DIALOGS
// ---------------------------------------------------------------------------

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
      constraints: const BoxConstraints(maxWidth: 400),
      margin: const EdgeInsets.all(kSpacing),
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
            AppHelper.translate('select_running_year').toTitleCase(),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _yearOption(context, null, AppHelper.translate('all').toSentenceCase()),
                  ...runningYears.map((y) => _yearOption(context, y, y)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                AppHelper.translate('cancel').toTitleCase(),
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _yearOption(BuildContext context, String? value, String label) {
    return Obx(() {
      final isSelected = selectedRunningYear.value == value;
      return InkWell(
        onTap: () {
          onRunningYearSelected(value);
          Navigator.pop(context);
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? Theme.of(context).colorScheme.primary.withOpacity(0.05) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).dividerColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal, color: isSelected ? Theme.of(context).colorScheme.primary : null),
              ),
              if (isSelected) Icon(Remix.check_line, size: 18, color: Theme.of(context).colorScheme.primary),
            ],
          ),
        ),
      );
    });
  }
}
