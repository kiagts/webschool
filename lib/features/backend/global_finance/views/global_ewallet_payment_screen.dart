import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/e_wallet_model.dart';
import 'package:skulhub/models/finance/global_checkout_payload.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class GlobalEwalletPaymentScreen extends StatefulWidget {
  final GlobalCheckoutPayload payload;
  final String orderId;
  final EWalletModel? userWallet;

  const GlobalEwalletPaymentScreen({
    super.key,
    required this.payload,
    required this.orderId,
    this.userWallet,
  });

  @override
  State<GlobalEwalletPaymentScreen> createState() => _GlobalEwalletPaymentScreenState();
}

class _GlobalEwalletPaymentScreenState extends State<GlobalEwalletPaymentScreen> {
  final dbRefs = FirestoreReferences.instance;
  late final Rxn<EWalletModel> _walletData;
  final RxBool _isProcessing = false.obs;
  StreamSubscription<DocumentSnapshot>? _walletSub;

  @override
  void initState() {
    super.initState();
    _walletData = Rxn<EWalletModel>(widget.userWallet);
    _initWalletStream();
  }

  @override
  void dispose() {
    _walletSub?.cancel();
    super.dispose();
  }

  /// Pantau dokumen e-wallet secara real-time dari Firestore
  void _initWalletStream() {
    final userId = Get.find<UserController>().userData.value?.id;
    if (userId == null || userId.isEmpty) return;

    _walletSub = dbRefs.eWalletRef.doc(userId).snapshots().listen((doc) {
      if (doc.exists) {
        _walletData.value = EWalletModel.fromFirestore(doc);
      }
    });
  }

  /// Proses Transaksi Pembayaran E-Wallet
  /// Proses Transaksi Pembayaran E-Wallet (Murni Server-Side via Cloud Function)
  Future<void> _handlePayment() async {
    final wallet = _walletData.value;
    final totalAmount = widget.payload.totalAmount;

    // 1. Validasi Awal di Sisi Client
    if (wallet == null) {
      _showSnackbar("Akun E-Wallet tidak ditemukan.", isError: true);
      return;
    }

    if (wallet.status != EWalletStatus.active) {
      _showSnackbar(
        "E-Wallet tidak dapat digunakan karena status akun sedang ${wallet.status.name.toTitleCase()}.",
        isError: true,
      );
      return;
    }

    if (wallet.balance < totalAmount) {
      _showSnackbar(AppHelper.translate("insufficient_ewallet_balance"), isError: true);
      return;
    }

    // 2. Konfirmasi Pengguna Sebelum Mengirim Permintaan
    final confirmed = await _showConfirmationDialog();
    if (confirmed != true) return;

    _isProcessing.value = true;
    try {
      final userCtrl = Get.find<UserController>();
      final user = userCtrl.userData.value;
      final userId = user?.id ?? '';

      // 3. Eksekusi HANYA via Cloud Function (Single Source of Truth)
      final result = await globalEwalletPayTransactionRequest.call({
        'order_id': widget.orderId,
        'amount': totalAmount,
        'userId': userId,
        'category': widget.payload.category.name,
        'itemId': widget.payload.itemId ?? widget.payload.metadata['ebook_id']?.toString() ?? widget.payload.metadata['item_id']?.toString(),
        'itemName': widget.payload.itemName,
        'metadata': {
          ...widget.payload.metadata,
          'description': widget.payload.description,
          'price': widget.payload.price,
          'discount_price': widget.payload.discountPrice,
          'quantity': widget.payload.quantity,
        },
      });

      final data = result.data as Map<String, dynamic>? ?? {};
      if (data['success'] != true) {
        throw data['error'] ?? "Gagal memproses pembayaran via E-Wallet.";
      }

      // 4. Jika Server Sukses, Tampilkan Dialog Berhasil
      if (mounted) {
        _showSuccessDialog();
      }
    } catch (e) {
      // 🛑 JIKA SERVER GAGAL: JANGAN PERNAH POTONG SALDO!
      // Saldo di Firestore otomatis aman/tidak terpotong karena transaksi server di-rollback.
      debugPrint("❌ Pembayaran E-Wallet Gagal: $e");
      if (mounted) {
        final errorMessage = e.toString().replaceAll("Exception: ", "");
        _showSnackbar(errorMessage, isError: true);
      }
    } finally {
      _isProcessing.value = false;
    }
  }

