import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../../../models/global_finance/global_payment_gateway_setting_model.dart';
import '../controllers/global_checkout_controller.dart';

// Tambahan import untuk model transaksi dan payload global
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/finance/global_checkout_payload.dart';

class GlobalCheckoutScreen extends StatefulWidget {
  final GlobalCheckoutPayload payload;

  const GlobalCheckoutScreen({super.key, required this.payload});

  @override
  State<GlobalCheckoutScreen> createState() => _GlobalCheckoutScreenState();
}

class _GlobalCheckoutScreenState extends State<GlobalCheckoutScreen> {
  static const Color accentColor = Color(0xFFE56A63);

  @override
  void initState() {
    super.initState();
    // Injeksi controller saat screen dimuat
    Get.put(GlobalCheckoutController(payload: widget.payload));
  }

  @override
  void dispose() {
    // Hapus controller dari memori saat screen dihancurkan
    Get.delete<GlobalCheckoutController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Ambil controller yang sudah diinisialisasi di initState
    final controller = Get.find<GlobalCheckoutController>();

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = isDark ? const Color(0xFF1E1E1E) : Theme.of(context).cardColor;
    final Color borderColor = isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
    final Color textMain = Theme.of(context).colorScheme.onSurface;
    final Color textSub = Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

    return Scaffold(
      backgroundColor: scaffoldBg,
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
          AppHelper.translate("secure_checkout"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.2),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator(color: accentColor, strokeWidth: 2));
        }

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Padding(
                padding: EdgeInsets.all(isDesktop ? 32.0 : 20.0),
                child: isDesktop
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: _buildOrderSummary(context, cardBg, borderColor, textMain, textSub)),
                          const SizedBox(width: 32),
                          Expanded(flex: 7, child: _buildPaymentMethodsSection(context, controller, cardBg, borderColor, textMain, textSub)),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildOrderSummary(context, cardBg, borderColor, textMain, textSub),
                          const SizedBox(height: 24),
                          _buildPaymentMethodsSection(context, controller, cardBg, borderColor, textMain, textSub),
                        ],
                      ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // --- RINGKASAN PESANAN (MENGGUNAKAN GLOBAL CHECKOUT PAYLOAD) ---
  Widget _buildOrderSummary(BuildContext context, Color cardBg, Color borderColor, Color textMain, Color textSub) {
    final finalPrice = widget.payload.finalPrice;
    final totalAmount = widget.payload.totalAmount;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate("order_summary"),
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: textMain),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  widget.payload.quantity > 1 ? "${widget.payload.itemName} (x${widget.payload.quantity})" : widget.payload.itemName,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textMain),
                ),
              ),
              const SizedBox(width: 16),
              Text(
                widget.payload.price == 0 ? "Free" : NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(finalPrice),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(widget.payload.description, style: TextStyle(fontSize: 12, color: textSub)),
          const SizedBox(height: 20),
          Divider(height: 1, color: borderColor),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("total_amount"),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: textMain),
              ),
              Text(
                totalAmount == 0 ? "Rp 0" : NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(totalAmount),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textMain),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- PILIHAN METODE PEMBAYARAN ---
  Widget _buildPaymentMethodsSection(BuildContext context, GlobalCheckoutController controller, Color cardBg, Color borderColor, Color textMain, Color textSub) {
    final settings = controller.gatewaySettings.value;
    final List<String> availableGateways = [];

    // Tambahkan E-Wallet di urutan pertama jika bukan transaksi Top Up[cite: 8]
    if (widget.payload.category != GlobalTransactionCategory.topUp) {
      availableGateways.add('e_wallet');
    }

    // Tambahkan gateway eksternal
    if (settings != null) {
      availableGateways.addAll(settings.activeGateways);
    }

    if (availableGateways.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Text(AppHelper.translate("no_payment_methods"), style: TextStyle(fontSize: 13, color: textSub)),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("select_payment_method_global"),
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: textMain),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(8),
            itemCount: availableGateways.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
            itemBuilder: (context, index) {
              final gatewayKey = availableGateways[index];
              return Obx(() {
                final isSelected = controller.selectedGateway.value == gatewayKey;

                // Jika E-Wallet, render dengan detail saldo
                if (gatewayKey == 'e_wallet') {
                  final balance = controller.userWallet.value?.balance ?? 0.0;
                  final isEnough = balance >= widget.payload.totalAmount;

                  return RadioListTile<String>(
                    value: gatewayKey,
                    groupValue: controller.selectedGateway.value,
                    onChanged: (val) {
                      if (val != null) controller.selectGateway(val);
                    },
                    activeColor: accentColor,
                    title: Row(
                      children: [
                        Text(
                          AppHelper.translate("my_ewallet"),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textMain),
                        ),
                        if (!isEnough) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                            child: Text(
                              AppHelper.translate("insufficient_funds"),
                              style: TextStyle(fontSize: 9, color: Colors.red, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Text(
                      "Balance: ${NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(balance)}",
                      style: TextStyle(fontSize: 11, color: isEnough ? textSub : Colors.red.shade400),
                    ),
                    secondary: Icon(Remix.wallet_line, color: isSelected ? accentColor : textSub, size: 20),
                  );
                }

                // Render Gateway Eksternal (Midtrans, Stripe, dll)
                return RadioListTile<String>(
                  value: gatewayKey,
                  groupValue: controller.selectedGateway.value,
                  onChanged: (val) {
                    if (val != null) controller.selectGateway(val);
                  },
                  activeColor: accentColor,
                  title: Text(
                    gatewayKey.replaceAll('_', ' ').toTitleCase(),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textMain),
                  ),
                  subtitle: Text(
                    _getGatewaySubtitle(gatewayKey),
                    style: TextStyle(fontSize: 11, color: textSub),
                  ),
                  secondary: Icon(_getGatewayIcon(gatewayKey), color: isSelected ? accentColor : textSub, size: 20),
                );
              });
            },
          ),
        ),

        Obx(() {
          if (controller.selectedGateway.value == 'bank_transfer' && settings != null && settings.bankAccounts.isNotEmpty) {
            return Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate("select_bank_account"),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textMain),
                  ),
                  const SizedBox(height: 8),
                  ...settings.bankAccounts.map((bank) {
                    return RadioListTile<BankAccountConfig>(
                      value: bank,
                      groupValue: controller.selectedBank.value,
                      onChanged: (val) => controller.selectedBank.value = val,
                      activeColor: accentColor,
                      title: Text(
                        "${bank.bankCode.toUpperCase()} - ${bank.accountNumber}",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textMain),
                      ),
                      subtitle: Text(
                        AppHelper.translate("holder_name", args: [bank.accountHolderName.toString()]),
                        style: TextStyle(fontSize: 11, color: textSub),
                      ),
                    );
                  }).toList(),
                ],
              ),
            );
          }
          return const SizedBox.shrink();
        }),

        const SizedBox(height: 24),

        SizedBox(
          width: double.infinity,
          height: 48,
          child: Obx(() {
            return ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: controller.isProcessing.value ? null : () => controller.processCheckout(context),
              child: controller.isProcessing.value ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : Text(AppHelper.translate("proceed_to_payment"), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            );
          }),
        ),
      ],
    );
  }

  String _getGatewaySubtitle(String key) {
    switch (key) {
      case 'midtrans':
        return 'Pay via GoPay, QRIS, Bank Transfer, etc.';
      case 'xendit':
        return 'Virtual accounts, e-wallets, and retail';
      case 'stripe':
        return 'International credit or debit cards';
      case 'paypal':
        return 'Pay securely using your PayPal account';
      case 'bank_transfer':
        return AppHelper.translate("direct_manual_transfer_corporate");
      default:
        return 'Standard online payment method';
    }
  }

  IconData _getGatewayIcon(String key) {
    switch (key) {
      case 'midtrans':
      case 'xendit':
        return Remix.money_dollar_circle_line;
      case 'stripe':
      case 'paypal':
        return Remix.bank_card_line;
      case 'bank_transfer':
        return Remix.bank_line;
      default:
        return Remix.secure_payment_line;
    }
  }
}
