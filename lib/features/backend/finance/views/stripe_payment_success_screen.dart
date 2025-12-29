import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart'; // Ensure intl is in pubspec, or remove date formatting
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';

class StripePaymentSuccessScreen extends StatefulWidget {
  final Map<String, String> queryParam;
  const StripePaymentSuccessScreen({super.key, required this.queryParam});

  @override
  State<StripePaymentSuccessScreen> createState() => _StripePaymentSuccessScreenState();
}

class _StripePaymentSuccessScreenState extends State<StripePaymentSuccessScreen> with SingleTickerProviderStateMixin {
  late String _amountStr;
  late String _currency;
  late String _description;
  late String _transId;

  // Animation for the checkmark
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _parseParams();

    // Setup Animation
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _scaleAnimation = CurvedAnimation(parent: _animController, curve: Curves.elasticOut);
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _parseParams() {
    final params = widget.queryParam;

    // We expect the ORIGINAL Amount (e.g. IDR) passed from the previous screen
    _amountStr = params['amount'] ?? '0';
    _currency = params['currency'] ?? 'IDR';
    _description = params['description'] ?? 'School Payment';

    // Extract a short ID from clientSecret or paymentIntentId for display
    String fullId = params['clientSecret'] ?? params['payment_intent'] ?? 'N/A';
    _transId = fullId.length > 10 ? "...${fullId.substring(fullId.length - 8)}" : fullId;
  }

  @override
  Widget build(BuildContext context) {
    // Parse double safely
    double amountVal = double.tryParse(_amountStr) ?? 0.0;

    // Use AppHelper to format (e.g. Rp 100.000 or $10.00)
    String formattedAmount = AppHelper.formatCurrency(amountVal, _currency);

    return Scaffold(
      backgroundColor: Colors.grey[100], // Light grey background
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // --- RECEIPT CARD ---
              Container(
                constraints: const BoxConstraints(maxWidth: 400),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 1. Success Icon Animation
                      ScaleTransition(
                        scale: _scaleAnimation,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check_rounded, color: Colors.green, size: 48),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // 2. Headings
                      const Text(
                        "Payment Successful!",
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Your payment has been processed successfully.",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                      ),

                      const SizedBox(height: 32),
                      const Divider(),
                      const SizedBox(height: 16),

                      // 3. Amount (Prominent)
                      Text(
                        "Total Amount".toUpperCase(),
                        style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formattedAmount,
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: Colors.black),
                      ),

                      const SizedBox(height: 24),

                      // 4. Details Grid
                      _buildDetailRow("Date", DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())),
                      _buildDetailRow("Payment Method", "Stripe / Card"),
                      _buildDetailRow("Ref ID", _transId),
                      _buildDetailRow("Description", _description),

                      const SizedBox(height: 32),

                      // 5. Back Button
                      SizedBox(
                        width: double.infinity,
                        child: DynamicButton(
                          onTap: () => context.go(AppUrl.dashboard),
                          builder: (_) => Text(
                            "Back to Dashboard",
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Optional: Receipt Link
                      // TextButton.icon(
                      //   onPressed: () {}, // Implement PDF download if available
                      //   icon: const Icon(Icons.download_rounded, size: 16),
                      //   label: const Text("Download Receipt"),
                      // )
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),
              // Brand / Footer
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline, size: 14, color: Colors.grey[500]),
                  const SizedBox(width: 4),
                  Text(
                    "Secured by Stripe",
                    style: TextStyle(color: Colors.grey[500], fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 14)),
          Flexible(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Colors.black87),
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
