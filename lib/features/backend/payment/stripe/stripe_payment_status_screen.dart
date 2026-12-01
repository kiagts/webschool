import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class StripePaymentStatusScreen extends StatefulWidget {
  final String? orderId;

  const StripePaymentStatusScreen({
    super.key,
    this.orderId,
  });

  @override
  State<StripePaymentStatusScreen> createState() => _StripePaymentStatusScreenState();
}

class _StripePaymentStatusScreenState extends State<StripePaymentStatusScreen> {
  // Dependencies
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  // State
  bool _isLoading = true;
  TransactionModel? _transaction;
  String _statusMessage = "Initializing...";

  @override
  void initState() {
    super.initState();
    _verifyAndFetchTransaction();
  }

  /// 1. Verifies payment with Server (Cloud Function)
  /// 2. Fetches the latest TransactionModel from Firestore
  Future<void> _verifyAndFetchTransaction() async {
    setState(() {
      _isLoading = true;
      _statusMessage = "Verifying payment with Stripe...";
    });

    if (widget.orderId == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = "Invalid Order ID.";
        });
      }
      return;
    }

    try {
      final schoolId = dbRefs.schoolId.value;

      // Step A: Attempt server-side verification
      if (schoolId != null) {
        try {
          await verifyAndFinalizeStripePayment.call({
            'order_id': widget.orderId,
            'schoolId': schoolId,
          });
          // We proceed to fetch the document regardless of the specific return
          // value here, as the Cloud Function updates the Firestore doc.
        } catch (e) {
          debugPrint("Verification warning (non-fatal): $e");
          // It's possible the payment was already verified via webhook
        }
      }

      // Step B: Fetch the actual Transaction Document
      final doc = await dbRefs.transactionsRef.doc(widget.orderId).get();

      if (doc.exists) {
        if (mounted) {
          setState(() {
            _transaction = TransactionModel.fromFirestore(doc);
          });
        }
      } else {
        debugPrint("Transaction document not found for ID: ${widget.orderId}");
      }
    } catch (e) {
      debugPrint("Error in verifyAndFetch: $e");
      if (mounted) AppSnackbar.error(context, AppHelper.translate("failed_load_transaction_details"));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _cancelTransaction() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppHelper.translate("cancel_transaction")),
        content: Text(AppHelper.translate("cancel_transaction_ask")),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppHelper.translate("no_keep_it")),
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
      // Update Firestore status to cancelled
      await dbRefs.transactionsRef.doc(widget.orderId).update({'status': 'cancelled'});

      if (mounted) {
        AppSnackbar.success(context, "Transaction cancelled successfully");
        await _verifyAndFetchTransaction(); // Refresh UI
      }
    } catch (e) {
      debugPrint("Cancel error: $e");
      if (mounted) AppSnackbar.error(context, AppHelper.translate("failed_cancel_transaction"));
      setState(() => _isLoading = false);
    }
  }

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
                  Text(_statusMessage, style: TextStyle(color: Colors.grey[600])),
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

          // 4. Action Buttons (Cancel)
          _buildActionButtons(context),

          const SizedBox(height: 30),

          // 5. Brand Footer
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline, size: 14, color: Colors.grey[500]),
              const SizedBox(width: 4),
              Text(
                AppHelper.translate("secured_by_stripe"),
                style: TextStyle(color: Colors.grey[500], fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildStatusHeader(BuildContext context, bool isDark) {
    Color color;
    IconData icon;
    String title;
    String message;

    // Map TransactionStatus to UI
    switch (_transaction!.status) {
      case TransactionStatus.succeeded:
        color = Colors.green;
        icon = Icons.check_circle_outline;
        title = "Payment Successful";
        message = "Your Stripe transaction is complete.";
        break;
      case TransactionStatus.failed:
        color = Colors.red;
        icon = Icons.error_outline;
        title = "Payment Failed";
        message = "The transaction was denied or failed.";
        break;
      case TransactionStatus.cancelled:
        color = Colors.grey;
        icon = Icons.cancel_outlined;
        title = "Cancelled";
        message = "You have cancelled this transaction.";
        break;
      case TransactionStatus.pending:
      default:
        color = Colors.blue;
        icon = Icons.credit_card;
        title = "Processing Payment";
        message = "Please complete the payment via Stripe.";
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
        _buildInfoRow(context, "Payment Method", _formatPaymentMethod(_transaction!.gateway)),
        const SizedBox(height: 16),
        _buildInfoRow(context, "Status", _transaction!.status.name.toUpperCase()),
      ],
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    final currentUser = userController.userData.value;
    final isSender = currentUser?.id != null && currentUser!.id == _transaction!.senderId;
    final isPending = _transaction!.status == TransactionStatus.pending;

    // Only show Cancel button if:
    // 1. Transaction is Pending
    // 2. Current User is the Sender
    if (!isPending || !isSender) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        children: [
          _buildDashedDivider(context, Theme.of(context).brightness == Brightness.dark),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: _isLoading ? null : _cancelTransaction,
              style: TextButton.styleFrom(
                foregroundColor: Colors.red[400],
                padding: const EdgeInsets.symmetric(vertical: 12),
                backgroundColor: Colors.red.withOpacity(0.05),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(AppHelper.translate("cancel_transaction")),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions(BuildContext context) {
    return TextButton.icon(
      onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          // Fallback navigation logic
          if (_transaction?.invoicePaymentId != null) {
            context.go('${AppUrl.billing}/${_transaction?.invoiceId}');
          } else {
            context.go(AppUrl.billing);
          }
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

  String _formatPaymentMethod(String gateway) {
    if (gateway.toLowerCase().contains('stripe')) return 'Online Payment (Stripe)';
    return gateway;
  }
}