  /// Eksekusi Atomik Firestore Lokal Sesuai Schema FirestoreReferences & Models
  Future<void> _executeLocalFirestoreTransaction(String userId, UserModel? user, double amount) async {
    final firestore = FirebaseFirestore.instance;
    final walletRef = dbRefs.eWalletRef.doc(userId);
    final txRef = dbRefs.globalTransactionsRef.doc(widget.orderId);

    await firestore.runTransaction((transaction) async {
      final walletSnap = await transaction.get(walletRef);
      if (!walletSnap.exists) {
        throw "Dokumen E-Wallet tidak ditemukan di sistem.";
      }

      // 🔹 Parsing menggunakan EWalletModel
      final currentWallet = EWalletModel.fromFirestore(walletSnap);

      if (currentWallet.status != EWalletStatus.active) {
        throw "Status E-Wallet sedang ${currentWallet.status.name}. Transaksi dibatalkan.";
      }

      if (currentWallet.balance < amount) {
        throw "Saldo E-Wallet tidak mencukupi.";
      }

      // Potong saldo di koleksi e_wallets
      transaction.update(walletRef, {
        'balance': FieldValue.increment(-amount),
        'updated_at': FieldValue.serverTimestamp(),
      });

      // Catat transaksi di global_transactions sesuai GlobalTransactionModel
      final globalTx = GlobalTransactionModel(
        id: widget.orderId,
        schoolId: user?.schoolId ?? '',
        userId: userId,
        userName: user?.name ?? 'User',
        senderId: userId,
        senderName: user?.name ?? 'User',
        category: widget.payload.category,
        itemId: widget.payload.itemId,
        itemName: widget.payload.itemName,
        amount: amount,
        currency: currentWallet.currency,
        type: GlobalTransactionType.income,
        status: GlobalTransactionStatus.succeeded,
        gateway: 'e_wallet',
        referenceId: widget.orderId,
        gatewayMetadata: {
          ...widget.payload.metadata,
          'payment_method': 'e_wallet',
          'deducted_balance': amount,
        },
        description: widget.payload.description,
        createdAt: Timestamp.now(),
        completedAt: Timestamp.now(),
      );

      transaction.set(txRef, globalTx.toFirestore());
    });
  }

