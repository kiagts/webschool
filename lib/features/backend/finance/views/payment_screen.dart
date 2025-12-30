// screens/payment_screen.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/payment_controller.dart';
import '../../payment/paypal/paypal_payment_screen.dart';
import '../../payment/stripe/stripe_payment_screen.dart';
import '../../payment/xendit/xendit_payment_screen.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  late final PaymentController controller;

  @override
  void initState() {
    super.initState();
    // Create fresh controller for this payment session
    controller = Get.put(PaymentController());

    // Initialize with dynamic data (replace with real data from invoice)
    controller.initialize(
      amount: 10,
      description: 'SPP Bulan November 2025',
      currency: 'USD',
      invoiceId: 'INV-2025-NOV-${AppHelper.generateRandomNumber(6)}',
      studentId: 'STD-2025-123',
      metadata: {'term': 'Semester 1', 'year': '2025/2026'},
    );
  }

  @override
  void dispose() {
    Get.delete<PaymentController>(); // Clean up when leaving
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final horizontalPadding = isDesktop ? desktopContentPadding : kSpacing;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppHelper.translate('payment_method').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: Obx(() {
        // Loading state
        if (controller.isLoadingGateways.value) {
          return const Center(child: CircularProgressIndicator());
        }

        // Error state
        if (controller.gatewayError.isNotEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Remix.error_warning_line, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  controller.gatewayError.value,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: controller.loadPaymentGateways,
                  child: Text(AppHelper.translate('retry')),
                ),
              ],
            ),
          );
        }

        // No gateways enabled
        if (controller.activeGateways.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Remix.error_warning_line, size: 64, color: Colors.orange),
                  const SizedBox(height: 16),
                  Text(
                    AppHelper.translate('no_payment_method_active'),
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppHelper.translate('contact_school_admin'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        // Main payment screen
        return Column(
          children: [
            // Amount Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              color: Theme.of(context).primaryColor.withOpacity(0.08),
              child: Column(
                children: [
                  Text(
                    AppHelper.translate('total_to_pay'),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    controller.formattedAmount,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).primaryColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    controller.description.value,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Payment Methods List
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                itemCount: controller.activeGateways.length,
                itemBuilder: (context, index) {
                  return Obx(
                    () {
                      final gateway = controller.activeGateways[index];
                      final isSelected = controller.selectedGateway.value == gateway;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            controller.selectGateway(gateway);

                            // Full-screen dedicated page with shared controller
                            switch (gateway) {
                              case 'paypal':
                                // AppRoutes.pushGlobalScreen(
                                //   child: PaypalPaymentScreen(paymentCtrl: controller),
                                //   type: TransitionType.slideFromRight,
                                // );
                                break;
                              case 'stripe':
                                // AppRoutes.pushGlobalScreen(
                                //   child: StripePaymentScreen(paymentCtrl: controller),
                                //   type: TransitionType.slideFromRight,
                                // );
                                break;
                              case 'xendit':
                                // AppRoutes.pushGlobalScreen(
                                //   child: XenditPaymentScreen(paymentCtrl: controller),
                                //   type: TransitionType.slideFromRight,
                                // );
                                break;
                              // case 'bank_transfer':
                              //   AppRoutes.pushGlobalScreen(
                              //     child: BankTransferScreen(paymentController: controller),
                              //     type: TransitionType.slideFromRight,
                              //   );
                              //   break;
                              // case 'offline':
                              //   AppRoutes.pushGlobalScreen(
                              //     child: OfflinePaymentScreen(paymentController: controller),
                              //     type: TransitionType.slideFromRight,
                              //   );
                              //   break;
                            }
                          },
                          child: CustomCardWidget(
                            color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.08) : null,
                            child: Row(
                              children: [
                                _buildGatewayIcon(gateway),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _getGatewayName(gateway),
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _getGatewayDesc(gateway),
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected) const Icon(Remix.checkbox_circle_fill, color: Colors.green, size: 28),
                                const Icon(Remix.arrow_right_s_line, color: Colors.grey),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      }),
    );
  }

  // Gateway Icon
  Widget _buildGatewayIcon(String gateway) {
    final Map<String, dynamic> info =
        {
          'paypal': {'icon': Remix.paypal_fill, 'color': const Color(0xFF003087)},
          'stripe': {'icon': Remix.mastercard_fill, 'color': const Color(0xFF635BFF)},
          'xendit': {'icon': Remix.bank_card_line, 'color': const Color(0xFF00A3E0)},
          'bank_transfer': {'icon': Remix.bank_line, 'color': Colors.green[700]},
          'offline': {'icon': Remix.cash_line, 'color': Colors.orange[700]},
        }[gateway] ??
        {'icon': Remix.money_dollar_circle_line, 'color': Colors.grey};

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: (info['color'] as Color).withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(info['icon'], size: 34, color: info['color']),
    );
  }

  // Gateway Name
  String _getGatewayName(String gateway) {
    final names = {
      'paypal': 'PayPal',
      'stripe': 'Kartu Kredit / Debit',
      'xendit': 'Virtual Account & E-Wallet',
      'bank_transfer': 'Transfer Bank Manual',
      'offline': 'Bayar di Sekolah',
    };
    return names[gateway] ?? gateway.toUpperCase();
  }

  // Gateway Description
  String _getGatewayDesc(String gateway) {
    final descs = {
      'paypal': 'Kartu kredit/debit internasional',
      'stripe': 'Visa, MasterCard, American Express',
      'xendit': 'BCA, BNI, Mandiri, GoPay, OVO, QRIS',
      'bank_transfer': 'Transfer langsung ke rekening sekolah',
      'offline': 'Tunai atau upload bukti transfer',
    };
    return descs[gateway] ?? 'Metode pembayaran';
  }
}
