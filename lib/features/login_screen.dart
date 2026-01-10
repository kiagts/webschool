import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:lottie/lottie.dart'; // Import Lottie
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/navigation_service.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  final userController = Get.find<UserController>();
  final navigationService = NavigationService(AppRoutes.router);

  final _formKey = GlobalKey<FormBuilderState>();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    // Ensure school settings are loaded for the logo
    if (institutionSettingController.schoolSetting.value == null) {
      institutionSettingController.schoolSetting();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Determine if we are in dark mode
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      // Dynamic background color
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF5F9FC),
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildMobileLayout(context, isDark),
        tabletBuilder: (context, constraints) => _buildTabletLayout(context, isDark),
        desktopBuilder: (context, constraints) => _buildDesktopLayout(context, isDark),
      ),
    );
  }

  // --- Mobile Layout: Animation on top, Form in a bottom sheet style ---
  Widget _buildMobileLayout(BuildContext context, bool isDark) {
    // Define gradient colors locally or use class variables if you have them
    final List<Color> gradientColors = [
      const Color(0xFF6A11CB), // Deep Purple
      const Color(0xFF2575FC), // Vibrant Blue
    ];

    return Container(
      width: double.infinity,
      height: double.infinity,
      // 1. Beautiful Gradient Background
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
      ),
      child: Center(
        // 2. ScrollView prevents overflow when keyboard opens
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 3. Animation Floating Above Card
              Container(
                height: 130,
                margin: const EdgeInsets.only(bottom: 10),
                child: Lottie.asset(
                  'assets/lottie/welcome.json',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    // Fallback if lottie fails or isn't loaded yet
                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.school_rounded, size: 60, color: Colors.white),
                    );
                  },
                ),
              ),

              // 4. The Modern Floating Form Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.25),
                      blurRadius: 25,
                      offset: const Offset(0, 10),
                      spreadRadius: -5,
                    ),
                  ],
                ),
                child: _buildLoginForm(context, isDark, isMobile: true),
              ),

              const SizedBox(height: 30),

              // Footer Text
              Text(
                institutionSettingController.schoolSetting.value?.name ?? '',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.8),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Tablet Layout: Centered Fixed-Width Card with Gradient ---
  Widget _buildTabletLayout(BuildContext context, bool isDark) {
    // Reusing the gradient from mobile for a consistent vibrant look
    final List<Color> gradientColors = [
      const Color(0xFF6A11CB), // Deep Purple
      const Color(0xFF2575FC), // Vibrant Blue
    ];

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Animation (Larger than mobile)
              Container(
                height: 180, // Increased height for tablet
                margin: const EdgeInsets.only(bottom: 24),
                child: Lottie.asset(
                  'assets/lottie/welcome.json',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      padding: const EdgeInsets.all(30),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.school_rounded, size: 80, color: Colors.white),
                    );
                  },
                ),
              ),

              // The Card
              Container(
                width: 480, // Constrained width for better ergonomics on tablets
                padding: const EdgeInsets.all(40), // More padding than mobile
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 30,
                      offset: const Offset(0, 15),
                      spreadRadius: -2,
                    ),
                  ],
                ),
                child: _buildLoginForm(context, isDark, isMobile: false),
              ),

              const SizedBox(height: 30),

              // Footer Text
              Text(
                institutionSettingController.schoolSetting.value?.name ?? '',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.8),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Desktop Layout: Split Screen (Left Animation, Right Form) ---
  Widget _buildDesktopLayout(BuildContext context, bool isDark) {
    return Row(
      children: [
        // Left Side: Hero Section / Animation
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
                  "Empowering Education",
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).primaryColor,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  "Manage your school with ease and efficiency.",
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Right Side: Login Form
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

  // --- The Core Logic & Form ---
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
          "Welcome Back!",
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
            fontSize: isMobile ? 22 : 26,
          ),
          textAlign: isMobile ? TextAlign.left : TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          "Please sign in to access your dashboard.",
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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

              // Forgot Password link
              // Align(
              //   alignment: Alignment.centerRight,
              //   child: TextButton(
              //     onPressed: () {
              //       // Navigate to forgot password
              //     },
              //     child: Text(
              //       "Forgot Password?",
              //       style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
              //     ),
              //   ),
              // ),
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
                        // Check logic after login if needed, typically controller handles nav
                      }
                    },
                    builder: (isHovered) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
                        child: Text(
                          AppHelper.translate('sign_in').toTitleCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Colors.white),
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

  // --- UI Helpers ---

  Widget _buildLabel(BuildContext context, String text) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: Theme.of(context).textTheme.bodyLarge?.color?.withOpacity(0.7),
      ),
    );
  }

  InputDecoration _inputDecoration(BuildContext context, String hint, IconData icon) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white12 : Colors.black12;

    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: Colors.grey),
      prefixIcon: Icon(icon, size: 20, color: Colors.grey),
      filled: true,
      fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.withOpacity(0.05),
      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 20),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Theme.of(context).primaryColor, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }
}
