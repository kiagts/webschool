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

class XenditPaymentStatusScreen extends StatefulWidget {
  // We assume the router extracts 'order_id' or 'external_id' from the URL.
  final String? orderId;

  const XenditPaymentStatusScreen({
    super.key,
    this.orderId,
  });

  @override
  State<XenditPaymentStatusScreen> createState() => _XenditPaymentStatusScreenState();
}

class _XenditPaymentStatusScreenState extends State<XenditPaymentStatusScreen> {
  final dbRefs = Get.find<FirestoreReferences>();

  bool _isLoading = true;
  bool _isSuccess = false;
  String _message = "Verifying payment status...";

  @override
  void initState() {
    super.initState();
    _verifyPayment();
  }

  Future<void> _verifyPayment() async {
    // 1. Validate Input
    if (widget.orderId == null) {
      setState(() {
        _isLoading = false;
        _isSuccess = false;
        _message = "Missing Order ID. Cannot verify payment.";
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
      // 2. Call Cloud Function (checkInvoiceStatus)
      // This function manually calls Xendit API to check status and updates Firestore
      final result = await verifyAndFinalizeXenditPayment.call({
        'order_id': widget.orderId,
        'schoolId': schoolId,
      });

      final data = result.data as Map<String, dynamic>;

      if (data['success'] == true) {
        final status = data['status']; // 'pending', 'succeeded', 'failed'

        if (status == 'succeeded' || status == 'PAID' || status == 'SETTLED') {
          setState(() {
            _isLoading = false;
            _isSuccess = true;
            _message = "Payment confirmed successfully!";
          });
        } else if (status == 'pending' || status == 'PENDING') {
          setState(() {
            _isLoading = false;
            _isSuccess = false; // Not strictly success yet, but not error
            _message = "Payment is still pending. Please wait a moment or check your banking app.";
          });
        } else {
          setState(() {
            _isLoading = false;
            _isSuccess = false;
            _message = "Payment status: $status";
          });
        }
      } else {
        throw data['error'] ?? "Verification failed.";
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
                    // --- LOADING STATE ---
                    if (_isLoading) ...[
                      const LoadingAnimationWidget(),
                      const SizedBox(height: 20),
                      const Text("Checking payment status with Xendit..."),
                    ]
                    // --- SUCCESS STATE ---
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
                    // --- ERROR / PENDING STATE ---
                    else ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _message.toLowerCase().contains("pending") ? Icons.hourglass_top : Icons.error_outline,
                          color: Colors.orange,
                          size: 60,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        _message.toLowerCase().contains("pending") ? "Payment Pending" : "Verification Failed",
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey),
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
