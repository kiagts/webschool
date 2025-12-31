import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/transaction_model.dart'; // [Added] Import TransactionModel
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/billing_payment_checkout_controller.dart';

class BillingPaymentCheckoutScreen extends StatefulWidget {
  final InstitutionInvoiceModel invoice;
  final UserModel student;
  final double amountToPay;

  // [Added] Optional existing transaction for resume flow
  final TransactionModel? existingTransaction;

  const BillingPaymentCheckoutScreen({
    super.key,
    required this.invoice,
    required this.student,
    required this.amountToPay,
    this.existingTransaction, // [Added]
  });

  @override
  State<BillingPaymentCheckoutScreen> createState() => _BillingPaymentCheckoutScreenState();
}

class _BillingPaymentCheckoutScreenState extends State<BillingPaymentCheckoutScreen> {
  late BillingPaymentCheckoutController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      BillingPaymentCheckoutController(
        invoice: widget.invoice,
        student: widget.student,
        amountToPay: widget.amountToPay,
        // [Added] Pass the existing transaction to the controller
        resumedTransaction: widget.existingTransaction,
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<BillingPaymentCheckoutController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    // [Added] Check if we are in resume mode
    final isResume = widget.existingTransaction != null;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        // [Updated] Dynamic Title
        title: Text(isResume ? "Resume Payment" : "Checkout"),
        centerTitle: true,
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 200 : kSpacing,
            vertical: kSpacing,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Order Summary
              _buildOrderSummary(context),
              const SizedBox(height: 32),

              Text("Select Payment Method", style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),

              // 2. Dynamic Payment Options
              _buildPaymentOptions(context),

              const SizedBox(height: 32),

              // 3. Confirm Button
              _buildPayButton(context, isResume), // [Updated] Pass isResume flag
              const SizedBox(height: 24),

              // 4. Secure Note
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_outline, size: 14, color: Colors.grey[500]),
                    const SizedBox(width: 6),
                    Text(
                      "Payments are secure and encrypted",
                      style: TextStyle(color: Colors.grey[500], fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildOrderSummary(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.receipt_long, color: Theme.of(context).primaryColor),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.invoice.title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      "For ${widget.student.name}",
                      style: TextStyle(color: Colors.grey[600], fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Divider(height: 1, color: Colors.grey.withOpacity(0.2)),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Total to Pay", style: TextStyle(fontWeight: FontWeight.w600)),
              Text(
                AppHelper.formatCurrency(widget.amountToPay, widget.invoice.currency),
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                  color: Theme.of(context).primaryColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentOptions(BuildContext context) {
    // Check if settings loaded successfully
    if (controller.gatewaySettings.value == null) {
      return const SizedBox(); // Or show loading/error
    }

    final settings = controller.gatewaySettings.value!;
    final hasAnyMethod = settings.activeGateways.isNotEmpty;

    if (!hasAnyMethod) {
      return Container(
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.red.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 32),
            const SizedBox(height: 8),
            const Text("No payment methods available.", style: TextStyle(fontWeight: FontWeight.bold)),
            Text("Please contact school administration.", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
          ],
        ),
      );
    }

    return Column(
      children: [
        // --- ONLINE GATEWAYS ---
        if (settings.stripeEnabled)
          _buildGatewayOption(
            context,
            id: 'stripe',
            name: "Credit Card (Stripe)",
            icon: Icons.credit_card,
            color: const Color(0xFF635BFF),
            isTestMode: settings.stripeTestMode,
          ),

        if (settings.xenditEnabled)
          _buildGatewayOption(
            context,
            id: 'xendit',
            name: "Xendit Payment",
            icon: Icons.qr_code,
            color: Colors.black,
            isTestMode: settings.xenditTestMode,
            description: "Virtual Accounts, QRIS, eWallets",
          ),

        if (settings.paypalEnabled)
          _buildGatewayOption(
            context,
            id: 'paypal',
            name: "PayPal",
            icon: Icons.paypal,
            color: const Color(0xFF003087),
            isTestMode: settings.paypalSandbox,
          ),

        if (settings.midtransEnabled)
          _buildGatewayOption(
            context,
            id: 'midtrans',
            name: "Midtrans",
            icon: Icons.payments,
            color: const Color(0xFF00539C),
            isTestMode: settings.midtransTestMode,
          ),

        if (settings.paystackEnabled)
          _buildGatewayOption(
            context,
            id: 'paystack',
            name: "Paystack",
            icon: Icons.credit_score,
            isTestMode: settings.paystackTestMode,
            color: const Color(0xFF0BA4DB),
          ),

        // --- MANUAL TRANSFERS ---
        // We route this to a separate screen for clarity
        if (settings.bankTransferEnabled && settings.bankAccounts.isNotEmpty)
          _buildGatewayOption(
            context,
            id: 'bank_transfer',
            name: "Manual Bank Transfer",
            icon: Icons.account_balance,
            color: Colors.blueGrey,
            description: "Transfer to school bank account",
          ),

        // --- OFFLINE ---
        if (settings.offlineEnabled)
          _buildGatewayOption(
            context,
            id: 'offline',
            name: "Cash / Offline Payment",
            icon: Icons.storefront,
            color: Colors.brown,
            description: "Pay directly at the school office",
          ),
      ],
    );
  }

  Widget _buildGatewayOption(
    BuildContext context, {
    required String id,
    required String name,
    required IconData icon,
    required Color color,
    String? description,
    bool isTestMode = false,
  }) {
    return Obx(() {
      final isSelected = controller.selectedGateway.value == id;

      return GestureDetector(
        onTap: () => controller.selectGateway(id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? Theme.of(context).primaryColor : Colors.transparent,
              width: 2,
            ),
            boxShadow: [
              if (!isSelected)
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        if (isTestMode) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: Colors.orange.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                            child: const Text(
                              "TEST",
                              style: TextStyle(fontSize: 9, color: Colors.orange, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (description != null) Text(description, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                  ],
                ),
              ),
              Icon(
                isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: isSelected ? Theme.of(context).primaryColor : Colors.grey[300],
              ),
            ],
          ),
        ),
      );
    });
  }

  // [Updated] Accepted isResume parameter
  Widget _buildPayButton(BuildContext context, bool isResume) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: Obx(() {
        final isProcessing = controller.isProcessing.value;
        final isEnabled = controller.selectedGateway.value != null;
        // [Updated] Dynamic Button Label
        final label = isResume ? "Resume Payment" : "Confirm Payment";

        return ElevatedButton(
          onPressed: (isEnabled && !isProcessing) ? () => controller.processPayment(context) : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).primaryColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: isEnabled ? 4 : 0,
            shadowColor: Theme.of(context).primaryColor.withOpacity(0.4),
          ),
          child: isProcessing ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        );
      }),
    );
  }
}
