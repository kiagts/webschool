import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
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
    // Initialize with Tag for uniqueness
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
          // --- 1. App Bar ---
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
                      controller.invoice.value?.title ?? AppHelper.translate("invoice_detail"),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // --- 2. Main Body ---
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? desktopContentPadding : kSpacing,
                vertical: kSpacing,
              ),
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const SizedBox(height: 300, child: LoadingAnimationWidget());
                }

                if (controller.invoice.value == null) {
                  return SizedBox(height: 300, child: Center(child: Text(AppHelper.translate("invoice_not_found"))));
                }

                final role = controller.userController.userData.value?.role;
                final isAdmin = role == 'admin';
                final isStudentOrParent = role == 'student' || role == 'parent';

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // A. Header Info
                    _buildHeaderSection(context),
                    const SizedBox(height: kSpacing * 2),

                    // B. Dates
                    _buildTimelineSection(context),
                    const SizedBox(height: kSpacing * 2),

                    // C. User Action Alert (Friendly Message)
                    if (isStudentOrParent) ...[
                      _buildUserActionAlert(context, role),
                      const SizedBox(height: kSpacing * 2),
                    ],

                    // D. Content based on Role
                    if (isAdmin) ...[
                      _buildAdminStats(context),
                      const SizedBox(height: kSpacing * 2),
                      _buildAdminStudentList(context),
                    ] else ...[
                      if (controller.studentPaymentDetails.isEmpty)
                        Center(child: Text(AppHelper.translate("no_students_invoice")))
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.zero,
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

  // --- WIDGETS ---

  Widget _buildUserActionAlert(BuildContext context, String? role) {
    final count = controller.unpaidChildCount;
    final totalRemaining = controller.totalFamilyRemaining;
    final currency = controller.invoice.value!.currency;
    final isAllPaid = controller.isAllChildrenPaid;
    final isParent = role == 'parent';

    // 1. Success State
    if (isAllPaid) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.green.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.green.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: const Icon(Icons.check, color: Colors.green),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate("all_caught_up"),
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 16),
                  ),
                  Text(
                    AppHelper.translate("no_pending_payments"),
                    style: TextStyle(color: Colors.green[800], fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // 2. Action Required State
    String message = isParent ? AppHelper.translate("pending_payments_parent") : AppHelper.translate("pending_payments_student");

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5), // Soft Amber
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.withOpacity(0.2)),
        boxShadow: [
          BoxShadow(color: Colors.orange.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: Colors.orange, size: 28),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("action_required"),
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange[800], fontSize: 16),
                ),
                const SizedBox(height: 4),
                RichText(
                  text: TextSpan(
                    style: TextStyle(color: Colors.orange[900], fontSize: 13, height: 1.4),
                    children: [
                      TextSpan(text: message),
                      if (isParent) ...[
                        TextSpan(
                          text: AppHelper.translate("children_count", args: [count.toString()]),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const TextSpan(text: ".\n"),
                      ] else ...[
                        const TextSpan(text: "\n"),
                      ],
                      TextSpan(text: AppHelper.translate("total_outstanding")),
                      TextSpan(
                        text: AppHelper.formatCurrency(totalRemaining, currency),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentBillCard(BuildContext context, StudentPaymentDetail detail) {
    final total = controller.invoice.value!.amount;
    final paid = detail.payment?.amountCollected ?? 0.0;
    final remaining = total - paid;
    final currency = controller.invoice.value!.currency;
    final isPaid = paid >= (total - 1);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          // A. Card Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Row(
              children: [
                ImageWidget(
                  width: 48,
                  height: 48,
                  borderRadius: 24,
                  imageUrl: detail.student.image,
                  initial: AppHelper.getInitials(detail.student.name),
                  bgColor: AppHelper.getBgImageColor(detail.student.id),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        detail.student.name ?? AppHelper.translate("student"),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          AppHelper.translate("id", args: [detail.student.regId ?? AppHelper.translate("na")]),
                          style: TextStyle(color: Colors.grey[600], fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
                _buildStatusChip(context, isPaid),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.grey.withOpacity(0.1), height: 1),
          const SizedBox(height: 16),

          // B. Financials
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildDataColumn(context, AppHelper.translate("total"), AppHelper.formatCurrency(total, currency)),
                Container(height: 30, width: 1, color: Colors.grey.withOpacity(0.2)),
                _buildDataColumn(context, AppHelper.translate("paid"), AppHelper.formatCurrency(paid, currency), color: Colors.green),
                Container(height: 30, width: 1, color: Colors.grey.withOpacity(0.2)),
                _buildDataColumn(context, AppHelper.translate("remaining"), AppHelper.formatCurrency(remaining, currency), color: isPaid ? Colors.grey : Colors.red),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // C. Footer (Pay Button)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // History Link
                if (detail.transactions.isNotEmpty)
                  InkWell(
                    onTap: () => _showHistoryModal(context, detail),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4),
                      child: Row(
                        children: [
                          Icon(Icons.history, size: 18, color: Colors.grey[600]),
                          const SizedBox(width: 6),
                          Text(
                            AppHelper.translate("history", args: [detail.transactions.length.toString()]),
                            style: TextStyle(color: Colors.grey[700], fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  const SizedBox(),

                // PAY BUTTON
                if (!isPaid)
                  ElevatedButton(
                    // CHANGED: Use handlePaymentAction to check for pending transactions first
                    onPressed: () => controller.handlePaymentAction(context, detail),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 4,
                      shadowColor: Theme.of(context).primaryColor.withOpacity(0.3),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    ),
                    child: Row(
                      children: [
                        Text(AppHelper.translate("pay_now"), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.green.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle, size: 16, color: Colors.green),
                        const SizedBox(width: 6),
                        Text(
                          AppHelper.translate("completed"),
                          style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Supporting UI ---

  Widget _buildHeaderSection(BuildContext context) {
    final invoice = controller.invoice.value!;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Theme.of(context).primaryColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            AppHelper.translate("invoice_detail_header"),
            style: TextStyle(
              color: Theme.of(context).primaryColor,
              fontWeight: FontWeight.bold,
              fontSize: 10,
              letterSpacing: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          invoice.title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        if (invoice.description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              invoice.description,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600], height: 1.5, fontSize: 13),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTimelineSection(BuildContext context) {
    final invoice = controller.invoice.value!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Expanded(child: _buildDateItem(context, AppHelper.translate("issued"), invoice.issuedAt, Icons.calendar_today, Colors.blue)),
          Container(width: 1, height: 32, color: Colors.grey[200]),
          Expanded(child: _buildDateItem(context, AppHelper.translate("due_date"), invoice.dueDate, Icons.flag_outlined, Colors.red)),
        ],
      ),
    );
  }

  Widget _buildDateItem(BuildContext context, String label, Timestamp? timestamp, IconData icon, Color color) {
    final dateStr = timestamp != null ? DateFormat('dd MMM yyyy').format(timestamp.toDate()) : AppHelper.translate("na");
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: color.withOpacity(0.7), size: 20),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey[500], letterSpacing: 0.5),
            ),
            Text(dateStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
      ],
    );
  }

  Widget _buildDataColumn(BuildContext context, String label, String value, {Color? color}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.grey[400], fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(color: color ?? Theme.of(context).textTheme.bodySmall?.color, fontWeight: FontWeight.bold, fontSize: 15),
        ),
      ],
    );
  }

  Widget _buildStatusChip(BuildContext context, bool isPaid) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isPaid ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isPaid ? AppHelper.translate("paid_status") : AppHelper.translate("unpaid"),
        style: TextStyle(
          color: isPaid ? Colors.green : Colors.orange[800],
          fontWeight: FontWeight.w800,
          fontSize: 10,
        ),
      ),
    );
  }

  void _showHistoryModal(BuildContext context, StudentPaymentDetail detail) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.5,
          minChildSize: 0.3,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(AppHelper.translate("payment_history"), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(
                    AppHelper.translate("for_student", args: [detail.student.name ?? ""]),
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollController,
                      itemCount: detail.transactions.length,
                      padding: EdgeInsets.zero,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final trans = detail.transactions[index];
                        return _buildTransactionRow(context, trans, detail); // Pass detail here
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTransactionRow(BuildContext context, TransactionModel trans, StudentPaymentDetail detail) {
    final bool isSuccess = trans.status == TransactionStatus.succeeded;
    final bool isPending = trans.status == TransactionStatus.pending;

    // 1. Calculate if the bill is already fully paid
    final total = controller.invoice.value?.amount ?? 0.0;
    final collected = detail.payment?.amountCollected ?? 0.0;
    final bool isFullyPaid = collected >= (total - 1);

    return InkWell(
      splashColor: Colors.transparent,
      hoverColor: Colors.transparent,
      onTap: () {
        context.push('/payment-status/${trans.gateway}?order_id=${trans.id}');
        Navigator.pop(context);
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.withOpacity(0.2)),
          borderRadius: BorderRadius.circular(12),
          color: isPending ? Colors.orange.withOpacity(0.05) : null,
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: isSuccess ? Colors.green.withOpacity(0.1) : (isPending ? Colors.orange.withOpacity(0.1) : Colors.red.withOpacity(0.1)),
              child: Icon(isSuccess ? Icons.arrow_downward : (isPending ? Icons.access_time : Icons.close), color: isSuccess ? Colors.green : (isPending ? Colors.orange : Colors.red), size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(trans.gateway.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(DateFormat('dd MMM yyyy, HH:mm').format(trans.createdAt.toDate()), style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                  if (isPending)
                    Text(
                      isFullyPaid ? AppHelper.translate("closed_bill_paid") : AppHelper.translate("waiting_for_payment"),
                      style: TextStyle(
                        color: isFullyPaid ? Colors.grey : Colors.orange[700],
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ),

            Text(
              AppHelper.formatCurrency(trans.amount, trans.currency),
              style: TextStyle(fontWeight: FontWeight.bold, color: isSuccess ? Colors.green : Theme.of(context).textTheme.bodySmall?.color),
            ),
          ],
        ),
      ),
    );
  }

  // --- Admin Views ---
  Widget _buildAdminStats(BuildContext context) {
    final invoice = controller.invoice.value!;
    final totalStudents = invoice.targetStudentIds.length;
    final paidCount = controller.paidStudentCount.value;
    final collected = controller.totalCollected.value;
    final currency = invoice.currency;

    // Calculate potential total
    final totalPotential = totalStudents * invoice.amount;
    final progress = totalStudents == 0 ? 0.0 : (paidCount / totalStudents);

    return Column(
      children: [
        Row(
          children: [
            // 1. Total Collected Card
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.green.withOpacity(0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.payments_outlined, size: 18, color: Colors.green[700]),
                        const SizedBox(width: 8),
                        Text(
                          AppHelper.translate("collected"),
                          style: TextStyle(
                            color: Colors.green[800],
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppHelper.formatCurrency(collected, currency),
                      style: TextStyle(
                        color: Colors.green[900],
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppHelper.translate("of_amount", args: [AppHelper.formatCurrency(totalPotential, currency)]),
                      style: TextStyle(color: Colors.green[700], fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: kSpacing),

            // 2. Participation/Count Card
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.blue.withOpacity(0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.people_alt_outlined, size: 18, color: Colors.blue[700]),
                        const SizedBox(width: 8),
                        Text(
                          AppHelper.translate("paid_count"),
                          style: TextStyle(
                            color: Colors.blue[800],
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "$paidCount / $totalStudents",
                      style: TextStyle(
                        color: Colors.blue[900],
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Mini Progress Bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: Colors.white,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.blue[400]!),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAdminStudentList(BuildContext context) {
    final invoice = controller.invoice.value!;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppHelper.translate("student_payments"),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    AppHelper.translate("students_count", args: [controller.adminStudentStatuses.length.toString()]),
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: Colors.grey.withOpacity(0.1)),

          // List
          if (controller.adminStudentStatuses.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32.0),
              child: Center(child: Text(AppHelper.translate("no_students_invoice"))),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: controller.adminStudentStatuses.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.withOpacity(0.05)),
              itemBuilder: (context, index) {
                final status = controller.adminStudentStatuses[index];
                final remaining = invoice.amount - status.amountPaid;

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Row(
                    children: [
                      // Avatar
                      ImageWidget(
                        width: 40,
                        height: 40,
                        borderRadius: 20,
                        imageUrl: status.student.image,
                        initial: AppHelper.getInitials(status.student.name),
                        bgColor: AppHelper.getBgImageColor(status.student.id),
                      ),
                      const SizedBox(width: 16),

                      // Name & ID
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              status.student.name ?? AppHelper.translate("unknown"),
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              status.student.regId ?? AppHelper.translate("no_id"),
                              style: TextStyle(color: Colors.grey[500], fontSize: 11),
                            ),
                          ],
                        ),
                      ),

                      // Status & Amount
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (status.isFullyPaid)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                AppHelper.translate("paid_status"),
                                style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 10),
                              ),
                            )
                          else
                            Text(
                              "-${AppHelper.formatCurrency(remaining, invoice.currency)}",
                              style: const TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),

                          const SizedBox(height: 4),
                          Text(
                            AppHelper.translate("amount_paid", args: [AppHelper.formatCurrency(status.amountPaid, invoice.currency)]),
                            style: TextStyle(color: Colors.grey[400], fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
