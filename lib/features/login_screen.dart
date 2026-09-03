import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:lottie/lottie.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' as mui;

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  final userController = Get.find<UserController>();
  final FirestoreReferences _dbRefs = Get.find<FirestoreReferences>();

  final _formKey = GlobalKey<FormBuilderState>();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    // 1. Fetch Settings if missing
    // We keep this check, but we REMOVED the 'ever' listener
    // because that logic is now handled globally in GlobalWrapper.
    if (institutionSettingController.schoolSetting.value == null) {
      institutionSettingController.schoolSetting();
    }
  }

  // ===========================================================================
  // UI COMPONENTS
  // ===========================================================================

  // 1. The Compact Top-Right Button
  Widget _buildSchoolSwitcherButton(BuildContext context) {
    if (kIsWeb) return const SizedBox.shrink();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 16, right: 16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _showSchoolSwitcherBottomSheet(context),
            borderRadius: BorderRadius.circular(30),
            child: Obx(() {
              final currentId = _dbRefs.schoolId.value;
              // Find current school in history to get Logo/Code
              final currentSchool = _dbRefs.savedSchools.firstWhere((element) => element['id'] == currentId, orElse: () => {});

              final code = currentSchool['code'];
              final logoUrl = currentSchool['logo'];
              final hasLogo = logoUrl != null && logoUrl.isNotEmpty;

              return Container(
                padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.25), // Glass effect
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white.withOpacity(0.15)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Tiny Logo Avatar
                    Container(
                      width: 24,
                      height: 24,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: hasLogo ? ImageWidget(imageUrl: logoUrl) : Icon(Icons.school, size: 14, color: Theme.of(context).primaryColor),
                    ),
                    const SizedBox(width: 8),
                    // Code or "Switch"
                    Text(
                      (code != null && code.isNotEmpty) ? code : "Switch",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white70, size: 14),
                  ],
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  // 2. The Bottom Sheet List
  void _showSchoolSwitcherBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.55),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag Handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2)),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(AppHelper.translate("switch_school"), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 15),

            Flexible(
              child: Obx(() {
                final saved = _dbRefs.savedSchools;
                final currentId = _dbRefs.schoolId.value;

                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: saved.length + 1, // +1 for "Add New" button
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    // --- LAST ITEM: ADD NEW SCHOOL ---
                    if (index == saved.length) {
                      return InkWell(
                        onTap: () async {
                          Navigator.pop(context);
                          await _dbRefs.clearCurrentSchool(); // Log out to show "Set School" screen
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.5), style: BorderStyle.solid),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_circle_outline, color: Theme.of(context).primaryColor, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                AppHelper.translate("connect_another_school"),
                                style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    // --- SCHOOL LIST ITEMS ---
                    final school = saved[index];
                    final isSelected = school['id'] == currentId;
                    final logoUrl = school['logo'];
                    final hasLogo = logoUrl != null && logoUrl.isNotEmpty;

                    return Container(
                      decoration: BoxDecoration(
                        color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.08) : (isDark ? Colors.grey[900] : Colors.grey[50]),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.3) : Colors.transparent),
                      ),
                      child: ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                        onTap: () async {
                          if (!isSelected) {
                            Navigator.pop(context);
                            await _dbRefs.setSchoolId(school['id']!, school['domain'] ?? '');
                            institutionSettingController.schoolSetting(); // Reload settings
                          }
                        },
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.withOpacity(0.2)),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: hasLogo ? ImageWidget(imageUrl: logoUrl) : Icon(Icons.school, color: Theme.of(context).primaryColor, size: 20),
                        ),
                        title: Text(
                          school['name'] ?? 'Unknown',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        subtitle: (school['code'] != null && school['code']!.isNotEmpty)
                            ? Text(
                                "Code: ${school['code']}",
                                style: TextStyle(fontSize: 11, color: Colors.grey[600], fontFamily: 'Monospace'),
                              )
                            : null,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isSelected)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Icon(Icons.check_circle, color: Theme.of(context).primaryColor, size: 18),
                              ),

                            // Delete Button
                            IconButton(
                              icon: Icon(Icons.delete_outline, size: 18, color: Colors.red.withOpacity(0.7)),
                              onPressed: () => _confirmDelete(context, school),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, Map<String, dynamic> school) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppHelper.translate("remove_school_question")),
        content: Text("Are you sure you want to remove ${school['name']} from your list?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(AppHelper.translate("cancel"))),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _dbRefs.removeSchoolFromHistory(school['id']);
            },
            child: Text(AppHelper.translate("remove_label"), style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // MAIN LAYOUT
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F9FC),
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => Stack(
          children: [
            _buildMobileContent(context, isDark),
            Positioned(top: 0, right: 0, child: _buildSchoolSwitcherButton(context)),
          ],
        ),
        tabletBuilder: (context, constraints) => Stack(
          children: [
            _buildTabletContent(context, isDark),
            Positioned(top: 0, right: 0, child: _buildSchoolSwitcherButton(context)),
          ],
        ),
        // FIX: Wrapped Desktop Layout in Stack to show button on large screens/native desktop
        desktopBuilder: (context, constraints) => Stack(
          children: [
            _buildDesktopLayout(context, isDark),
            Positioned(top: 0, right: 0, child: _buildSchoolSwitcherButton(context)),
          ],
        ),
      ),
    );
  }

  // Content for Mobile
  Widget _buildMobileContent(BuildContext context, bool isDark) {
    final List<Color> gradientColors = [const Color(0xFF6A11CB), const Color(0xFF2575FC)];
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: gradientColors),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                height: 130,
                margin: const EdgeInsets.only(bottom: 10),
                child: Lottie.asset('assets/lottie/welcome.json', fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 25, offset: const Offset(0, 10), spreadRadius: -5)],
                ),
                child: _buildLoginForm(context, isDark, isMobile: true),
              ),
              const SizedBox(height: 30),
              Obx(
                () => Text(
                  institutionSettingController.schoolSetting.value?.name ?? '',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Content for Tablet
  Widget _buildTabletContent(BuildContext context, bool isDark) {
    final List<Color> gradientColors = [const Color(0xFF6A11CB), const Color(0xFF2575FC)];
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: gradientColors),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                height: 180,
                margin: const EdgeInsets.only(bottom: 24),
                child: Lottie.asset('assets/lottie/welcome.json', fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
              Container(
                width: 480,
                padding: const EdgeInsets.all(40),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 30, offset: const Offset(0, 15), spreadRadius: -2)],
                ),
                child: _buildLoginForm(context, isDark, isMobile: false),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Content for Desktop
  Widget _buildDesktopLayout(BuildContext context, bool isDark) {
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: Container(
            color: Theme.of(context).primaryColor.withOpacity(isDark ? 0.1 : 0.05),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: 400, child: Image.asset('assets/images/raster/login-image.png')),
                const SizedBox(height: 30),
                Text(
                  AppHelper.translate("empowering_education"),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                ),
                const SizedBox(height: 10),
                Text(AppHelper.translate("manage_school_ease_efficiency"), style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey)),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 4,
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 500),
              padding: const EdgeInsets.all(40),
              child: _buildLoginForm(context, isDark, isMobile: false),
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // LOGIN FORM
  // ===========================================================================

  Widget _buildLoginForm(BuildContext context, bool isDark, {required bool isMobile}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Logo
        Obx(() {
          final logo = institutionSettingController.schoolSetting.value?.logo;
          if (logo != null && logo.isNotEmpty) {
            return Center(
              child: ImageWidget(
                imageUrl: logo,
                width: 80,
                height: 80,
              ),
            );
          }
          return const SizedBox.shrink();
        }),
        const SizedBox(height: 10),

        // Welcome Text
        Text(
          AppHelper.translate("welcome_back"),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
            fontSize: isMobile ? 22 : 26,
          ),
          textAlign: isMobile ? TextAlign.left : TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          AppHelper.translate("please_sign_in_access_dashboard"),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.grey,
            fontSize: 12,
          ),
          textAlign: isMobile ? TextAlign.left : TextAlign.center,
        ),
        const SizedBox(height: 20),

        // Form
        FormBuilder(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildLabel(context, "Email Address"),
              const SizedBox(height: 8),
              FormBuilderTextField(
                name: 'email',
                keyboardType: TextInputType.emailAddress,
                validator: FormBuilderValidators.compose([
                  FormBuilderValidators.required(),
                  FormBuilderValidators.email(),
                ]),
                style: AppDecoration.inputTextStyle(context),
                decoration: _inputDecoration(context, "Enter your email", Icons.email_outlined),
              ),
              const SizedBox(height: 20),

              _buildLabel(context, "Password"),
              const SizedBox(height: 8),
              FormBuilderTextField(
                name: 'password',
                obscureText: _obscure,
                style: AppDecoration.inputTextStyle(context),
                validator: FormBuilderValidators.required(),
                decoration: _inputDecoration(context, "Enter your password", Icons.lock_outline).copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      color: Colors.grey,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Login Button
              Align(
                alignment: Alignment.topRight,
                child: Obx(
                  () => DynamicButton(
                    isLoading: userController.isLoading.value,
                    onTap: () async {
                      if (_formKey.currentState?.saveAndValidate() ?? false) {
                        final values = _formKey.currentState!.value;
                        await userController.login(context: context, email: values['email'], password: values['password']);
                      }
                    },
                    builder: (isHovered) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
                        child: Text(
                          AppHelper.translate('sign_in').toTitleCase(),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, color: Colors.white),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLabel(BuildContext context, String text) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: Theme.of(context).textTheme.bodyLarge?.color?.withOpacity(0.7),
      ),
    );
  }

  mui.InputDecoration _inputDecoration(BuildContext context, String hint, IconData icon) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white12 : Colors.black12;

    return mui.InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: Colors.grey),
      prefixIcon: Icon(icon, size: 20, color: Colors.grey),
      filled: true,
      fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.withOpacity(0.05),
      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
      enabledBorder: mui.OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: mui.OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Theme.of(context).primaryColor, width: 1.5),
      ),
      errorBorder: mui.OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1),
      ),
      focusedErrorBorder: mui.OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }
}
