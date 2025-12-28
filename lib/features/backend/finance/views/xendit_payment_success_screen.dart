// screens/xendit_payment_success_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:url_launcher/url_launcher.dart';

class XenditPaymentSuccessScreen extends StatefulWidget {
  final Map<String, String> queryParam;
  const XenditPaymentSuccessScreen({super.key, required this.queryParam});

  @override
  State<XenditPaymentSuccessScreen> createState() => _XenditPaymentSuccessScreenState();
}

class _XenditPaymentSuccessScreenState extends State<XenditPaymentSuccessScreen> {
  late String orderId;
  late double amount;
  late String description;
  late String invoiceUrl;

  final dbRefs = Get.find<FirestoreReferences>();

  @override
  void initState() {
    super.initState();
    final params = widget.queryParam;

    orderId = params['orderId'] ?? '';
    amount = double.tryParse(params['amount'] ?? '0') ?? 0;
    description = Uri.decodeComponent(params['description'] ?? '');
    invoiceUrl = params['invoiceUrl'] ?? '';
  }

  // Listen to the Transaction Document in Real-time
  Stream<DocumentSnapshot> _transactionStream() {
    // Construct path: school/{schoolId}/transactions/{orderId}
    return dbRefs.transactionsRef.doc(orderId).snapshots();
  }

  Future<void> _continuePayment() async {
    if (invoiceUrl.isNotEmpty) {
      final uri = Uri.parse(invoiceUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      body: Center(
        child: StreamBuilder<DocumentSnapshot>(
          stream: _transactionStream(),
          builder: (context, snapshot) {
            // 1. Loading State (Waiting for Firestore)
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const CircularProgressIndicator();
            }

            // 2. Error or Empty Data
            if (!snapshot.hasData || !snapshot.data!.exists) {
              return _buildErrorView("Transaksi tidak ditemukan.");
            }

            final data = snapshot.data!.data() as Map<String, dynamic>;
            final status = data['status'] ?? 'pending';

            // 3. Status Handling
            if (status == 'paid' || status == 'completed' || status == 'succeeded') {
              return _buildSuccessView();
            } else if (status == 'expired') {
              return _buildErrorView("Waktu pembayaran habis (Expired).");
            } else if (status == 'failed') {
              return _buildErrorView("Pembayaran gagal.");
            }

            // 4. Default: PENDING (Waiting for payment)
            return _buildPendingView();
          },
        ),
      ),
    );
  }

  Widget _buildPendingView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 24),
        const Text(
          'Menunggu Pembayaran...',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            "Silakan selesaikan pembayaran di browser yang terbuka. Halaman ini akan update otomatis.",
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 30),
        ElevatedButton(
          onPressed: _continuePayment,
          child: const Text('Buka Ulang Halaman Pembayaran'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => context.go(AppUrl.dashboard),
          child: const Text('Cek Nanti (Kembali ke Beranda)'),
        ),
      ],
    );
  }

  Widget _buildSuccessView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check_circle, color: Colors.green, size: 100),
        const SizedBox(height: 24),
        const Text('Pembayaran Berhasil!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        Text(AppHelper.formatCurrency(amount, 'IDR'), style: const TextStyle(fontSize: 36, color: Colors.green)),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(description, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 40),
        ElevatedButton(
          onPressed: () => context.go(AppUrl.dashboard),
          child: const Text('Kembali ke Beranda'),
        ),
      ],
    );
  }

  Widget _buildErrorView(String msg) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.error_outline, color: Colors.red, size: 80),
        const SizedBox(height: 16),
        Text(msg, style: const TextStyle(fontSize: 18)),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: () => context.go('/'),
          child: const Text('Kembali'),
        ),
      ],
    );
  }
}
