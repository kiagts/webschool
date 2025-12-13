// screens/payment_gateway_setting_screen.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/payment_gateway_setting_controller.dart'; // for kSpacing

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
          ? const LoadingAnimationWidget()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // PayPal
                  _buildSectionHeader(
                    title: 'PayPal',
                    value: controller.paypalEnabled.value,
                    onChanged: (v) => controller.paypalEnabled.value = v ?? false,
                  ),
                  _buildGatewayCard(
                    enabled: controller.paypalEnabled,
                    testMode: controller.paypalSandbox,
                    fields: [
                      _buildField('Client ID', controller.paypalClientIdController),
                      _buildField('Secret Key', controller.paypalSecretController, obscure: true),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Stripe
                  _buildSectionHeader(
                    title: 'Stripe',
                    value: controller.stripeEnabled.value,
                    onChanged: (v) => controller.stripeEnabled.value = v ?? false,
                  ),
                  _buildGatewayCard(
                    enabled: controller.stripeEnabled,
                    testMode: controller.stripeTestMode,
                    fields: [
                      _buildField('Publishable Key', controller.stripePublishableKeyController),
                      _buildField('Secret Key', controller.stripeSecretKeyController, obscure: true),
                      _buildField('Webhook Secret (Optional)', controller.stripeWebhookSecretController, obscure: true),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Xendit
                  _buildSectionHeader(
                    title: 'Xendit',
                    value: controller.xenditEnabled.value,
                    onChanged: (v) => controller.xenditEnabled.value = v ?? false,
                  ),
                  _buildGatewayCard(
                    enabled: controller.xenditEnabled,
                    testMode: controller.xenditTestMode,
                    fields: [
                      _buildField('Secret Key', controller.xenditSecretKeyController, obscure: true),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Bank Transfer
                  _buildSectionHeader(
                    title: 'Bank Transfer / Virtual Account',
                    value: controller.bankTransferEnabled.value,
                    onChanged: (v) => controller.bankTransferEnabled.value = v ?? false,
                  ),

                  Obx(
                    () => controller.bankTransferEnabled.value
                        ? Column(
                            spacing: 20,
                            children: [
                              ...controller.bankAccounts.asMap().entries.map((entry) {
                                final idx = entry.key;

                                // SAFE: Always get from controller's persistent map
                                final codeCtrl = controller.bankControllers[idx]!['code']!;
                                final numCtrl = controller.bankControllers[idx]!['number']!;
                                final holderCtrl = controller.bankControllers[idx]!['holder']!;

                                return CustomCardWidget(
                                  child: Column(
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(child: _buildField('Bank Code (BCA, BNI, etc.)', codeCtrl)),
                                          IconButton(
                                            icon: const Icon(Remix.delete_bin_line, color: Colors.red),
                                            onPressed: () => controller.removeBankAccount(idx),
                                          ),
                                        ],
                                      ),
                                      _buildField('Account Number', numCtrl),
                                      _buildField('Account Holder Name', holderCtrl),
                                    ],
                                  ),
                                );
                              }),
                              TextButton.icon(
                                onPressed: controller.addBankAccount,
                                icon: const Icon(Remix.add_line),
                                label: const Text('Add Bank Account'),
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),

                  const SizedBox(height: 20),

                  // Offline Payment
                  _buildSectionHeader(
                    title: 'Offline / Manual Payment',
                    value: controller.offlineEnabled.value,
                    onChanged: (v) => controller.offlineEnabled.value = v ?? false,
                  ),

                  const SizedBox(height: 40),

                  // Save Button
                  Align(
                    alignment: Alignment.centerRight,
                    child: Obx(
                      () => DynamicButton(
                        isLoading: controller.isSaving.value,
                        onTap: controller.save,
                        builder: (_) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Remix.save_line, color: Colors.white),
                            const SizedBox(width: 8),
                            Text(
                              AppHelper.translate('save').toTitleCase(),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SafeArea(top: false, child: SizedBox()),
                ],
              ),
            ),
    );
  }

  // NEW: Clean section header with checkbox on the right
  Widget _buildSectionHeader({
    required String title,
    required bool value,
    required ValueChanged<bool?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: kSpacing),
          Checkbox(
            value: value,
            onChanged: onChanged,
            activeColor: Theme.of(context).primaryColor,
          ),
        ],
      ),
    );
  }

  // Gateway card (now only shows fields + test mode)
  Widget _buildGatewayCard({
    required RxBool enabled,
    required RxBool testMode,
    required List<Widget> fields,
  }) {
    return Obx(
      () => enabled.value
          ? CustomCardWidget(
              child: Column(
                children: [
                  // Test/Sandbox Mode
                  CheckboxListTile(
                    title: Text('Test / Sandbox Mode', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14)),
                    value: testMode.value,
                    onChanged: (v) => testMode.value = v ?? true,
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                  // Fields
                  ...fields,
                ],
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _buildField(String label, TextEditingController ctrl, {bool obscure = false}) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: TextField(
        controller: ctrl,
        obscureText: obscure,
        decoration: AppDecoration.customInputDecoration(
          context,
          labelText: label,
          hintText: label,
        ),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}
