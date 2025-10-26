import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/frontend/components/main_button.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../../text_style.dart';
import '../../widget/animated_dotted_line.dart';
import '../../widget/parallax_card.dart';

class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key});

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  final ValueNotifier<bool> visibility = ValueNotifier<bool>(false);
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  void setVisibility() {
    Future.delayed(const Duration(milliseconds: 300)).then((_) {
      visibility.value = true;
    });
  }

  void _sendEmail() {
    if (_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppHelper.translate('email_sent_successfully'))),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    setVisibility();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

    return Obx(
      () => schoolSettingController.contactPageSettings.value == null
          ? SizedBox(
              height: MediaQuery.of(context).size.height - 200,
              child: const LoadingAnimationWidget(),
            )
          : Column(
              children: [
                SizedBox(
                  height: ResponsiveBuilder.isDesktop(context) ? 400 : 200,
                  child: ParallaxItem(
                    height: ResponsiveBuilder.isDesktop(context) ? 800 : 400,
                    blurSigma: 0,
                    imageUrl: schoolSettingController.contactPageSettings.value?['header_image'] ?? 'assets/images/raster/bg-3.jpg',
                    isAsset: (schoolSettingController.contactPageSettings.value?['header_image'] ?? '').isEmpty,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: kSpacing / 2),
                  child: RevealDottedLine(
                    dashLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
                    dashGapLength: ResponsiveBuilder.isMobile(context) ? 5 : 10,
                    lineThickness: ResponsiveBuilder.isMobile(context) ? 2 : 3,
                    dashColor: kPrimaryColor,
                    duration: Duration(seconds: 3),
                    direction: Axis.horizontal,
                  ),
                ),
                const SizedBox(height: 60),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                  ),
                  child: ValueListenableBuilder(
                    valueListenable: visibility,
                    builder: (context, isVisible, child) {
                      return AnimatedOpacity(
                        duration: const Duration(milliseconds: 500),
                        opacity: isVisible ? 1.0 : 0.0,
                        child: AnimatedSlide(
                          duration: const Duration(milliseconds: 500),
                          offset: isVisible ? const Offset(0, 0) : const Offset(0, 0.2),
                          child: _buildContactSection(schoolSettingController),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  /// Builds the Contact Form and Info Section
  Widget _buildContactSection(InstitutionSettingController schoolSettingController) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
        mainAxisSpacing: 100,
        crossAxisSpacing: 100,
        children: [
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('send_us_message'),
                  style: bodyBold(fontSize: 24, color: textColor),
                ),
                const SizedBox(height: 16),
                _buildTextField(_nameController, AppHelper.translate('name'), AppHelper.translate('name_required')),
                const SizedBox(height: 10),
                _buildTextField(_emailController, AppHelper.translate('email'), AppHelper.translate('enter_valid_email'), email: true),
                const SizedBox(height: 10),
                _buildTextField(_messageController, AppHelper.translate('message'), AppHelper.translate('message_required'), maxLines: 4),
                const SizedBox(height: 16),
                MainButton(title: AppHelper.translate('send_message'), tapEvent: _sendEmail, color: textColor),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('contact_info'),
                style: bodyBold(fontSize: 24, color: textColor),
              ),
              const SizedBox(height: 30),
              _buildInfoRow(
                icon: Icons.phone,
                text: schoolSettingController.schoolSetting.value?.phone ?? '',
              ),
              const SizedBox(height: 20),
              _buildInfoRow(
                icon: Icons.email,
                text: schoolSettingController.schoolSetting.value?.email ?? '',
              ),
              const SizedBox(height: 20),
              _buildInfoRow(
                icon: Icons.location_on,
                text: schoolSettingController.schoolSetting.value?.name ?? '',
                text2: schoolSettingController.schoolSetting.value?.address ?? '',
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Reusable TextField Widget
  Widget _buildTextField(TextEditingController controller, String label, String errorMsg, {int maxLines = 1, bool email = false}) {
    return TextFormField(
      controller: controller,
      style: body(fontSize: 13),
      decoration: InputDecoration(
        labelStyle: body(fontSize: 14),
        hintStyle: body(fontSize: 14),
        focusColor: kPrimaryColor,
        labelText: label,
        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.grey.shade500)),
        border: OutlineInputBorder(borderSide: BorderSide(color: Colors.grey.shade500)),
        focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: kPrimaryColor)),
      ),
      keyboardType: email ? TextInputType.emailAddress : TextInputType.text,
      maxLines: maxLines,
      validator: (value) {
        if (value == null || value.isEmpty) return errorMsg;
        if (email && !value.contains('@')) return AppHelper.translate('enter_valid_email');
        return null;
      },
    );
  }

  /// Reusable Contact Info Row Widget
  Widget _buildInfoRow({required IconData icon, required String text, String? text2}) {
    return Row(
      children: [
        Container(
          width: 45,
          height: 45,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: kPrimaryColor, borderRadius: BorderRadius.circular(50)),
          child: Icon(icon, color: Colors.white, size: 26),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(text, style: bodySemiBold(fontSize: 14)),
              if (text2 != null) Text(text2, style: bodySemiBold(fontSize: 14)),
            ],
          ),
        ),
      ],
    );
  }
}
