// screens/finance/institution_invoice_management_screen.dart
import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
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
        title: Text(AppHelper.translate("institution_invoices"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
                  Expanded(child: _searchWidget()),
                  const SizedBox(width: 8),
                  _topMenu(isMobile: true),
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
        title: Text(AppHelper.translate("institution_invoices"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200), // Max Width Constraints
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
                              AppHelper.translate("invoices_overview"),
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppHelper.translate("manage_all_institutional_bills"),
                              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            SizedBox(width: 260, child: _searchWidget()),
                            const SizedBox(width: 16),
                            _topMenu(),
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
  Widget _searchWidget() => SizedBox(
    height: 40,
    child: TextField(
      controller: _searchController,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        hintText: AppHelper.translate('search_invoices').toSentenceCase(),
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
        suffixIcon: _searchController.text.isNotEmpty
            ? IconButton(
                icon: Icon(EvaIcons.closeCircle, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                onPressed: () {
                  _searchController.clear();
                  controller.onSearchChanged('');
                },
              )
            : null,
      ),
    ),
  );

  // --- TOP MENU BUTTONS & FILTER ---
  Widget _topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;

    return Wrap(
      spacing: 8,
      children: [
        Obx(
          () => PopupMenuButton<String>(
            color: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            elevation: 8,
            shadowColor: Colors.black.withOpacity(0.1),
            offset: const Offset(0, 45),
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

              // Soft Divider
              PopupMenuItem<String>(
                enabled: false,
                height: 10,
                padding: EdgeInsets.zero,
                child: Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
              ),

              PopupMenuItem(
                value: 'reset',
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Remix.refresh_line, size: 18, color: Colors.redAccent),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      AppHelper.translate('reset').toSentenceCase(),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.redAccent),
                    ),
                  ],
                ),
              ),
            ],
            child: badges.Badge(
              showBadge: controller.selectedClassroom.value != null || controller.selectedRunningYear.value != null,
              badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: primary),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                ),
                child: Icon(EvaIcons.funnelOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
              ),
            ),
          ),
        ),

        DynamicButton(
          onTap: () async {
            await AppRoutes.pushGlobalScreen(child: const InstitutionInvoiceFormScreen());
            controller.refreshData();
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
          borderRadius: BorderRadius.circular(12),
          minimumSize: const Size(40, 40),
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
      ],
    );
  }

  PopupMenuItem<String> _buildPopupMenuItem(String value, IconData icon, String labelKey, {bool isActive = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    return PopupMenuItem(
      value: value,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 18, color: isActive ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
          ),
          const SizedBox(width: 14),
          Text(
            AppHelper.translate(labelKey).toSentenceCase(),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isActive ? primary : Theme.of(context).colorScheme.onSurface),
          ),
        ],
      ),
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
                AppHelper.translate('no_invoices_found').toSentenceCase(),
                style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(kSpacing, isDesktop ? 24 : 0, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.displayItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final invoice = controller.displayItems[index];
                return _buildCompactInvoiceRow(invoice);
              },
            ),
            const SizedBox(height: 24),
            _buildPaginationBar(),
          ],
        ),
      );
    });
  }

  // --- COMPACT INVOICE ROW ---
  Widget _buildCompactInvoiceRow(InstitutionInvoiceModel invoice) {
    final bool isDraft = !invoice.isPublished;
    final primaryColor = Theme.of(context).primaryColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)), // Subtle Border
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon Box
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(isDraft ? Remix.edit_circle_line : Remix.file_list_3_line, color: primaryColor, size: 22),
          ),
          const SizedBox(width: 14),

          // Main Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  invoice.title,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  AppHelper.formatCurrency(invoice.amount, invoice.currency),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: primaryColor,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Target Pill
                    _buildTargetPill(invoice),

                    // Date Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Remix.calendar_2_line, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                          const SizedBox(width: 4),
                          Text(
                            AppHelper.dateFormat(timestamp: invoice.issuedAt, format: 'dd MMM yy'),
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Right Info (Status & Action)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isDraft ? Colors.grey.withOpacity(0.1) : const Color(0xFF00C48C).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isDraft ? 'DRAFT' : 'ACTIVE',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: isDraft ? Colors.grey : const Color(0xFF00C48C),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Soft Action Menu
              Theme(
                data: Theme.of(context).copyWith(
                  popupMenuTheme: PopupMenuThemeData(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 4,
                  ),
                ),
                child: PopupMenuButton<String>(
                  icon: Icon(EvaIcons.moreHorizontalOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                  offset: const Offset(0, 30),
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
                            Text(AppHelper.translate("edit"), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),

                      // Soft Divider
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
                            const Icon(Remix.delete_bin_line, size: 18, color: Colors.redAccent),
                            const SizedBox(width: 10),
                            Text(
                              AppHelper.translate("delete_label"),
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.redAccent),
                            ),
                          ],
                        ),
                      ),
                    ];
                  },
                ),
              ),
            ],
          ),
        ],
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
        pillColor = Colors.blue.shade700;
        icon = Remix.earth_line;
        label = AppHelper.translate('all_students');
        break;
      case InvoiceTargetType.byClassroom:
        pillColor = Colors.purple.shade600;
        icon = Remix.building_4_line;
        label = "By Classrooms";
        isInteractive = true;
        break;
      case InvoiceTargetType.byStudent:
        pillColor = Colors.teal.shade700;
        icon = Remix.user_smile_line;
        label = "By Students";
        isInteractive = true;
        break;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isInteractive ? () => _showTargetDetails(invoice) : null,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: pillColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: pillColor),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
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

      content = ListView.separated(
        shrinkWrap: true,
        itemCount: invoice.targetStudentIds.length,
        separatorBuilder: (context, index) => Divider(
          color: Theme.of(context).dividerColor.withOpacity(0.1),
          height: 1,
        ),
        itemBuilder: (context, index) {
          final id = invoice.targetStudentIds[index];
          final student = controller.studentMap[id];

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Row(
              children: [
                ImageWidget(
                  imageUrl: student?.image,
                  width: 40,
                  height: 40,
                  borderRadius: 40,
                  bgColor: AppHelper.getBgImageColor(student?.id),
                  initial: AppHelper.getInitials(student?.name),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student?.name ?? "Unknown Student",
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
          borderRadius: BorderRadius.circular(24),
        ),
        width: 450,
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

  Widget _buildPaginationBar() {
    return Obx(
      () => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Page ${controller.currentPage.value}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          Row(
            children: [
              DynamicButton(
                onTap: controller.currentPage.value > 1 ? () => controller.previousPage() : null,
                builder: (isHovered) => const Icon(
                  Remix.arrow_left_s_line,
                  color: Colors.white,
                ),
                backgroundColor: Theme.of(context).colorScheme.primary,
                hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
              ),
              const SizedBox(width: 8),
              DynamicButton(
                onTap: controller.hasMorePages.value ? () => controller.nextPage() : null,
                builder: (isHovered) => const Icon(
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
      constraints: const BoxConstraints(maxWidth: 400),
      margin: const EdgeInsets.all(kSpacing),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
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
        borderRadius: BorderRadius.circular(12),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? Theme.of(context).colorScheme.primary.withOpacity(0.05) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).dividerColor.withOpacity(0.2)),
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
