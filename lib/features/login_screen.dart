import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';

import 'package:skulhub/controller/school_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final SchoolSettingController schoolSettingController = Get.find<SchoolSettingController>();
  final userController = Get.find<UserController>();

  final _formKey = GlobalKey<FormBuilderState>();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (userController.userData.value != null) {
        userController.navigationService.replaceTo("/dashboard");
      }
    });
  }

  void _onLogin() {
    if (!_formKey.currentState!.saveAndValidate()) return;
    final formData = _formKey.currentState!.value;

    userController.login(
      context: context,
      email: formData["email"],
      password: formData["password"],
    );
  }

  Widget _buildLoginForm(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Card(
            elevation: theme.brightness == Brightness.dark ? 0 : 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: FormBuilder(
                key: _formKey,
                child: Obx(() {
                  final loading = userController.isLoading.value;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ImageWidget(
                        imageUrl: schoolSettingController.schoolSetting.value?.logo ?? '',
                        height: 70,
                      ),
                      const SizedBox(height: 16),
                      Text("Welcome Back", style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 24),

                      // Email
                      FormBuilderTextField(
                        name: "email",
                        decoration: InputDecoration(
                          labelText: "Email",
                          prefixIcon: const Icon(Icons.email_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.required(errorText: "Email required"),
                          FormBuilderValidators.email(errorText: "Invalid email"),
                        ]),
                      ),
                      const SizedBox(height: 16),

                      // Password
                      FormBuilderTextField(
                        name: "password",
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: "Password",
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            ),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.required(errorText: "Password required"),
                          FormBuilderValidators.minLength(6, errorText: "Min 6 characters"),
                        ]),
                      ),
                      const SizedBox(height: 24),

                      // Button
                      SizedBox(
                        width: double.infinity,
                        child: DynamicButton(
                          onTap: loading ? null : _onLogin,
                          backgroundColor: theme.primaryColor,
                          hoverColor: theme.primaryColorDark,
                          borderRadius: BorderRadius.circular(12),
                          builder: (hovered) {
                            if (loading) {
                              return const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation(Colors.white),
                                ),
                              );
                            }
                            return Text(
                              "Login",
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () {},
                        child: const Text("Forgot password?"),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) {
        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage("assets/images/login-bg1.jpeg"),
                fit: BoxFit.cover,
              ),
            ),
            child: _buildLoginForm(context),
          ),
        );
      },
      tabletBuilder: (context, constraints) {
        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage("assets/images/login-bg1.jpeg"),
                fit: BoxFit.cover,
              ),
            ),
            child: _buildLoginForm(context),
          ),
        );
      },
      desktopBuilder: (context, constraints) {
        return Scaffold(
          body: Row(
            children: [
              // Kiri → Lottie
              Expanded(
                flex: 4,
                child: Image.asset('assets/images/login_image.png'),
              ),
              // Kanan → Form login
              Expanded(
                flex: 5,
                child: _buildLoginForm(context),
              ),
            ],
          ),
        );
      },
    );
  }
}
