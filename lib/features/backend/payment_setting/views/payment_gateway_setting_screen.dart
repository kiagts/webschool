// payment_gateway_setting_screen.dart
import 'package:material_ui/material_ui.dart';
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

  // ── Soft colour palette ─────────────────────────────────────────────────
  static const Color _paypalColor = Color(0xFF5B8DEF);
  static const Color _stripeColor = Color(0xFF8B5CF6);
  static const Color _xenditColor = Color(0xFF64748B);
  static const Color _paystackColor = Color(0xFF14B8A6);
  static const Color _midtransColor = Color(0xFF38BDF8);
  static const Color _bankColor = Color(0xFFF6C23E);
  static const Color _offlineColor = Color(0xFF23C16B);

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
      mobileBuilder: (_, __) => _buildBody(isDesktop: false),
      desktopBuilder: (_, __) => _buildBody(isDesktop: true),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // BODY
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildBody({required bool isDesktop}) {
    final double hPad = isDesktop ? 28 : 16;
    final double vPad = isDesktop ? 28 : 16;

    return Obx(
      () => controller.isLoading.value
          ? const Center(child: LoadingAnimationWidget())
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(hPad, vPad, hPad, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Info banner (mobile only) ─────────────────────────────
                  if (!isDesktop) ...[
                    _InfoBanner(
                      icon: Remix.shield_check_line,
                      color: _paypalColor,
                      message: AppHelper.translate("enable_gateways_accept_payments"),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Gateway cards ──────────────────────────────────────────
                  _GatewayCard(
                    title: 'PayPal',
                    subtitle: AppHelper.translate("global_online_payments"),
                    icon: Remix.paypal_fill,
                    accentColor: _paypalColor,
                    isEnabled: controller.paypalEnabled,
                    isTestMode: controller.paypalSandbox,
                    isDesktop: isDesktop,
                    children: [
                      _field(AppHelper.translate("client_id"), controller.paypalClientIdController),
                      _field('Secret Key', controller.paypalSecretController, obscure: true),
                    ],
                  ),

                  _GatewayCard(
                    title: 'Stripe',
                    subtitle: 'Unified payment infrastructure',
                    icon: Remix.bank_card_fill,
                    accentColor: _stripeColor,
                    isEnabled: controller.stripeEnabled,
                    isTestMode: controller.stripeTestMode,
                    isDesktop: isDesktop,
                    children: [
                      _field('Publishable Key', controller.stripePublishableKeyController),
                      _field('Secret Key', controller.stripeSecretKeyController, obscure: true),
                      _field('Webhook Secret', controller.stripeWebhookSecretController, obscure: true, hint: 'Optional'),
                    ],
                  ),

                  _GatewayCard(
                    title: 'Xendit',
                    subtitle: 'Southeast Asia payments',
                    icon: Remix.exchange_dollar_fill,
                    accentColor: _xenditColor,
                    isEnabled: controller.xenditEnabled,
                    isTestMode: controller.xenditTestMode,
                    isDesktop: isDesktop,
                    children: [
                      _field('Secret Key', controller.xenditSecretKeyController, obscure: true),
                      _field('Webhook Token', controller.xenditWebhookTokenController, obscure: true, hint: 'Validation Token for Callback'),
                    ],
                  ),

                  _GatewayCard(
                    title: 'Paystack',
                    subtitle: AppHelper.translate("africa_first_payment_platform"),
                    icon: Remix.secure_payment_fill,
                    accentColor: _paystackColor,
                    isEnabled: controller.paystackEnabled,
                    isTestMode: controller.paystackTestMode,
                    isDesktop: isDesktop,
                    children: [
                      _field('Public Key', controller.paystackPublicKeyController),
                      _field('Secret Key', controller.paystackSecretKeyController, obscure: true),
                    ],
                  ),

                  _GatewayCard(
                    title: 'Midtrans',
                    subtitle: 'Indonesia payment aggregator',
                    icon: Remix.shopping_bag_3_fill,
                    accentColor: _midtransColor,
                    isEnabled: controller.midtransEnabled,
                    isTestMode: controller.midtransTestMode,
                    isDesktop: isDesktop,
                    children: [
                      _field('Merchant ID', controller.midtransMerchantIdController),
                      _field(AppHelper.translate("client_key"), controller.midtransClientKeyController),
                      _field('Server Key', controller.midtransServerKeyController, obscure: true),
                    ],
                  ),

                  _GatewayCard(
                    title: AppHelper.translate("bank_transfer"),
                    subtitle: 'Virtual account & direct transfer',
                    icon: Remix.bank_fill,
                    accentColor: _bankColor,
                    isEnabled: controller.bankTransferEnabled,
                    isTestMode: null,
                    isDesktop: isDesktop,
                    customContent: _buildBankTransferContent(),
                  ),

                  _GatewayCard(
                    title: 'Offline / Manual Payment',
                    subtitle: AppHelper.translate("cash_receipt_uploads"),
                    icon: Remix.hand_coin_fill,
                    accentColor: _offlineColor,
                    isEnabled: controller.offlineEnabled,
                    isTestMode: null,
                    isDesktop: isDesktop,
                    children: [
                      _InfoBanner(
                        icon: Remix.information_line,
                        color: _offlineColor,
                        message: 'Students can pay with cash or upload a payment receipt manually.',
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),
                  _buildSaveButton(isDesktop: isDesktop),
                  const SafeArea(top: false, child: SizedBox()),
                ],
              ),
            ),
    );
  }

  // ── Compact labelled text field ─────────────────────────────────────────
  Widget _field(
    String label,
    TextEditingController ctrl, {
    bool obscure = false,
    String? hint,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: theme.disabledColor,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: ctrl,
            obscureText: obscure,
            style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurface),
            decoration: AppDecoration.customInputDecoration(context, hintText: hint ?? 'Enter $label').copyWith(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              filled: true,
              fillColor: theme.scaffoldBackgroundColor.withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }

  // ── Bank transfer content ───────────────────────────────────────────────
  Widget _buildBankTransferContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Reactive account list
        Obx(
          () => Column(
            children: controller.bankAccounts.asMap().entries.map((entry) {
              final idx = entry.key;
              final codeCtrl = controller.bankControllers[idx]!['code']!;
              final numCtrl = controller.bankControllers[idx]!['number']!;
              final holderCtrl = controller.bankControllers[idx]!['holder']!;

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _bankColor.withOpacity(0.04),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _bankColor.withOpacity(0.15)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Account badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _bankColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Account #${idx + 1}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              color: _bankColor.withOpacity(0.85).withRed((_bankColor.red * 0.8).round()),
                            ),
                          ),
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: () => controller.removeBankAccount(idx),
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.all(4.0),
                            child: Icon(
                              Remix.delete_bin_line,
                              color: Colors.redAccent.withOpacity(0.7),
                              size: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _field(AppHelper.translate("bank_code"), codeCtrl, hint: 'e.g. BCA, MANDIRI'),
                    _field(AppHelper.translate("account_number_label"), numCtrl),
                    _field('Holder Name', holderCtrl),
                  ],
                ),
              );
            }).toList(),
          ),
        ),

        // Add bank account button
        InkWell(
          onTap: controller.addBankAccount,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            decoration: BoxDecoration(
              color: _bankColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _bankColor.withOpacity(0.2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.add_line, size: 14, color: _bankColor),
                const SizedBox(width: 6),
                Text(
                  AppHelper.translate("add_bank_account"),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _bankColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Save button — right-aligned on desktop, full-width on mobile ─────────
  Widget _buildSaveButton({required bool isDesktop}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isDesktop ? 0 : 20),
      child: Align(
        alignment: isDesktop ? Alignment.centerRight : Alignment.center,
        child: Obx(
          () => SizedBox(
            width: isDesktop ? null : double.infinity,
            child: DynamicButton(
              isLoading: controller.isSaving.value,
              onTap: controller.save,
              borderRadius: BorderRadius.circular(12),
              builder: (_) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  AppHelper.translate('save').toTitleCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// GATEWAY CARD
//
// Design signature: a 2 px top accent line that appears (and fades in) when
// the gateway is enabled. Keeps state visible at a glance without clutter.
// ═══════════════════════════════════════════════════════════════════════════════
class _GatewayCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final RxBool isEnabled;
  final RxBool? isTestMode;
  final List<Widget>? children;
  final Widget? customContent;
  final bool isDesktop;

  const _GatewayCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.isEnabled,
    required this.isDesktop,
    this.isTestMode,
    this.children,
    this.customContent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final double hPad = isDesktop ? 18 : 14;
    final double vPad = isDesktop ? 14 : 12;

    return Obx(() {
      final enabled = isEnabled.value;

      return Container(
        margin: EdgeInsets.only(bottom: isDesktop ? 14 : 10),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: enabled ? accentColor.withOpacity(0.16) : theme.dividerColor.withOpacity(0.08),
          ),
          boxShadow: [
            BoxShadow(
              color: enabled ? accentColor.withOpacity(0.04) : Colors.black.withOpacity(0.015),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Top accent line ────────────────────────────────────────
              // Appears when enabled; this is the card's visual signature.
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 2.5,
                color: enabled ? accentColor.withOpacity(0.7) : Colors.transparent,
              ),

              // ── Header row ─────────────────────────────────────────────
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
                child: Row(
                  children: [
                    // Icon badge
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accentColor.withOpacity(enabled ? 0.1 : 0.05),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        icon,
                        color: enabled ? accentColor : accentColor.withOpacity(0.35),
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Title + subtitle
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: enabled ? theme.colorScheme.onSurface : theme.disabledColor,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: theme.disabledColor.withOpacity(0.65),
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Enable/disable toggle (slightly scaled down)
                    Transform.scale(
                      scale: 0.85,
                      alignment: Alignment.centerRight,
                      child: Switch.adaptive(
                        value: enabled,
                        onChanged: (v) => isEnabled.value = v,
                        activeColor: accentColor,
                      ),
                    ),
                  ],
                ),
              ),

              // ── Expandable config area ─────────────────────────────────
              AnimatedSize(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeInOut,
                child: enabled
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Divider(
                            height: 1,
                            color: accentColor.withOpacity(0.1),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(hPad, vPad, hPad, vPad),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Test / sandbox toggle
                                if (isTestMode != null) ...[
                                  _TestModeRow(isTestMode: isTestMode!),
                                  const SizedBox(height: 14),
                                ],

                                if (children != null) ...children!,
                                if (customContent != null) customContent!,
                              ],
                            ),
                          ),
                        ],
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      );
    });
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// TEST MODE ROW — compact info-box style toggle
// ═══════════════════════════════════════════════════════════════════════════════
class _TestModeRow extends StatelessWidget {
  final RxBool isTestMode;

  const _TestModeRow({required this.isTestMode});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const amber = Color(0xFFF59E0B);

    return Obx(
      () => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: amber.withOpacity(0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: amber.withOpacity(0.18)),
        ),
        child: Row(
          children: [
            Icon(Remix.flask_line, size: 13, color: amber),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate("sandbox_test_mode"),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  Text(
                    AppHelper.translate("no_real_charges_applied"),
                    style: TextStyle(fontSize: 10, color: theme.disabledColor),
                  ),
                ],
              ),
            ),
            Transform.scale(
              scale: 0.8,
              alignment: Alignment.centerRight,
              child: Switch.adaptive(
                value: isTestMode.value,
                onChanged: (v) => isTestMode.value = v,
                activeColor: amber,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// INFO BANNER — reusable soft-tinted info strip
// ═══════════════════════════════════════════════════════════════════════════════
class _InfoBanner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String message;

  const _InfoBanner({
    required this.icon,
    required this.color,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 11.5,
                color: theme.disabledColor,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
