// screens/xendit_payment_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import '../controllers/payment_controller.dart';

class XenditPaymentScreen extends StatefulWidget {
  final PaymentController paymentCtrl;
  const XenditPaymentScreen({super.key, required this.paymentCtrl});

  @override
  State<XenditPaymentScreen> createState() => _XenditPaymentScreenState();
}

class _XenditPaymentScreenState extends State<XenditPaymentScreen> {
  late final PaymentController controller;
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  bool _isProcessing = false;
  String? _pendingInvoiceUrl;

  @override
  void initState() {
    super.initState();
    getTransactionGroup();
    controller = widget.paymentCtrl;
  }

  getTransactionGroup() {
    FirebaseFirestore.instance.collectionGroup('transactions').where('reference_id', isEqualTo: 'JUDGGDD').get();
  }

  Future<void> _createInvoiceAndPay() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      // 1. Generate Order ID locally if not provided
      final orderId = controller.invoiceId.value ?? "ORD-${DateTime.now().millisecondsSinceEpoch}";

      print('schoolId ${dbRefs.schoolId.value}');
      print('email ${dbRefs.schoolId.value}');
      print('orderId ${controller.invoiceId.value ?? "ORD-${DateTime.now().millisecondsSinceEpoch}"}');

      // 2. Call Cloud Function
      final result = await FirebaseFunctions.instanceFor(region: 'asia-southeast2').httpsCallable('createXenditInvoice').call({
        'schoolId': dbRefs.schoolId.value,
        'userId': userController.userData.value?.id ?? 'guest',
        'amount': 10000, //controller.amount.value, // Xendit uses IDR (no cents usually, but SDK handles it)
        'email': 'parent@example.com', // Replace with actual user email
        'description': controller.description.value,
        'order_id': orderId,
      });

      if (result.data['success'] != true) {
        throw Exception(result.data['error'] ?? 'Failed to create invoice');
      }

      final invoiceUrl = result.data['invoiceUrl'];
      _pendingInvoiceUrl = invoiceUrl;

      // 3. Launch the Payment Page
      if (invoiceUrl != null) {
        final uri = Uri.parse(invoiceUrl);
        if (await canLaunchUrl(uri)) {
          await launchUrl(
            uri,
            mode: LaunchMode.externalApplication, // Open in browser/system webview
          );

          // 4. Navigate to Success/Pending Screen to wait for result
          _goToPendingScreen(orderId);
        } else {
          throw Exception("Could not launch payment URL");
        }
      }
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _goToPendingScreen(String orderId) {
    if (!mounted) return;

    final params = {
      'orderId': orderId,
      'amount': controller.amount.value.toString(),
      'description': Uri.encodeComponent(controller.description.value),
      'invoiceUrl': _pendingInvoiceUrl ?? '',
    };

    // Navigate to the Success/Status screen
    // Note: Xendit is async, so we go there to "listen" for the result
    final uri = Uri(
      path: '/payment-success/xendit',
      queryParameters: params,
    );

    context.go(uri.toString());
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Xendit Payment',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: Obx(() {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            CustomCardWidget(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Detail Pembayaran (IDR)', style: Theme.of(context).textTheme.titleMedium),
                    const Divider(height: 32),
                    _buildRow('Total', controller.formattedAmount, isBold: true), // Ensure formattedAmount is in IDR
                    const SizedBox(height: 8),
                    _buildRow('Deskripsi', controller.description.value),
                    if (controller.invoiceId.value != null) _buildRow('Order Ref', controller.invoiceId.value!),
                  ],
                ),
              ),
            ),
            const SizedBox(height: kSpacing),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8.0),
              child: Text(
                "Anda akan diarahkan ke halaman pembayaran aman Xendit (VA, E-Wallet, QRIS, dll).",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            ),
            const SizedBox(height: kSpacing),

            Align(
              alignment: Alignment.centerRight,
              child: DynamicButton(
                onTap: _isProcessing ? null : _createInvoiceAndPay,
                builder: (_) => Text(
                  _isProcessing ? 'Memproses...' : 'Bayar Sekarang',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: TextStyle(fontWeight: isBold ? FontWeight.bold : null)),
        ],
      ),
    );
  }
}
