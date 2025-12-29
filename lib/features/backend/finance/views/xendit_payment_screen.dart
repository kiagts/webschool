import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
// Ensure this matches your project
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:webview_flutter/webview_flutter.dart';

class XenditPaymentScreen extends StatefulWidget {
  final InstitutionInvoiceModel invoice;
  final UserModel student;
  final double amount;
  final String transactionRef; // The specific Transaction ID (order_id)
  final String invoicePaymentId; // REQUIRED: The Ledger ID this payment belongs to

  const XenditPaymentScreen({
    super.key,
    required this.invoice,
    required this.student,
    required this.amount,
    required this.transactionRef,
    required this.invoicePaymentId,
  });

  @override
  State<XenditPaymentScreen> createState() => _XenditPaymentScreenState();
}

class _XenditPaymentScreenState extends State<XenditPaymentScreen> {
  final dbRefs = Get.find<FirestoreReferences>();
  late final WebViewController _webViewController;

  String? _invoiceUrl;
  bool _isLoadingInit = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();

    // 1. Initialize WebView without NavigationDelegate
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000));

    // 2. Start Process Immediately
    _loadOrInitTransaction();
  }

  // --- LOGIC: Check Firestore or Create Invoice ---
  Future<void> _loadOrInitTransaction() async {
    setState(() {
      _isLoadingInit = true;
      _errorMessage = null;
    });

    try {
      // A. Check if Transaction has invoice_url already (Resume)
      final docSnap = await dbRefs.transactionsRef.doc(widget.transactionRef).get();

      if (!docSnap.exists) {
        // If doc doesn't exist, we assume we need to create it via the Cloud Function
        await _createXenditInvoice();
        return;
      }

      final data = docSnap.data() as Map<String, dynamic>;
      String? existingUrl;

      // Check 'gateway_metadata' (Standard) first, then fallback to 'gateway_data' (Legacy)
      if (data.containsKey('gateway_metadata') && data['gateway_metadata'] is Map) {
        existingUrl = data['gateway_metadata']['invoice_url'];
      } else if (data.containsKey('gateway_data') && data['gateway_data'] is Map) {
        existingUrl = data['gateway_data']['invoice_url'];
      }

      if (existingUrl != null && existingUrl.isNotEmpty) {
        // RESUME: Load existing
        _loadUrl(existingUrl);
      } else {
        // Doc exists but no URL? Retry creation/update
        await _createXenditInvoice();
      }
    } catch (e) {
      if (mounted) setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isLoadingInit = false);
    }
  }

  Future<void> _createXenditInvoice() async {
    // Payload matching your updated xendit.js
    final payload = {
      // Identity
      'schoolId': widget.invoice.schoolId,
      'userId': widget.student.id,

      // IDs for Linking
      'order_id': widget.transactionRef,
      'invoicePaymentId': widget.invoicePaymentId, // REQUIRED: Links to Ledger
      'invoiceId': widget.invoice.id, // OPTIONAL: Links to Invoice Def
      // Payment Details
      'amount': widget.amount,
      'email': widget.student.email ?? 'no-email@example.com',
      'description': "Bill: ${widget.invoice.title}",
    };

    final result = await createXenditInvoice.call(payload);

    final data = result.data as Map<String, dynamic>;

    if (data['success'] == true) {
      _loadUrl(data['invoiceUrl']);
    } else {
      throw data['error'] ?? 'Gagal membuat invoice Xendit';
    }
  }

  void _loadUrl(String url) {
    setState(() => _invoiceUrl = url);
    _webViewController.loadRequest(Uri.parse(url));
  }

  // --- UI BUILDING ---

  @override
  Widget build(BuildContext context) {
    // If we haven't got the URL yet, show loading or error
    if (_invoiceUrl == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Memuat Pembayaran...')),
        body: _isLoadingInit ? const Center(child: LoadingAnimationWidget()) : _buildInitError(),
      );
    }

    return PopScope(
      canPop: false, // Prevent back button during payment
      child: Scaffold(
        backgroundColor: Theme.of(context).cardColor,
        appBar: AppBar(
          title: Text(
            'Pembayaran Xendit',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(), // Allow manual close
          ),
        ),
        body: _buildWebViewWithStatus(),
      ),
    );
  }

  // Watch Firestore status in real-time
  Widget _buildWebViewWithStatus() {
    return StreamBuilder<DocumentSnapshot>(
      stream: dbRefs.transactionsRef.doc(widget.transactionRef).snapshots(),
      builder: (context, snapshot) {
        // 1. Loading Data
        if (!snapshot.hasData || !snapshot.data!.exists) {
          // If the doc is still being created by the cloud function, show loading
          return const Center(child: LoadingAnimationWidget());
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;

        // Match status logic from your xendit.js/TransactionModel
        final status = (data['status'] as String?)?.toLowerCase() ?? 'pending';

        // 2. Success State
        if (status == 'succeeded') {
          return _buildSuccessWidget();
        }
        // 3. Failed State
        else if (status == 'failed' || status == 'expired') {
          return _buildFailedWidget(status == 'expired' ? "Waktu pembayaran habis." : "Pembayaran gagal.");
        }

        // 4. Pending State -> Show WebView
        return _buildWebViewContainer();
      },
    );
  }

  Widget _buildWebViewContainer() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
      child: Column(
        children: [
          Expanded(
            child: WebViewWidget(controller: _webViewController),
          ),
          Container(
            width: double.infinity,
            color: Colors.amber.withOpacity(0.1),
            padding: const EdgeInsets.all(12),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: Colors.amber),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "Layar akan otomatis berubah setelah pembayaran berhasil.",
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessWidget() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 100),
            const SizedBox(height: 24),
            const Text('Pembayaran Berhasil!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Text(
              AppHelper.formatCurrency(widget.amount, 'IDR'),
              style: const TextStyle(fontSize: 36, color: Colors.green, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text("Ref: ${widget.transactionRef}", style: TextStyle(color: Colors.grey[600])),
            const SizedBox(height: 40),
            DynamicButton(
              onTap: () {
                Navigator.of(context).pop(true);
              },
              builder: (isHovered) {
                return Text(AppHelper.translate('go_back').toTitleCase(), style: TextStyle(color: Colors.white, fontSize: 13));
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFailedWidget(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 80),
            const SizedBox(height: 16),
            Text(message, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () {
                // Return 'false' or just pop
                Navigator.of(context).pop(false);
              },
              child: const Text('Kembali'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInitError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? "Gagal memuat pembayaran.",
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadOrInitTransaction,
              child: const Text("Coba Lagi"),
            ),
          ],
        ),
      ),
    );
  }
}
