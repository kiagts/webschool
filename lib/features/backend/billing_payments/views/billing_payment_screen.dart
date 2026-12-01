// billing_payment_screen.dart
import 'dart:ui';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/billing_payment_controller.dart';

class BillingPaymentScreen extends StatefulWidget {
  const BillingPaymentScreen({super.key});

  @override
  State<BillingPaymentScreen> createState() => _BillingPaymentScreenState();
}

class _BillingPaymentScreenState extends State<BillingPaymentScreen> {
  late BillingPaymentController controller;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<BillingPaymentController>()) {
      controller = Get.find<BillingPaymentController>();
    } else {
      controller = Get.put(BillingPaymentController());
    }
  }

  @override
  void dispose() {
    // Sesuaikan manajemen state dengan alur aplikasi Anda
    // Get.delete<BillingPaymentController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: isMobile ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, -2))],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: _buildMainContent(context, isMobile),
          ),
        ),
      ),
    );
  }

  Widget _buildMainContent(BuildContext context, bool isMobile) {
    return Obx(() {
      final role = controller.userController.userData.value?.role;
      final invoices = controller.filteredInvoices;

      return CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // 1. Unified Header (Title & Subtitle)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 16, isMobile ? 16 : 24, 12),
              child: _buildHeader(),
            ),
          ),

          // 2. Role-Based Filters
          SliverToBoxAdapter(
            child: Column(
              children: [
                if (role == 'parent' && controller.myChildren.isNotEmpty) _buildChildSelector(context) else if (role == 'student') _buildStudentFilterBar(context) else if (role == 'admin') _buildAdminFilterBar(context),
                const SizedBox(height: 16),
              ],
            ),
          ),

          // 3. Sticky Table Header (Desktop Only)
          if (!isMobile)
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyTableHeaderDelegate(
                height: 44.0,
                child: _buildTableHeader(),
              ),
            ),

          // 4. Content State (Loading, Empty, List)
          if (controller.isLoading.value || controller.isLoadingData.value)
            const SliverToBoxAdapter(
              child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
            )
          else if (invoices.isEmpty)
            SliverToBoxAdapter(child: _buildEmptyState())
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final invoice = invoices[index];
                  return isMobile ? _buildMobileRow(invoice, index == invoices.length - 1) : _buildDesktopTableRow(invoice);
                },
                childCount: invoices.length,
              ),
            ),

          // Bottom padding for mobile
          if (isMobile) SliverToBoxAdapter(child: SizedBox(height: MediaQuery.of(context).padding.bottom + 24)),
        ],
      );
    });
  }

  // === HEADERS ===

  Widget _buildHeader() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("billing_payment"),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 4),
        Text(
          AppHelper.translate("manage_invoices"),
          style: TextStyle(fontSize: 12, color: theme.disabledColor),
        ),
      ],
    );
  }

  // === FILTERS ===

  Widget _buildAdminFilterBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            AppHelper.translate("all_published_invoices"),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
          ),
          _buildFilterChipButton(),
        ],
      ),
    );
  }

  Widget _buildStudentFilterBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            AppHelper.translate("my_invoices"),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
          ),
          _buildFilterChipButton(),
        ],
      ),
    );
  }

  Widget _buildChildSelector(BuildContext context) {
    final isMobile = !ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildChildItem(
                      context: context,
                      isSelected: controller.selectedChild.value == null,
                      onTap: () => controller.selectChild(null),
                      name: AppHelper.translate("all_children"),
                      imageWidget: CircleAvatar(
                        radius: 12,
                        backgroundColor: theme.primaryColor.withOpacity(0.1),
                        child: Icon(EvaIcons.peopleOutline, size: 14, color: theme.primaryColor),
                      ),
                    ),
                  ),
                  ...controller.myChildren.map((child) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _buildChildItem(
                        context: context,
                        isSelected: controller.selectedChild.value?.id == child.id,
                        onTap: () => controller.selectChild(child),
                        name: child.name ?? AppHelper.translate("student"),
                        imageWidget: ImageWidget(
                          width: 24,
                          height: 24,
                          borderRadius: 12,
                          imageUrl: child.image,
                          initial: AppHelper.getInitials(child.name),
                          bgColor: AppHelper.getBgImageColor(child.id),
                          initialFontSize: 10,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          Container(width: 1, height: 24, color: theme.dividerColor.withOpacity(0.1), margin: const EdgeInsets.symmetric(horizontal: 12)),
          _buildFilterChipButton(),
        ],
      ),
    );
  }

  Widget _buildChildItem({required BuildContext context, required bool isSelected, required VoidCallback onTap, required String name, required Widget imageWidget}) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? theme.primaryColor.withOpacity(0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? theme.primaryColor.withOpacity(0.2) : theme.dividerColor.withOpacity(0.1)),
        ),
        child: Row(
          children: [
            imageWidget,
            const SizedBox(width: 8),
            Text(
              name,
              style: TextStyle(
                fontSize: 12,
                color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Mengganti PopupMenu default menjadi Dropdown minimalis
  Widget _buildFilterChipButton() {
    final theme = Theme.of(context);
    final status = controller.filterStatus.value;
    final isActive = status != 'all';

    String label = AppHelper.translate("all_status");
    if (status == 'paid') label = AppHelper.translate("paid_status");
    if (status == 'unpaid') label = AppHelper.translate("unpaid");

    return PopupMenuButton<String>(
      tooltip: AppHelper.translate("filter_status"),
      onSelected: (value) => controller.setFilter(value),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      offset: const Offset(0, 40),
      itemBuilder: (context) => [
        _buildPopupItem(context, AppHelper.translate("all_status"), "all"),
        _buildPopupItem(context, AppHelper.translate("unpaid"), "unpaid"),
        _buildPopupItem(context, AppHelper.translate("paid_status"), "paid"),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isActive ? theme.primaryColor.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isActive ? theme.primaryColor.withOpacity(0.2) : theme.dividerColor.withOpacity(0.06)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(EvaIcons.funnelOutline, size: 14, color: isActive ? theme.primaryColor : theme.disabledColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(fontSize: 11, fontWeight: isActive ? FontWeight.w600 : FontWeight.w500, color: isActive ? theme.primaryColor : theme.colorScheme.onSurface),
            ),
            const SizedBox(width: 4),
            Icon(EvaIcons.chevronDown, size: 14, color: theme.disabledColor),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _buildPopupItem(BuildContext context, String label, String value) {
    final isSelected = controller.filterStatus.value == value;
    final primary = Theme.of(context).primaryColor;
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(isSelected ? EvaIcons.checkmarkCircle2 : EvaIcons.radioButtonOffOutline, size: 16, color: isSelected ? primary : Colors.grey),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? primary : null),
          ),
        ],
      ),
    );
  }

  // === DESKTOP VIEWS ===

  Widget _buildTableHeader() {
    final theme = Theme.of(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: theme.primaryColor,
            border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
          ),
          child: Row(
            children: [
              Expanded(flex: 3, child: _tableCellHeader(AppHelper.translate("invoice_details_header"))),
              Expanded(flex: 2, child: _tableCellHeader(AppHelper.translate("amount"))),
              Expanded(flex: 2, child: _tableCellHeader(AppHelper.translate("status").toUpperCase())),
              SizedBox(
                width: 100,
                child: Align(alignment: Alignment.centerRight, child: _tableCellHeader(AppHelper.translate("action"))),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tableCellHeader(String text) {
    return Text(
      text,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: 0.5),
    );
  }

  Widget _buildDesktopTableRow(InstitutionInvoiceModel invoice) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final primary = theme.primaryColor;
    final isAdmin = controller.userController.userData.value?.role == 'admin';

    // Calculation Logic
    int multiplier = _calculateMultiplier(invoice);
    final totalDue = invoice.amount * multiplier;
    final paidAmount = controller.paymentsMap[invoice.id] ?? 0.0;
    final remaining = totalDue - paidAmount;
    final percentage = controller.adminInvoicePercentages[invoice.id] ?? 0.0;
    final countText = controller.adminInvoiceCounts[invoice.id] ?? "0/0";
    final status = controller.getStatus(invoice);

    void navigateToDetails() => context.push('${AppUrl.billing}/${invoice.id}');

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.04))),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          hoverColor: theme.scaffoldBackgroundColor.withOpacity(0.4),
          onTap: navigateToDetails,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Row(
              children: [
                // Column 1: Invoice Details
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: primary.withOpacity(0.05), borderRadius: BorderRadius.circular(10)),
                        child: Icon(EvaIcons.fileTextOutline, size: 18, color: primary),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              invoice.title,
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: onSurface.withOpacity(0.9)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(EvaIcons.calendarOutline, size: 12, color: theme.disabledColor),
                                    const SizedBox(width: 4),
                                    Text(
                                      invoice.dueDate != null ? DateFormat('dd MMM yyyy').format(invoice.dueDate!.toDate()) : "-",
                                      style: TextStyle(fontSize: 11, color: theme.disabledColor),
                                    ),
                                  ],
                                ),
                                if (multiplier > 1) ...[
                                  Container(
                                    width: 3,
                                    height: 3,
                                    decoration: BoxDecoration(color: theme.disabledColor.withOpacity(0.5), shape: BoxShape.circle),
                                  ),
                                  Text(
                                    AppHelper.translate("students_multiplier", args: [multiplier.toString()]),
                                    style: TextStyle(fontSize: 11, color: primary, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Column 2: Amount
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        AppHelper.formatCurrency(totalDue, invoice.currency),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: onSurface.withOpacity(0.8)),
                      ),
                      if (!isAdmin && status != InvoiceStatus.paid) ...[
                        const SizedBox(height: 2),
                        Text(
                          AppHelper.translate("rem_amount", args: [AppHelper.formatCurrency(remaining, invoice.currency)]),
                          style: const TextStyle(fontSize: 10, color: Colors.redAccent, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ],
                  ),
                ),

                // Column 3: Status / Progress
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: isAdmin
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    AppHelper.translate("paid_stats", args: [countText]),
                                    style: TextStyle(fontSize: 10, color: theme.disabledColor),
                                  ),
                                  Text(
                                    "${(percentage * 100).toStringAsFixed(0)}%",
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: percentage == 1.0 ? Colors.green : primary),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: percentage,
                                  backgroundColor: theme.dividerColor.withOpacity(0.1),
                                  valueColor: AlwaysStoppedAnimation<Color>(percentage == 1.0 ? Colors.green : primary),
                                  minHeight: 4,
                                ),
                              ),
                            ],
                          )
                        : Align(
                            alignment: Alignment.centerLeft,
                            child: _buildStatusBadge(status),
                          ),
                  ),
                ),

                // Column 4: Actions
                SizedBox(
                  width: 100,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: (!isAdmin && status != InvoiceStatus.paid)
                        ? _buildActionButton(
                            label: AppHelper.translate("pay"),
                            icon: EvaIcons.creditCardOutline,
                            color: primary,
                            onTap: navigateToDetails,
                          )
                        : _buildActionIcon(
                            icon: EvaIcons.arrowIosForward,
                            tooltip: AppHelper.translate("view_details"),
                            onTap: navigateToDetails,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // === MOBILE VIEWS ===

  Widget _buildMobileRow(InstitutionInvoiceModel invoice, bool isLastItem) {
    final theme = Theme.of(context);
    final isAdmin = controller.userController.userData.value?.role == 'admin';

    // Calculation Logic
    int multiplier = _calculateMultiplier(invoice);
    final totalDue = invoice.amount * multiplier;
    final paidAmount = controller.paymentsMap[invoice.id] ?? 0.0;
    final remaining = totalDue - paidAmount;
    final percentage = controller.adminInvoicePercentages[invoice.id] ?? 0.0;
    final countText = controller.adminInvoiceCounts[invoice.id] ?? "0/0";
    final status = controller.getStatus(invoice);

    void navigateToDetails() => context.push('${AppUrl.billing}/${invoice.id}');

    return Container(
      margin: EdgeInsets.only(left: 16, right: 16, bottom: isLastItem ? 0 : 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
      ),
      child: InkWell(
        onTap: navigateToDetails,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: theme.primaryColor.withOpacity(0.05), borderRadius: BorderRadius.circular(10)),
                  child: Icon(EvaIcons.fileTextOutline, size: 18, color: theme.primaryColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        invoice.title,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface.withOpacity(0.9)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        invoice.dueDate != null ? DateFormat('dd MMM yyyy').format(invoice.dueDate!.toDate()) : "-",
                        style: TextStyle(fontSize: 11, color: theme.disabledColor),
                      ),
                    ],
                  ),
                ),
                if (!isAdmin) _buildStatusBadge(status),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.dividerColor.withOpacity(0.04)),
              ),
              child: isAdmin
                  ? Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(AppHelper.translate("total"), style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                            Text(
                              AppHelper.formatCurrency(totalDue, invoice.currency),
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppHelper.translate("paid_stats", args: [countText]),
                              style: TextStyle(fontSize: 10, color: theme.disabledColor),
                            ),
                            Text(
                              "${(percentage * 100).toStringAsFixed(0)}%",
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: percentage == 1.0 ? Colors.green : theme.primaryColor),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: percentage,
                            backgroundColor: theme.dividerColor.withOpacity(0.1),
                            valueColor: AlwaysStoppedAnimation<Color>(percentage == 1.0 ? Colors.green : theme.primaryColor),
                            minHeight: 4,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              multiplier > 1 ? AppHelper.translate("total_multiplier", args: [multiplier.toString()]) : AppHelper.translate("total"),
                              style: TextStyle(fontSize: 10, color: theme.disabledColor),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppHelper.formatCurrency(totalDue, invoice.currency),
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface.withOpacity(0.8)),
                            ),
                          ],
                        ),
                        if (status != InvoiceStatus.paid)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(AppHelper.translate("remaining"), style: TextStyle(fontSize: 10, color: Colors.red[300])),
                              const SizedBox(height: 2),
                              Text(
                                AppHelper.formatCurrency(remaining, invoice.currency),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.redAccent),
                              ),
                            ],
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // === HELPERS & WIDGETS ===

  int _calculateMultiplier(InstitutionInvoiceModel invoice) {
    int multiplier = 0;
    if (controller.selectedChild.value != null) {
      if (invoice.targetStudentIds.contains(controller.selectedChild.value!.id)) multiplier = 1;
    } else {
      for (var child in controller.myChildren) {
        if (invoice.targetStudentIds.contains(child.id)) multiplier++;
      }
    }
    return multiplier == 0 ? 1 : multiplier;
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(60.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.fileTextOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.3)),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate("no_invoices_found"),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(InvoiceStatus status) {
    Color color = status == InvoiceStatus.paid ? Colors.green : (status == InvoiceStatus.partial ? Colors.orange : Colors.redAccent);
    String label = status == InvoiceStatus.paid ? AppHelper.translate("paid_status") : (status == InvoiceStatus.partial ? AppHelper.translate("partial") : AppHelper.translate("unpaid"));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 0.5),
      ),
    );
  }

  Widget _buildActionButton({required String label, required IconData icon, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionIcon({required IconData icon, required String tooltip, required VoidCallback onTap}) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 18, color: theme.disabledColor),
        ),
      ),
    );
  }
}

class _StickyTableHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  _StickyTableHeaderDelegate({required this.child, this.height = 44.0});
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => SizedBox.expand(child: child);
  @override
  double get maxExtent => height;
  @override
  double get minExtent => height;
  @override
  bool shouldRebuild(covariant _StickyTableHeaderDelegate oldDelegate) => oldDelegate.child != child || oldDelegate.height != height;
}
