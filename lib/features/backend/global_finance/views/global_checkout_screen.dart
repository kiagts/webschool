import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/finance/global_checkout_payload.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../../../models/global_finance/global_payment_gateway_setting_model.dart';
import '../controllers/global_checkout_controller.dart';

class GlobalCheckoutScreen extends StatefulWidget {
  final GlobalCheckoutPayload payload;

  const GlobalCheckoutScreen({super.key, required this.payload});

  @override
  State<GlobalCheckoutScreen> createState() => _GlobalCheckoutScreenState();
}

class _GlobalCheckoutScreenState extends State<GlobalCheckoutScreen> {
  @override
  void initState() {
    super.initState();
    Get.put(GlobalCheckoutController(payload: widget.payload));
  }

  @override
  void dispose() {
    Get.delete<GlobalCheckoutController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<GlobalCheckoutController>();

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    // Penyelarasan Palet dengan AppTheme
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;
    final Color borderColor = isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.12);
    final Color textMain = Theme.of(context).colorScheme.onSurface;
    final Color textSub = Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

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
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: textMain,
            letterSpacing: 0.8,
          ),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return Center(
            child: CircularProgressIndicator(
              color: primaryColor,
              strokeWidth: 2.5,
            ),
          );
        }

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Padding(
                padding: EdgeInsets.all(isDesktop ? 32.0 : 20.0),
                child: isDesktop
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 5,
                            child: _buildOrderSummary(
                              context,
                              cardBg,
                              borderColor,
                              textMain,
                              textSub,
                              primaryColor,
                            ),
                          ),
                          const SizedBox(width: 32),
                          Expanded(
                            flex: 7,
                            child: _buildPaymentMethodsSection(
                              context,
                              controller,
                              cardBg,
                              borderColor,
                              textMain,
                              textSub,
                              primaryColor,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildOrderSummary(
                            context,
                            cardBg,
                            borderColor,
                            textMain,
                            textSub,
                            primaryColor,
                          ),
                          const SizedBox(height: 24),
                          _buildPaymentMethodsSection(
                            context,
                            controller,
                            cardBg,
                            borderColor,
                            textMain,
                            textSub,
                            primaryColor,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // --- RINGKASAN PESANAN ---
  Widget _buildOrderSummary(
    BuildContext context,
    Color cardBg,
    Color borderColor,
    Color textMain,
    Color textSub,
    Color primaryColor,
  ) {
    final finalPrice = widget.payload.finalPrice;
    final totalAmount = widget.payload.totalAmount;

    return Material(
      color: cardBg,
      clipBehavior: Clip.antiAlias,
      // 🔹 Hanya gunakan shape (jangan sertakan borderRadius bersamaan)
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate("order_summary"),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textMain,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    widget.payload.quantity > 1 ? "${widget.payload.itemName} (x${widget.payload.quantity})" : widget.payload.itemName,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: textMain,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  widget.payload.price == 0
                      ? "Free"
                      : NumberFormat.currency(
                          locale: 'id',
                          symbol: 'Rp ',
                          decimalDigits: 0,
                        ).format(finalPrice),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              widget.payload.description,
              style: TextStyle(fontSize: 12, color: textSub, height: 1.4),
            ),
            const SizedBox(height: 20),
            Divider(height: 1, color: borderColor),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppHelper.translate("total_amount"),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textMain,
                  ),
                ),
                Text(
                  totalAmount == 0
                      ? "Rp 0"
                      : NumberFormat.currency(
                          locale: 'id',
                          symbol: 'Rp ',
                          decimalDigits: 0,
                        ).format(totalAmount),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- PILIHAN METODE PEMBAYARAN ---
  Widget _buildPaymentMethodsSection(
    BuildContext context,
    GlobalCheckoutController controller,
    Color cardBg,
    Color borderColor,
    Color textMain,
    Color textSub,
    Color primaryColor,
  ) {
    final settings = controller.gatewaySettings.value;
    final List<String> availableGateways = [];

    // E-Wallet pertama jika bukan Top Up
    if (widget.payload.category != GlobalTransactionCategory.topUp) {
      availableGateways.add('e_wallet');
    }

    if (settings != null) {
      availableGateways.addAll(settings.activeGateways);
    }

    if (availableGateways.isEmpty) {
      return Material(
        color: cardBg,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            AppHelper.translate("no_payment_methods"),
            style: TextStyle(fontSize: 13, color: textSub),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("select_payment_method_global"),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: textMain,
          ),
        ),
        const SizedBox(height: 16),

        // 🔹 Material Widget tanpa parameter borderRadius berlebih
        Material(
          color: cardBg,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemCount: availableGateways.length,
            separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
            itemBuilder: (context, index) {
              final gatewayKey = availableGateways[index];

              return Obx(() {
                final isSelected = controller.selectedGateway.value == gatewayKey;

                // 1. E-Wallet Option
                if (gatewayKey == 'e_wallet') {
                  final balance = controller.userWallet.value?.balance ?? 0.0;
                  final isEnough = balance >= widget.payload.totalAmount;

                  return RadioListTile<String>(
                    value: gatewayKey,
                    groupValue: controller.selectedGateway.value,
                    onChanged: (val) {
                      if (val != null) controller.selectGateway(val);
                    },
                    activeColor: primaryColor,
                    title: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            AppHelper.translate("my_ewallet"),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!isEnough) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              AppHelper.translate("insufficient_funds"),
                              style: const TextStyle(
                                fontSize: 9,
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Text(
                      "Saldo: ${NumberFormat.currency(locale: 'id', symbol: 'Rp ', decimalDigits: 0).format(balance)}",
                      style: TextStyle(
                        fontSize: 11,
                        color: isEnough ? textSub : Colors.red.shade400,
                      ),
                    ),
                    secondary: Icon(
                      Remix.wallet_3_line,
                      color: isSelected ? primaryColor : textSub,
                      size: 20,
                    ),
                  );
                }

                // 2. Gateway Eksternal (Midtrans / Online Payment)
                return RadioListTile<String>(
                  value: gatewayKey,
                  groupValue: controller.selectedGateway.value,
                  onChanged: (val) {
                    if (val != null) controller.selectGateway(val);
                  },
                  activeColor: primaryColor,
                  title: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _getGatewayTitle(gatewayKey),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: textMain,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (gatewayKey == 'midtrans') ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.successColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            "Instant",
                            style: TextStyle(
                              fontSize: 9,
                              color: AppTheme.successColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    _getGatewaySubtitle(gatewayKey),
                    style: TextStyle(
                      fontSize: 11,
                      color: textSub,
                      height: 1.3,
                    ),
                  ),
                  secondary: Icon(
                    _getGatewayIcon(gatewayKey),
                    color: isSelected ? primaryColor : textSub,
                    size: 21,
                  ),
                );
              });
            },
          ),
        ),

        // Opsi pilihan rekening bank manual jika dipilih
        Obx(() {
          if (controller.selectedGateway.value == 'bank_transfer' && settings != null && settings.bankAccounts.isNotEmpty) {
            return Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Material(
                color: cardBg,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: borderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("select_bank_account"),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...settings.bankAccounts.map((bank) {
                        return RadioListTile<BankAccountConfig>(
                          value: bank,
                          groupValue: controller.selectedBank.value,
                          onChanged: (val) => controller.selectedBank.value = val,
                          activeColor: primaryColor,
                          title: Text(
                            "${bank.bankCode.toUpperCase()} - ${bank.accountNumber}",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                          subtitle: Text(
                            AppHelper.translate(
                              "holder_name",
                              args: [bank.accountHolderName.toString()],
                            ),
                            style: TextStyle(fontSize: 11, color: textSub),
                          ),
                        );
                      }).toList(),
                    ],
                  ),
                ),
              ),
            );
          }
          return const SizedBox.shrink();
        }),

        const SizedBox(height: 24),

        // Tombol Lanjut Pembayaran dengan AppTheme.primaryGradient
        Container(
          width: double.infinity,
          height: 48,
          decoration: BoxDecoration(
            gradient: AppTheme.primaryGradient,
            borderRadius: BorderRadius.circular(12),
          ),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: controller.isProcessing.value ? null : () => controller.processCheckout(context),
            child: controller.isProcessing.value
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    AppHelper.translate("proceed_to_payment"),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  // --- HELPER JUDUL GATEWAY ---
  String _getGatewayTitle(String key) {
    switch (key) {
      case 'midtrans':
        return 'Pembayaran Online';
      case 'bank_transfer':
        return 'Transfer Bank Manual';
      case 'xendit':
        return 'Virtual Account & E-Wallet';
      case 'stripe':
        return 'Kartu Kredit / Debit';
      case 'paypal':
        return 'PayPal';
      default:
        return key.replaceAll('_', ' ').toTitleCase();
    }
  }

  // --- HELPER DESKRIPSI LENGKAP GATEWAY ---
  String _getGatewaySubtitle(String key) {
    switch (key) {
      case 'midtrans':
        return 'GoPay, QRIS, Transfer Bank (Virtual Account), & Kartu Kredit';
      case 'xendit':
        return 'Virtual account, e-wallets, dan gerai retail';
      case 'stripe':
        return 'Kartu kredit atau debit internasional';
      case 'paypal':
        return 'Bayar aman menggunakan akun PayPal';
      case 'bank_transfer':
        return AppHelper.translate("direct_manual_transfer_corporate");
      default:
        return 'Metode pembayaran online terpercaya';
    }
  }

  // --- HELPER IKON GATEWAY ---
  IconData _getGatewayIcon(String key) {
    switch (key) {
      case 'midtrans':
        return Remix.bank_card_2_line;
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
