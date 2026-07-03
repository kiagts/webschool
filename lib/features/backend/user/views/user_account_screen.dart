import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/models/user/user_face_model.dart';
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
    final surfaceColor = isDark ? const Color(0xFF1E1F29) : Colors.white;
    final headerTextColor = isDark ? Colors.white : Colors.black87;

    // Shadow sangat tipis untuk kesan flat/modern
    final cardShadow = [
      BoxShadow(
        color: Colors.black.withOpacity(isDark ? 0.15 : 0.02),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ];

    return Obx(
      () => Stack(
        children: [
          Scaffold(
            backgroundColor: scaffoldBg,
            appBar: AppBar(
              backgroundColor: scaffoldBg,
              elevation: 0,
              scrolledUnderElevation: 0,
              toolbarHeight: 56,
              leading: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Remix.arrow_left_s_line, size: 24, color: headerTextColor),
              ),
              title: Text(
                AppHelper.translate('edit_profile').toTitleCase(),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: headerTextColor,
                ),
              ),
              centerTitle: true,
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    children: [
                      // --- Profile Header Card ---
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: cardShadow,
                        ),
                        child: Row(
                          children: [
                            _buildAvatarSection(context),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    userFormController.nameController.text.isEmpty ? "User Name" : userFormController.nameController.text,
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: headerTextColor),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    userFormController.emailController.text,
                                    style: TextStyle(
                                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // --- Personal Info Form ---
                      Form(
                        key: userFormController.formKey,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: cardShadow,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionTitle(context, "Personal Information"),
                              const SizedBox(height: 16),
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
                                              readOnly: true,
                                              label: AppHelper.translate('name'),
                                              hint: "John Doe",
                                              validator: _validateRequired,
                                              prefixIcon: Remix.user_line,
                                            ),
                                          ),
                                          SizedBox(width: isWide ? 12 : 0, height: isWide ? 0 : 12),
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
                                      const SizedBox(height: 12),
                                      Flex(
                                        direction: isWide ? Axis.horizontal : Axis.vertical,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            flex: isWide ? 1 : 0,
                                            child: _buildGenderSelector(context),
                                          ),
                                          SizedBox(width: isWide ? 12 : 0, height: isWide ? 0 : 12),
                                          Expanded(
                                            flex: isWide ? 1 : 0,
                                            child: _buildDateSelector(context),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      _buildModernTextField(
                                        context,
                                        controller: userFormController.emailController,
                                        label: AppHelper.translate('email'),
                                        readOnly: true,
                                        prefixIcon: Remix.mail_line,
                                      ),
                                      const SizedBox(height: 12),
                                      _buildModernTextField(
                                        context,
                                        controller: userFormController.addressController,
                                        label: AppHelper.translate('address'),
                                        prefixIcon: Remix.map_pin_line,
                                      ),
                                      const SizedBox(height: 12),
                                      _buildModernTextField(
                                        context,
                                        controller: userFormController.descriptionController,
                                        label: AppHelper.translate('bio'),
                                        maxLines: 2,
                                      ),
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 20),

                              _buildResponsiveAction(
                                context,
                                isLoading: userFormController.isLoading.value,
                                onTap: () => userFormController.save(context: context),
                                backgroundColor: primaryColor,
                                hoverColor: primaryColor.withOpacity(0.9),
                                child: Text(
                                  AppHelper.translate('save_changes').toTitleCase(),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // --- Security (Change Password) Card ---
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: cardShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildSectionTitle(context, "Security"),
                            const SizedBox(height: 16),
                            _buildModernTextField(
                              context,
                              controller: userFormController.newPasswordController,
                              label: "New Password",
                              hint: "Enter new password",
                              isPassword: true,
                              prefixIcon: Remix.lock_password_line,
                            ),
                            const SizedBox(height: 12),
                            _buildModernTextField(
                              context,
                              controller: userFormController.confirmPasswordController,
                              label: "Confirm Password",
                              hint: "Re-enter new password",
                              isPassword: true,
                              prefixIcon: Remix.lock_password_line,
                            ),
                            const SizedBox(height: 20),

                            _buildResponsiveAction(
                              context,
                              isLoading: userFormController.isUpdatingPassword.value,
                              onTap: () => userFormController.updatePassword(context: context),
                              backgroundColor: Colors.redAccent,
                              hoverColor: Colors.redAccent.withOpacity(0.9),
                              child: const Text(
                                "Update Password",
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // --- 🔹 Biometric Security (Face Recognition) Card ---
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: cardShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildSectionTitle(context, "Biometric Authentication"),
                            const SizedBox(height: 4),
                            Text(
                              "Data wajah digunakan untuk absensi mandiri dan akses cepat.",
                              style: TextStyle(
                                color: isDark ? Colors.grey.shade400 : Colors.grey[500],
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 16),

                            Obx(() {
                              final faceData = userFormController.userFaceData.value;
                              final bool isConfirmed = faceData?.status == FaceStatus.confirmed;
                              final bool hasFaceData = faceData != null && faceData.embedding != null;

                              if (userFormController.isUploadingFace.value) {
                                return SizedBox(
                                  height: 200,
                                  child: LoadingAnimationWidget(),
                                );
                              }

                              if (userFormController.faceLoaded.value == false) {
                                return SizedBox(
                                  height: 200,
                                  width: double.infinity,
                                  child: Center(
                                    child: Text('Error load face data'),
                                  ),
                                );
                              }

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (faceData != null && faceData.faceImageUrl != null) ...[
                                    Row(
                                      children: [
                                        Container(
                                          width: 60,
                                          height: 60,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(color: theme.primaryColor.withOpacity(0.3), width: 1.5),
                                            image: DecorationImage(
                                              image: NetworkImage(faceData.faceImageUrl!),
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),

                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                "Status Wajah",
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade500,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              _buildStatusBadge(faceData.status),

                                              if (isConfirmed) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  "Dikonfirmasi Admin. Tidak dapat diubah.",
                                                  style: TextStyle(fontSize: 11, color: Colors.green.shade600, fontWeight: FontWeight.w500),
                                                ),
                                              ] else if (faceData.status == FaceStatus.rejected) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  "Pendaftaran ditolak. Silakan rekam ulang wajah Anda.",
                                                  style: TextStyle(fontSize: 11, color: Colors.redAccent, fontWeight: FontWeight.w500),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                  ],

                                  // 1. TOMBOL REGISTRASI (UTAMA)
                                  if (!isConfirmed)
                                    _buildResponsiveAction(
                                      context,
                                      isLoading: userFormController.isUploadingFace.value,
                                      onTap: () => userFormController.registerFace(context),
                                      backgroundColor: primaryColor,
                                      hoverColor: primaryColor.withOpacity(0.9),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const Icon(Remix.focus_3_line, color: Colors.white, size: 16),
                                          const SizedBox(width: 6),
                                          Text(
                                            faceData == null ? "Rekam Wajah Sekarang" : "Perbarui Wajah",
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                                          ),
                                        ],
                                      ),
                                    )
                                  else
                                    _buildResponsiveAction(
                                      context,
                                      isLocked: true,
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Remix.lock_line, color: isDark ? Colors.grey.shade500 : Colors.grey.shade400, size: 16),
                                          const SizedBox(width: 6),
                                          Text(
                                            "Wajah Terkunci",
                                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.grey.shade500 : Colors.grey.shade400),
                                          ),
                                        ],
                                      ),
                                    ),

                                  // 2. 🔹 TOMBOL UJI COBA (Tampil Jika Siswa Sudah Punya Wajah)
                                  if (hasFaceData) ...[
                                    const SizedBox(height: 10),
                                    _buildResponsiveAction(
                                      context,
                                      onTap: () => userFormController.testFaceVerification(context),
                                      backgroundColor: isDark ? Colors.blueAccent.withOpacity(0.15) : Colors.blue.shade50,
                                      hoverColor: isDark ? Colors.blueAccent.withOpacity(0.25) : Colors.blue.shade100,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Remix.scan_2_line, color: isDark ? Colors.blueAccent : Colors.blue.shade700, size: 16),
                                          const SizedBox(width: 6),
                                          Text(
                                            "Uji Coba Verifikasi",
                                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.blueAccent : Colors.blue.shade700),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              );
                            }),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),

          if (userFormController.isLoading.value || userFormController.isUploadingFace.value) _buildLoadingOverlay(context),
        ],
      ),
    );
  }

  // ===========================================================================
  // 🔹 HELPER: TOMBOL 40px ULTRA-COMPACT (MOBILE FULL, DESKTOP KANAN)
  // ===========================================================================
  Widget _buildResponsiveAction(
    BuildContext context, {
    required Widget child,
    VoidCallback? onTap,
    bool isLoading = false,
    Color? backgroundColor,
    Color? hoverColor,
    bool isLocked = false,
  }) {
    final isDesktop = MediaQuery.of(context).size.width > 600;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    Widget buttonWidget;

    if (isLocked) {
      buttonWidget = Container(
        height: 40,
        width: isDesktop ? 180 : double.infinity,
        decoration: BoxDecoration(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(8),
        ),
        child: child,
      );
    } else {
      buttonWidget = SizedBox(
        height: 40,
        width: isDesktop ? 180 : double.infinity,
        child: DynamicButton(
          isLoading: isLoading,
          onTap: onTap,
          builder: (isHovered) => child,
          backgroundColor: backgroundColor ?? theme.primaryColor,
          hoverColor: hoverColor ?? theme.primaryColor.withOpacity(0.9),
          padding: EdgeInsets.zero,
          borderRadius: BorderRadius.circular(8),
        ),
      );
    }

    if (isDesktop) {
      return Align(
        alignment: Alignment.centerRight,
        child: buttonWidget,
      );
    }

    return buttonWidget;
  }

  // --- Helpers ---

  Widget _buildStatusBadge(FaceStatus status) {
    Color bgColor;
    Color textColor;
    String text;
    IconData icon;

    switch (status) {
      case FaceStatus.confirmed:
        bgColor = Colors.green.withOpacity(0.15);
        textColor = Colors.green.shade700;
        text = "Verified";
        icon = Remix.shield_check_fill;
        break;
      case FaceStatus.rejected:
        bgColor = Colors.red.withOpacity(0.15);
        textColor = Colors.red.shade700;
        text = "Rejected";
        icon = Remix.close_circle_fill;
        break;
      case FaceStatus.pending:
      default:
        bgColor = Colors.orange.withOpacity(0.15);
        textColor = Colors.orange.shade800;
        text = "Pending Review";
        icon = Remix.time_fill;
        break;
    }

    if (Theme.of(context).brightness == Brightness.dark) {
      if (status == FaceStatus.confirmed) textColor = Colors.greenAccent;
      if (status == FaceStatus.rejected) textColor = Colors.redAccent;
      if (status == FaceStatus.pending) textColor = Colors.orangeAccent;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(4)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: textColor),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(color: textColor, fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingOverlay(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Colors.black.withOpacity(0.5),
      body: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1F29) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 20, offset: Offset(0, 10))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 30,
                width: 30,
                child: CircularProgressIndicator(color: Theme.of(context).primaryColor, strokeWidth: 3),
              ),
              const SizedBox(height: 12),
              Text(
                userFormController.isUploadingFace.value ? "Mengunggah..." : "Processing...",
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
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
        fontSize: 14,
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
          width: 60,
          height: 60,
          borderRadius: 60,
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: GestureDetector(
            onTap: _showImagePicker,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor,
                shape: BoxShape.circle,
                border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
              ),
              child: const Icon(Remix.camera_line, color: Colors.white, size: 12),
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
    bool isPassword = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final fillColor = isDark ? const Color(0xFF13141B) : const Color(0xFFF7F8FA);
    final borderColor = isDark ? const Color(0xFF2C2D3A) : Colors.grey.shade200;
    final textColor = isDark ? Colors.white : Colors.black87;
    final hintColor = isDark ? Colors.grey.shade600 : Colors.grey.shade400;
    final labelColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toTitleCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 6),
        isPassword
            ? Obx(
                () => _textFieldWidget(
                  controller: controller,
                  readOnly: readOnly,
                  maxLines: 1,
                  keyboardType: keyboardType,
                  validator: validator,
                  textColor: textColor,
                  hintColor: hintColor,
                  fillColor: fillColor,
                  labelColor: labelColor,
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
                      size: 16,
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
                hintColor: hintColor,
                fillColor: fillColor,
                labelColor: labelColor,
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
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: readOnly ? (isDark ? Colors.grey : Colors.grey[600]) : textColor,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: hintColor, fontSize: 12),
        filled: true,
        fillColor: fillColor,
        prefixIcon: prefixIcon != null ? Icon(prefixIcon, color: readOnly ? Colors.grey.shade600 : labelColor, size: 16) : null,
        suffixIcon: suffixIcon,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: theme.primaryColor, width: 1),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1),
        ),
      ),
    );
  }

  Widget _buildGenderSelector(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final fillColor = isDark ? const Color(0xFF13141B) : const Color(0xFFF7F8FA);
    final borderColor = isDark ? const Color(0xFF2C2D3A) : Colors.grey.shade200;
    final textColor = isDark ? Colors.white : Colors.black87;
    final labelColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('gender').toTitleCase(),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: labelColor),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: () => _showGenderBottomSheet(context),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Obx(
                  () => Text(
                    userFormController.gender.value == null ? AppHelper.translate('select') : AppHelper.translate(userFormController.gender.value!).toTitleCase(),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: userFormController.gender.value == null ? (isDark ? Colors.grey.shade600 : Colors.grey.shade400) : textColor,
                    ),
                  ),
                ),
                Icon(Remix.arrow_down_s_line, size: 16, color: labelColor),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showGenderBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1E1F29) : Colors.white;

    showModalBottomSheet(
      context: context,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 12),
            _buildBottomSheetOption("Male", "male", ctx),
            _buildBottomSheetOption("Female", "female", ctx),
            const SizedBox(height: 16),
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
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87),
      ),
      onTap: () {
        userFormController.gender.value = value;
        Navigator.pop(ctx);
      },
      trailing: userFormController.gender.value == value ? Icon(Remix.check_line, color: Theme.of(context).primaryColor, size: 20) : null,
    );
  }

  Widget _buildDateSelector(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final fillColor = isDark ? const Color(0xFF13141B) : const Color(0xFFF7F8FA);
    final borderColor = isDark ? const Color(0xFF2C2D3A) : Colors.grey.shade200;
    final textColor = isDark ? Colors.white : Colors.black87;
    final labelColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('birthdate').toTitleCase(),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: labelColor),
        ),
        const SizedBox(height: 6),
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
                    colorScheme: isDark ? ColorScheme.dark(primary: Theme.of(context).primaryColor, surface: const Color(0xFF1E1F29)) : ColorScheme.light(primary: Theme.of(context).primaryColor, surface: Colors.white),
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
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(Remix.calendar_line, size: 16, color: labelColor),
                const SizedBox(width: 8),
                Obx(
                  () => Text(
                    userFormController.birthdate.value == null ? 'DD/MM/YYYY' : AppHelper.dateFormat(timestamp: userFormController.birthdate.value, format: 'dd/MM/yyyy'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: userFormController.birthdate.value == null ? (isDark ? Colors.grey.shade600 : Colors.grey.shade400) : textColor,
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
