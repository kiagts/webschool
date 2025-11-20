// screens/payment_gateway_setting_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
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
  late PaymentGatewaySettingController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(PaymentGatewaySettingController(context: context));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<PaymentGatewaySettingController>();
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (_, __) => mobileView(),
      desktopBuilder: (_, __) => desktopView(),
    );
  }

  Widget mobileView() => Obx(
    () => controller.firstLoading.value
        ? LoadingAnimationWidget()
        : SingleChildScrollView(
            padding: EdgeInsets.all(kSpacing),
            child: form(),
          ),
  );

  Widget desktopView() => Obx(() => controller.firstLoading.value ? LoadingAnimationWidget() : SingleChildScrollView(padding: EdgeInsets.all(kSpacing * 2), child: form()));

  Widget form() => Obx(
    () => FormBuilder(
      key: controller.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('PayPal'),
          _buildGatewayCard(
            enabled: controller.paypalEnabled,
            testMode: controller.paypalSandbox,
            children: [
              _buildTextField('paypal_client_id', controller.paypalClientIdController, 'Client ID'),
              _buildTextField('paypal_secret', controller.paypalSecretController, 'Secret', obscure: true),
            ],
          ),

          SizedBox(height: 24),
          _buildSectionTitle('Stripe'),
          _buildGatewayCard(
            enabled: controller.stripeEnabled,
            testMode: controller.stripeTestMode,
            children: [
              _buildTextField('stripe_publishable_key', controller.stripePublishableKeyController, 'Publishable Key'),
              _buildTextField('stripe_secret_key', controller.stripeSecretKeyController, 'Secret Key', obscure: true),
              _buildTextField('stripe_webhook_secret', controller.stripeWebhookSecretController, 'Webhook Secret (Optional)', obscure: true),
            ],
          ),

          SizedBox(height: 24),
          _buildSectionTitle('Xendit'),
          _buildGatewayCard(
            enabled: controller.xenditEnabled,
            testMode: controller.xenditTestMode,
            children: [
              _buildTextField('xendit_secret_key', controller.xenditSecretKeyController, 'Secret Key', obscure: true),
            ],
          ),

          SizedBox(height: 24),
          _buildSectionTitle('Bank Transfer / Virtual Account'),
          _buildSwitchTile('Bank Transfer Enabled', controller.bankTransferEnabled),
          if (controller.bankTransferEnabled.value) ...[
            SizedBox(height: 12),
            ...controller.bankAccounts.asMap().entries.map((entry) {
              int idx = entry.key;
              var account = entry.value;
              return CustomCardWidget(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _buildTextField('bank_code_$idx', TextEditingController(text: account.bankCode), 'Bank Code (BCA, BNI, etc.)')),
                        SizedBox(width: 8),
                        IconButton(
                          onPressed: () => controller.removeBankAccount(idx),
                          icon: Icon(Remix.delete_bin_line, color: Colors.red),
                        ),
                      ],
                    ),
                    _buildTextField('account_number_$idx', TextEditingController(text: account.accountNumber), 'Account Number'),
                    _buildTextField('account_holder_$idx', TextEditingController(text: account.accountHolderName), 'Account Holder Name'),
                  ],
                ),
              );
            }),
            TextButton.icon(
              onPressed: controller.addBankAccount,
              icon: Icon(Remix.add_line),
              label: Text('Add Bank Account'),
            ),
          ],

          SizedBox(height: 24),
          _buildSectionTitle('Offline / Manual Payment'),
          _buildSwitchTile('Offline Payment Enabled', controller.offlineEnabled),

          SizedBox(height: 40),
          Align(
            alignment: Alignment.centerRight,
            child: DynamicButton(
              isLoading: controller.isSaving.value,
              onTap: controller.save,
              builder: (_) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.save_line, color: Colors.white),
                  SizedBox(width: 8),
                  Text(
                    AppHelper.translate('save').toTitleCase(),
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          if (!ResponsiveBuilder.isDesktop(context)) SafeArea(top: false, child: SizedBox()),
        ],
      ),
    ),
  );

  Widget _buildSectionTitle(String title) => Padding(
    padding: EdgeInsets.symmetric(vertical: 12),
    child: Text(title.toUpperCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 18)),
  );

  Widget _buildGatewayCard({required RxBool enabled, required RxBool testMode, required List<Widget> children}) {
    return CustomCardWidget(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: FormBuilderCheckbox(
                  name: '${enabled.hashCode}_enabled',
                  title: Text('Enable this gateway', style: TextStyle(fontWeight: FontWeight.w600)),
                  initialValue: enabled.value,
                  onChanged: (val) => enabled.value = val ?? false,
                ),
              ),
              if (enabled.value)
                Expanded(
                  child: FormBuilderCheckbox(
                    name: '${testMode.hashCode}_test',
                    title: Text('Test/Sandbox Mode'),
                    initialValue: testMode.value,
                    onChanged: (val) => testMode.value = val ?? true,
                  ),
                ),
            ],
          ),
          if (enabled.value) ...[
            SizedBox(height: 16),
            ...children,
          ],
        ],
      ),
    );
  }

  Widget _buildSwitchTile(String title, RxBool value) {
    return SwitchListTile(
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w600)),
      value: value.value,
      onChanged: (val) => value.value = val,
    );
  }

  Widget _buildTextField(String name, TextEditingController ctrl, String label, {bool obscure = false}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: FormBuilderTextField(
        name: name,
        controller: ctrl,
        obscureText: obscure,
        decoration: AppDecoration.customInputDecoration(
          context,
          labelText: label,
          hintText: label,
        ),
        validator: controller.paypalEnabled.value || controller.stripeEnabled.value || controller.xenditEnabled.value ? FormBuilderValidators.required() : null,
      ),
    );
  }
}
