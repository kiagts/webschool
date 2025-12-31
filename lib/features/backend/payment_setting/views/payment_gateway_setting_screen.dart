// screens/payment_gateway_setting_screen.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/payment_gateway_setting_controller.dart';

class PaymentGatewaySettingScreen extends StatefulWidget {
  const PaymentGatewaySettingScreen({super.key});

  @override
  State<PaymentGatewaySettingScreen> createState() => _PaymentGatewaySettingScreenState();
}

class _PaymentGatewaySettingScreenState extends State<PaymentGatewaySettingScreen> {
  late final PaymentGatewaySettingController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(PaymentGatewaySettingController(context: context));
  }

  @override
  void dispose() {
    Get.delete<PaymentGatewaySettingController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (_, __) => _buildBody(),
      desktopBuilder: (_, __) => _buildBody(),
    );
  }

  Widget _buildBody() {
    return Obx(
      () => controller.isLoading.value
          ? SizedBox(height: 200, child: const LoadingAnimationWidget())
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 30),

                  // PayPal Section
                  _GatewayCard(
                    title: 'PayPal',
                    icon: Remix.paypal_fill,
                    iconColor: Colors.blue.shade800,
                    isEnabled: controller.paypalEnabled,
                    isTestMode: controller.paypalSandbox,
                    children: [
                      _buildTextField('Client ID', controller.paypalClientIdController),
                      _buildTextField('Secret Key', controller.paypalSecretController, obscure: true),
                    ],
                  ),

                  // Stripe Section
                  _GatewayCard(
                    title: 'Stripe',
                    icon: Remix.bank_card_fill,
                    iconColor: Colors.deepPurple,
                    isEnabled: controller.stripeEnabled,
                    isTestMode: controller.stripeTestMode,
                    children: [
                      _buildTextField('Publishable Key', controller.stripePublishableKeyController),
                      _buildTextField('Secret Key', controller.stripeSecretKeyController, obscure: true),
                      _buildTextField('Webhook Secret', controller.stripeWebhookSecretController, obscure: true, hint: 'Optional'),
                    ],
                  ),

                  // Xendit Section
                  _GatewayCard(
                    title: 'Xendit',
                    icon: Remix.exchange_dollar_fill,
                    iconColor: Colors.black87,
                    isEnabled: controller.xenditEnabled,
                    isTestMode: controller.xenditTestMode,
                    children: [
                      _buildTextField('Secret Key', controller.xenditSecretKeyController, obscure: true),
                      _buildTextField('Webhook Token', controller.xenditWebhookTokenController, obscure: true, hint: 'Validation Token for Callback'),
                    ],
                  ),

                  // Paystack Section (Updated)
                  _GatewayCard(
                    title: 'Paystack',
                    icon: Remix.secure_payment_fill,
                    iconColor: Colors.teal,
                    isEnabled: controller.paystackEnabled,
                    isTestMode: controller.paystackTestMode, // <--- Linked to controller
                    children: [
                      _buildTextField('Public Key', controller.paystackPublicKeyController),
                      _buildTextField('Secret Key', controller.paystackSecretKeyController, obscure: true),
                    ],
                  ),

                  // Midtrans Section
                  _GatewayCard(
                    title: 'Midtrans',
                    icon: Remix.shopping_bag_3_fill,
                    iconColor: Colors.blue,
                    isEnabled: controller.midtransEnabled,
                    isTestMode: controller.midtransTestMode,
                    children: [
                      _buildTextField('Merchant ID', controller.midtransMerchantIdController),
                      _buildTextField('Client Key', controller.midtransClientKeyController),
                      _buildTextField('Server Key', controller.midtransServerKeyController, obscure: true),
                    ],
                  ),

                  // Bank Transfer Section
                  _GatewayCard(
                    title: 'Bank Transfer / Virtual Account',
                    icon: Remix.bank_fill,
                    iconColor: Colors.orange,
                    isEnabled: controller.bankTransferEnabled,
                    isTestMode: null,
                    customContent: _buildBankTransferContent(),
                  ),

                  // Offline Section
                  _GatewayCard(
                    title: 'Offline / Manual Payment',
                    icon: Remix.hand_coin_fill,
                    iconColor: Colors.green,
                    isEnabled: controller.offlineEnabled,
                    isTestMode: null,
                    children: const [
                      Padding(
                        padding: EdgeInsets.only(top: 8.0, bottom: 8.0),
                        child: Text(
                          "Enables cash payments or manual receipt uploads.",
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 40),
                  _buildSaveButton(),
                  const SizedBox(height: 20),
                  if (!ResponsiveBuilder.isDesktop(context)) SafeArea(child: SizedBox(), top: false),
                ],
              ),
            ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Payment Settings',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Configure payment gateways and methods for your application.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
        ),
      ],
    );
  }

  Widget _buildTextField(String label, TextEditingController ctrl, {bool obscure = false, String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600, color: Colors.grey[700]),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: ctrl,
            obscureText: obscure,
            decoration:
                AppDecoration.customInputDecoration(
                  context,
                  hintText: hint ?? 'Enter $label',
                ).copyWith(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  isDense: true,
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                ),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildBankTransferContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        ...controller.bankAccounts.asMap().entries.map((entry) {
          final idx = entry.key;
          final codeCtrl = controller.bankControllers[idx]!['code']!;
          final numCtrl = controller.bankControllers[idx]!['number']!;
          final holderCtrl = controller.bankControllers[idx]!['holder']!;

          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.withOpacity(0.2)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Account #${idx + 1}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    InkWell(
                      onTap: () => controller.removeBankAccount(idx),
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Icon(Remix.delete_bin_line, color: Colors.red[400], size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildTextField('Bank Code', codeCtrl, hint: 'e.g. BCA, MANDIRI'),
                _buildTextField('Account Number', numCtrl),
                _buildTextField('Holder Name', holderCtrl),
              ],
            ),
          );
        }),
        TextButton.icon(
          onPressed: controller.addBankAccount,
          icon: const Icon(Remix.add_circle_line),
          label: const Text('Add Bank Account'),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          ),
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    return Align(
      alignment: Alignment.topRight,
      child: Obx(
        () => DynamicButton(
          isLoading: controller.isSaving.value,
          onTap: controller.save,
          builder: (_) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Remix.save_line, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate('save').toTitleCase(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A professional, clean card widget for each gateway
class _GatewayCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final RxBool isEnabled;
  final RxBool? isTestMode;
  final List<Widget>? children;
  final Widget? customContent;

  const _GatewayCard({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.isEnabled,
    this.isTestMode,
    this.children,
    this.customContent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header Row
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: iconColor, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                Obx(
                  () => Switch.adaptive(
                    value: isEnabled.value,
                    onChanged: (v) => isEnabled.value = v,
                    activeColor: Theme.of(context).primaryColor,
                  ),
                ),
              ],
            ),
          ),

          // Expandable Content
          Obx(
            () => AnimatedCrossFade(
              firstChild: const SizedBox(width: double.infinity),
              secondChild: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Divider(height: 1, color: Theme.of(context).dividerColor),
                    const SizedBox(height: 20),

                    if (isTestMode != null) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Test / Sandbox Mode',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  'Enable this to test payments without real charges.',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: isTestMode!.value,
                            onChanged: (v) => isTestMode!.value = v,
                            activeColor: Colors.orange,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Config Fields
                    if (children != null) ...children!,
                    if (customContent != null) customContent!,
                  ],
                ),
              ),
              crossFadeState: isEnabled.value ? CrossFadeState.showSecond : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 300),
            ),
          ),
        ],
      ),
    );
  }
}
