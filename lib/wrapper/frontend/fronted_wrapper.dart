import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/frontend/components/footer.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/features/frontend/text_style.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class FrontedWrapper extends StatefulWidget {
  final Widget child;
  final GoRouterState state;
  const FrontedWrapper({super.key, required this.state, required this.child});

  @override
  State<FrontedWrapper> createState() => _FrontedWrapperState();
}

class _FrontedWrapperState extends State<FrontedWrapper> {
  final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();
  Rxn<UserModel> user = Get.find<UserController>().userData;
  final RxBool _isLoading = false.obs; // Reactive loading state
  String? _previousPath; // Store previous URL path

  @override
  void initState() {
    super.initState();
    _previousPath = widget.state.uri.path; // Initialize with current path
  }

  @override
  void didUpdateWidget(covariant FrontedWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Detect URL change
    if (widget.state.uri.path != _previousPath) {
      _isLoading.value = true; // Show loading animation
      // Simulate loading delay (adjust duration as needed)
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _isLoading.value = false; // Hide loading animation
          _previousPath = widget.state.uri.path; // Update previous path
        }
      });
    }
  }

  int _getSelectedIndex() {
    switch (widget.state.uri.path) {
      case AppUrl.home:
        return 0;
      case AppUrl.academyManagement:
        return 1;
      case AppUrl.feature:
        return 2;
      case AppUrl.about:
        return 3;
      case AppUrl.contact:
        return 4;
      default:
        return 0;
    }
  }

  Widget _buildDesktop(BuildContext context, BoxConstraints constraints) {
    return Scaffold(
      backgroundColor: Colors.white,

      body: Obx(
        () => CustomScrollView(
          slivers: [
            // Header 1 (Non-floating)
            SliverAppBar(
              automaticallyImplyLeading: false,
              elevation: 0,
              toolbarHeight: 40,
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  padding: EdgeInsets.symmetric(
                    vertical: kSpacing / 2,
                    horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                  ),
                  decoration: const BoxDecoration(
                    color: kPrimaryColor,
                  ),
                  alignment: Alignment.centerLeft,
                  child: Row(
                    spacing: 10,
                    children: [
                      Image.asset("assets/images/raster/algeria_flag.png", height: 35),
                      Expanded(
                        child: Text(
                          'People’s Democratic Republic of Algeria',
                          style: body(fontSize: 12, color: kSecondaryColor),
                        ),
                      ),
                      const LanguageButton(),
                    ],
                  ),
                ),
              ),
            ),
            // Header 2 (Floating)
            SliverAppBar(
              floating: true,
              snap: true,
              automaticallyImplyLeading: false,
              backgroundColor: Colors.white.withOpacity(0.8),
              elevation: 0,
              toolbarHeight: 70,
              flexibleSpace: FlexibleSpaceBar(
                background: Obx(
                  () => Container(
                    padding: EdgeInsets.symmetric(
                      vertical: kSpacing / 5,
                      horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                    ),
                    // decoration: BoxDecoration(
                    //   //color: Colors.white.withOpacity(0.9),
                    // ),
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        ImageWidget(imageUrl: schoolSettingController.schoolSetting.value?.logo ?? '', height: 60),
                        const SizedBox(width: 20),
                        TextButton(
                          onPressed: () => context.go(AppUrl.home),
                          style: ButtonStyle(
                            overlayColor: WidgetStateProperty.resolveWith<Color?>((states) => Colors.transparent),
                          ),
                          child: Text(
                            AppHelper.translate('home').toTitleCase(),
                            style: TextStyle(
                              fontWeight: _getSelectedIndex() == 0 ? FontWeight.bold : FontWeight.w600,
                              color: _getSelectedIndex() == 0 ? Colors.black : Colors.black87,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          style: ButtonStyle(
                            overlayColor: WidgetStateProperty.resolveWith<Color?>((states) => Colors.transparent),
                          ),
                          iconAlignment: IconAlignment.end,
                          onPressed: () {},
                          label: Text(
                            AppHelper.translate('blog_&_info').toTitleCase(),
                            style: TextStyle(
                              fontWeight: _getSelectedIndex() == 1 ? FontWeight.bold : FontWeight.w600,
                              color: _getSelectedIndex() == 1 ? Colors.black : Colors.black87,
                              fontSize: 15,
                            ),
                          ),
                          icon: const Icon(Icons.arrow_drop_down_sharp, color: Colors.black87),
                        ),
                        TextButton(
                          onPressed: () => context.go(AppUrl.feature),
                          style: ButtonStyle(
                            overlayColor: WidgetStateProperty.resolveWith<Color?>((states) => Colors.transparent),
                          ),
                          child: Text(
                            AppHelper.translate('feature').toTitleCase(),
                            style: TextStyle(
                              fontWeight: _getSelectedIndex() == 2 ? FontWeight.bold : FontWeight.w600,
                              color: _getSelectedIndex() == 2 ? Colors.black : Colors.black87,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go(AppUrl.about),
                          style: ButtonStyle(
                            overlayColor: WidgetStateProperty.resolveWith<Color?>((states) => Colors.transparent),
                          ),
                          child: Text(
                            AppHelper.translate('about').toTitleCase(),
                            style: TextStyle(
                              fontWeight: _getSelectedIndex() == 3 ? FontWeight.bold : FontWeight.w600,
                              color: _getSelectedIndex() == 3 ? Colors.black : Colors.black87,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go(AppUrl.contact),
                          style: ButtonStyle(
                            overlayColor: WidgetStateProperty.resolveWith<Color?>((states) => Colors.transparent),
                          ),
                          child: Text(
                            AppHelper.translate('contact').toTitleCase(),
                            style: TextStyle(
                              fontWeight: _getSelectedIndex() == 4 ? FontWeight.bold : FontWeight.w600,
                              color: _getSelectedIndex() == 4 ? Colors.black : Colors.black87,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const Spacer(),
                        DynamicButton(
                          backgroundColor: kSecondaryColor,
                          hoverColor: kSecondaryColor,
                          minimumSize: const Size(100, 48),
                          borderRadius: BorderRadius.circular(30),
                          onTap: () => context.go(AppUrl.dashboard),
                          builder: (isHovered) {
                            return Text(
                              AppHelper.translate(user.value == null ? 'login' : 'dashboard').toTitleCase(),
                              style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 14),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Main content
            if (_isLoading.value)
              SliverFillRemaining(
                child: LoadingAnimationWidget(),
              )
            else
              SliverToBoxAdapter(
                child: Transform.translate(offset: Offset(0, -70), child: widget.child),
              ),
            SliverToBoxAdapter(
              child: const Footer(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobile(BuildContext context, BoxConstraints constraints) {
    return Scaffold(
      backgroundColor: Colors.white,
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(
                color: Colors.blue,
              ),
              child: Obx(
                () => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ImageWidget(imageUrl: schoolSettingController.schoolSetting.value?.logo ?? '', height: 60),
                    const SizedBox(height: 10),
                    Text(
                      schoolSettingController.schoolSetting.value?.name?.toTitleCase() ?? 'School Name',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ListTile(
              title: const Text('Home'),
              selected: _getSelectedIndex() == 0,
              onTap: () {
                context.go('/');
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: const Text('News'),
              selected: _getSelectedIndex() == 1,
              onTap: () {
                context.go('/news');
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: const Text('About'),
              selected: _getSelectedIndex() == 2,
              onTap: () {
                context.go('/about');
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: const Text('Contact'),
              selected: _getSelectedIndex() == 3,
              onTap: () {
                context.go('/contact');
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: Text(AppHelper.translate(user.value == null ? 'login' : 'dashboard').toTitleCase()),
              onTap: () {
                context.go(AppUrl.dashboard);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
      body: Obx(
        () => CustomScrollView(
          slivers: [
            // Header 2 (Floating)
            SliverAppBar(
              floating: true,
              snap: true,
              backgroundColor: Colors.white.withOpacity(0.9),
              elevation: 0,
              toolbarHeight: 50,
              centerTitle: false,
              title: ImageWidget(imageUrl: schoolSettingController.schoolSetting.value?.logo ?? '', height: 40),
              actions: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: kSpacing / 2, horizontal: kSpacing),
                  child: DynamicButton(
                    backgroundColor: kSecondaryColor,
                    hoverColor: kSecondaryColor,
                    minimumSize: const Size(80, 45),
                    borderRadius: BorderRadius.circular(30),
                    onTap: () => context.go(AppUrl.dashboard),
                    builder: (isHovered) {
                      return Text(
                        AppHelper.translate(user.value == null ? 'login' : 'dashboard').toTitleCase(),
                        style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 14),
                      );
                    },
                  ),
                ),
              ],
            ),
            // Main content
            if (_isLoading.value)
              SliverFillRemaining(
                child: LoadingAnimationWidget(),
              )
            else
              SliverToBoxAdapter(
                child: widget.child,
              ),
            SliverToBoxAdapter(
              child: const Footer(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: _buildMobile,
      desktopBuilder: _buildDesktop,
    );
  }
}
