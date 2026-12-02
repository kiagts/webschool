import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_web/web.dart' as web;
import 'package:webview_flutter/webview_flutter.dart';

class MidtransPaymentScreen extends StatefulWidget {
  final InstitutionInvoiceModel invoice;
  final UserModel student;
  final double amount;
  final String transactionRef;
  final String invoicePaymentId;

  const MidtransPaymentScreen({
    super.key,
    required this.invoice,
    required this.student,
    required this.amount,
    required this.transactionRef,
    required this.invoicePaymentId,
  });

  @override
  State<MidtransPaymentScreen> createState() => _MidtransPaymentScreenState();
}

class _MidtransPaymentScreenState extends State<MidtransPaymentScreen> {
  WebViewController? _webViewController;
  bool _isLoading = true;
  String? _errorMessage;

  // These paths match your router setup
  final String _successPath = '/payment-status/midtrans';
  final String _cancelPath = '/payment-cancel/midtrans';

  static const String _blobInterceptJs = '''
    (function() {
      if (window.__qrisBlobHooked) return;
      window.__qrisBlobHooked = true;

      function sendBlobUrlToFlutter(url) {
        if (!url) return;
        if (url.startsWith('data:image/')) {
          QrisDownloader.postMessage(url);
          return;
        }
        fetch(url)
          .then(function(res) { return res.blob(); })
          .then(function(blob) {
            var reader = new FileReader();
            reader.onloadend = function() {
              if (reader.result) {
                QrisDownloader.postMessage(reader.result);
              }
            };
            reader.readAsDataURL(blob);
          })
          .catch(function(err) {
            QrisDownloader.postMessage('ERROR:' + err.toString());
          });
      }

      window.__downloadQrisBlob = sendBlobUrlToFlutter;

      var origClick = HTMLAnchorElement.prototype.click;
      HTMLAnchorElement.prototype.click = function() {
        var href = this.getAttribute('href') || this.href || '';
        if (href.startsWith('blob:') || href.startsWith('data:image/')) {
          sendBlobUrlToFlutter(href);
          return;
        }
        return origClick.apply(this, arguments);
      };

      document.addEventListener('click', function(e) {
        var el = e.target;
        while (el && el.tagName !== 'A') {
          el = el.parentElement;
        }
        if (el) {
          var href = el.getAttribute('href') || el.href || '';
          if (href.startsWith('blob:') || href.startsWith('data:image/')) {
            e.preventDefault();
            e.stopPropagation();
            sendBlobUrlToFlutter(href);
          }
        }
      }, true);
    })();
  ''';

  @override
  void initState() {
    super.initState();
    _initiateMidtransTransaction();
  }

  Future<void> _initiateMidtransTransaction() async {
    try {
      // 1. Construct the Return URL
      String origin;

      if (kIsWeb) {
        // Dynamic origin for Web
        origin = web.window.location.origin;
      } else {
        origin = domainSchemaUrl;
      }

      final String returnUrl = "$origin$_successPath?order_id=${widget.transactionRef}";

      // 2. Call Cloud Function
      final result = await midtransCreateTransactionRequest.call({
        'schoolId': widget.invoice.schoolId,
        'userId': widget.student.id,
        'email': widget.student.email ?? 'no-email@example.com',
        'name': widget.student.name,
        'phone': widget.student.phone,
        'order_id': widget.transactionRef,
        'invoicePaymentId': widget.invoicePaymentId,
        'invoiceId': widget.invoice.id,
        'amount': widget.amount,
        'description': "Bill: ${widget.invoice.title}",
        'return_url': returnUrl,
      });

      final data = result.data as Map<String, dynamic>;
      if (data['success'] != true) throw data['error'] ?? "Failed to init Midtrans";

      final String redirectUrl = data['redirectUrl'];

      // 3. Handle Navigation
      if (kIsWeb) {
        web.window.location.href = redirectUrl;
      } else {
        _loadWebView(redirectUrl);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _handleQrisDownload(String dataUrl) async {
    if (dataUrl.startsWith('ERROR:')) {
      if (mounted) {
        AppSnackbar.error(context, 'Gagal mengunduh QRIS. Silakan coba lagi.');
      }
      return;
    }

    try {
      final int commaIndex = dataUrl.indexOf(',');
      final String base64Part = commaIndex != -1 ? dataUrl.substring(commaIndex + 1) : dataUrl;
      final Uint8List bytes = base64Decode(base64Part);

      final Directory tempDir = await getTemporaryDirectory();
      final String filePath = '${tempDir.path}/QRIS_${widget.transactionRef}.png';
      final File file = File(filePath);
      await file.writeAsBytes(bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: 'QRIS Pembayaran #${widget.transactionRef}',
        ),
      );
    } catch (e) {
      debugPrint('Error saving QRIS: $e');
      if (mounted) {
        AppSnackbar.error(context, 'Gagal menyimpan gambar QRIS.');
      }
    }
  }

  void _loadWebView(String url) {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'QrisDownloader',
        onMessageReceived: (JavaScriptMessage message) {
          _handleQrisDownload(message.message);
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (url) {
            if (mounted) setState(() => _isLoading = false);
            _webViewController?.runJavaScript(_blobInterceptJs);
          },
          onNavigationRequest: (NavigationRequest request) {
            final reqUrl = request.url;

            // Intercept QRIS blob:/data: downloads so Android WebView never shows ERR_FILE_NOT_FOUND
            if (reqUrl.startsWith('blob:')) {
              final safeUrl = jsonEncode(reqUrl);
              _webViewController?.runJavaScript(
                'window.__downloadQrisBlob && window.__downloadQrisBlob($safeUrl);',
              );
              return NavigationDecision.prevent;
            }
            if (reqUrl.startsWith('data:image/')) {
              _handleQrisDownload(reqUrl);
              return NavigationDecision.prevent;
            }

            // DETECT REDIRECTS based on the path
            if (reqUrl.contains(_successPath)) {
              context.go('/payment-status/midtrans?order_id=${widget.transactionRef}');
              return NavigationDecision.prevent;
            }
            if (reqUrl.contains(_cancelPath) || reqUrl.contains('cancel')) {
              Navigator.pop(context, false);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(url));

    if (mounted) {
      setState(() {
        _webViewController = controller;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return const Scaffold(
        body: Center(child: LoadingAnimationWidget()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(AppHelper.translate("midtrans_checkout")),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
      body: Stack(
        children: [
          // Error State
          if (_errorMessage != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(kSpacing),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 48),
                    const SizedBox(height: 16),
                    Text(
                      AppHelper.translate("payment_initialization_failed"),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(_errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    DynamicButton(
                      onTap: () => Navigator.pop(context, false),
                      builder: (_) => Text(AppHelper.translate("go_back"), style: const TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              ),
            ),

          // WebView
          if (_errorMessage == null && _webViewController != null) WebViewWidget(controller: _webViewController!),

          // Loader
          if (_isLoading && _errorMessage == null) const Center(child: LoadingAnimationWidget()),
        ],
      ),
    );
  }
}
