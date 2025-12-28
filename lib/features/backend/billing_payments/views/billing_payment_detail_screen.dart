import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/billing_payment_detail_controller.dart';

class BillingPaymentDetailScreen extends StatefulWidget {
  final String invoiceId;

  const BillingPaymentDetailScreen({
    super.key,
    required this.invoiceId,
  });

  @override
  State<BillingPaymentDetailScreen> createState() => _BillingPaymentDetailScreenState();
}

class _BillingPaymentDetailScreenState extends State<BillingPaymentDetailScreen> {
  late BillingPaymentDetailController controller;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      BillingPaymentDetailController(
        invoiceId: widget.invoiceId,
      ),
      tag: widget.invoiceId,
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  @override
  void dispose() {
    Get.delete<BillingPaymentDetailController>(tag: widget.invoiceId);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    super.dispose();
  }

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return 'N/A';
    final dateTime = timestamp.toDate();
    return DateFormat('dd MMM yyyy').format(dateTime);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final backgroundColor = theme.scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          // --- App Bar ---
          SliverAppBar(
            pinned: true,
            centerTitle: true,
            elevation: 0,
            backgroundColor: backgroundColor,
            surfaceTintColor: Colors.transparent,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: theme.cardColor,
                child: BackButton(color: theme.colorScheme.onSurface),
              ),
            ),
            title: ValueListenableBuilder<bool>(
              valueListenable: _showTitleInAppBar,
              builder: (context, showTitle, _) {
                return AnimatedOpacity(
                  opacity: showTitle ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Obx(
                    () => Text(
                      controller.invoice.value?.title ?? "Invoice Detail",
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // --- Body ---
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 100 : kSpacing,
                vertical: kSpacing,
              ),
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const SizedBox(height: 300, child: LoadingAnimationWidget());
                }

                if (controller.invoice.value == null) {
                  return const SizedBox(
                    height: 300,
                    child: Center(child: Text("Invoice not found")),
                  );
                }

                final role = controller.userController.userData.value?.role;
                final isAdmin = role == 'admin';

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Header Section
                    _buildHeaderSection(context),
                    const SizedBox(height: kSpacing * 3),

                    // 2. Timeline (Dates)
                    _buildTimelineSection(context),
                    const SizedBox(height: kSpacing * 2),

                    // 3. Content based on Role
                    if (isAdmin) ...[
                      _buildAdminStats(context),
                      const SizedBox(height: kSpacing * 2),
                      _buildAdminStudentList(context),
                    ] else ...[
                      // List of Student Bills (Works for Parent & Student)
                      if (controller.studentPaymentDetails.isEmpty)
                        const Center(child: Text("No billing details found."))
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: controller.studentPaymentDetails.length,
                          separatorBuilder: (_, __) => const SizedBox(height: kSpacing * 2),
                          itemBuilder: (context, index) {
                            final detail = controller.studentPaymentDetails[index];
                            return _buildStudentBillCard(context, detail);
                          },
                        ),
                    ],

                    const SizedBox(height: kSpacing * 4),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  // --- WIDGET HELPERS ---

  Widget _buildSoftCard({
    required BuildContext context,
    required Widget child,
    EdgeInsetsGeometry? padding,
    Color? color,
  }) {
    return Container(
      padding: padding ?? const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: color ?? Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
            spreadRadius: 0,
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildHeaderSection(BuildContext context) {
    final invoice = controller.invoice.value!;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).primaryColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(
            'INVOICE DETAIL',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).primaryColor,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
        ),
        const SizedBox(height: kSpacing * 1.5),
        Text(
          invoice.title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurface,
            letterSpacing: -0.5,
            height: 1.2,
          ),
        ),
        if (invoice.description.isNotEmpty) ...[
          const SizedBox(height: kSpacing),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kSpacing),
            child: Text(
              invoice.description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                height: 1.6,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTimelineSection(BuildContext context) {
    final invoice = controller.invoice.value!;

    return _buildSoftCard(
      context: context,
      child: Row(
        children: [
          Expanded(
            child: _buildDateItem(
              context,
              "ISSUED DATE",
              invoice.issuedAt,
              Icons.calendar_today_outlined,
              Colors.blue,
            ),
          ),
          Container(
            height: 40,
            width: 1,
            color: Theme.of(context).dividerColor,
            margin: const EdgeInsets.symmetric(horizontal: kSpacing),
          ),
          Expanded(
            child: _buildDateItem(
              context,
              "DUE DATE",
              invoice.dueDate,
              Icons.flag_outlined,
              Colors.red,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateItem(BuildContext context, String label, Timestamp? timestamp, IconData icon, Color color) {
    final dateStr = _formatTimestamp(timestamp);

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dateStr,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- Student Bill Card (New Design) ---

  Widget _buildStudentBillCard(BuildContext context, StudentPaymentDetail detail) {
    final total = controller.invoice.value!.amount;
    final paid = detail.payment?.amountCollected ?? 0.0;
    final remaining = total - paid;
    final currency = controller.invoice.value!.currency;

    final isPaid = paid >= (total - 1);
    final isPartial = paid > 0 && !isPaid;

    return _buildSoftCard(
      context: context,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header: Student Info & Status
          Row(
            children: [
              ImageWidget(
                width: 40,
                height: 40,
                borderRadius: 20,
                imageUrl: detail.student.image,
                initial: AppHelper.getInitials(detail.student.name),
                bgColor: AppHelper.getBgImageColor(detail.student.id),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      detail.student.name ?? "Student",
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      "Student ID: ${detail.student.regId ?? '-'}",
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                    ),
                  ],
                ),
              ),
              _buildStatusBadge(isPaid ? "PAID" : (isPartial ? "PARTIAL" : "UNPAID"), isPaid ? Colors.green : (isPartial ? Colors.orange : Colors.red)),
            ],
          ),

          const SizedBox(height: 20),
          const Divider(height: 1),
          const SizedBox(height: 20),

          // 2. Financial Stats (Simplified)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSimpleStat(context, "TOTAL", AppHelper.formatCurrency(total, currency)),
              _buildSimpleStat(context, "PAID", AppHelper.formatCurrency(paid, currency), color: Colors.green),
              _buildSimpleStat(context, "REMAINING", AppHelper.formatCurrency(remaining, currency), color: remaining > 0 ? Colors.red : Colors.grey),
            ],
          ),

          const SizedBox(height: 24),

          // 3. Footer: Pay Button (Bottom Right)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Show history count if any, or empty
              if (detail.transactions.isNotEmpty)
                InkWell(
                  onTap: () => _showHistoryModal(context, detail),
                  child: Row(
                    children: [
                      Icon(Icons.history, size: 16, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 4),
                      Text(
                        "${detail.transactions.length} Transactions",
                        style: TextStyle(
                          color: Theme.of(context).primaryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                )
              else
                const SizedBox(),

              // PAY BUTTON
              if (!isPaid)
                ElevatedButton(
                  onPressed: () => controller.initiatePayment(detail),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 4,
                    shadowColor: Theme.of(context).primaryColor.withOpacity(0.4),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text("Pay Now", style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(width: 8),
                      Icon(Icons.arrow_forward, size: 16),
                    ],
                  ),
                )
              else
                // Disabled / Done State
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle, size: 16, color: Colors.green),
                      SizedBox(width: 6),
                      Text(
                        "Completed",
                        style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showHistoryModal(BuildContext context, StudentPaymentDetail detail) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(kSpacing),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Payment History - ${detail.student.name}", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: detail.transactions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    return _buildTransactionCard(context, detail.transactions[index]);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSimpleStat(BuildContext context, String label, String value, {Color? color}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.grey[500], fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(color: color ?? Theme.of(context).textTheme.bodyMedium?.color, fontWeight: FontWeight.bold, fontSize: 15),
        ),
      ],
    );
  }

  Widget _buildStatusBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
      child: Text(
        text,
        style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11),
      ),
    );
  }

  Widget _buildTransactionCard(BuildContext context, TransactionModel trans) {
    final bool isSuccess = trans.status == TransactionStatus.succeeded;
    final Color statusColor = isSuccess ? Colors.green : (trans.status == TransactionStatus.failed ? Colors.red : Colors.orange);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(
            isSuccess ? Icons.check_circle : (trans.status == TransactionStatus.failed ? Icons.error : Icons.access_time),
            color: statusColor,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trans.gateway.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                Text(DateFormat('dd MMM yyyy, HH:mm').format(trans.createdAt.toDate()), style: TextStyle(color: Colors.grey[500], fontSize: 11)),
              ],
            ),
          ),
          Text(
            (trans.isRefund ? "- " : "+ ") + AppHelper.formatCurrency(trans.amount, trans.currency),
            style: TextStyle(fontWeight: FontWeight.bold, color: trans.isRefund ? Colors.red : Colors.green),
          ),
        ],
      ),
    );
  }

  // --- Admin Views (Unchanged) ---

  Widget _buildAdminStats(BuildContext context) {
    // ... (Keep existing Admin Stats code)
    final total = controller.invoice.value!.targetStudentIds.length;
    final paid = controller.paidStudentCount.value;
    final percent = total == 0 ? 0.0 : paid / total;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double itemWidth = (constraints.maxWidth - kSpacing) / 2;
        return Wrap(
          spacing: kSpacing,
          runSpacing: kSpacing,
          children: [
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                "COLLECTED",
                AppHelper.formatCurrency(controller.totalCollected.value, controller.invoice.value!.currency),
                Icons.savings_outlined,
                Colors.green,
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _buildStatPill(
                context,
                "COMPLETION",
                "${(percent * 100).toStringAsFixed(1)}%",
                Icons.pie_chart_outline,
                Theme.of(context).primaryColor,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAdminStudentList(BuildContext context) {
    // ... (Keep existing Admin List code)
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 16),
          child: Text(
            "Student Status (${controller.adminStudentStatuses.length})",
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
            ),
          ),
        ),

        _buildSoftCard(
          context: context,
          padding: EdgeInsets.zero,
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: controller.adminStudentStatuses.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.5)),
            itemBuilder: (context, index) {
              final item = controller.adminStudentStatuses[index];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                leading: ImageWidget(
                  width: 40,
                  height: 40,
                  borderRadius: 20,
                  imageUrl: item.student.image,
                  initial: AppHelper.getInitials(item.student.name),
                  bgColor: AppHelper.getBgImageColor(item.student.id),
                ),
                title: Text(item.student.name ?? "Unknown", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: Text(
                  item.isFullyPaid ? "Fully Paid" : "Paid: ${AppHelper.formatCurrency(item.amountPaid, controller.invoice.value!.currency)}",
                  style: TextStyle(fontSize: 12, color: item.isFullyPaid ? Colors.green : Colors.orange),
                ),
                trailing: item.isFullyPaid ? const Icon(Icons.check_circle, color: Colors.green, size: 20) : const Icon(Icons.circle_outlined, color: Colors.grey, size: 20),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStatPill(BuildContext context, String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
