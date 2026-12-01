import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import 'receipt_pdf_helper.dart';

class OfflinePaymentStatusScreen extends StatefulWidget {
  final String? orderId;

  const OfflinePaymentStatusScreen({
    super.key,
    this.orderId,
  });

  @override
  State<OfflinePaymentStatusScreen> createState() => _OfflinePaymentStatusScreenState();
}

class _OfflinePaymentStatusScreenState extends State<OfflinePaymentStatusScreen> {
  // Dependencies
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  // State
  bool _isLoading = true;
  bool _isGeneratingPdf = false;
  TransactionModel? _transaction;

  // Data for PDF
  String _studentName = "Loading...";
  String _payerName = "Loading...";

  @override
  void initState() {
    super.initState();
    _fetchTransactionDetails();
  }

  /// Fetches Transaction, Student Name, and prepares data for the PDF
  Future<void> _fetchTransactionDetails() async {
    setState(() => _isLoading = true);

    if (widget.orderId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      // 1. Fetch Transaction
      final doc = await dbRefs.transactionsRef.doc(widget.orderId).get();

      if (doc.exists) {
        _transaction = TransactionModel.fromFirestore(doc);

        // 3. Fetch Student Name (from Transaction userId)
        if (_transaction!.userId != null) {
          UserModel? student = await UserService.getUserById(_transaction!.userId!);
          _studentName = student?.name ?? "Unknown Student";
        }

        // 4. Determine Payer Name (The Sender)
        if (_transaction!.senderId == userController.userData.value?.id) {
          _payerName = userController.userData.value?.name ?? _studentName;
        } else if (_transaction!.senderId != null) {
          UserModel? sender = await UserService.getUserById(_transaction!.senderId!);
          _payerName = sender?.name ?? _studentName;
        } else {
          _payerName = _studentName;
        }
      } else {
        debugPrint("Transaction document not found for ID: ${widget.orderId}");
      }
    } catch (e) {
      debugPrint("Error fetching details: $e");
      if (mounted) AppSnackbar.error(context, AppHelper.translate("failed_load_transaction_details"));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // PDF Generation Logic (Using Helper)
  // ---------------------------------------------------------------------------

  Future<void> _downloadReceipt() async {
    if (_transaction == null) return;

    setState(() => _isGeneratingPdf = true);
    try {
      await ReceiptPdfHelper.generateAndDownload(
        transaction: _transaction!,
        schoolSettings: settingController.schoolSetting.value,
        studentName: _studentName,
        payerName: _payerName,
        // Since we are viewing history, we might not have the original Invoice Title
        // handy without an extra fetch. "Payment Transaction" is a safe default.
        invoiceTitle: "Payment Transaction",
        invoiceRef: _transaction!.referenceId ?? _transaction!.id,
      );
    } catch (e) {
      debugPrint("PDF Error: $e");
      if (mounted) AppSnackbar.error(context, AppHelper.translate("failed_generate_receipt"));
    } finally {
      if (mounted) setState(() => _isGeneratingPdf = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Action Logic
  // ---------------------------------------------------------------------------

  Future<void> _cancelTransaction() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppHelper.translate("cancel_payment")),
        content: Text(AppHelper.translate("cancel_offline_payment_confirm")),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppHelper.translate("keep_it")),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppHelper.translate("yes_cancel"), style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    try {
      await dbRefs.transactionsRef.doc(widget.orderId).update({'status': 'cancelled'});
      if (mounted) {
        AppSnackbar.success(context, "Transaction cancelled successfully");
        await _fetchTransactionDetails(); // Refresh UI
      }
    } catch (e) {
      debugPrint("Cancel error: $e");
      if (mounted) AppSnackbar.error(context, AppHelper.translate("failed_cancel_transaction"));
      setState(() => _isLoading = false);
    }
  }

  // ---------------------------------------------------------------------------
  // UI Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final backgroundColor = isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA);

    return Scaffold(
      backgroundColor: backgroundColor,
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const LoadingAnimationWidget(),
                  const SizedBox(height: 20),
                  Text(AppHelper.translate("loading_payment_details"), style: TextStyle(color: Colors.grey[600])),
                ],
              ),
            )
          : _transaction == null
          ? _buildNotFound(context)
          : SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: Column(
                      children: [
                        _buildReceiptCard(context, isDark),
                        const SizedBox(height: 24),
                        _buildBottomActions(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildNotFound(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(AppHelper.translate("transaction_not_found"), style: TextStyle(color: Colors.grey[600], fontSize: 16)),
          const SizedBox(height: 24),
          TextButton(
            onPressed: () => context.go(AppUrl.billing),
            child: Text(AppHelper.translate("back_to_billing")),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptCard(BuildContext context, bool isDark) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 32),
          // 1. Status Notification
          _buildStatusHeader(context, isDark),

          const SizedBox(height: 24),

          // 2. Amount Display
          Center(
            child: Text(
              AppHelper.formatCurrency(_transaction!.amount, _transaction!.currency),
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ),

          const SizedBox(height: 32),
          _buildDashedDivider(context, isDark),
          const SizedBox(height: 32),

          // 3. Details
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: _buildDetailsContent(context, isDark),
          ),

          const SizedBox(height: 24),
          _buildDashedDivider(context, isDark),
          const SizedBox(height: 24),

          // 4. Download PDF Button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: _isGeneratingPdf
                ? const Center(child: LoadingAnimationWidget())
                : DynamicButton(
                    onTap: _downloadReceipt,
                    builder: (_) => Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.download_rounded, color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          AppHelper.translate("download_receipt_pdf"),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
          ),

          const SizedBox(height: 16),

          // 5. Cancel Button (Only if Pending & Sender is User)
          _buildCancelButton(context),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildStatusHeader(BuildContext context, bool isDark) {
    Color color;
    IconData icon;
    String title;
    String message;

    switch (_transaction!.status) {
      case TransactionStatus.succeeded:
        color = Colors.green;
        icon = Icons.check_circle_outline;
        title = "Payment Accepted";
        message = "The administration has verified this payment.";
        break;
      case TransactionStatus.failed:
        color = Colors.red;
        icon = Icons.error_outline;
        title = "Payment Failed";
        message = "This transaction was rejected.";
        break;
      case TransactionStatus.cancelled:
        color = Colors.grey;
        icon = Icons.cancel_outlined;
        title = "Cancelled";
        message = "You have cancelled this request.";
        break;
      case TransactionStatus.pending:
      default:
        color = Colors.blue;
        icon = Icons.storefront_outlined;
        title = "Pay at Office";
        message = "Please visit the administration to pay.";
        break;
    }

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 50, color: color),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildDetailsContent(BuildContext context, bool isDark) {
    return Column(
      children: [
        _buildInfoRow(context, "Order ID", _transaction!.referenceId ?? _transaction!.id, isMono: true),
        const SizedBox(height: 16),
        _buildInfoRow(context, "Date", DateFormat('dd MMM yyyy, HH:mm').format(_transaction!.createdAt.toDate())),
        const SizedBox(height: 16),
        _buildInfoRow(context, "Payer", _payerName),
        const SizedBox(height: 16),
        _buildInfoRow(context, "Method", "Offline / Cash"),
        const SizedBox(height: 16),
        _buildInfoRow(context, "Status", _transaction!.status.name.toUpperCase()),
      ],
    );
  }

  Widget _buildCancelButton(BuildContext context) {
    final currentUser = userController.userData.value;
    final isSender = currentUser?.id != null && currentUser!.id == _transaction!.senderId;
    final isPending = _transaction!.status == TransactionStatus.pending;

    if (!isPending || !isSender) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: TextButton(
        onPressed: _isLoading ? null : _cancelTransaction,
        style: TextButton.styleFrom(
          foregroundColor: Colors.red[400],
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        child: Text(AppHelper.translate("cancel_payment_request")),
      ),
    );
  }

  Widget _buildBottomActions(BuildContext context) {
    return TextButton.icon(
      onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppUrl.billing);
        }
      },
      icon: const Icon(Icons.arrow_back, size: 18),
      label: Text(AppHelper.translate("back_to_billing")),
      style: TextButton.styleFrom(
        foregroundColor: Colors.grey[600],
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value, {bool isMono = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.grey[600], fontSize: 13),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              fontFamily: isMono ? 'Monospace' : null,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDashedDivider(BuildContext context, bool isDark) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final boxWidth = constraints.constrainWidth();
        const dashWidth = 8.0;
        const dashHeight = 1.0;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
          children: List.generate(dashCount, (_) {
            return SizedBox(
              width: dashWidth,
              height: dashHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(color: isDark ? Colors.grey[700] : Colors.grey[300]),
              ),
            );
          }),
        );
      },
    );
  }
}
