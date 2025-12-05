// screens/stripe_payment_success_screen.dart
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:universal_web/web.dart' as web;

class StripePaymentSuccessScreen extends StatefulWidget {
  final Map<String, String> queryParam;
  const StripePaymentSuccessScreen({super.key, required this.queryParam});

  @override
  State<StripePaymentSuccessScreen> createState() => _StripePaymentSuccessScreenState();
}

class _StripePaymentSuccessScreenState extends State<StripePaymentSuccessScreen> {
  bool _isVerifying = true;
  bool _isSuccess = false;
  String? _error;

  // Data dari query parameters
  late String clientSecret;
  late String paymentIntentId;
  late double amount;
  late String currency;
  late String description;

  @override
  void initState() {
    // TODO: implement initState
    super.initState();

    // SEKARANG AMAN: context sudah siap!
    final params = widget.queryParam;

    clientSecret = params['clientSecret'] ?? '';
    paymentIntentId = clientSecret.split('_secret_')[0]; //params['paymentIntentId'] ?? params['payment_intent'] ?? clientSecret.split('_secret_')[0];
    //
    //
    amount = double.tryParse(params['amount'] ?? '0') ?? 0;
    currency = params['currency'] ?? 'USD';
    description = Uri.decodeComponent(params['description'] ?? 'Pembayaran');

    // Validasi data
    if (clientSecret.isEmpty || amount <= 0) {
      _error = 'Data pembayaran tidak lengkap';
      _isVerifying = false;
      if (mounted) setState(() {});
      return;
    }

    // Hanya jalankan sekali
    if (_isVerifying) {
      _verifyPayment();
    }
  }

  Future<void> _verifyPayment() async {
    final dbRefs = Get.find<FirestoreReferences>();

    try {
      final result = await FirebaseFunctions.instanceFor(region: 'asia-southeast2').httpsCallable('verifyAndFinalizeStripePayment').call({
        'paymentIntentId': paymentIntentId,
        'schoolId': dbRefs.schoolId.value,
        //'invoiceId': invoiceId,
        //'amount': amount,
      });

      print(result.data);

      if (result.data['success'] == true) {
        setState(() => _isSuccess = true);

        // Bersihkan URL setelah sukses (hanya web)
        // if (kIsWeb) {
        //   web.window.history.replaceState(null, '', '/payment-success/stripe');
        // }
      } else {
        throw Exception('Payment invalid');
      }
    } catch (e) {
      print(e);
      setState(() => _error = 'Pembayaran gagal diverifikasi');
    } finally {
      setState(() => _isVerifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      // appBar: AppBar(
      //   title: const Text('Status Pembayaran'),
      //   automaticallyImplyLeading: false,
      // ),
      body: Center(
        child: _isVerifying
            ? const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Memverifikasi pembayaran...'),
                ],
              )
            : _isSuccess
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle, color: Colors.green, size: 100),
                  const SizedBox(height: 24),
                  const Text('Pembayaran Berhasil!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  Text(AppHelper.formatCurrency(amount, 'USD'), style: const TextStyle(fontSize: 36, color: Colors.green)),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(description, textAlign: TextAlign.center),
                  ),
                  // if (invoiceId.isNotEmpty) Text('Invoice: $invoiceId', style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 40),
                  ElevatedButton(
                    onPressed: () => context.go(AppUrl.dashboard),
                    child: const Text('Kembali ke Beranda'),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 80),
                  const SizedBox(height: 16),
                  Text(_error ?? 'Pembayaran gagal'),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => context.go('/'),
                    child: const Text('Kembali'),
                  ),
                ],
              ),
      ),
    );
  }
}
