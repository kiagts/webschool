import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key});

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnimation = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    if (_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppHelper.translate('email_sent_successfully')),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    double headerHeight = isDesktop ? 380 : 300; // Taller to accommodate the image & overlap

    return Obx(() {
      // --- RESTORED LOGIC FROM ORIGINAL CODE ---
      final contactSettings = schoolSettingController.contactPageSettings.value;

      final String headerImage = contactSettings?['header_image'] ?? 'assets/images/raster/bg-3.jpg';
      final bool isAsset = headerImage.startsWith('assets/');

      return FadeTransition(
        opacity: _fadeAnimation,
        child: Stack(
          children: [
            // --- 1. DISTINCT HEADER WITH IMAGE BACKGROUND ---
            Container(
              height: headerHeight,
              width: double.infinity,
              decoration: BoxDecoration(
                color: kPrimaryColor, // Fallback color
                image: DecorationImage(
                  image: isAsset ? AssetImage(headerImage) as ImageProvider : NetworkImage(headerImage),
                  fit: BoxFit.cover,
                ),
              ),
              child: Container(
                // Heavy overlay to ensure text readability and differentiation from Jumbotron
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      kPrimaryColor.withOpacity(0.9),
                      kPrimaryColor.withOpacity(0.75),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        AppHelper.translate('contact_us').toUpperCase(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: kSecondaryColor,
                          letterSpacing: 2.0,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppHelper.translate('get_in_touch'),
                        style: TextStyle(
                          fontSize: isDesktop ? 42 : 32,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "We'd love to hear from you.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                      const SizedBox(height: 50), // Space for overlap
                    ],
                  ),
                ),
              ),
            ),

            // --- 2. OVERLAPPING FLOATING CARD ---
            SingleChildScrollView(
              child: Column(
                children: [
                  // Push content down to overlap the header
                  SizedBox(height: headerHeight - 80),

                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? desktopContentPadding : kSpacing,
                    ),
                    child: Container(
                      padding: EdgeInsets.all(isDesktop ? 50 : 30),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 40,
                            offset: const Offset(0, 15),
                          ),
                        ],
                      ),
                      child: isDesktop ? _buildDesktopLayout() : _buildMobileLayout(),
                    ),
                  ),

                  const SizedBox(height: 100),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 3, child: _buildFormSection()),
        Container(
          width: 1,
          height: 400,
          margin: const EdgeInsets.symmetric(horizontal: 50),
          color: Colors.grey.shade200,
        ),
        Expanded(flex: 2, child: _buildInfoSection()),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return Column(
      children: [
        _buildInfoSection(),
        const SizedBox(height: 40),
        const Divider(),
        const SizedBox(height: 40),
        _buildFormSection(),
      ],
    );
  }

  Widget _buildFormSection() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('send_us_message'),
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: kTextColor),
          ),
          const SizedBox(height: 30),

          _buildModernTextField(_nameController, AppHelper.translate('name'), AppHelper.translate('name_required'), Remix.user_line),
          const SizedBox(height: 20),

          _buildModernTextField(_emailController, AppHelper.translate('email'), AppHelper.translate('enter_valid_email'), Remix.mail_line, email: true),
          const SizedBox(height: 20),

          _buildModernTextField(_messageController, AppHelper.translate('message'), AppHelper.translate('message_required'), Remix.chat_1_line, maxLines: 5),
          const SizedBox(height: 30),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _sendMessage,
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: Text(
                AppHelper.translate('send_message').toUpperCase(),
                style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoSection() {
    final setting = schoolSettingController.schoolSetting.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('contact_info'),
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: kTextColor),
        ),
        const SizedBox(height: 30),

        _buildInfoItem(Remix.phone_fill, "Phone", setting?.phone ?? ''),
        const SizedBox(height: 30),
        _buildInfoItem(Remix.mail_fill, "Email", setting?.email ?? ''),
        const SizedBox(height: 30),
        _buildInfoItem(Remix.map_pin_fill, "Address", setting?.name ?? '', subText: setting?.address),

        const SizedBox(height: 50),
        Row(
          children: [
            _buildSocialIcon(Remix.facebook_circle_fill),
            const SizedBox(width: 16),
            _buildSocialIcon(Remix.instagram_fill),
            const SizedBox(width: 16),
            _buildSocialIcon(Remix.ri_twitter_x_fill),
          ],
        ),
      ],
    );
  }

  Widget _buildModernTextField(TextEditingController controller, String label, String errorMsg, IconData icon, {bool email = false, int maxLines = 1}) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 15, color: Colors.black87),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.grey.shade600, fontSize: 13),
        alignLabelWithHint: maxLines > 1,
        filled: true,
        fillColor: const Color(0xFFF9FAFB),
        contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        prefixIcon: Icon(icon, color: Colors.grey.shade400, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: kPrimaryColor, width: 1),
        ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) return errorMsg;
        if (email && !GetUtils.isEmail(value)) return AppHelper.translate('enter_valid_email');
        return null;
      },
    );
  }

  Widget _buildInfoItem(IconData icon, String label, String text, {String? subText}) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: kPrimaryColor.withOpacity(0.08), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: kPrimaryColor, size: 22),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey.shade500),
              ),
              const SizedBox(height: 4),
              Text(
                text,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: kTextColor),
              ),
              if (subText != null && subText.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subText, style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.4)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSocialIcon(IconData icon) {
    return InkWell(
      onTap: () {},
      child: Icon(icon, color: Colors.grey.shade400, size: 28),
    );
  }
}
