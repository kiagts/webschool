import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/features/backend/finance/controllers/payment_transaction_controller.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:badges/badges.dart' as badges;

import '../../../../models/user/user_model.dart';
import '../components/transaction_detail_modal.dart';

class PaymentTransactionScreen extends StatefulWidget {
  const PaymentTransactionScreen({super.key});

  @override
  State<PaymentTransactionScreen> createState() => _PaymentTransactionScreenState();
}

class _PaymentTransactionScreenState extends State<PaymentTransactionScreen> {
  late final PaymentTransactionController controller;
  late final TextEditingController _searchController;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    controller = Get.put(PaymentTransactionController());
    _searchController = TextEditingController();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.handleSearch(text);
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    Get.delete<PaymentTransactionController>();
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
        title: Text(AppHelper.translate("payment_transactions"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
        title: Text(AppHelper.translate("payment_transactions"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
                              AppHelper.translate("transactions_overview"),
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppHelper.translate("monitor_verify_student_payments"),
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
      onChanged: _onSearchTextChanged,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        hintText: 'Search Order ID...',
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
                  controller.handleSearch('');
                },
              )
            : null,
      ),
    ),
  );

  // --- TOP MENU BUTTONS & FILTER ---
  Widget _topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;

    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Obx(
          () => PopupMenuButton<String>(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            initialValue: controller.selectedStatus.value,
            onSelected: controller.onStatusChanged,
            itemBuilder: (_) => [
              _buildPopupMenuItem('All', 'All Status', isActive: controller.selectedStatus.value == 'All'),
              _buildPopupMenuItem('pending', 'Pending', isActive: controller.selectedStatus.value == 'pending'),
              _buildPopupMenuItem('succeeded', 'Succeeded', isActive: controller.selectedStatus.value == 'succeeded'),
              _buildPopupMenuItem('failed', 'Failed', isActive: controller.selectedStatus.value == 'failed'),
            ],
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
              ),
              child: badges.Badge(
                showBadge: controller.selectedStatus.value != 'All',
                position: badges.BadgePosition.topEnd(top: -2, end: -2),
                badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: primary, padding: const EdgeInsets.all(4)),
                child: Icon(EvaIcons.funnelOutline, size: 20, color: Theme.of(context).textTheme.bodySmall?.color),
              ),
            ),
          ),
        ),
      ],
    );
  }

  PopupMenuItem<String> _buildPopupMenuItem(String value, String label, {bool isActive = false}) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(Remix.check_line, size: 18, color: isActive ? Theme.of(context).colorScheme.primary : Colors.transparent),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(fontSize: 13, fontWeight: isActive ? FontWeight.w600 : FontWeight.normal, color: isActive ? Theme.of(context).colorScheme.primary : null),
          ),
        ],
      ),
    );
  }

  // --- MAIN CONTENT AREA (FLAT LIST) ---
  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Center(child: LoadingAnimationWidget());
      }

      if (controller.transactions.isEmpty) {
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
                child: Icon(EvaIcons.swapOutline, size: 48, color: Theme.of(context).primaryColor.withOpacity(0.5)),
              ),
              const SizedBox(height: 16),
              Text(
                AppHelper.translate("no_transactions_found"),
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
              itemCount: controller.transactions.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final tx = controller.transactions[index];
                return _buildCompactTransactionRow(tx);
              },
            ),
            const SizedBox(height: 24),

            // INFINITE PAGINATION LOAD MORE BUTTON
            if (controller.hasMore.value)
              Center(
                child: DynamicButton(
                  onTap: controller.isFetchingMore.value ? null : () => controller.loadNextPage(),
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.isFetchingMore.value)
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: LoadingAnimationWidget(),
                        )
                      else
                        Icon(EvaIcons.arrowDownwardOutline, size: 16, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 8),
                      Text(
                        controller.isFetchingMore.value ? "Loading..." : "Load More",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  // --- COMPACT TRANSACTION ROW ---
  Widget _buildCompactTransactionRow(TransactionModel transaction) {
    final user = controller.userMap[transaction.userId];
    final isPendingManual = transaction.status == TransactionStatus.pending && (transaction.gateway == 'bank_transfer' || transaction.gateway == 'manual' || transaction.gateway == 'manual_bank_transfer');

    Color statusColor;
    switch (transaction.status) {
      case TransactionStatus.succeeded:
        statusColor = const Color(0xFF00C48C);
        break;
      case TransactionStatus.pending:
        statusColor = Colors.orange;
        break;
      case TransactionStatus.failed:
        statusColor = Colors.redAccent;
        break;
      default:
        statusColor = Colors.grey;
    }

    final gatewayName = transaction.gateway.replaceAll('_', ' ').split(' ').map((str) => str.toUpperCase()).join(' ');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isPendingManual ? Colors.orange.withOpacity(0.3) : Theme.of(context).dividerColor.withOpacity(0.08)), // Highlight border if needs review
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          ImageWidget(
            imageUrl: user?.image,
            width: 44,
            height: 44,
            borderRadius: 44,
            bgColor: AppHelper.getBgImageColor(user?.id),
            initial: AppHelper.getInitials(user?.name ?? "?"),
          ),
          const SizedBox(width: 14),

          // Main Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user?.name ?? "Unknown User",
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isPendingManual) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.info_outline, size: 10, color: Colors.orange[800]),
                            const SizedBox(width: 4),
                            Text(
                              AppHelper.translate("needs_review"),
                              style: TextStyle(fontSize: 9, color: Colors.orange[800], fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),

                // Amount & Reference
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.formatCurrency(transaction.amount, transaction.currency),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: transaction.type == TransactionType.income ? const Color(0xFF00C48C) : Colors.redAccent,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                      ),
                      child: Text(
                        transaction.referenceId ?? transaction.id,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, fontFamily: 'Monospace', color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Gateway Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Remix.bank_card_line, size: 12, color: Theme.of(context).primaryColor),
                          const SizedBox(width: 4),
                          Text(
                            gatewayName,
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                          ),
                        ],
                      ),
                    ),

                    // Date Pill
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.time_line, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                        const SizedBox(width: 4),
                        Text(
                          DateFormat('dd MMM yyyy, HH:mm').format(transaction.createdAt.toDate()),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                        ),
                      ],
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
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  transaction.status.name.toUpperCase(),
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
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
                    if (value == 'view') {
                      _showDetails(context, transaction, user);
                    } else if (value == 'approve') {
                      _showConfirmationDialog(context, transaction, isApprove: true);
                    } else if (value == 'reject') {
                      _showConfirmationDialog(context, transaction, isApprove: false);
                    }
                  },
                  itemBuilder: (context) {
                    List<PopupMenuEntry<String>> items = [
                      PopupMenuItem(
                        value: 'view',
                        child: Row(
                          children: [
                            const Icon(EvaIcons.eyeOutline, size: 18, color: Colors.blueAccent),
                            const SizedBox(width: 10),
                            Text(AppHelper.translate("view_details"), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ];

                    if (isPendingManual) {
                      items.addAll([
                        // Soft Divider
                        PopupMenuItem<String>(
                          enabled: false,
                          height: 10,
                          padding: EdgeInsets.zero,
                          child: Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                        ),
                        PopupMenuItem(
                          value: 'approve',
                          child: Row(
                            children: [
                              const Icon(Remix.check_line, size: 18, color: Colors.green),
                              const SizedBox(width: 10),
                              Text(
                                AppHelper.translate("approve"),
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.green),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'reject',
                          child: Row(
                            children: [
                              const Icon(Remix.close_line, size: 18, color: Colors.redAccent),
                              const SizedBox(width: 10),
                              Text(
                                AppHelper.translate("reject"),
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.redAccent),
                              ),
                            ],
                          ),
                        ),
                      ]);
                    }
                    return items;
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ACTIONS & MODALS
  // ---------------------------------------------------------------------------

  void _showDetails(BuildContext context, TransactionModel transaction, UserModel? user) {
    final invoice = transaction.invoiceId != null ? controller.invoiceMap[transaction.invoiceId] : null;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => TransactionDetailModal(
        transaction: transaction,
        user: user,
        invoice: invoice,
        onApprove: () => controller.processTransaction(context, transaction.id, transaction.schoolId, true),
        onReject: () => controller.processTransaction(context, transaction.id, transaction.schoolId, false),
        onVerify: () => controller.verifyTransaction(context, transaction),
      ),
    );
  }

  void _showConfirmationDialog(BuildContext context, TransactionModel transaction, {required bool isApprove}) {
    final action = isApprove ? "Approve" : "Reject";
    final color = isApprove ? Colors.green : Colors.red;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppHelper.translate("confirm_action", args: [action.toString()])),
        content: Text(AppHelper.translate("confirm_action_desc", args: [action.toLowerCase().toString()])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate("cancel"), style: TextStyle(color: Theme.of(context).hintColor)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              controller.processTransaction(context, transaction.id, transaction.schoolId, isApprove);
            },
            child: Text(action),
          ),
        ],
      ),
    );
  }
}
