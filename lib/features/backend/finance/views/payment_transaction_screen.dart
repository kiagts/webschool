import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/features/backend/finance/controllers/payment_transaction_controller.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../components/transaction_detail_modal.dart';

class PaymentTransactionScreen extends StatefulWidget {
  const PaymentTransactionScreen({super.key});

  @override
  State<PaymentTransactionScreen> createState() => _PaymentTransactionScreenState();
}

class _PaymentTransactionScreenState extends State<PaymentTransactionScreen> {
  late final PaymentTransactionController controller;
  // Define local controller here
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    controller = Get.put(PaymentTransactionController());
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    Get.delete<PaymentTransactionController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildHeaderActions(context, controller),
        Obx(() {
          // 1. Initial Loading
          if (controller.isLoading.value) {
            return const SizedBox(height: 220, child: Center(child: LoadingAnimationWidget()));
          }

          // 2. Empty State
          if (controller.transactions.isEmpty) {
            return SizedBox(
              height: 220,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(EvaIcons.fileTextOutline, size: 60, color: Colors.grey[300]),
                    const SizedBox(height: 16),
                    const Text("No transactions found"),
                  ],
                ),
              ),
            );
          }

          // 3. List with Load More Button
          Widget child = ListView.separated(
            padding: const EdgeInsets.all(kSpacing),
            shrinkWrap: true,
            physics: ResponsiveBuilder.isDesktop(context) ? const AlwaysScrollableScrollPhysics() : const NeverScrollableScrollPhysics(),
            itemCount: controller.transactions.length + 1,
            separatorBuilder: (c, i) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              if (index == controller.transactions.length) {
                if (controller.hasMore.value) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Obx(
                      () => Center(
                        child: DynamicButton(
                          onTap: controller.loadNextPage,
                          isLoading: controller.isFetchingMore.value,
                          builder: (isHovered) => const Text(
                            "Load More",
                            style: TextStyle(color: Colors.white, fontSize: 13),
                          ),
                        ),
                      ),
                    ),
                  );
                } else {
                  return const SizedBox(height: 20);
                }
              }

              final tx = controller.transactions[index];
              final user = controller.userMap[tx.userId];
              final invoice = tx.invoiceId != null ? controller.invoiceMap[tx.invoiceId] : null;

              return _TransactionCard(
                transaction: tx,
                user: user,
                invoice: invoice,
                onApprove: () => controller.processTransaction(context, tx.id, tx.schoolId, true),
                onReject: () => controller.processTransaction(context, tx.id, tx.schoolId, false),
              );
            },
          );

          if (ResponsiveBuilder.isDesktop(context)) {
            return Expanded(child: child);
          } else {
            return SafeArea(
              top: false,
              child: child,
            );
          }
        }),
      ],
    );
  }

  Widget _buildHeaderActions(BuildContext context, PaymentTransactionController controller) {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Row(
        children: [
          // Search Bar
          Expanded(
            child: TextField(
              controller: _searchController, // Using local controller
              onSubmitted: (value) => controller.handleSearch(value), // Trigger search on Enter
              decoration: AppDecoration.customInputDecoration(
                context,
                // Changed from simple Icon to IconButton for triggering search
                suffixIcon: IconButton(
                  icon: const Icon(EvaIcons.searchOutline),
                  color: Colors.grey,
                  onPressed: () => controller.handleSearch(_searchController.text),
                ),
                hintText: 'Search Order ID ...',
                bgColor: Theme.of(context).cardColor,
                borderRadius: 25,
              ),
              // Removed onChanged to stop debounce behavior
            ),
          ),
          const SizedBox(width: 12),
          // Filter Dropdown
          Obx(
            () => PopupMenuButton<String>(
              initialValue: controller.selectedStatus.value,
              onSelected: controller.onStatusChanged,
              child: Container(
                height: 45,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(kBorderRadius),
                ),
                child: Row(
                  children: [
                    Icon(EvaIcons.funnelOutline, size: 18, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(
                      controller.selectedStatus.value == 'All' ? 'Status: All' : controller.selectedStatus.value.toUpperCase(),
                      style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'All', child: Text('All Status')),
                const PopupMenuItem(value: 'pending', child: Text('Pending')),
                const PopupMenuItem(value: 'succeeded', child: Text('Succeeded')),
                const PopupMenuItem(value: 'failed', child: Text('Failed')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionCard extends StatelessWidget {
  final TransactionModel transaction;
  final UserModel? user;
  final InstitutionInvoiceModel? invoice;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _TransactionCard({
    required this.transaction,
    this.user,
    this.invoice,
    required this.onApprove,
    required this.onReject,
  });

  void _showDetails(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => TransactionDetailModal(
        transaction: transaction,
        user: user,
        invoice: invoice,
        onApprove: onApprove,
        onReject: onReject,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPendingManual = transaction.status == TransactionStatus.pending && (transaction.gateway == 'bank_transfer' || transaction.gateway == 'manual' || transaction.gateway == 'manual_bank_transfer');

    Color statusColor;
    switch (transaction.status) {
      case TransactionStatus.succeeded:
        statusColor = Colors.green;
        break;
      case TransactionStatus.pending:
        statusColor = Colors.orange;
        break;
      case TransactionStatus.failed:
        statusColor = Colors.red;
        break;
      default:
        statusColor = Colors.grey;
    }

    final gatewayName = transaction.gateway.replaceAll('_', ' ').split(' ').map((str) => str.toUpperCase()).join(' ');

    return InkWell(
      onTap: () => _showDetails(context),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- ID & Date ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(EvaIcons.hashOutline, size: 16, color: Theme.of(context).hintColor),
                      const SizedBox(width: 4),
                      Text(
                        transaction.referenceId ?? transaction.id,
                        style: TextStyle(
                          fontFamily: 'Monospace',
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    DateFormat('dd MMM yyyy, HH:mm').format(transaction.createdAt.toDate()),
                    style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: Theme.of(context).dividerColor),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- Avatar ---
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                    backgroundImage: (user?.image != null && user!.image!.isNotEmpty) ? NetworkImage(user!.image!) : null,
                    child: (user?.image == null || user!.image!.isEmpty)
                        ? Text(
                            (user?.name ?? "?")[0].toUpperCase(),
                            style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),

                  // --- User Details ---
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? "Unknown User",
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        Text(
                          user?.email ?? user?.phone ?? "No contact info",
                          style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                        ),
                        if (isPendingManual)
                          Padding(
                            padding: const EdgeInsets.only(top: 6.0),
                            child: Row(
                              children: [
                                Icon(Icons.info_outline, size: 12, color: Colors.orange[800]),
                                const SizedBox(width: 4),
                                Text(
                                  "Needs Review",
                                  style: TextStyle(fontSize: 11, color: Colors.orange[800], fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),

                  // --- Financials & Gateway ---
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppHelper.formatCurrency(transaction.amount, transaction.currency),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: transaction.type == TransactionType.income ? Colors.green : Colors.red,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        gatewayName,
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).hintColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          transaction.status.name.toUpperCase(),
                          style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // --- Footer ---
            Divider(height: 1, color: Theme.of(context).dividerColor),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () => _showDetails(context),
                    icon: const Icon(EvaIcons.eyeOutline, size: 16),
                    label: const Text("View Details"),
                  ),

                  if (isPendingManual) ...[
                    const SizedBox(width: 8),
                    Container(width: 1, height: 20, color: Theme.of(context).dividerColor),
                    const SizedBox(width: 8),

                    TextButton(
                      onPressed: onReject,
                      child: const Text("Reject", style: TextStyle(color: Colors.red, fontSize: 14)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: onApprove,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                      ),
                      child: const Text("Approve", style: TextStyle(fontSize: 14, color: Colors.white)),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