  void _showSnackbar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade600 : AppTheme.successColor,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<bool?> _showConfirmationDialog() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Konfirmasi Pembayaran", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        content: Text(
          "Saldo E-Wallet Anda akan dipotong sebesar ${NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(widget.payload.totalAmount)} untuk pembayaran ${widget.payload.itemName}.",
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppHelper.translate("cancel")),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Ya, Bayar Sekarang"),
          ),
        ],
      ),
    );
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.successColor.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Remix.check_line, color: AppTheme.successColor, size: 40),
            ),
            const SizedBox(height: 16),
            const Text(
              "Pembayaran Berhasil!",
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              "Transaksi ${widget.orderId} telah selesai diproses menggunakan E-Wallet.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600, height: 1.4),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  Navigator.pop(ctx); // Tutup dialog
                  Navigator.pop(context, true); // Tutup E-Wallet Screen
                  Navigator.pop(context, true); // Tutup Checkout Screen
                },
                child: const Text("Selesai", style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;
    final cardBg = Theme.of(context).cardColor;
    final textMain = Theme.of(context).colorScheme.onSurface;
    final textSub = Theme.of(context).colorScheme.onSurface.withOpacity(0.55);
    final borderColor = isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.12);

    final totalAmount = widget.payload.totalAmount;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Remix.arrow_left_s_line, size: 22, color: textMain),
        ),
        title: Text(
          "Pembayaran E-Wallet",
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: textMain,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. KARTU SALDO E-WALLET USER
                  _buildWalletBalanceCard(cardBg, borderColor, primaryColor, textMain, textSub),
                  const SizedBox(height: 20),

                  // 2. RINCIAN PESANAN
                  _buildOrderDetailsCard(cardBg, borderColor, textMain, textSub, primaryColor),
                  const SizedBox(height: 20),

                  // 3. KALKULASI PENGURANGAN SALDO
                  _buildBalanceCalculationCard(cardBg, borderColor, textMain, textSub, totalAmount),
                  const SizedBox(height: 32),

                  // 4. TOMBOL KONFIRMASI PEMBAYARAN
                  Obx(() {
                    final wallet = _walletData.value;
                    final double balance = wallet?.balance ?? 0.0;
                    final bool isActive = wallet?.status == EWalletStatus.active;
                    final bool isEnough = balance >= totalAmount;
                    final bool canPay = isActive && isEnough && !_isProcessing.value;

                    String buttonText = "Konfirmasi & Bayar Sekarang";
                    if (!isActive && wallet != null) {
                      buttonText = "E-Wallet ${wallet.status.name.toTitleCase()}";
                    } else if (!isEnough) {
                      buttonText = AppHelper.translate("insufficient_funds");
                    }

                    return Container(
                      width: double.infinity,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: canPay ? AppTheme.primaryGradient : null,
                        color: canPay ? null : (isDark ? Colors.white12 : Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          foregroundColor: canPay ? Colors.white : textSub,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: canPay ? _handlePayment : null,
                        child: _isProcessing.value
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(canPay ? Remix.shield_check_line : Remix.forbid_2_line, size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    buttonText,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- WIDGET HELPER: KARTU SALDO ---
  Widget _buildWalletBalanceCard(Color cardBg, Color borderColor, Color primaryColor, Color textMain, Color textSub) {
    return Material(
      color: cardBg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Obx(() {
          final wallet = _walletData.value;
          final double balance = wallet?.balance ?? 0.0;
          final status = wallet?.status ?? EWalletStatus.active;
          final bool isActive = status == EWalletStatus.active;

          return Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Remix.wallet_3_fill, color: primaryColor, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          "Saldo E-Wallet",
                          style: TextStyle(fontSize: 11, color: textSub, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: (isActive ? AppTheme.successColor : Colors.red).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            status.name.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: isActive ? AppTheme.successColor : Colors.red,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(balance),
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: textMain),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  // --- WIDGET HELPER: DETAIL PESANAN ---
  Widget _buildOrderDetailsCard(Color cardBg, Color borderColor, Color textMain, Color textSub, Color primaryColor) {
    return Material(
      color: cardBg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Order ID",
                  style: TextStyle(fontSize: 11, color: textSub, fontWeight: FontWeight.w500),
                ),
                Row(
                  children: [
                    Text(
                      widget.orderId,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textMain),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: widget.orderId));
                        _showSnackbar("Order ID disalin ke clipboard!");
                      },
                      child: Icon(Remix.file_copy_line, size: 14, color: primaryColor),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: borderColor),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    widget.payload.itemName,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: textMain),
                  ),
                ),
                Text(
                  NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(widget.payload.finalPrice),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: primaryColor),
                ),
              ],
            ),
            if (widget.payload.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(widget.payload.description, style: TextStyle(fontSize: 12, color: textSub, height: 1.4)),
            ],
          ],
        ),
      ),
    );
  }

  // --- WIDGET HELPER: KALKULASI SALDO ---
  Widget _buildBalanceCalculationCard(Color cardBg, Color borderColor, Color textMain, Color textSub, double totalAmount) {
    return Material(
      color: cardBg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Rincian Pembayaran",
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: textMain),
            ),
            const SizedBox(height: 16),
            _buildRowText("Total Tagihan", NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(totalAmount), textSub, textMain),
            const SizedBox(height: 10),
            Obx(() {
              final double balance = _walletData.value?.balance ?? 0.0;
              final remaining = balance - totalAmount;
              final isPositive = remaining >= 0;

              return Column(
                children: [
                  _buildRowText(
                    "Sisa Saldo Setelah Transaksi",
                    NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(remaining),
                    textSub,
                    isPositive ? AppTheme.successColor : Colors.red.shade600,
                    isBold: true,
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildRowText(String label, String value, Color textSub, Color textVal, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: textSub)),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
            color: textVal,
          ),
        ),
      ],
    );
  }
}
