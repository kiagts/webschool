// screens/payment/paypal_payment_screen.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../controllers/payment_controller.dart';
import '../controllers/paypal_payment_controller.dart';

class PaypalPaymentScreen extends StatefulWidget {
  final PaymentController paymentCtrl;
  const PaypalPaymentScreen({super.key, required this.paymentCtrl});

  @override
  State<PaypalPaymentScreen> createState() => _PaypalPaymentScreenState();
}

class _PaypalPaymentScreenState extends State<PaypalPaymentScreen> {
  late final PaypalPaymentController ctrl;
  late final WebViewController webController;

  @override
  void initState() {
    super.initState();
    ctrl = Get.put(PaypalPaymentController(paymentCtrl: widget.paymentCtrl));

    webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final url = request.url;
            if (url.contains('https://www.paypal.com/checkoutnow') || url.contains('token=EC-') || url.contains('PayerID=')) {
              ctrl.onPaymentApproved();
              return NavigationDecision.prevent;
            }

            if (url.contains('cancel')) {
              ctrl.onPaymentCancelled();
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageStarted: (_) => ctrl.isLoading.value = true,
          onPageFinished: (_) => ctrl.isLoading.value = false,
        ),
      );

    // Load URL setelah approvalUrl siap
    ever(ctrl.approvalUrl, (url) {
      if (url.isNotEmpty) {
        webController.loadRequest(Uri.parse(url)); // FIXED!
      }
    });
  }

  @override
  void dispose() {
    Get.delete<PaypalPaymentController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true, //ctrl.paymentSuccess.value || ctrl.paymentCancelled.value,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('PayPal'),
          centerTitle: true,
          leading: (ctrl.paymentSuccess.value || ctrl.paymentCancelled.value) ? IconButton(icon: const Icon(Icons.close), onPressed: () => Get.back()) : null,
        ),
        body: Obx(() {
          // SUCCESS
          if (ctrl.paymentSuccess.value) {
            return _buildSuccess();
          }

          // CANCELLED
          if (ctrl.paymentCancelled.value) {
            return _buildCancelled();
          }

          // ERROR
          if (ctrl.errorMessage.isNotEmpty) {
            return _buildError();
          }

          // LOADING / WEBVIEW
          if (ctrl.approvalUrl.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          return Stack(
            children: [
              WebViewWidget(controller: webController),
              if (ctrl.isLoading.value) const Center(child: CircularProgressIndicator()),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildSuccess() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.check_circle, size: 90, color: Colors.green),
        const SizedBox(height: 24),
        const Text('Pembayaran Berhasil!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        Text('Rp ${widget.paymentCtrl.formattedAmount}', style: const TextStyle(fontSize: 20)),
        const SizedBox(height: 40),
        ElevatedButton(onPressed: () => Get.back(), child: const Text('Kembali')),
      ],
    ),
  );

  Widget _buildCancelled() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.cancel, size: 80, color: Colors.orange),
        const SizedBox(height: 24),
        const Text('Pembayaran Dibatalkan', style: TextStyle(fontSize: 20)),
        const SizedBox(height: 40),
        ElevatedButton(onPressed: () => Get.back(), child: const Text('Pilih Metode Lain')),
      ],
    ),
  );

  Widget _buildError() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.error, size: 64, color: Colors.red),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.all(32),
          child: Text(ctrl.errorMessage.value, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 24),
        ElevatedButton(onPressed: ctrl.retry, child: const Text('Coba Lagi')),
      ],
    ),
  );
}
