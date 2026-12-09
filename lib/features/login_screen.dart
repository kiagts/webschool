// login_screen.dart
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:universal_platform/universal_platform.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();
  final FirestoreReferences _dbRefs = Get.find<FirestoreReferences>();

  final _formKey = GlobalKey<FormBuilderState>();
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _confirmPasswordFocus = FocusNode();

  bool _isRegisterMode = false;
  bool _obscure = true;
  bool _obscureConfirm = true;
  bool _isNameFocused = false;
  bool _isEmailFocused = false;
  bool _isPasswordFocused = false;
  bool _isConfirmPasswordFocused = false;

  /// Mengatur perpindahan 6 tahap objek 3D secara halus & tenang
  late final AnimationController _stageController;

  /// Mengatur rotasi 3D kontinu secara lambat & anggun
  late final AnimationController _motionController;

  /// Mengatur animasi masuk (entrance reveal) yang bersih
  late final AnimationController _revealController;

  Offset _pointerTilt = Offset.zero;

  late final Animation<double> _heroScale;
  late final Animation<double> _heroFade;
  late final Animation<double> _contentFade;
  late final Animation<Offset> _contentSlide;

  @override
  void initState() {
    super.initState();
    if (!_dbRefs.isPublicMode.value && institutionSettingController.schoolSetting.value == null) {
      institutionSettingController.schoolSetting();
    }

    _nameFocus.addListener(() {
      if (mounted) setState(() => _isNameFocused = _nameFocus.hasFocus);
    });
    _emailFocus.addListener(() {
      if (mounted) setState(() => _isEmailFocused = _emailFocus.hasFocus);
    });
    _passwordFocus.addListener(() {
      if (mounted) setState(() => _isPasswordFocused = _passwordFocus.hasFocus);
    });
    _confirmPasswordFocus.addListener(() {
      if (mounted) setState(() => _isConfirmPasswordFocused = _confirmPasswordFocus.hasFocus);
    });

    // 1. Siklus perpindahan 6 bentuk 3D (24 detik penuh -> 4 detik per tahap)
    _stageController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 24000),
    )..repeat();

    // 2. Siklus rotasi 3D kontinu yang lambat & tenang (8 detik per siklus)
    _motionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 8000),
    )..repeat();

    // 3. Entrance reveal yang bersih & tidak berlebihan
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    _heroScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _revealController,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic),
      ),
    );
    _heroFade = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
    );

    _contentFade = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.15, 1.0, curve: Curves.easeOutCubic),
    );
    _contentSlide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(_contentFade);

    _revealController.forward();
  }

  @override
  void dispose() {
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmPasswordFocus.dispose();
    _stageController.dispose();
    _motionController.dispose();
    _revealController.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (userController.isLoading.value) return;
    if (_formKey.currentState?.saveAndValidate() ?? false) {
      FocusScope.of(context).unfocus();
      final values = _formKey.currentState!.value;
      if (_isRegisterMode && !kIsWeb && _dbRefs.isPublicMode.value) {
        await userController.registerPublicUser(
          context: context,
          name: values['name'],
          email: values['email'],
          password: values['password'],
        );
      } else {
        await userController.login(
          context: context,
          email: values['email'],
          password: values['password'],
        );
      }
    }
  }

  Future<void> _submitGoogleLogin() async {
    if (userController.isLoading.value) return;
    FocusScope.of(context).unfocus();
    await userController.loginWithGoogle(context: context);
  }

  Future<void> _submitAppleLogin() async {
    if (userController.isLoading.value) return;
    FocusScope.of(context).unfocus();
    await userController.loginWithApple(context: context);
  }

  void _showResetPasswordDialog(BuildContext context) {
    final theme = Theme.of(context);
    final prefilledEmail = (_formKey.currentState?.fields['email']?.value as String?) ?? '';
    final TextEditingController resetEmailCtrl = TextEditingController(text: prefilledEmail);
    bool isSending = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: theme.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text(
            "Reset Password",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Enter your registered email address and we'll send you a link to reset your password.",
                style: TextStyle(fontSize: 12.5, color: theme.hintColor, height: 1.4),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: resetEmailCtrl,
                keyboardType: TextInputType.emailAddress,
                style: AppDecoration.inputTextStyle(context),
                decoration: _inputDecoration(
                  context,
                  hint: "name@email.com",
                  icon: Remix.mail_line,
                  isFocused: false,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSending ? null : () => Navigator.pop(dialogContext),
              child: Text(AppHelper.translate("cancel")),
            ),
            TextButton(
              onPressed: isSending
                  ? null
                  : () async {
                      setDialogState(() => isSending = true);
                      final sent = await userController.resetPassword(
                        context: this.context,
                        email: resetEmailCtrl.text,
                      );
                      if (dialogContext.mounted) {
                        setDialogState(() => isSending = false);
                        if (sent) Navigator.pop(dialogContext);
                      }
                    },
              child: isSending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      "Send Link",
                      style: TextStyle(
                        color: theme.primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 1. MINIMALIST TOP-RIGHT ACTIVE SCHOOL / PUBLIC SWITCHER PILL
  // ===========================================================================
  Widget _buildSchoolSwitcherButton(BuildContext context, bool isDark) {
    if (kIsWeb) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final primaryColor = theme.primaryColor;
    final borderColor = isDark ? Colors.white.withOpacity(0.09) : const Color(0xFFE2E8F0);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 10, right: 16),
        child: Obx(() {
          final bool isPublicMode = _dbRefs.isPublicMode.value;
          final currentId = _dbRefs.schoolId.value;
          final currentSchool = _dbRefs.savedSchools.firstWhere(
            (element) => element['id'] == currentId,
            orElse: () => {},
          );

          final String code = currentSchool['code'] ?? '';
          final String schoolName = institutionSettingController.schoolSetting.value?.name ?? currentSchool['name'] ?? '';
          final String? logoUrl = isPublicMode ? null : (institutionSettingController.schoolSetting.value?.logo ?? currentSchool['logo']);
          final bool hasLogo = logoUrl != null && logoUrl.isNotEmpty;

          final String displayLabel = isPublicMode ? "Public User" : (code.isNotEmpty ? code : (schoolName.isNotEmpty ? schoolName : "Switch"));

          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showSchoolSwitcherBottomSheet(context),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 175),
                padding: const EdgeInsets.fromLTRB(7, 5, 10, 5),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withOpacity(0.04) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: hasLogo ? Colors.white : primaryColor.withOpacity(0.10),
                            shape: BoxShape.circle,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: hasLogo
                              ? ImageWidget(imageUrl: logoUrl)
                              : Icon(
                                  isPublicMode ? Remix.global_line : Remix.building_4_line,
                                  size: 11,
                                  color: primaryColor,
                                ),
                        ),
                        Positioned(
                          right: -1,
                          bottom: -1,
                          child: Container(
                            width: 6.5,
                            height: 6.5,
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: theme.cardColor,
                                width: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.colorScheme.onSurface.withOpacity(0.85),
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Remix.expand_up_down_line,
                      color: theme.hintColor,
                      size: 13,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ===========================================================================
  // 2. MODERN MINIMALIST SCHOOL SWITCHER BOTTOM SHEET
  // ===========================================================================
  void _showSchoolSwitcherBottomSheet(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.primaryColor;
    final borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.65,
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: theme.hintColor.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("switch_school").toTitleCase(),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "Select your active school workspace",
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(
                    Remix.close_line,
                    size: 19,
                    color: theme.hintColor,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: (isDark ? Colors.white : Colors.black).withOpacity(0.04),
                    padding: const EdgeInsets.all(6),
                    minimumSize: const Size(30, 30),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Flexible(
              child: Obx(() {
                final saved = _dbRefs.savedSchools;
                final currentId = _dbRefs.schoolId.value;
                final bool isPublicMode = _dbRefs.isPublicMode.value;

                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: saved.length + 2,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    // Index 0: Public User Mode option
                    if (index == 0) {
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () async {
                            if (!isPublicMode) {
                              Navigator.pop(context);
                              await _dbRefs.setPublicMode();
                            }
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: isPublicMode ? primaryColor.withOpacity(isDark ? 0.10 : 0.05) : (isDark ? Colors.white.withOpacity(0.02) : const Color(0xFFF8FAFC)),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isPublicMode ? primaryColor.withOpacity(0.40) : borderColor,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: primaryColor.withOpacity(0.10),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Icon(
                                    Remix.global_line,
                                    color: primaryColor,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              "Public User",
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13,
                                                color: theme.colorScheme.onSurface,
                                              ),
                                            ),
                                          ),
                                          if (isPublicMode) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF10B981).withOpacity(0.12),
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: const Text(
                                                "Active",
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFF10B981),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        "Explore & Forum without school",
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: theme.hintColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    // Last index: Connect Another School
                    if (index == saved.length + 1) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () async {
                              Navigator.pop(context);
                              if (_isRegisterMode && mounted) {
                                setState(() => _isRegisterMode = false);
                              }
                              await _dbRefs.clearCurrentSchool();
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: primaryColor.withOpacity(0.05),
                                border: Border.all(
                                  color: primaryColor.withOpacity(0.22),
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Remix.add_line,
                                    color: primaryColor,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppHelper.translate("connect_another_school"),
                                    style: TextStyle(
                                      color: primaryColor,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    final school = saved[index - 1];
                    final bool isSelected = !isPublicMode && school['id'] == currentId;
                    final String? logoUrl = school['logo'];
                    final bool hasLogo = logoUrl != null && logoUrl.isNotEmpty;
                    final String schoolCode = school['code'] ?? '';

                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () async {
                          if (!isSelected) {
                            Navigator.pop(context);
                            if (_isRegisterMode && mounted) {
                              setState(() => _isRegisterMode = false);
                            }
                            await _dbRefs.setSchoolId(school['id']!, school['domain'] ?? '');
                            institutionSettingController.schoolSetting();
                          }
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? primaryColor.withOpacity(isDark ? 0.10 : 0.05) : (isDark ? Colors.white.withOpacity(0.02) : const Color(0xFFF8FAFC)),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected ? primaryColor.withOpacity(0.40) : borderColor,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: borderColor),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: hasLogo
                                    ? ImageWidget(imageUrl: logoUrl)
                                    : Icon(
                                        Remix.building_4_line,
                                        color: primaryColor,
                                        size: 18,
                                      ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            school['name'] ?? 'Unknown School',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                              color: theme.colorScheme.onSurface,
                                            ),
                                          ),
                                        ),
                                        if (isSelected) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF10B981).withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: const Text(
                                              "Active",
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF10B981),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (schoolCode.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        "ID: $schoolCode",
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: theme.hintColor,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Remix.delete_bin_6_line,
                                  size: 16,
                                  color: theme.colorScheme.error.withOpacity(0.70),
                                ),
                                onPressed: () => _confirmDelete(context, school),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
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
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: theme.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          AppHelper.translate("remove_school_question"),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: Text(
          "Remove ${school['name']} from your saved list?",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: theme.hintColor),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppHelper.translate("cancel")),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _dbRefs.removeSchoolFromHistory(school['id']);
            },
            child: Text(
              AppHelper.translate("remove_label"),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. MAIN BUILDER (PURE CARD COLOR ON MOBILE IN BRIGHT MODE, NO VISUAL NOISE)
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bool isMobileScreen = ResponsiveBuilder.isMobile(context);

    // Di mobile gunakan theme.cardColor (Putih bersih pada Light Mode, bukan abu-abu)
    final Color scaffoldBg = isMobileScreen ? theme.cardColor : (isDark ? const Color(0xFF0B0F17) : const Color(0xFFF8FAFC));

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: Stack(
        children: [
          // Responsive Layout
          ResponsiveBuilder(
            mobileBuilder: (context, constraints) => _buildMobileExperience(context, isDark),
            tabletBuilder: (context, constraints) => _buildTabletExperience(context, isDark),
            desktopBuilder: (context, constraints) => _buildDesktopExperience(context, isDark),
          ),

          // Top-Right Active School Switcher Pill
          Positioned(
            top: 0,
            right: 0,
            child: _buildSchoolSwitcherButton(context, isDark),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 4. CLEAN, MINIMALIST 6-STAGE 3D MORPHING HERO CANVAS
  // ===========================================================================
  Widget _buildMorphingScienceHero(
    BuildContext context, {
    required double width,
    required double height,
    required bool isDark,
  }) {
    final primaryColor = Theme.of(context).primaryColor;

    return FadeTransition(
      opacity: _heroFade,
      child: ScaleTransition(
        scale: _heroScale,
        child: MouseRegion(
          onHover: (event) {
            final RenderBox? box = context.findRenderObject() as RenderBox?;
            if (box != null && box.hasSize) {
              final local = box.globalToLocal(event.position);
              final dx = ((local.dx / box.size.width) - 0.5) * 2.0;
              final dy = ((local.dy / box.size.height) - 0.5) * 2.0;
              setState(() {
                _pointerTilt = Offset(
                  dx.clamp(-1.0, 1.0) * 0.12,
                  dy.clamp(-1.0, 1.0) * 0.08,
                );
              });
            }
          },
          onExit: (_) => setState(() => _pointerTilt = Offset.zero),
          child: SizedBox(
            width: width,
            height: height,
            child: AnimatedBuilder(
              animation: Listenable.merge([_stageController, _motionController]),
              builder: (context, _) {
                return TweenAnimationBuilder<Offset>(
                  tween: Tween<Offset>(begin: Offset.zero, end: _pointerTilt),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  builder: (context, smoothTilt, _) {
                    final Matrix4 transform = Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..rotateX(-smoothTilt.dy)
                      ..rotateY(smoothTilt.dx);

                    return Transform(
                      alignment: Alignment.center,
                      transform: transform,
                      child: CustomPaint(
                        size: Size(width, height),
                        painter: _MinimalistMultiSubjectMorphPainter(
                          cycle: _stageController.value,
                          motionPhase: _motionController.value,
                          primaryColor: primaryColor,
                          isDark: isDark,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 5. MOBILE EXPERIENCE (CLEAN CARD COLOR SURFACE, ULTRA-MINIMALIST)
  // ===========================================================================
  Widget _buildMobileExperience(BuildContext context, bool isDark) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(26, 40, 26, 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 1. Clean 6-Stage 3D Morphing Illustration
                _buildMorphingScienceHero(
                  context,
                  width: 210,
                  height: 148,
                  isDark: isDark,
                ),
                const SizedBox(height: 16),

                // 2. Minimalist Login Form
                FadeTransition(
                  opacity: _contentFade,
                  child: SlideTransition(
                    position: _contentSlide,
                    child: _buildLoginForm(context, isDark),
                  ),
                ),

                const SizedBox(height: 28),

                // 3. Clean School Identity Footer (Logo in front of School Name)
                FadeTransition(
                  opacity: _contentFade,
                  child: _buildSchoolIdentityFooter(context, isDark),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 6. TABLET EXPERIENCE
  // ===========================================================================
  Widget _buildTabletExperience(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    final borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0);

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildMorphingScienceHero(
                  context,
                  width: 240,
                  height: 165,
                  isDark: isDark,
                ),
                const SizedBox(height: 18),
                FadeTransition(
                  opacity: _contentFade,
                  child: SlideTransition(
                    position: _contentSlide,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 36,
                        vertical: 34,
                      ),
                      decoration: BoxDecoration(
                        color: theme.cardColor,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: borderColor),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(isDark ? 0.28 : 0.04),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: _buildLoginForm(context, isDark),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                FadeTransition(
                  opacity: _contentFade,
                  child: _buildSchoolIdentityFooter(context, isDark),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 7. DESKTOP SPLIT-SCREEN EXPERIENCE
  // ===========================================================================
  Widget _buildDesktopExperience(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    final borderColor = isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0);

    return Row(
      children: [
        // Left 54%: Minimalist 3D Morphing Showcase
        Expanded(
          flex: 11,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 48),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E131D) : const Color(0xFFF8FAFC),
              border: Border(right: BorderSide(color: borderColor, width: 1)),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildMorphingScienceHero(
                      context,
                      width: 300,
                      height: 220,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 24),
                    FadeTransition(
                      opacity: _contentFade,
                      child: SlideTransition(
                        position: _contentSlide,
                        child: Column(
                          children: [
                            Text(
                              AppHelper.translate("empowering_education"),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurface,
                                letterSpacing: -0.5,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              AppHelper.translate("manage_school_ease_efficiency"),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w400,
                                color: theme.hintColor,
                                height: 1.55,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Right 46%: Clean White/Card Surface Panel
        Expanded(
          flex: 9,
          child: Container(
            color: theme.cardColor,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(40),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: FadeTransition(
                    opacity: _contentFade,
                    child: SlideTransition(
                      position: _contentSlide,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildLoginForm(context, isDark),
                          const SizedBox(height: 28),
                          _buildSchoolIdentityFooter(context, isDark),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 8. MINIMALIST LOGIN & PUBLIC REGISTER FORM
  // ===========================================================================
  Widget _buildLoginForm(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    final primaryColor = theme.primaryColor;

    return Obx(() {
      final bool publicModeFlag = _dbRefs.isPublicMode.value;
      final bool isPublicMode = !kIsWeb && publicModeFlag;
      final bool showRegister = isPublicMode && _isRegisterMode;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Centered Title & Subtitle
          Text(
            showRegister ? "Create Public Account" : AppHelper.translate("welcome_back"),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 23,
              color: theme.colorScheme.onSurface,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            showRegister
                ? "Sign up to explore courses, competitions, and community forum"
                : (isPublicMode ? "Sign in to access Explore and Community Forum" : AppHelper.translate("please_sign_in_access_dashboard")),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: theme.hintColor,
              fontSize: 13,
              fontWeight: FontWeight.w400,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 26),

          // 2. Left-Aligned Form Fields
          FormBuilder(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showRegister) ...[
                  _buildFieldLabel(context, "Full Name", _isNameFocused),
                  const SizedBox(height: 6),
                  FormBuilderTextField(
                    name: 'name',
                    focusNode: _nameFocus,
                    textAlign: TextAlign.start,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: FormBuilderValidators.compose([
                      FormBuilderValidators.required(),
                      FormBuilderValidators.minLength(2),
                    ]),
                    style: AppDecoration.inputTextStyle(context),
                    decoration: _inputDecoration(
                      context,
                      hint: "Enter your full name",
                      icon: Remix.user_line,
                      isFocused: _isNameFocused,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                _buildFieldLabel(context, "Email", _isEmailFocused),
                const SizedBox(height: 6),
                FormBuilderTextField(
                  name: 'email',
                  focusNode: _emailFocus,
                  textAlign: TextAlign.start,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: FormBuilderValidators.compose([
                    FormBuilderValidators.required(),
                    FormBuilderValidators.email(),
                  ]),
                  style: AppDecoration.inputTextStyle(context),
                  decoration: _inputDecoration(
                    context,
                    hint: isPublicMode ? "name@email.com" : "name@school.sch.id",
                    icon: Remix.mail_line,
                    isFocused: _isEmailFocused,
                  ),
                ),
                const SizedBox(height: 16),
                _buildFieldLabel(context, "Password", _isPasswordFocused),
                const SizedBox(height: 6),
                FormBuilderTextField(
                  name: 'password',
                  focusNode: _passwordFocus,
                  obscureText: _obscure,
                  textAlign: TextAlign.start,
                  textInputAction: showRegister ? TextInputAction.next : TextInputAction.done,
                  onSubmitted: showRegister ? null : (_) => _submitLogin(),
                  style: AppDecoration.inputTextStyle(context),
                  validator: showRegister
                      ? FormBuilderValidators.compose([
                          FormBuilderValidators.required(),
                          FormBuilderValidators.minLength(6),
                        ])
                      : FormBuilderValidators.required(),
                  decoration:
                      _inputDecoration(
                        context,
                        hint: showRegister ? "Create a password (min. 6 chars)" : "Enter your password",
                        icon: Remix.lock_password_line,
                        isFocused: _isPasswordFocused,
                      ).copyWith(
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure ? Remix.eye_line : Remix.eye_off_line,
                            color: _isPasswordFocused ? primaryColor : theme.hintColor,
                            size: 18,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                ),
                if (showRegister) ...[
                  const SizedBox(height: 16),
                  _buildFieldLabel(context, "Confirm Password", _isConfirmPasswordFocused),
                  const SizedBox(height: 6),
                  FormBuilderTextField(
                    name: 'confirm_password',
                    focusNode: _confirmPasswordFocus,
                    obscureText: _obscureConfirm,
                    textAlign: TextAlign.start,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submitLogin(),
                    style: AppDecoration.inputTextStyle(context),
                    validator: (val) {
                      final pwd = _formKey.currentState?.fields['password']?.value as String?;
                      if (val == null || val.isEmpty) return 'Please confirm your password';
                      if (val != pwd) return 'Passwords do not match';
                      return null;
                    },
                    decoration:
                        _inputDecoration(
                          context,
                          hint: "Re-enter your password",
                          icon: Remix.lock_password_line,
                          isFocused: _isConfirmPasswordFocused,
                        ).copyWith(
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirm ? Remix.eye_line : Remix.eye_off_line,
                              color: _isConfirmPasswordFocused ? primaryColor : theme.hintColor,
                              size: 18,
                            ),
                            onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                          ),
                        ),
                  ),
                ],
                if (!showRegister && !kIsWeb) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => _showResetPasswordDialog(context),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        "Forgot Password?",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),

          // 3. Full-Width Sign In / Sign Up Button
          SizedBox(
            width: double.infinity,
            child: Obx(
              () => DynamicButton(
                isLoading: userController.isLoading.value,
                onTap: _submitLogin,
                builder: (isHovered) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 9,
                      horizontal: 16,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          showRegister ? "Sign Up" : AppHelper.translate('sign_in').toTitleCase(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        AnimatedSlide(
                          offset: Offset(isHovered ? 0.16 : 0.0, 0),
                          duration: const Duration(milliseconds: 180),
                          child: const Icon(
                            Remix.arrow_right_line,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),

          // 4. Public Mode Google Sign-In & Register / Login Toggle
          if (isPublicMode) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Divider(color: theme.dividerColor.withOpacity(0.18))),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    "or",
                    style: TextStyle(fontSize: 12, color: theme.hintColor),
                  ),
                ),
                Expanded(child: Divider(color: theme.dividerColor.withOpacity(0.18))),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: Obx(
                () => OutlinedButton.icon(
                  onPressed: userController.isLoading.value ? null : _submitGoogleLogin,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: isDark ? Colors.white.withOpacity(0.03) : Colors.white,
                    side: BorderSide(
                      color: isDark ? Colors.white.withOpacity(0.12) : const Color(0xFFE2E8F0),
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: Icon(
                    Remix.google_fill,
                    size: 18,
                    color: theme.colorScheme.onSurface,
                  ),
                  label: Text(
                    "Continue with Google",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
            if (UniversalPlatform.isIOS) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: Obx(
                  () => ElevatedButton.icon(
                    onPressed: userController.isLoading.value ? null : _submitAppleLogin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? Colors.white : Colors.black,
                      foregroundColor: isDark ? Colors.black : Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: Icon(
                      Remix.apple_fill,
                      size: 18,
                      color: isDark ? Colors.black : Colors.white,
                    ),
                    label: Text(
                      "Continue with Apple",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.black : Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  showRegister ? "Already have an account?" : "Don't have an account?",
                  style: TextStyle(fontSize: 12.5, color: theme.hintColor),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _isRegisterMode = !_isRegisterMode;
                      _formKey.currentState?.reset();
                    });
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    showRegister ? "Sign In" : "Sign Up",
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      );
    });
  }

  // ===========================================================================
  // 9. CLEAN FLAT INSTITUTION / PUBLIC IDENTITY FOOTER
  // ===========================================================================
  Widget _buildSchoolIdentityFooter(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    final primaryColor = theme.primaryColor;

    return Obx(() {
      if (!kIsWeb && _dbRefs.isPublicMode.value) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Remix.global_line,
              size: 15,
              color: primaryColor,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                "Public Access • Explore & Forum",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.hintColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        );
      }

      final setting = institutionSettingController.schoolSetting.value;
      final String schoolName = setting?.name ?? '';
      final String? logo = setting?.logo;
      final bool hasLogo = logo != null && logo.isNotEmpty;

      if (schoolName.isEmpty && !hasLogo) return const SizedBox.shrink();

      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasLogo)
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: ImageWidget(
                imageUrl: logo,
                width: 20,
                height: 20,
              ),
            )
          else
            Icon(
              Remix.building_4_line,
              size: 15,
              color: primaryColor,
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              schoolName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.hintColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildFieldLabel(BuildContext context, String text, bool isFocused) {
    final theme = Theme.of(context);
    return AnimatedDefaultTextStyle(
      duration: const Duration(milliseconds: 180),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: isFocused ? theme.primaryColor : theme.colorScheme.onSurface.withOpacity(0.80),
      ),
      child: Text(text, textAlign: TextAlign.start),
    );
  }

  InputDecoration _inputDecoration(
    BuildContext context, {
    required String hint,
    required IconData icon,
    required bool isFocused,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.primaryColor;
    final borderColor = isDark ? Colors.white.withOpacity(0.10) : const Color(0xFFE2E8F0);

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontSize: 12.5,
        color: theme.hintColor.withOpacity(0.60),
      ),
      prefixIcon: Icon(
        icon,
        size: 18,
        color: isFocused ? primaryColor : theme.hintColor,
      ),
      filled: true,
      fillColor: isFocused ? primaryColor.withOpacity(isDark ? 0.06 : 0.025) : (isDark ? Colors.white.withOpacity(0.03) : const Color(0xFFF8FAFC)),
      contentPadding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: primaryColor, width: 1.3),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: theme.colorScheme.error, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: theme.colorScheme.error, width: 1.3),
      ),
    );
  }
}

// =============================================================================
// ULTRA-CLEAN MINIMALIST 6-STAGE 3D MORPHING PAINTER
// (Zero random particle clutter, no muddy floor shadow, crisp geometric lines)
// =============================================================================
class _MinimalistMultiSubjectMorphPainter extends CustomPainter {
  final double cycle;
  final double motionPhase;
  final Color primaryColor;
  final bool isDark;

  _MinimalistMultiSubjectMorphPainter({
    required this.cycle,
    required this.motionPhase,
    required this.primaryColor,
    required this.isDark,
  });

  static const int stageCount = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width * 0.5;
    final double cy = size.height * 0.45;
    final double scale = math.min(size.width / 250.0, size.height / 180.0);

    final double floatY = math.sin(motionPhase * math.pi * 2) * 3.0 * scale;

    final double scaled = (cycle * stageCount) % stageCount;
    final int currentStage = scaled.floor();
    final int nextStage = (currentStage + 1) % stageCount;
    final double local = scaled - currentStage;

    double morphT = 0.0;
    if (local > 0.65) {
      morphT = Curves.easeInOutSine.transform((local - 0.65) / 0.35);
    }

    final List<double> weights = List<double>.filled(stageCount, 0.0);
    weights[currentStage] = 1.0 - morphT;
    if (morphT > 0.0) {
      weights[nextStage] = morphT;
    }

    final List<Color> stageColors = [
      primaryColor, // 0: Literature (Blue)
      const Color(0xFF8B5CF6), // 1: Mathematics (Violet)
      const Color(0xFF0EA5E9), // 2: Chemistry (Cyan)
      const Color(0xFF10B981), // 3: Biology (Emerald)
      const Color(0xFFF59E0B), // 4: Physics (Amber)
      const Color(0xFF6366F1), // 5: Geography (Indigo)
    ];

    final Color activeColor = Color.lerp(
      stageColors[currentStage],
      stageColors[nextStage],
      morphT,
    )!;

    // Subtle soft circular halo behind the 3D object
    final Offset coreCenter = Offset(cx, cy + floatY);
    canvas.drawCircle(
      coreCenter,
      62 * scale,
      Paint()
        ..shader = ui.Gradient.radial(
          coreCenter,
          62 * scale,
          [
            activeColor.withOpacity(isDark ? 0.16 : 0.08),
            activeColor.withOpacity(0.0),
          ],
        ),
    );

    canvas.save();
    canvas.translate(cx, cy + floatY);

    for (int st = 0; st < stageCount; st++) {
      final double w = weights[st];
      if (w <= 0.01) continue;

      canvas.save();
      final double stScale = 0.86 + 0.14 * w;
      canvas.scale(stScale, stScale);
      canvas.rotate((1.0 - w) * (st.isEven ? 0.10 : -0.10));

      switch (st) {
        case 0:
          _draw3DBookStage(canvas, scale, motionPhase, w, stageColors[0]);
          break;
        case 1:
          _drawMathGeometryStage(canvas, scale, motionPhase, w, stageColors[1]);
          break;
        case 2:
          _drawChemistryAtomStage(canvas, scale, motionPhase, w, stageColors[2]);
          break;
        case 3:
          _drawBiologyDnaStage(canvas, scale, motionPhase, w, stageColors[3]);
          break;
        case 4:
          _drawPhysicsWaveStage(canvas, scale, motionPhase, w, stageColors[4]);
          break;
        case 5:
          _drawGeographyGlobeStage(canvas, scale, motionPhase, w, stageColors[5]);
          break;
      }
      canvas.restore();
    }

    canvas.restore();

    // Minimal 6-Dot Stage Indicator at Bottom
    _drawStageDots(
      canvas,
      center: Offset(cx, size.height - 4 * scale),
      scale: scale,
      weights: weights,
      activeColor: activeColor,
    );
  }

  void _draw3DBookStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    final double bw = 68.0 * scale;
    final double bh = 40.0 * scale;
    final double pageThickness = 7.5 * scale;

    final Color coverDark = Color.lerp(color, const Color(0xFF1E1B4B), 0.35)!.withOpacity(alpha);
    final Color coverLight = Color.lerp(color, const Color(0xFF6366F1), 0.25)!.withOpacity(alpha);

    final Path coverPath = Path()
      ..moveTo(0, 12 * scale + pageThickness)
      ..lineTo(-bw - 4 * scale, -2 * scale + pageThickness)
      ..lineTo(-bw + 10 * scale, -bh - 4 * scale)
      ..lineTo(0, -bh + 10 * scale)
      ..lineTo(bw - 10 * scale, -bh - 4 * scale)
      ..lineTo(bw + 4 * scale, -2 * scale + pageThickness)
      ..close();

    canvas.drawPath(
      coverPath,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-bw, 0),
          Offset(bw, 0),
          [coverDark, coverLight, coverDark],
          [0.0, 0.5, 1.0],
        ),
    );

    final Path leftPage = Path()
      ..moveTo(0, 9 * scale)
      ..quadraticBezierTo(-bw * 0.45, -2 * scale, -bw, -2 * scale)
      ..lineTo(-bw + 10 * scale, -bh - 2 * scale)
      ..quadraticBezierTo(-bw * 0.38, -bh - 3 * scale, 0, -bh + 9 * scale)
      ..close();

    final Path rightPage = Path()
      ..moveTo(0, 9 * scale)
      ..quadraticBezierTo(bw * 0.45, -2 * scale, bw, -2 * scale)
      ..lineTo(bw - 10 * scale, -bh - 2 * scale)
      ..quadraticBezierTo(bw * 0.38, -bh - 3 * scale, 0, -bh + 9 * scale)
      ..close();

    canvas.drawPath(leftPage, Paint()..color = Colors.white.withOpacity(0.96 * alpha));
    canvas.drawPath(
      rightPage,
      Paint()..color = const Color(0xFFF1F5F9).withOpacity(0.96 * alpha),
    );

    final double rawFlip = (phase * 2.0) % 1.0;
    final double flip = Curves.easeInOutSine.transform(rawFlip);
    final double a = flip * math.pi;
    final double cosA = math.cos(a);
    final double sinA = math.sin(a);
    final Path flipPage = Path()
      ..moveTo(0, 9 * scale)
      ..quadraticBezierTo(
        cosA * bw * 0.35,
        3 * scale - sinA * 20 * scale,
        cosA * bw * 0.90,
        -2 * scale - sinA * 28 * scale,
      )
      ..lineTo(
        cosA * (bw - 10 * scale) * 0.90,
        -bh - 2 * scale - sinA * 26 * scale,
      )
      ..quadraticBezierTo(
        cosA * bw * 0.30,
        -bh + 5 * scale - sinA * 18 * scale,
        0,
        -bh + 9 * scale,
      )
      ..close();
    canvas.drawPath(flipPage, Paint()..color = Colors.white.withOpacity(alpha));
    canvas.drawPath(
      flipPage,
      Paint()
        ..color = color.withOpacity(0.25 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1 * scale,
    );
  }

  void _drawMathGeometryStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    final double r = 52.0 * scale;
    final double rotY = phase * math.pi * 2;
    final double rotX = 0.42 + math.sin(phase * math.pi * 2) * 0.14;

    Offset project3D(double x, double y, double z) {
      final double x1 = x * math.cos(rotY) + z * math.sin(rotY);
      final double z1 = -x * math.sin(rotY) + z * math.cos(rotY);
      final double y2 = y * math.cos(rotX) - z1 * math.sin(rotX);
      final double z2 = y * math.sin(rotX) + z1 * math.cos(rotX);
      final double perspective = 260.0 / (260.0 + z2);
      return Offset(x1 * r * perspective, y2 * r * perspective);
    }

    final Offset top = project3D(0, -1.05, 0);
    final Offset bottom = project3D(0, 1.05, 0);
    final List<Offset> eq = [
      project3D(1, 0, 0),
      project3D(0, 0, 1),
      project3D(-1, 0, 0),
      project3D(0, 0, -1),
    ];

    for (int i = 0; i < 4; i++) {
      final Offset p1 = eq[i];
      final Offset p2 = eq[(i + 1) % 4];

      final Path upperFace = Path()
        ..moveTo(top.dx, top.dy)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..close();
      canvas.drawPath(
        upperFace,
        Paint()..color = color.withOpacity((0.08 + (i % 2) * 0.06) * alpha),
      );

      final Path lowerFace = Path()
        ..moveTo(bottom.dx, bottom.dy)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..close();
      canvas.drawPath(
        lowerFace,
        Paint()..color = color.withOpacity((0.05 + (i % 2) * 0.05) * alpha),
      );
    }

    final Paint edgePaint = Paint()
      ..color = color.withOpacity(0.85 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7 * scale
      ..strokeJoin = StrokeJoin.round;

    for (int i = 0; i < 4; i++) {
      final Offset p1 = eq[i];
      final Offset p2 = eq[(i + 1) % 4];
      canvas.drawLine(top, p1, edgePaint);
      canvas.drawLine(bottom, p1, edgePaint);
      canvas.drawLine(p1, p2, edgePaint);
    }

    for (final v in [top, bottom, ...eq]) {
      canvas.drawCircle(v, 2.6 * scale, Paint()..color = color.withOpacity(alpha));
    }
  }

  void _drawChemistryAtomStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    final double rx = 64.0 * scale;
    final double ry = 22.0 * scale;

    for (int i = 0; i < 3; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 3);
      final Rect orbitRect = Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2);

      canvas.drawOval(
        orbitRect,
        Paint()
          ..color = color.withOpacity(0.30 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * scale,
      );

      final double eAngle = (phase * math.pi * 4) + (i * 2.1);
      final Offset ePos = Offset(math.cos(eAngle) * rx, math.sin(eAngle) * ry);

      canvas.drawCircle(ePos, 3.2 * scale, Paint()..color = color.withOpacity(alpha));
      canvas.restore();
    }

    canvas.drawCircle(
      Offset.zero,
      7.5 * scale,
      Paint()..color = color.withOpacity(alpha),
    );
  }

  void _drawBiologyDnaStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    const Color secondaryBio = Color(0xFF0EA5E9);
    final double heightSpan = 96.0 * scale;
    final double radiusX = 32.0 * scale;
    const int rungs = 9;

    canvas.save();
    canvas.rotate(0.28);

    final Path strand1 = Path();
    final Path strand2 = Path();

    for (int i = 0; i <= 32; i++) {
      final double norm = i / 32.0;
      final double y = (norm - 0.5) * heightSpan;
      final double angle = (norm * math.pi * 2.6) + (phase * math.pi * 4);
      final double x1 = math.sin(angle) * radiusX;
      final double x2 = math.sin(angle + math.pi) * radiusX;

      if (i == 0) {
        strand1.moveTo(x1, y);
        strand2.moveTo(x2, y);
      } else {
        strand1.lineTo(x1, y);
        strand2.lineTo(x2, y);
      }
    }

    for (int r = 0; r < rungs; r++) {
      final double norm = (r + 0.5) / rungs;
      final double y = (norm - 0.5) * heightSpan;
      final double angle = (norm * math.pi * 2.6) + (phase * math.pi * 4);
      final double x1 = math.sin(angle) * radiusX;
      final double x2 = math.sin(angle + math.pi) * radiusX;

      canvas.drawLine(
        Offset(x1, y),
        Offset(x2, y),
        Paint()
          ..color = color.withOpacity(0.35 * alpha)
          ..strokeWidth = 1.5 * scale
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.drawPath(
      strand1,
      Paint()
        ..color = color.withOpacity(0.90 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * scale
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      strand2,
      Paint()
        ..color = secondaryBio.withOpacity(0.85 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * scale
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  void _drawPhysicsWaveStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    final double baseR = 48.0 * scale;
    for (int ring = 0; ring < 2; ring++) {
      final double r = baseR * (1.0 - ring * 0.22);
      final double squash = (0.38 + 0.45 * math.sin(phase * math.pi * 2 + ring).abs()).clamp(0.30, 0.85);

      canvas.save();
      canvas.rotate((phase * math.pi * 2 * (ring.isEven ? 1 : -1)) + ring * 0.9);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 2 * squash),
        Paint()
          ..color = color.withOpacity((0.35 - ring * 0.08) * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 * scale,
      );
      canvas.restore();
    }

    final Path wave = Path();
    const int pts = 40;
    for (int i = 0; i <= pts; i++) {
      final double n = i / pts;
      final double x = (n - 0.5) * 116 * scale;
      final double env = math.sin(n * math.pi);
      final double y = math.sin((n * math.pi * 3.5) - (phase * math.pi * 4)) * 20 * scale * env;

      if (i == 0) {
        wave.moveTo(x, y);
      } else {
        wave.lineTo(x, y);
      }
    }

    canvas.drawPath(
      wave,
      Paint()
        ..color = color.withOpacity(0.92 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * scale
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawGeographyGlobeStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    final double r = 46.0 * scale;

    canvas.save();
    canvas.rotate(-0.20);

    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..color = color.withOpacity(0.07 * alpha)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..color = color.withOpacity(0.80 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7 * scale,
    );

    for (final double latFactor in [-0.5, 0.0, 0.5]) {
      final double y = latFactor * r;
      final double halfChord = math.sqrt(math.max(0.0, r * r - y * y));
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, y),
          width: halfChord * 2,
          height: halfChord * 0.34,
        ),
        Paint()
          ..color = color.withOpacity(0.32 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1 * scale,
      );
    }

    for (int m = 0; m < 3; m++) {
      final double lonAngle = ((phase * math.pi * 2) + (m * math.pi / 3)) % math.pi;
      final double widthRatio = math.cos(lonAngle).abs();
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: (r * 2 * widthRatio).clamp(2.0, r * 2),
          height: r * 2,
        ),
        Paint()
          ..color = color.withOpacity(0.36 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1 * scale,
      );
    }

    canvas.restore();
  }

  void _drawStageDots(
    Canvas canvas, {
    required Offset center,
    required double scale,
    required List<double> weights,
    required Color activeColor,
  }) {
    const double spacing = 5.0;
    final List<double> widths = weights.map((w) => (4.0 + 9.0 * w) * scale).toList();
    final double totalWidth = widths.fold(0.0, (a, b) => a + b) + (spacing * (stageCount - 1) * scale);

    double currentX = center.dx - totalWidth * 0.5;
    for (int i = 0; i < stageCount; i++) {
      final double w = widths[i];
      final RRect pill = RRect.fromRectAndRadius(
        Rect.fromLTWH(currentX, center.dy - 1.7 * scale, w, 3.4 * scale),
        Radius.circular(2 * scale),
      );
      canvas.drawRRect(
        pill,
        Paint()
          ..color = Color.lerp(
            (isDark ? Colors.white : Colors.black).withOpacity(0.12),
            activeColor,
            weights[i],
          )!,
      );
      currentX += w + spacing * scale;
    }
  }

  @override
  bool shouldRepaint(covariant _MinimalistMultiSubjectMorphPainter oldDelegate) {
    return oldDelegate.cycle != cycle || oldDelegate.motionPhase != motionPhase || oldDelegate.isDark != isDark || oldDelegate.primaryColor != primaryColor;
  }
}
