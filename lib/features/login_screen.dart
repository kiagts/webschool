import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/navigation_service.dart';
import 'package:skulhub/config/themes/app_decoration.dart';

import 'package:skulhub/controller/school_setting_controller.dart';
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
  final SchoolSettingController schoolSettingController = Get.find<SchoolSettingController>();
  final userController = Get.find<UserController>();
  final navigationService = NavigationService(AppRoutes.router);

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
            elevation: 0,
            color: Theme.of(context).cardColor.withOpacity(0.9),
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
                      SizedBox(height: 20),
                      ImageWidget(
                        imageUrl: schoolSettingController.schoolSetting.value?.logo ?? '',
                        height: 100,
                      ),
                      Text(schoolSettingController.schoolSetting.value?.name ?? '', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 15)),
                      const SizedBox(height: 24),
                      // Email
                      FormBuilderTextField(
                        name: "email",
                        style: theme.textTheme.bodyMedium!,

                        decoration: AppDecoration.customInputDecoration(
                          context,
                          bgColor: Theme.of(context).cardColor.withOpacity(0.8),
                          hintText: AppHelper.translate('email').toTitleCase(),
                          prefixIcon: Icon(Icons.email_outlined, size: 20),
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
                        style: theme.textTheme.bodyMedium!,

                        decoration: AppDecoration.customInputDecoration(
                          context,
                          bgColor: Theme.of(context).cardColor.withOpacity(0.8),
                          hintText: AppHelper.translate('password').toTitleCase(),
                          prefixIcon: Icon(Icons.lock_outlined, size: 20),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            ),
                            onPressed: () => setState(() => _obscure = !_obscure),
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
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white,
                              ),
                            );
                          },
                        ),
                      ),

                      // const SizedBox(height: 16),
                      // DynamicButton(
                      //   onTap: () => navigationService.replaceTo('/'),
                      //   backgroundColor: theme.primaryColor,
                      //   hoverColor: theme.primaryColorDark,
                      //   borderRadius: BorderRadius.circular(12),
                      //   minimumSize: Size(50, 50),
                      //   padding: EdgeInsets.all(15),
                      //   builder: (hovered) {
                      //     return Icon(EvaIcons.home);
                      //   },
                      // ),
                      SizedBox(height: 20),

                      // const SizedBox(height: 16),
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
          backgroundColor: Colors.deepPurple,
          body: Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage("assets/images/raster/login-bg.jpg"),
                fit: BoxFit.cover,
              ),
            ),
            child: _buildLoginForm(context),
          ),
        );
      },
      desktopBuilder: (context, constraints) {
        return Scaffold(
          backgroundColor: Colors.deepPurple,
          body: Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage("assets/images/raster/login-bg.jpg"),
                fit: BoxFit.cover,
              ),
            ),
            child: Row(
              children: [
                // Kiri → Lottie
                Expanded(
                  flex: 4,
                  child: Padding(
                    padding: const EdgeInsets.all(40),
                    child: Image.asset('assets/images/raster/login-image.png'),
                  ),
                ),
                // Kanan → Form login
                Expanded(
                  flex: 4,
                  child: _buildLoginForm(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
