import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/finance/global_checkout_payload.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:flutter/foundation.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:universal_web/web.dart' as web;

import 'global_midtrans_payment_screen.dart';

class GlobalTransactionDetailScreen extends StatefulWidget {
  final GlobalTransactionModel? transaction;
  final String? transactionId;

  const GlobalTransactionDetailScreen({
    super.key,
    this.transaction,
    this.transactionId,
  });

  @override
  State<GlobalTransactionDetailScreen> createState() => _GlobalTransactionDetailScreenState();
}

class _GlobalTransactionDetailScreenState extends State<GlobalTransactionDetailScreen> {
  final dbRefs = FirestoreReferences.instance;

  bool _isLoading = true;
  bool _isActionProcessing = false;
  GlobalTransactionModel? _transaction;

  final Color _amberGold = const Color(0xFFF59E0B);
  final Color _emeraldSoft = AppTheme.successColor;
  final Color _roseSoft = const Color(0xFFFF5E62);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  void initState() {
    super.initState();
    if (widget.transaction != null) {
      _transaction = widget.transaction;
      _isLoading = false;
      // Jika statusnya pending, lakukan pengecekan status otomatis di background
      if (_transaction!.status == GlobalTransactionStatus.pending) {
        _verifyStatus();
      }
    } else {
      _fetchTransaction();
    }
  }

