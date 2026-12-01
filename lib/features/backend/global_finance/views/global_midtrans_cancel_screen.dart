import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class GlobalMidtransCancelScreen extends StatefulWidget {
  final String? orderId;

  const GlobalMidtransCancelScreen({
    super.key,
    this.orderId,
  });

  @override
  State<GlobalMidtransCancelScreen> createState() => _GlobalMidtransCancelScreenState();
}

class _GlobalMidtransCancelScreenState extends State<GlobalMidtransCancelScreen> {
  // --- Soft Palette ---
  final Color _orangeSoft = const Color(0xFFF59E0B);
  final Color _primarySoft = const Color(0xFF5B8DEF);

  bool _isLoading = true;
  GlobalTransactionModel? _transaction;

  @override
  void initState() {
    super.initState();
    _markTransactionAsCancelled();
  }

  /// Mengambil data dengan GlobalTransactionModel dan membatalkan status jika masih pending
  Future<void> _markTransactionAsCancelled() async {
    if (widget.orderId == null || widget.orderId!.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final docRef = FirestoreReferences.instance.globalTransactionsRef.doc(widget.orderId);
      final doc = await docRef.get();

      if (doc.exists) {
        // 1. Parsing dokumen menggunakan GlobalTransactionModel
        final transaction = GlobalTransactionModel.fromFirestore(doc);

        // 2. Type-safe check menggunakan Enum
        if (transaction.status == GlobalTransactionStatus.pending) {
          await docRef.update({
            'status': GlobalTransactionStatus.cancelled.name,
          });

          if (mounted) {
            setState(() {
              _transaction = transaction.copyWith(
                status: GlobalTransactionStatus.cancelled,
              );
            });
          }
        } else {
          if (mounted) {
            setState(() {
              _transaction = transaction;
            });
          }
        }
      }
    } catch (e) {
      debugPrint("Gagal memproses pembatalan transaksi: $e");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = theme.scaffoldBackgroundColor;
    final cardBg = isDark ? const Color(0xFF1E2024) : Colors.white;
    final borderColor = isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06);
    final textMain = theme.colorScheme.onSurface;
    final textSub = theme.colorScheme.onSurface.withOpacity(0.55);

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(32),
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
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Icon Status Pembatalan
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: _orangeSoft.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Remix.close_circle_line,
                        color: _orangeSoft,
                        size: 48,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Judul
                    Text(
                      AppHelper.translate("payment_incomplete"),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: textMain,
                        letterSpacing: -0.3,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),

                    // Pesan Informasi
                    Text(
                      AppHelper.translate("payment_process_not_completed"),
                      style: TextStyle(
                        fontSize: 13,
                        color: textSub,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    // Detail Transaksi dari GlobalTransactionModel
                    if (_isLoading) ...[
                      const SizedBox(height: 24),
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _orangeSoft,
                        ),
                      ),
                    ] else if (_transaction != null) ...[
                      const SizedBox(height: 24),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.02),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          children: [
                            Text(
                              _transaction!.itemName,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: textMain,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              NumberFormat.currency(
                                locale: 'id',
                                symbol: 'Rp ',
                                decimalDigits: 0,
                              ).format(_transaction!.amount),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: _orangeSoft,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Divider(height: 1, color: borderColor),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "Order ID",
                                  style: TextStyle(fontSize: 11, color: textSub),
                                ),
                                Text(
                                  _transaction!.referenceId ?? _transaction!.id,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'Monospace',
                                    fontWeight: FontWeight.w600,
                                    color: textMain,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 32),

                    // Tombol Kembali
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primarySoft,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          } else if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/');
                          }
                        },
                        child: const Text(
                          "Kembali ke Aplikasi",
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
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
