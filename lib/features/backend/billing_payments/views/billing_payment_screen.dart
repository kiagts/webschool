import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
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
  final controller = Get.put(BillingPaymentController());

  @override
  void dispose() {
    Get.delete<BillingPaymentController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent, // Transparan agar background BackendWrapper terlihat
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // === HEADER (Title & Subtitle) ===
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Billing & Payment',
                  style: TextStyle(
                    fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Manage your invoices, payments, and financial history',
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).disabledColor,
                  ),
                ),
              ],
            ),
          ),

          // === MAIN CONTENT ===
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: _buildMainContent(context, controller),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent(BuildContext context, BillingPaymentController controller) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Center(child: LoadingAnimationWidget());
      }

      final role = controller.userController.userData.value?.role;

      return Column(
        children: [
          // 1. Filter / Header Area
          if (role == 'parent' && controller.myChildren.isNotEmpty) _buildChildSelector(context, controller) else if (role == 'student') _buildStudentFilterBar(context, controller) else if (role == 'admin') _buildAdminHeader(context),

          // 2. Invoice Grid
          Expanded(
            child: controller.isLoadingData.value
                ? const Center(child: LoadingAnimationWidget())
                : Container(
                    color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                    child: _buildInvoiceGrid(context, controller),
                  ),
          ),
        ],
      );
    });
  }

  // --- Helper Widgets ---
  Widget _buildAdminHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      color: Theme.of(context).cardColor,
      child: Text(
        "All Published Invoices",
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildStudentFilterBar(BuildContext context, BillingPaymentController controller) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Theme.of(context).cardColor,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          const Text("Filter: ", style: TextStyle(color: Colors.grey)),
          _buildFilterPopup(context, controller),
        ],
      ),
    );
  }

  Widget _buildChildSelector(BuildContext context, BillingPaymentController controller) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Viewing bill for:", style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.grey)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      // "ALL" Option
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: _buildChildItem(
                          context: context,
                          isSelected: controller.selectedChild.value == null,
                          onTap: () => controller.selectChild(null),
                          name: "All Children",
                          imageWidget: CircleAvatar(
                            radius: 12,
                            backgroundColor: Colors.grey[200],
                            child: const Icon(Icons.people_outline, size: 14, color: Colors.black54),
                          ),
                        ),
                      ),
                      // Individual Children
                      ...controller.myChildren.map((child) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: _buildChildItem(
                            context: context,
                            isSelected: controller.selectedChild.value?.id == child.id,
                            onTap: () => controller.selectChild(child),
                            name: child.name ?? "Student",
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
              Container(width: 1, height: 24, color: Colors.grey.withOpacity(0.3), margin: const EdgeInsets.symmetric(horizontal: 8)),
              _buildFilterPopup(context, controller),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPopup(BuildContext context, BillingPaymentController controller) {
    return PopupMenuButton<String>(
      icon: Obx(
        () => Badge(
          isLabelVisible: controller.filterStatus.value != 'all',
          alignment: Alignment.topRight,
          offset: const Offset(1, 2),
          smallSize: 8,
          child: Icon(Remix.filter_2_line, color: Theme.of(context).primaryColor),
        ),
      ),
      tooltip: "Filter Status",
      onSelected: (value) => controller.setFilter(value),
      itemBuilder: (context) => [
        _buildPopupItem(context, controller, "All Status", "all"),
        _buildPopupItem(context, controller, "Unpaid", "unpaid"),
        _buildPopupItem(context, controller, "Paid", "paid"),
      ],
    );
  }

  PopupMenuItem<String> _buildPopupItem(BuildContext context, BillingPaymentController controller, String label, String value) {
    final isSelected = controller.filterStatus.value == value;
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(isSelected ? Icons.check_circle : Icons.circle_outlined, size: 18, color: isSelected ? Theme.of(context).primaryColor : Colors.grey),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, color: isSelected ? Theme.of(context).primaryColor : null),
          ),
        ],
      ),
    );
  }

  Widget _buildChildItem({required BuildContext context, required bool isSelected, required VoidCallback onTap, required String name, required Widget imageWidget}) {
    final primaryColor = Theme.of(context).primaryColor;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? primaryColor : Colors.grey.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            imageWidget,
            const SizedBox(width: 8),
            Text(
              name,
              style: TextStyle(color: isSelected ? Colors.white : Theme.of(context).textTheme.bodySmall?.color, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoiceGrid(BuildContext context, BillingPaymentController controller) {
    final invoices = controller.filteredInvoices;
    final statusLabel = controller.filterStatus.value == 'all' ? '' : controller.filterStatus.value;

    if (invoices.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assignment_outlined, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text("No $statusLabel bills found", style: TextStyle(color: Colors.grey[500])),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        int crossAxisCount = constraints.maxWidth >= 1000 ? 3 : (constraints.maxWidth >= 600 ? 2 : 1);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(kSpacing),
          child: StaggeredGrid.count(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: kSpacing,
            crossAxisSpacing: kSpacing,
            children: invoices.map((invoice) => StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildInvoiceCard(context, invoice, controller))).toList(),
          ),
        );
      },
    );
  }

  Widget _buildInvoiceCard(BuildContext context, InstitutionInvoiceModel invoice, BillingPaymentController controller) {
    final isAdmin = controller.userController.userData.value?.role == 'admin';
    final status = controller.getStatus(invoice);

    int multiplier = 0;
    if (controller.selectedChild.value != null) {
      if (invoice.targetStudentIds.contains(controller.selectedChild.value!.id)) multiplier = 1;
    } else {
      for (var child in controller.myChildren) {
        if (invoice.targetStudentIds.contains(child.id)) multiplier++;
      }
    }
    if (multiplier == 0) multiplier = 1;

    final unitPrice = invoice.amount;
    final totalDue = unitPrice * multiplier;
    final paidAmount = controller.paymentsMap[invoice.id] ?? 0.0;
    final remaining = totalDue - paidAmount;
    final percentage = controller.adminInvoicePercentages[invoice.id] ?? 0.0;
    final countText = controller.adminInvoiceCounts[invoice.id] ?? "0/0";

    void navigateToDetails() => context.push('${AppUrl.billing}/${invoice.id}');

    return InkWell(
      onTap: navigateToDetails,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), offset: const Offset(0, 4), blurRadius: 10)],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    invoice.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),
                if (!isAdmin) _buildStatusBadge(status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              invoice.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey[600], fontSize: 12),
            ),
            const SizedBox(height: 16),
            Divider(color: Theme.of(context).dividerColor.withOpacity(0.1), height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (multiplier > 1) ...[
                      Text(
                        "${AppHelper.formatCurrency(unitPrice, invoice.currency)} / student",
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).primaryColor.withOpacity(0.7), fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(multiplier > 1 ? "Total ($multiplier students)" : "Total Amount", style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.grey)),
                    Text(
                      AppHelper.formatCurrency(totalDue, invoice.currency),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                    ),
                  ],
                ),
                if (!isAdmin && status != InvoiceStatus.paid)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text("Remaining", style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.red[300])),
                      Text(
                        AppHelper.formatCurrency(remaining, invoice.currency),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.red),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (isAdmin) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Students Paid",
                    style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.w600),
                  ),
                  Text(
                    countText,
                    style: TextStyle(fontSize: 12, color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: percentage, backgroundColor: Colors.grey[100], valueColor: AlwaysStoppedAnimation<Color>(percentage == 1.0 ? Colors.green : Theme.of(context).primaryColor), minHeight: 6),
              ),
            ] else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.calendar_today_outlined, size: 14, color: Colors.grey[400]),
                      const SizedBox(width: 4),
                      Text(invoice.dueDate != null ? DateFormat('dd MMM yyyy').format(invoice.dueDate!.toDate()) : "-", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                    ],
                  ),
                  if (status != InvoiceStatus.paid)
                    SizedBox(
                      height: 32,
                      child: ElevatedButton(
                        onPressed: navigateToDetails,
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                          foregroundColor: Theme.of(context).primaryColor,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        child: const Text("Pay", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(InvoiceStatus status) {
    Color color = status == InvoiceStatus.paid ? Colors.green : (status == InvoiceStatus.partial ? Colors.orange : Colors.red);
    String label = status == InvoiceStatus.paid ? "PAID" : (status == InvoiceStatus.partial ? "PARTIAL" : "UNPAID");
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }
}
