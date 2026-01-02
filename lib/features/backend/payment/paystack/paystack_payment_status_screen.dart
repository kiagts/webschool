import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

class PaystackPaymentStatusScreen extends StatefulWidget {
  // We only need the orderId to query the status from our backend
  final String? orderId;

  const PaystackPaymentStatusScreen({
    super.key,
    this.orderId,
  });

  @override
  State<PaystackPaymentStatusScreen> createState() => _PaystackPaymentStatusScreenState();
}

class _PaystackPaymentStatusScreenState extends State<PaystackPaymentStatusScreen> {
  final dbRefs = Get.find<FirestoreReferences>();

  bool _isLoading = true;
  bool _isSuccess = false;
  String _message = "Verifying payment with Paystack...";

  @override
  void initState() {
    super.initState();
    _verifyPayment();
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
      // 2. Call Cloud Function to confirm with Paystack API
      // The backend should use the order_id to lookup the transaction reference and verify
      final result = await verifyAndFinalizePaystackPayment.call({
        'order_id': widget.orderId,
        'schoolId': schoolId,
      });

      final data = result.data as Map<String, dynamic>;

      if (data['success'] == true) {
        setState(() {
          _isSuccess = true;
          _isLoading = false;
          _message = "Payment Confirmed!";
        });
      } else {
        throw data['error'] ?? "Verification failed.";
      }
    } catch (e) {
      setState(() {
        _isSuccess = false;
        _isLoading = false;
        _message = "Error: $e";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(kSpacing),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 500),
            child: CustomCardWidget(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // --- 1. LOADING STATE ---
                    if (_isLoading) ...[
                      const LoadingAnimationWidget(),
                      const SizedBox(height: 20),
                      const Text("Finalizing transaction with Paystack..."),
                    ]
                    // --- 2. SUCCESS STATE ---
                    else if (_isSuccess) ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check_circle, color: Colors.green, size: 60),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        "Payment Successful!",
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        "Order ID: ${widget.orderId}\nHas been successfully processed.",
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 30),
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
                    // --- 3. ERROR STATE ---
                    else ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.error_outline, color: Colors.red, size: 60),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        "Payment Failed",
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                      const SizedBox(height: 30),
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
          ),
        ),
      ),
    );
  }
}
