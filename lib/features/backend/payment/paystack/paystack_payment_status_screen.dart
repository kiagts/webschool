import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';

class PaystackPaymentStatusScreen extends StatefulWidget {
  final String? trxref; // Paystack sends this
  final String? reference; // And this (usually same as trxref)

  const PaystackPaymentStatusScreen({
    super.key,
    this.trxref,
    this.reference,
  });

  @override
  State<PaystackPaymentStatusScreen> createState() => _PaystackPaymentStatusScreenState();
}

class _PaystackPaymentStatusScreenState extends State<PaystackPaymentStatusScreen> {
  final UserController _userController = Get.find<UserController>();
  final dbRefs = Get.find<FirestoreReferences>();
  bool _isLoading = true;
  bool _isSuccess = false;
  String _message = "Verifying payment...";

  @override
  void initState() {
    super.initState();
    _verifyPayment();
  }

  Future<void> _verifyPayment() async {
    final ref = widget.reference ?? widget.trxref;
    final schoolId = dbRefs.schoolId.value;

    if (ref == null || schoolId == null) {
      setState(() {
        _isLoading = false;
        _message = "Missing transaction reference or user session.";
      });
      return;
    }

    try {
      final result = await verifyAndFinalizePaystackPayment.call({
        'reference': ref,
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
                    if (_isLoading) ...[
                      const LoadingAnimationWidget(),
                      const SizedBox(height: 20),
                      const Text("Verifying with Paystack..."),
                    ] else if (_isSuccess) ...[
                      const Icon(Icons.check_circle, color: Colors.green, size: 60),
                      const SizedBox(height: 20),
                      Text("Payment Successful!", style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 30),
                      SizedBox(
                        width: double.infinity,
                        child: DynamicButton(
                          onTap: () => context.go(AppUrl.billing),
                          builder: (_) => const Text("Return to Invoices", style: TextStyle(color: Colors.white)),
                        ),
                      ),
                    ] else ...[
                      const Icon(Icons.error_outline, color: Colors.red, size: 60),
                      const SizedBox(height: 20),
                      Text("Payment Failed", style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 10),
                      Text(
                        _message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.red),
                      ),
                      const SizedBox(height: 30),
                      SizedBox(
                        width: double.infinity,
                        child: DynamicButton(
                          backgroundColor: Colors.grey[800],
                          onTap: () => context.go(AppUrl.billing),
                          builder: (_) => const Text("Back", style: TextStyle(color: Colors.white)),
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
