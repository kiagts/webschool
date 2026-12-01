import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart'; // Pastikan import ini ada
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart'; // Digunakan untuk cek desktop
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
  // Tetap gunakan softAccent asli untuk warna identitas screen ini,
  // tapi terapkan pada style komponen reference.
  final Color softAccent = const Color(0xFFE56A63);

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
    // === THEME ADAPTATION VARIABLES (Bergaya StudyProgramForm) ===
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    // Adaptive colors based on theme
    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;
    final Color borderColor = isDark ? const Color(0xFF35384B) : Colors.grey.shade200;
    final Color inputBg = isDark ? scaffoldBg : const Color(0xFFF9FAFB);
    // Glow aksen lembut (menggunakan softAccent)
    final Color accentGlow = softAccent.withOpacity(isDark ? 0.05 : 0.1);

    // Widget konten utama form (agar Obx bisa diletakkan spesifik)
    Widget bodyContent() {
      return Form(
        key: userFormController.formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Avatar Section (Gaya Center) ---
            Center(child: _buildAvatarSection(context)),
            const SizedBox(height: 24),

            // --- Section 1: Personal Info ---
            _buildSectionHeader(
              context,
              title: "Personal Information",
              subtitle: "Update your basic profile details.",
              icon: Remix.user_smile_line,
              textMain: textMain,
              textSub: textSub,
            ),
            const SizedBox(height: 24),

            _buildModernTextField(
              context,
              controller: userFormController.nameController,
              readOnly: true, // Nama dikunci di model asli
              label: AppHelper.translate('name'),
              hint: "e.g., John Doe",
              validator: _validateRequired,
              inputBg: inputBg,
              textSub: textSub,
            ),
            const SizedBox(height: 16),

            // Responsive Phone & Email (seperti Teacher/Year di ref)
            _buildResponsiveRow(
              isDesktop,
              child1: _buildModernTextField(
                context,
                controller: userFormController.phoneController,
                label: AppHelper.translate('phone'),
                hint: "e.g., 08123456xxx",
                keyboardType: TextInputType.phone,
                inputBg: inputBg,
                textSub: textSub,
              ),
              child2: _buildModernTextField(
                context,
                controller: userFormController.emailController,
                label: AppHelper.translate('email'),
                hint: "e.g., mail@domain.com",
                readOnly: true, // Email dikunci di model asli
                keyboardType: TextInputType.emailAddress,
                inputBg: inputBg,
                textSub: textSub,
              ),
            ),
            const SizedBox(height: 16),

            // Responsive Gender & Date
            _buildResponsiveRow(
              isDesktop,
              child1: _buildGenderSelector(context, inputBg, borderColor, textMain, textSub),
              child2: _buildDateSelector(context, inputBg, borderColor, textMain, textSub, isDark),
            ),
            const SizedBox(height: 16),

            _buildModernTextField(
              context,
              controller: userFormController.addressController,
              label: AppHelper.translate('address'),
              hint: AppHelper.translate("enter_full_address_hint"),
              inputBg: inputBg,
              textSub: textSub,
            ),
            const SizedBox(height: 16),

            _buildModernTextField(
              context,
              controller: userFormController.descriptionController,
              label: AppHelper.translate('bio'),
              hint: "Write a short bio about yourself...",
              maxLines: 3,
              inputBg: inputBg,
              textSub: textSub,
            ),

            const SizedBox(height: 24),

            // Tombol Simpan Perubahan Personal (Full Width, gaya reference)
            Obx(
              () => _buildFullWidthActionButton(
                context,
                isLoading: userFormController.isLoading.value,
                onTap: () => userFormController.save(context: context),
                color: softAccent,
                text: AppHelper.translate('save_changes'),
              ),
            ),

            const SizedBox(height: 32),
            Divider(color: borderColor, height: 1),
            const SizedBox(height: 32),

            // --- Section 2: Security ---
            _buildSectionHeader(
              context,
              title: "Security & Password",
              subtitle: AppHelper.translate("change_password_secure_account"),
              icon: Remix.shield_keyhole_line,
              textMain: textMain,
              textSub: textSub,
            ),
            const SizedBox(height: 24),

            _buildModernTextField(
              context,
              controller: userFormController.newPasswordController,
              label: "New Password",
              hint: AppHelper.translate("enter_new_secure_password"),
              isPassword: true,
              inputBg: inputBg,
              textSub: textSub,
            ),
            const SizedBox(height: 16),

            _buildModernTextField(
              context,
              controller: userFormController.confirmPasswordController,
              label: AppHelper.translate("confirm_password"),
              hint: "Re-enter new password",
              isPassword: true,
              inputBg: inputBg,
              textSub: textSub,
            ),
            const SizedBox(height: 24),

            // Tombol Update Password (menggunakan warna gelap seperti ref admin)
            Obx(
              () => _buildFullWidthActionButton(
                context,
                isLoading: userFormController.isUpdatingPassword.value,
                onTap: () => userFormController.updatePassword(context: context),
                color: const Color(0xFF2D3142), // Warna gelap tombol keamanan
                text: "Update Password",
              ),
            ),

            const SizedBox(height: 32),
            Divider(color: borderColor, height: 1),
            const SizedBox(height: 32),

            // --- Section 3: Biometric ---
            _buildSectionHeader(
              context,
              title: AppHelper.translate("biometric_authentication"),
              subtitle: AppHelper.translate("face_data_used_for_self_attendance"),
              icon: Remix.fingerprint_line,
              textMain: textMain,
              textSub: textSub,
            ),
            const SizedBox(height: 24),

            // Bagian Biometrik menggunakan Obx internal (seperti Objectives list di ref)
            Obx(() {
              final faceData = userFormController.userFaceData.value;
              final bool isConfirmed = faceData?.status == FaceStatus.confirmed;
              final bool hasFaceData = faceData != null && faceData.embedding != null;

              if (userFormController.isUploadingFace.value) {
                return const SizedBox(height: 100, child: Center(child: CupertinoActivityIndicator()));
              }

              if (userFormController.faceLoaded.value == false) {
                return Center(
                  child: Text(AppHelper.translate("error_load_face_data"), style: TextStyle(color: textSub)),
                );
              }

              return Column(
                children: [
                  if (faceData != null && faceData.faceImageUrl != null) ...[
                    // Kartu Status Wajah Modern
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: inputBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: softAccent.withOpacity(0.3), width: 2),
                              image: DecorationImage(
                                image: NetworkImage(faceData.faceImageUrl!),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildStatusBadge(faceData.status),
                                const SizedBox(height: 8),
                                if (isConfirmed)
                                  Text(
                                    AppHelper.translate("confirmed_by_admin_cannot_change"),
                                    style: TextStyle(fontSize: 11, color: const Color(0xFF51C790), fontWeight: FontWeight.w500),
                                  )
                                else if (faceData.status == FaceStatus.rejected)
                                  Text(
                                    AppHelper.translate("registration_rejected_please_rerecord"),
                                    style: TextStyle(fontSize: 11, color: Colors.redAccent, fontWeight: FontWeight.w500),
                                  )
                                else
                                  Text(
                                    AppHelper.translate("waiting_for_admin_review"),
                                    style: TextStyle(fontSize: 11, color: textSub, fontWeight: FontWeight.w500),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Tombol Aksi Biometrik (Gaya Row Responsive)
                  Row(
                    children: [
                      if (hasFaceData) ...[
                        Expanded(
                          child: DynamicButton(
                            onTap: () => userFormController.testFaceVerification(context),
                            backgroundColor: isDark ? Colors.blueAccent.withOpacity(0.1) : Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(8),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            builder: (_) => Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Remix.scan_2_line, color: isDark ? Colors.blueAccent : Colors.blue.shade700, size: 16),
                                const SizedBox(width: 8),
                                Text(
                                  AppHelper.translate("trial_label"),
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? Colors.blueAccent : Colors.blue.shade700),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: !isConfirmed
                            ? DynamicButton(
                                onTap: () => userFormController.registerFace(context),
                                backgroundColor: softAccent,
                                borderRadius: BorderRadius.circular(8),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                builder: (_) => Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Remix.focus_3_line, color: Colors.white, size: 16),
                                    const SizedBox(width: 8),
                                    Text(
                                      faceData == null ? "Rekam Wajah" : "Perbarui",
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                    ),
                                  ],
                                ),
                              )
                            : Container(
                                height: 45,
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Remix.lock_line, color: textSub, size: 16),
                                    const SizedBox(width: 8),
                                    Text(
                                      AppHelper.translate("locked_label"),
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: textSub),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ],
              );
            }),

            const SizedBox(height: 40),
          ],
        ),
      );
    }

    // === MAIN SCALFFOLD & LAYOUT STRUCTURE (Bergaya StudyProgramForm) ===
    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent, // Gaya ref
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Remix.arrow_left_s_line, size: 24, color: textMain),
        ),
        centerTitle: true,
        // Gaya Judul UpperCase, Kecil, Spasi lebar
        title: Text(
          AppHelper.translate('edit_profile').toUpperCase(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: textSub,
            letterSpacing: 1.5,
          ),
        ),
      ),
      // Menerapkan pola struktur Constrained Box + Container Card dari reference
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800), // Max width gaya ref
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)), // Gaya ref
              boxShadow: [
                if (isDesktop && !isDark) BoxShadow(color: accentGlow, blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(color: isDark ? Colors.white10 : borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    // Padding konsisten gaya reference
                    padding: EdgeInsets.all(isDesktop ? 32 : 24).copyWith(bottom: MediaQuery.of(context).padding.bottom + 20),
                    child: bodyContent(),
                  ),

                  // Loading Overlay terpisah (menggunakan Obx spesifik)
                  Obx(() {
                    if (userFormController.isLoading.value || userFormController.isUploadingFace.value) {
                      return Container(
                        color: Colors.black.withOpacity(0.4), // Gelap transparan
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(16)),
                            child: const CupertinoActivityIndicator(),
                          ),
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 HELPERS (Disesuaikan dengan style StudyProgramForm)
  // ===========================================================================

  // Gaya Header Section: Ikon berlatar belakang lingkaran + Teks & Subteks
  Widget _buildSectionHeader(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color textMain,
    required Color textSub,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: softAccent.withOpacity(0.1), shape: BoxShape.circle),
          child: Icon(icon, color: softAccent, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textMain),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: textSub),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Helper untuk membuat Row Responsive (2 kolom di desktop, stack di mobile)
  Widget _buildResponsiveRow(bool isDesktop, {required Widget child1, required Widget child2}) {
    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: child1),
          const SizedBox(width: 16),
          Expanded(child: child2),
        ],
      );
    } else {
      return Column(
        children: [
          child1,
          const SizedBox(height: 16),
          child2,
        ],
      );
    }
  }

  // Tombol aksi full width di bawah form gaya reference
  Widget _buildFullWidthActionButton(
    BuildContext context, {
    required bool isLoading,
    required VoidCallback onTap,
    required Color color,
    required String text,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: DynamicButton(
        onTap: onTap,
        backgroundColor: color,
        hoverColor: color.withOpacity(0.85),
        borderRadius: BorderRadius.circular(8), // Gaya ref radius 8
        isLoading: isLoading,
        builder: (isHovered) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                text.toUpperCase(),
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2),
              ),
              const SizedBox(width: 8),
              const Icon(Remix.arrow_right_up_line, color: Colors.white, size: 16),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAvatarSection(BuildContext context) {
    return Stack(
      children: [
        Obx(
          () => ImageFieldWidget(
            onTap: _showImagePicker,
            imageUrl: userFormController.imageUrl.value,
            fileImage: userFormController.fileImage.value,
            width: 90, // Sedikit lebih besar
            height: 90,
            borderRadius: 90,
          ),
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: GestureDetector(
            onTap: _showImagePicker,
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: softAccent,
                shape: BoxShape.circle,
                border: Border.all(color: Theme.of(context).cardColor, width: 2.5),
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

  // Refactored TextField bergaya reference (tanpa prefix icon, label di atas)
  Widget _buildModernTextField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    String? hint,
    bool readOnly = false,
    bool isPassword = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    required Color inputBg,
    required Color textSub,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label Kecil di Atas
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        isPassword
            ? Obx(
                () => _textFieldWidget(
                  context,
                  controller: controller,
                  readOnly: readOnly,
                  maxLines: 1,
                  keyboardType: keyboardType,
                  validator: validator,
                  inputBg: inputBg,
                  hint: hint,
                  obscureText: !userFormController.isPasswordVisible.value,
                  suffixIcon: IconButton(
                    icon: Icon(
                      userFormController.isPasswordVisible.value ? Remix.eye_line : Remix.eye_off_line,
                      color: textSub,
                      size: 18,
                    ),
                    onPressed: () => userFormController.isPasswordVisible.toggle(),
                  ),
                ),
              )
            : _textFieldWidget(
                context,
                controller: controller,
                readOnly: readOnly,
                maxLines: maxLines,
                keyboardType: keyboardType,
                validator: validator,
                inputBg: inputBg,
                hint: hint,
                obscureText: false,
              ),
      ],
    );
  }

  Widget _textFieldWidget(
    BuildContext context, {
    required TextEditingController controller,
    required bool readOnly,
    required int maxLines,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    required Color inputBg,
    String? hint,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    // Gunakan AppDecoration.inputTextStyle jika tersedia, atau style custom
    final textStyle = AppDecoration.inputTextStyle(context);

    return SizedBox(
      height: maxLines == 1 ? 45 : null, // Tinggi standar gaya ref
      child: TextFormField(
        controller: controller,
        readOnly: readOnly,
        maxLines: maxLines,
        keyboardType: keyboardType,
        validator: validator,
        obscureText: obscureText,
        style: textStyle,
        // Menggunakan AppDecoration custom bergaya reference
        decoration:
            AppDecoration.customInputDecoration(
              context,
              hintText: hint ?? '',
              borderRadius: 8, // Radius standar ref
              bgColor: readOnly ? inputBg.withOpacity(0.5) : inputBg,
            ).copyWith(
              suffixIcon: suffixIcon,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
      ),
    );
  }

  Widget _buildGenderSelector(BuildContext context, Color inputBg, Color borderColor, Color textMain, Color textSub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('gender'),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () => _showGenderBottomSheet(context),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 45,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: inputBg,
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
                      color: userFormController.gender.value == null ? textSub : textMain,
                    ),
                  ),
                ),
                Icon(Remix.arrow_down_s_line, size: 16, color: textSub),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Bottom sheet gender bergaya list reference
  void _showGenderBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = Theme.of(context).cardColor;
    final Color textMain = isDark ? Colors.white : Colors.black87;

    showModalBottomSheet(
      context: context,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(height: 8),
            _buildBottomSheetOption("Male", "male", ctx, textMain),
            _buildBottomSheetOption("Female", "female", ctx, textMain),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomSheetOption(String label, String value, BuildContext ctx, Color textMain) {
    final bool isSelected = userFormController.gender.value == value;
    return ListTile(
      title: Text(
        AppHelper.translate(label).toTitleCase(),
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: textMain),
      ),
      trailing: isSelected ? Icon(Remix.check_line, color: softAccent, size: 20) : null,
      onTap: () {
        userFormController.gender.value = value;
        Navigator.pop(ctx);
      },
    );
  }

  Widget _buildDateSelector(BuildContext context, Color inputBg, Color borderColor, Color textMain, Color textSub, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('birthdate'),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () async {
            DateTime? picked = await showDatePicker(
              context: context,
              initialDate: userFormController.birthdate.value?.toDate() ?? DateTime(2000),
              firstDate: DateTime(1900),
              lastDate: DateTime.now(),
              builder: (context, child) {
                return Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: isDark ? ColorScheme.dark(primary: softAccent, surface: Theme.of(context).cardColor) : ColorScheme.light(primary: softAccent, surface: Colors.white),
                  ),
                  child: child!,
                );
              },
            );
            if (picked != null) {
              userFormController.birthdate.value = Timestamp.fromDate(picked);
            }
          },
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 45,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Obx(
                  () => Text(
                    userFormController.birthdate.value == null ? 'DD/MM/YYYY' : AppHelper.dateFormat(timestamp: userFormController.birthdate.value, format: 'dd/MM/yyyy'),
                    style: TextStyle(
                      fontSize: 13,
                      color: userFormController.birthdate.value == null ? textSub : textMain,
                    ),
                  ),
                ),
                Icon(Remix.calendar_line, size: 16, color: textSub),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBadge(FaceStatus status) {
    Color color;
    String text;
    IconData icon;

    switch (status) {
      case FaceStatus.confirmed:
        color = const Color(0xFF51C790); // Green
        text = "Verified";
        icon = Remix.shield_check_fill;
        break;
      case FaceStatus.rejected:
        color = Colors.redAccent;
        text = "Rejected";
        icon = Remix.close_circle_fill;
        break;
      case FaceStatus.pending:
      default:
        color = const Color(0xFFF9AC53); // Orange
        text = "Pending Review";
        icon = Remix.time_fill;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
