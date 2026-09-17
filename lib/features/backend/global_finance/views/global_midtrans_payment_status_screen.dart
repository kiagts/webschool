import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class GlobalMidtransPaymentStatusScreen extends StatefulWidget {
  final String? orderId;

  const GlobalMidtransPaymentStatusScreen({
    super.key,
    this.orderId,
  });

  @override
  State<GlobalMidtransPaymentStatusScreen> createState() => _GlobalMidtransPaymentStatusScreenState();
}

class _GlobalMidtransPaymentStatusScreenState extends State<GlobalMidtransPaymentStatusScreen> {
  final dbRefs = FirestoreReferences.instance;
  final userController = Get.find<UserController>();

  bool _isLoading = true;
  GlobalTransactionModel? _transaction;
  String _statusMessage = "Memeriksa status pembayaran...";

  // Palette
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFFB7185);
  final Color _orangeSoft = const Color(0xFFF59E0B);
  final Color _primarySoft = const Color(0xFF5B8DEF);

  @override
  void initState() {
    super.initState();
    _verifyAndFetchTransaction();
  }

  Future<void> _verifyAndFetchTransaction() async {
    setState(() {
      _isLoading = true;
      _statusMessage = "Verifikasi status transaksi dengan Midtrans...";
    });

    if (widget.orderId == null || widget.orderId!.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = "Order ID tidak valid.";
        });
      }
      return;
    }

    try {
      // Step A: Verifikasi ke server lewat Cloud Function Global
      try {
        await globalVerifyAndFinalizeMidtransPayment.call({
          'order_id': widget.orderId,
        });
      } catch (e) {
        debugPrint("Verifikasi warning (mungkin sudah diselesaikan webhook): $e");
      }

      // Step B: Ambil dokumen dari koleksi global_transactions
      final doc = await dbRefs.globalTransactionsRef.doc(widget.orderId).get();

      if (doc.exists) {
        if (mounted) {
          setState(() {
            _transaction = GlobalTransactionModel.fromFirestore(doc);
          });
        }
      } else {
        debugPrint("Global transaction doc tidak ditemukan untuk: ${widget.orderId}");
      }
    } catch (e) {
      debugPrint("Error di verifyAndFetch Global: $e");
      if (mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_load_transaction_details"));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _cancelTransaction() async {
    final bool? confirm = await showDialog<bool>(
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

    setState(() => _isLoading = true);
    try {
      await dbRefs.globalTransactionsRef.doc(widget.orderId).update({'status': 'cancelled'});

      if (mounted) {
        AppSnackbar.success(context, "Transaksi berhasil dibatalkan");
        await _verifyAndFetchTransaction();
      }
    } catch (e) {
      debugPrint("Gagal batalkan transaksi: $e");
      if (mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_cancel_transaction"));
      }
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const LoadingAnimationWidget(),
                  const SizedBox(height: 20),
                  Text(
                    _statusMessage,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            )
          : _transaction == null
          ? _buildNotFound(context)
          : SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      children: [
                        _buildReceiptCard(context, isDark),
                        const SizedBox(height: 24),
                        _buildBottomAction(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildNotFound(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Remix.file_warning_line, size: 56, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            AppHelper.translate("transaction_not_found"),
            style: TextStyle(color: Colors.grey[600], fontSize: 15),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primarySoft,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text("Kembali", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptCard(BuildContext context, bool isDark) {
    final cardBg = isDark ? const Color(0xFF1E2024) : Colors.white;
    final borderColor = isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
        boxShadow: [
          if (!isDark)
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 32),
          _buildStatusHeader(context, isDark),
          const SizedBox(height: 24),

          // Total Nominal
          Center(
            child: Text(
              NumberFormat.currency(
                locale: 'id',
                symbol: 'Rp ',
                decimalDigits: 0,
              ).format(_transaction!.amount),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : Colors.black87,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 32),

          _buildDashedDivider(context, isDark),
          const SizedBox(height: 28),

          // Detail Transaksi
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: _buildDetailsContent(context, isDark),
          ),

          const SizedBox(height: 24),

          // Tombol Batal jika masih pending
          _buildActionButtons(context),

          const SizedBox(height: 28),
        ],
      ),
    );
  }

  Widget _buildStatusHeader(BuildContext context, bool isDark) {
    Color color;
    IconData icon;
    String title;
    String message;

    switch (_transaction!.status) {
      case GlobalTransactionStatus.succeeded:
        color = _emeraldSoft;
        icon = Remix.checkbox_circle_line;
        title = "Pembayaran Berhasil";
        message = "Transaksi Anda telah berhasil diverifikasi dan diproses.";
        break;
      case GlobalTransactionStatus.failed:
        color = _roseSoft;
        icon = Remix.close_circle_line;
        title = "Pembayaran Gagal";
        message = "Transaksi ditolak atau waktu pembayaran telah kedaluwarsa.";
        break;
      case GlobalTransactionStatus.cancelled:
        color = Colors.grey;
        icon = Remix.prohibited_line;
        title = "Dibatalkan";
        message = "Transaksi ini telah dibatalkan.";
        break;
      case GlobalTransactionStatus.refunded:
        color = _orangeSoft;
        icon = Remix.refund_2_line;
        title = "Dana Dikembalikan";
        message = "Dana transaksi telah dikembalikan ke akun Anda.";
        break;
      case GlobalTransactionStatus.pending:
      default:
        color = _orangeSoft;
        icon = Remix.time_line;
        title = "Menunggu Pembayaran";
        message = "Silakan selesaikan pembayaran sesuai petunjuk Midtrans.";
        break;
    }

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 44, color: color),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 17,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55),
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailsContent(BuildContext context, bool isDark) {
    return Column(
      children: [
        _buildInfoRow("Nama Item", _transaction!.itemName),
        const SizedBox(height: 14),
        _buildInfoRow("Order ID", _transaction!.referenceId ?? _transaction!.id, isMono: true),
        const SizedBox(height: 14),
        _buildInfoRow(
          "Tanggal",
          DateFormat('dd MMM yyyy, HH:mm').format(_transaction!.createdAt.toDate()),
        ),
        const SizedBox(height: 14),
        _buildInfoRow("Metode Pembayaran", "Online Payment (Midtrans)"),
        const SizedBox(height: 14),
        _buildInfoRow(
          "Status",
          _transaction!.status.name.toUpperCase(),
          statusColor: _getStatusColor(_transaction!.status),
        ),
      ],
    );
  }

  Color _getStatusColor(GlobalTransactionStatus status) {
    switch (status) {
      case GlobalTransactionStatus.succeeded:
        return _emeraldSoft;
      case GlobalTransactionStatus.failed:
        return _roseSoft;
      case GlobalTransactionStatus.cancelled:
        return Colors.grey;
      case GlobalTransactionStatus.refunded:
        return _orangeSoft;
      case GlobalTransactionStatus.pending:
      default:
        return _orangeSoft;
    }
  }

  Widget _buildActionButtons(BuildContext context) {
    final currentUser = userController.userData.value;
    final isOwner = currentUser?.id != null && currentUser!.id == _transaction!.userId;
    final isPending = _transaction!.status == GlobalTransactionStatus.pending;

    if (!isPending || !isOwner) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        children: [
          _buildDashedDivider(context, Theme.of(context).brightness == Brightness.dark),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _isLoading ? null : _cancelTransaction,
              style: OutlinedButton.styleFrom(
                foregroundColor: _roseSoft,
                side: BorderSide(color: _roseSoft.withOpacity(0.3)),
                backgroundColor: _roseSoft.withOpacity(0.06),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                AppHelper.translate("cancel_transaction"),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomAction(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () {
        // Pop kembali ke halaman sebelumnya (atau subscription)
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else if (context.canPop()) {
          context.pop();
        } else {
          context.go('/');
        }
      },
      icon: const Icon(Remix.arrow_left_line, size: 16),
      label: const Text("Kembali ke Aplikasi"),
      style: ElevatedButton.styleFrom(
        backgroundColor: _primarySoft,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        elevation: 0,
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isMono = false, Color? statusColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55),
            fontSize: 12,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              fontFamily: isMono ? 'Monospace' : null,
              color: statusColor ?? Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDashedDivider(BuildContext context, bool isDark) {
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
                  color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.08),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
