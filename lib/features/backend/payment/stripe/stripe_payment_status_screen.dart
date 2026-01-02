import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

class StripePaymentStatusScreen extends StatefulWidget {
  // We only need the orderId (or paymentIntentId) to query the status from our backend
  final String? orderId;

  const StripePaymentStatusScreen({
    super.key,
    this.orderId,
  });

  @override
  State<StripePaymentStatusScreen> createState() => _StripePaymentStatusScreenState();
}

class _StripePaymentStatusScreenState extends State<StripePaymentStatusScreen> with SingleTickerProviderStateMixin {
  final dbRefs = Get.find<FirestoreReferences>();

  bool _isLoading = true;
  bool _isSuccess = false;
  String _message = "Verifying payment status...";

  // Animation for the checkmark
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    // Setup Animation
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _scaleAnimation = CurvedAnimation(parent: _animController, curve: Curves.elasticOut);

    _verifyPayment();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _verifyPayment() async {
    // 1. Validate Inputs
    if (widget.orderId == null) {
      setState(() {
        _isLoading = false;
        _isSuccess = false;
        _message = "Invalid response. Missing Order ID.";
      });
      return;
    }

    final schoolId = dbRefs.schoolId.value;
    if (schoolId == null) {
      setState(() {
        _isLoading = false;
        _isSuccess = false;
        _message = "User session invalid. Could not verify payment.";
      });
      return;
    }

    try {
      // 2. Call Cloud Function to confirm with Stripe API
      // Ensure 'verifyAndFinalizeStripePayment' is defined in your cloud_function_reference.dart
      final result = await verifyAndFinalizeStripePayment.call({
        'order_id': widget.orderId,
        'schoolId': schoolId,
      });

      final data = result.data as Map<String, dynamic>;

      if (data['success'] == true) {
        setState(() {
          _isLoading = false;
          _isSuccess = true;
          _message = "Payment confirmed successfully!";
        });
        _animController.forward(); // Start success animation
      } else {
        throw data['error'] ?? "Payment verification failed.";
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _isSuccess = false;
        _message = "Verification Error: $e";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // --- STATUS CARD ---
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
                      // --- LOADING STATE ---
                      if (_isLoading) ...[
                        const LoadingAnimationWidget(),
                        const SizedBox(height: 24),
                        Text(
                          "Verifying with Stripe...",
                          style: TextStyle(color: Colors.grey[600], fontSize: 16),
                        ),
                      ]
                      // --- SUCCESS STATE ---
                      else if (_isSuccess) ...[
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
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey[200]!),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                "Order ID: ",
                                style: TextStyle(color: Colors.grey[600], fontSize: 12),
                              ),
                              Flexible(
                                child: Text(
                                  widget.orderId ?? "-",
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          child: DynamicButton(
                            onTap: () => context.go(AppUrl.billing),
                            builder: (_) => const Text(
                              "Return to Invoices",
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ]
                      // --- ERROR STATE ---
                      else ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          "Payment Failed",
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _message,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14, color: Colors.redAccent),
                        ),
                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          child: DynamicButton(
                            backgroundColor: Colors.grey[800],
                            onTap: () => context.go(AppUrl.billing),
                            builder: (_) => const Text(
                              "Back to Billing",
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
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
}