  /// Mengambil data transaksi dari Firestore jika hanya transactionId yang diberikan
  Future<void> _fetchTransaction() async {
    final id = widget.transactionId ?? widget.transaction?.id;
    if (id == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final doc = await dbRefs.globalTransactionsRef.doc(id).get();
      if (doc.exists && mounted) {
        setState(() {
          _transaction = GlobalTransactionModel.fromFirestore(doc);
        });
        if (_transaction!.status == GlobalTransactionStatus.pending) {
          _verifyStatus();
        }
      }
    } catch (e) {
      debugPrint("Gagal mengambil transaksi: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// 🔹 Verifikasi status dengan Midtrans ke Cloud Function
  Future<void> _verifyStatus() async {
    if (_transaction == null || _transaction!.gateway != 'midtrans') return;

    try {
      final res = await globalVerifyAndFinalizeMidtransPayment.call({
        'order_id': _transaction!.id,
      });

      // Muat ulang dokumen terbaru setelah verifikasi backend
      final doc = await dbRefs.globalTransactionsRef.doc(_transaction!.id).get();
      if (doc.exists && mounted) {
        setState(() {
          _transaction = GlobalTransactionModel.fromFirestore(doc);
        });
      }
    } catch (e) {
      debugPrint("Verifikasi status: $e");
    }
  }

  String _getCurrentAppOrigin() {
    if (kIsWeb) {
      // Mengambil URL & Port browser saat ini (misal: http://localhost:3000 atau https://skulhub.com)
      return web.window.location.origin;
    } else {
      // Skema domain mobile dari konstanta aplikasi
      return domainSchemaUrl;
    }
  }

  /// 🔹 Lanjutkan Pembayaran (Resume Payment)
  void _resumePayment() {
    if (_transaction == null) return;

    if (_transaction!.gateway == 'midtrans') {
      final currentOrigin = _getCurrentAppOrigin();

      // Ambil origin dan redirect url yang tersimpan saat transaksi dibuat
      final savedOrigin = _transaction!.gatewayMetadata['origin'] as String?;
      final existingRedirectUrl = _transaction!.gatewayMetadata['midtrans_redirect_url'] as String?;

      // 🔹 DETEKSI PERUBAHAN DOMAIN / PORT:
      // Jika origin berbeda (misal beda port localhost atau ganti domain),
      // kita JANGAN pakai URL lama karena akan redirect ke port/domain mati!
      final bool isOriginChanged = savedOrigin != null && savedOrigin != currentOrigin;

      final payload = GlobalCheckoutPayload(
        category: _transaction!.category,
        itemId: _transaction!.itemId,
        itemName: _transaction!.itemName,
        description: _transaction!.description ?? _transaction!.itemName,
        price: _transaction!.amount,
        discountPrice: 0.0,
        metadata: {
          ..._transaction!.gatewayMetadata,
          'origin': currentOrigin, // Simpan origin terbaru
          'resumed_at': DateTime.now().toIso8601String(),
        },
      );

      if (isOriginChanged || existingRedirectUrl == null) {
        // Buat Order ID baru bertahap agar Midtrans menerima return_url baru
        final newOrderId = "${_transaction!.id}-R${DateTime.now().millisecondsSinceEpoch.toString().substring(10)}";

        AppRoutes.pushGlobalScreen(
          child: GlobalMidtransPaymentScreen(
            payload: payload,
            orderId: newOrderId,
            // existingRedirectUrl dibiarkan null agar buat sesi baru dengan domain sekarang
          ),
        ).then((_) => _fetchTransaction());
      } else {
        // Jika domain/port masih sama persis, aman gunakan sesi lama
        AppRoutes.pushGlobalScreen(
          child: GlobalMidtransPaymentScreen(
            payload: payload,
            orderId: _transaction!.id,
            existingRedirectUrl: existingRedirectUrl,
          ),
        ).then((_) => _fetchTransaction());
      }
    } else {
      AppSnackbar.info(
        context,
        "Silakan ikuti instruksi pembayaran pada metode ${_transaction!.gateway.toUpperCase()}.",
      );
    }
  }

  /// 🔹 Batalkan Transaksi yang masih pending
  Future<void> _cancelTransaction() async {
    if (_transaction == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppHelper.translate("cancel_transaction")),
        content: Text(AppHelper.translate("cancel_transaction_ask")),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppHelper.translate("no_keep_it")),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppHelper.translate("yes_cancel"),
              style: TextStyle(color: _roseSoft, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isActionProcessing = true);
    try {
      await dbRefs.globalTransactionsRef.doc(_transaction!.id).update({
        'status': GlobalTransactionStatus.cancelled.name,
      });

      if (mounted) {
        AppSnackbar.success(context, "Transaksi berhasil dibatalkan");
        await _fetchTransaction();
      }
    } catch (e) {
      debugPrint("Gagal membatalkan transaksi: $e");
      if (mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_cancel_transaction"));
      }
    } finally {
      if (mounted) setState(() => _isActionProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Remix.arrow_left_s_line, size: 24, color: _textMain),
        ),
        centerTitle: true,
        title: Text(
          "Rincian Transaksi",
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: _textMain,
          ),
        ),
        actions: [
          if (_transaction != null && _transaction!.status == GlobalTransactionStatus.pending)
            IconButton(
              icon: Icon(Remix.refresh_line, size: 20, color: _textMain),
              onPressed: () {
                _verifyStatus();
                AppSnackbar.info(context, "Memperbarui status transaksi...");
              },
            ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: Theme.of(context).primaryColor,
                strokeWidth: 2.5,
              ),
            )
          : _transaction == null
          ? _buildNotFound()
          : SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      children: [
                        _buildReceiptCard(),
                        const SizedBox(height: 20),
                        _buildActionButtons(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildNotFound() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Remix.file_warning_line, size: 48, color: _textSub.withOpacity(0.4)),
          const SizedBox(height: 12),
          Text(
            AppHelper.translate("transaction_not_found"),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptCard() {
    final trx = _transaction!;
    final isSuccess = trx.status == GlobalTransactionStatus.succeeded;
    final isPending = trx.status == GlobalTransactionStatus.pending;
    final isCancelled = trx.status == GlobalTransactionStatus.cancelled;

    Color statusColor;
    IconData statusIcon;
    String statusTitle;

    if (isSuccess) {
      statusColor = _emeraldSoft;
      statusIcon = Remix.checkbox_circle_line;
      statusTitle = "Pembayaran Berhasil";
    } else if (isPending) {
      statusColor = _amberGold;
      statusIcon = Remix.time_line;
      statusTitle = "Menunggu Pembayaran";
    } else if (isCancelled) {
      statusColor = Colors.grey;
      statusIcon = Remix.close_circle_line;
      statusTitle = "Transaksi Dibatalkan";
    } else {
      statusColor = _roseSoft;
      statusIcon = Remix.error_warning_line;
      statusTitle = "Pembayaran Gagal";
    }

    return Material(
      color: _cardBg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          children: [
            // Icon Status
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(statusIcon, color: statusColor, size: 40),
            ),
            const SizedBox(height: 12),

            // Judul Status
            Text(
              statusTitle,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _textMain,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isPending
                  ? "Selesaikan pembayaran sebelum batas waktu berakhir."
                  : isSuccess
                  ? "Terima kasih, pembayaran telah diterima."
                  : "Transaksi ini tidak dapat dilanjutkan.",
              style: TextStyle(fontSize: 11.5, color: _textSub),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),

            // Nominal
            Text(
              NumberFormat.currency(
                locale: 'id',
                symbol: 'Rp ',
                decimalDigits: 0,
              ).format(trx.amount),
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: _textMain,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 24),

            _buildDashedDivider(),
            const SizedBox(height: 20),

            // Detail Rincian
            _buildDetailRow("Nama Item", trx.itemName),
            const SizedBox(height: 12),
            _buildDetailRow(
              "Order ID",
              trx.referenceId ?? trx.id,
              isCopyable: true,
            ),
            const SizedBox(height: 12),
            _buildDetailRow(
              "Waktu Transaksi",
              DateFormat('dd MMM yyyy, HH:mm').format(trx.createdAt.toDate()),
            ),
            const SizedBox(height: 12),
            _buildDetailRow(
              "Metode Pembayaran",
              trx.gateway == 'midtrans' ? 'Pembayaran Online' : trx.gateway.replaceAll('_', ' ').toTitleCase(),
            ),
            const SizedBox(height: 12),
            _buildDetailRow(
              "Status",
              trx.status.name.toUpperCase(),
              valueColor: statusColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(
    String label,
    String value, {
    Color? valueColor,
    bool isCopyable = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: _textSub),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: valueColor ?? _textMain,
                  ),
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isCopyable) ...[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: value));
                    AppSnackbar.success(context, "ID berhasil disalin");
                  },
                  child: Icon(Remix.file_copy_line, size: 14, color: _textSub),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    final isPending = _transaction!.status == GlobalTransactionStatus.pending;

    if (!isPending) {
      return SizedBox(
        width: double.infinity,
        height: 44,
        child: OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: _borderColor),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text("Kembali"),
        ),
      );
    }

    return Column(
      children: [
        // 🔹 Tombol Lanjutkan Pembayaran (Resume)
        Container(
          width: double.infinity,
          height: 46,
          decoration: BoxDecoration(
            gradient: AppTheme.primaryGradient,
            borderRadius: BorderRadius.circular(12),
          ),
          child: ElevatedButton.icon(
            onPressed: _isActionProcessing ? null : _resumePayment,
            icon: const Icon(Remix.secure_payment_line, size: 17),
            label: const Text(
              "Lanjutkan Pembayaran",
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Tombol Batalkan Transaksi
        SizedBox(
          width: double.infinity,
          height: 44,
          child: OutlinedButton(
            onPressed: _isActionProcessing ? null : _cancelTransaction,
            style: OutlinedButton.styleFrom(
              foregroundColor: _roseSoft,
              side: BorderSide(color: _roseSoft.withOpacity(0.35)),
              backgroundColor: _roseSoft.withOpacity(0.05),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isActionProcessing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _roseSoft,
                    ),
                  )
                : const Text(
                    "Batalkan Pesanan",
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildDashedDivider() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final boxWidth = constraints.constrainWidth();
        const dashWidth = 6.0;
        const dashHeight = 1.0;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
          children: List.generate(dashCount, (_) {
            return SizedBox(
              width: dashWidth,
              height: dashHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _isDark ? Colors.white.withOpacity(0.12) : Colors.black.withOpacity(0.08),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
