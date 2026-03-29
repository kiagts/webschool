import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import '../controllers/user_account_controller.dart';

class UserAccountScreen extends StatefulWidget {
  const UserAccountScreen({super.key});

  @override
  State<UserAccountScreen> createState() => _UserAccountScreenState();
}

class _UserAccountScreenState extends State<UserAccountScreen> {
  late UserAccountController userFormController;

  @override
  void initState() {
    super.initState();
    userFormController = Get.put(UserAccountController());
  }

  @override
  void dispose() {
    Get.delete<UserAccountController>();
    super.dispose();
  }

  String? _validateRequired(String? value) {
    if (value == null || value.trim().isEmpty) {
      return AppHelper.translate('required');
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final primaryColor = theme.primaryColor;
    final scaffoldBg = theme.scaffoldBackgroundColor;
    final surfaceColor = isDark ? const Color(0xFF262837) : Colors.white;
    final headerTextColor = isDark ? Colors.white : Colors.black87;

    return Obx(
      () => Stack(
        children: [
          Scaffold(
            backgroundColor: scaffoldBg,
            appBar: AppBar(
              backgroundColor: scaffoldBg,
              elevation: 0,
              scrolledUnderElevation: 0,
              leading: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Remix.arrow_left_s_line, size: 28, color: headerTextColor),
              ),
              title: Text(
                AppHelper.translate('edit_profile').toTitleCase(),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: headerTextColor,
                ),
              ),
              centerTitle: false,
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // --- Profile Header Card ---
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                              blurRadius: 20,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            _buildAvatarSection(context),
                            const SizedBox(width: 24),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    userFormController.nameController.text.isEmpty ? "User Name" : userFormController.nameController.text,
                                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: headerTextColor),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    userFormController.emailController.text,
                                    style: TextStyle(
                                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // --- Personal Info Form ---
                      Form(
                        key: userFormController.formKey,
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                                blurRadius: 20,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionTitle(context, "Personal Information"),
                              const SizedBox(height: 24),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  bool isWide = constraints.maxWidth > 600;
                                  return Column(
                                    children: [
                                      Flex(
                                        direction: isWide ? Axis.horizontal : Axis.vertical,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            flex: isWide ? 1 : 0,
                                            child: _buildModernTextField(
                                              context,
                                              controller: userFormController.nameController,
                                              label: AppHelper.translate('name'),
                                              hint: "John Doe",
                                              validator: _validateRequired,
                                              prefixIcon: Remix.user_line,
                                            ),
                                          ),
                                          SizedBox(width: isWide ? 20 : 0, height: isWide ? 0 : 20),
                                          Expanded(
                                            flex: isWide ? 1 : 0,
                                            child: _buildModernTextField(
                                              context,
                                              controller: userFormController.phoneController,
                                              label: AppHelper.translate('phone'),
                                              prefixIcon: Remix.phone_line,
                                              keyboardType: TextInputType.phone,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 20),
                                      Flex(
                                        direction: isWide ? Axis.horizontal : Axis.vertical,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            flex: isWide ? 1 : 0,
                                            child: _buildGenderSelector(context),
                                          ),
                                          SizedBox(width: isWide ? 20 : 0, height: isWide ? 0 : 20),
                                          Expanded(
                                            flex: isWide ? 1 : 0,
                                            child: _buildDateSelector(context),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 20),
                                      _buildModernTextField(
                                        context,
                                        controller: userFormController.emailController,
                                        label: AppHelper.translate('email'),
                                        readOnly: true,
                                        prefixIcon: Remix.mail_line,
                                      ),
                                      const SizedBox(height: 20),
                                      _buildModernTextField(
                                        context,
                                        controller: userFormController.addressController,
                                        label: AppHelper.translate('address'),
                                        prefixIcon: Remix.map_pin_line,
                                      ),
                                      const SizedBox(height: 20),
                                      _buildModernTextField(
                                        context,
                                        controller: userFormController.descriptionController,
                                        label: AppHelper.translate('bio'),
                                        maxLines: 4,
                                      ),
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 30),
                              DynamicButton(
                                isLoading: userFormController.isLoading.value,
                                onTap: () => userFormController.save(context: context),
                                builder: (isHovered) => Text(
                                  AppHelper.translate('save_changes').toTitleCase(),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Colors.white),
                                ),
                                backgroundColor: primaryColor,
                                hoverColor: primaryColor.withOpacity(0.9),
                                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // --- Security (Change Password) Card ---
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                              blurRadius: 20,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildSectionTitle(context, "Security"),
                            const SizedBox(height: 24),
                            _buildModernTextField(
                              context,
                              controller: userFormController.newPasswordController,
                              label: "New Password",
                              hint: "Enter new password",
                              isPassword: true,
                              prefixIcon: Remix.lock_password_line,
                            ),
                            const SizedBox(height: 20),
                            _buildModernTextField(
                              context,
                              controller: userFormController.confirmPasswordController,
                              label: "Confirm Password",
                              hint: "Re-enter new password",
                              isPassword: true,
                              prefixIcon: Remix.lock_password_line,
                            ),
                            const SizedBox(height: 30),
                            DynamicButton(
                              isLoading: userFormController.isUpdatingPassword.value,
                              onTap: () => userFormController.updatePassword(context: context),
                              builder: (isHovered) => const Text(
                                "Update Password",
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Colors.white),
                              ),
                              backgroundColor: Colors.redAccent, // Different color to signify sensitive action
                              hoverColor: Colors.redAccent.withOpacity(0.9),
                              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // --- Loading Overlay ---
          if (userFormController.isLoading.value) _buildLoadingOverlay(context),
        ],
      ),
    );
  }

  // --- Helpers ---

  Widget _buildLoadingOverlay(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Colors.black.withOpacity(0.5),
      body: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 32),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF262837) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 20, offset: Offset(0, 10))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Theme.of(context).primaryColor),
              const SizedBox(height: 16),
              Text(
                "Processing...",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      title,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: isDark ? Colors.white : Colors.black87,
      ),
    );
  }

  Widget _buildAvatarSection(BuildContext context) {
    return Stack(
      children: [
        ImageFieldWidget(
          onTap: _showImagePicker,
          imageUrl: userFormController.imageUrl.value,
          fileImage: userFormController.fileImage.value,
          width: 80,
          height: 80,
          borderRadius: 80,
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: GestureDetector(
            onTap: _showImagePicker,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor,
                shape: BoxShape.circle,
                border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
              ),
              child: const Icon(Remix.camera_line, color: Colors.white, size: 16),
            ),
          ),
        ),
      ],
    );
  }

  void _showImagePicker() {
    AppModal.show(
      context: context,
      builder: (ctx) => ImagePickerSheet(
        cameraTap: () async {
          Navigator.pop(ctx);
          var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
          if (getImage != null) userFormController.fileImage.value = getImage;
        },
        galleryTap: () async {
          Navigator.pop(ctx);
          var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
          if (getImage != null) userFormController.fileImage.value = getImage;
        },
      ),
      alignment: Alignment.bottomCenter,
    );
  }

  Widget _buildModernTextField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    String? hint,
    IconData? prefixIcon,
    bool readOnly = false,
    bool isPassword = false, // Added support for password fields
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final fillColor = isDark ? const Color(0xFF1A1C28) : const Color(0xFFF5F7FA);
    final borderColor = isDark ? const Color(0xFF35384B) : Colors.transparent;
    final textColor = isDark ? Colors.white : Colors.black87;
    final hintColor = isDark ? Colors.grey.shade500 : Colors.grey[400];
    final labelColor = isDark ? Colors.grey.shade400 : Colors.grey[600];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toTitleCase(),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 8),
        // Use Obx only if it is a password field to toggle visibility
        isPassword
            ? Obx(
                () => _textFieldWidget(
                  controller: controller,
                  readOnly: readOnly,
                  maxLines: 1, // Passwords must be single line
                  keyboardType: keyboardType,
                  validator: validator,
                  textColor: textColor,
                  hintColor: hintColor!,
                  fillColor: fillColor,
                  labelColor: labelColor!,
                  borderColor: borderColor,
                  theme: theme,
                  isDark: isDark,
                  hint: hint,
                  prefixIcon: prefixIcon,
                  obscureText: !userFormController.isPasswordVisible.value,
                  suffixIcon: IconButton(
                    icon: Icon(
                      userFormController.isPasswordVisible.value ? Remix.eye_line : Remix.eye_off_line,
                      color: labelColor,
                    ),
                    onPressed: () => userFormController.isPasswordVisible.toggle(),
                  ),
                ),
              )
            : _textFieldWidget(
                controller: controller,
                readOnly: readOnly,
                maxLines: maxLines,
                keyboardType: keyboardType,
                validator: validator,
                textColor: textColor,
                hintColor: hintColor!,
                fillColor: fillColor,
                labelColor: labelColor!,
                borderColor: borderColor,
                theme: theme,
                isDark: isDark,
                hint: hint,
                prefixIcon: prefixIcon,
                obscureText: false,
              ),
      ],
    );
  }

  // Refactored actual Text Form Field for reusability
  Widget _textFieldWidget({
    required TextEditingController controller,
    required bool readOnly,
    required int maxLines,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    required Color textColor,
    required Color hintColor,
    required Color fillColor,
    required Color labelColor,
    required Color borderColor,
    required ThemeData theme,
    required bool isDark,
    String? hint,
    IconData? prefixIcon,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      readOnly: readOnly,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      obscureText: obscureText,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: readOnly ? (isDark ? Colors.grey : Colors.grey[600]) : textColor,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: hintColor, fontSize: 13),
        filled: true,
        fillColor: fillColor,
        prefixIcon: prefixIcon != null ? Icon(prefixIcon, color: readOnly ? Colors.grey : labelColor, size: 20) : null,
        suffixIcon: suffixIcon,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.primaryColor, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1),
        ),
      ),
    );
  }

  Widget _buildGenderSelector(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final fillColor = isDark ? const Color(0xFF1A1C28) : const Color(0xFFF5F7FA);
    final borderColor = isDark ? const Color(0xFF35384B) : Colors.transparent;
    final textColor = isDark ? Colors.white : Colors.black87;
    final labelColor = isDark ? Colors.grey.shade400 : Colors.grey[600];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('gender').toTitleCase(),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: labelColor),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => _showGenderBottomSheet(context),
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Obx(
                  () => Text(
                    userFormController.gender.value == null ? AppHelper.translate('select') : AppHelper.translate(userFormController.gender.value!).toTitleCase(),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: userFormController.gender.value == null ? (isDark ? Colors.grey.shade500 : Colors.grey[400]) : textColor,
                    ),
                  ),
                ),
                Icon(Remix.arrow_down_s_line, size: 18, color: labelColor),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showGenderBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF262837) : Colors.white;

    showModalBottomSheet(
      context: context,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 20),
            _buildBottomSheetOption("Male", "male", ctx),
            _buildBottomSheetOption("Female", "female", ctx),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomSheetOption(String label, String value, BuildContext ctx) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      title: Text(
        AppHelper.translate(label).toTitleCase(),
        style: TextStyle(fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87),
      ),
      onTap: () {
        userFormController.gender.value = value;
        Navigator.pop(ctx);
      },
      trailing: userFormController.gender.value == value ? Icon(Remix.check_line, color: Theme.of(context).primaryColor) : null,
    );
  }

  Widget _buildDateSelector(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final fillColor = isDark ? const Color(0xFF1A1C28) : const Color(0xFFF5F7FA);
    final borderColor = isDark ? const Color(0xFF35384B) : Colors.transparent;
    final textColor = isDark ? Colors.white : Colors.black87;
    final labelColor = isDark ? Colors.grey.shade400 : Colors.grey[600];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('birthdate').toTitleCase(),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: labelColor),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () async {
            DateTime? picked = await showDatePicker(
              context: context,
              initialDate: userFormController.birthdate.value?.toDate() ?? DateTime(2000),
              firstDate: DateTime(1900),
              lastDate: DateTime.now(),
              builder: (context, child) {
                return Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: isDark ? ColorScheme.dark(primary: Theme.of(context).primaryColor, surface: const Color(0xFF262837)) : ColorScheme.light(primary: Theme.of(context).primaryColor),
                  ),
                  child: child!,
                );
              },
            );
            if (picked != null) {
              userFormController.birthdate.value = Timestamp.fromDate(picked);
            }
          },
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(Remix.calendar_line, size: 18, color: labelColor),
                const SizedBox(width: 10),
                Obx(
                  () => Text(
                    userFormController.birthdate.value == null ? 'DD/MM/YYYY' : AppHelper.dateFormat(timestamp: userFormController.birthdate.value, format: 'dd/MM/yyyy'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: userFormController.birthdate.value == null ? (isDark ? Colors.grey.shade500 : Colors.grey[400]) : textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
