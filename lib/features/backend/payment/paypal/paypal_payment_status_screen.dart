import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

class PaypalPaymentStatusScreen extends StatefulWidget {
  // Parameters passed via URL query params
  final String? transactionRef;
  final String? schoolId;
  final String? token; // PayPal Order ID (sent by PayPal)
  final String? payerId; // Payer ID (sent by PayPal)

  const PaypalPaymentStatusScreen({
    super.key,
    this.transactionRef,
    this.schoolId,
    this.token,
    this.payerId,
  });

  @override
  State<PaypalPaymentStatusScreen> createState() => _PaypalPaymentStatusScreenState();
}

class _PaypalPaymentStatusScreenState extends State<PaypalPaymentStatusScreen> {
  bool _isLoading = true;
  bool _isSuccess = false;
  String _message = "Verifying payment...";

  @override
  void initState() {
    super.initState();
    // Start verification as soon as the screen loads
    if (widget.token != null && widget.schoolId != null) {
      _verifyPayment();
    } else {
      setState(() {
        _isLoading = false;
        _isSuccess = false;
        _message = "Missing payment information.";
      });
    }
  }

  Future<void> _verifyPayment() async {
    try {
      // Call the Cloud Function you identified
      final result = await verifyAndFinalizePaypalPayment.call({
        'paypalOrderId': widget.token, // PayPal sends the OrderID as 'token' in the URL
        'schoolId': widget.schoolId,
        'order_id': widget.transactionRef,
      });

      final data = result.data as Map<String, dynamic>;

      if (data['success'] == true) {
        setState(() {
          _isSuccess = true;
          _isLoading = false;
          _message = "Payment Successful!";
        });
      } else {
        throw data['error'] ?? "Payment verification failed.";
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
                      const Text("Verifying your payment with PayPal..."),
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
                      const Text(
                        "Your transaction has been verified and recorded.",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 30),
                      SizedBox(
                        width: double.infinity,
                        child: DynamicButton(
                          onTap: () => context.go(AppUrl.billing),
                          builder: (_) => const Text(
                            "Return to Billing",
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
                        "Verification Failed",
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
                          onTap: () => context.go('/billing-payment'),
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
