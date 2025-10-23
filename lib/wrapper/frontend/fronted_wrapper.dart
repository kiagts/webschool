import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_routes.dart';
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
  final InstitutionSettingController schoolSettingController = Get.put(InstitutionSettingController());
  Rxn<UserModel> user = Get.find<UserController>().userData;

  int _getSelectedIndex() {
    switch (widget.state.uri.path) {
      case '/':
        return 0;
      case '/news':
        return 1;
      case '/about':
        return 2;
      case '/contact':
        return 3;
      default:
        return 0;
    }
  }

  Widget _buildDesktop(BuildContext context, BoxConstraints constraints) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        slivers: [
          // Header 1 (Non-floating)
          SliverAppBar(
            automaticallyImplyLeading: false,
            backgroundColor: Colors.white,
            elevation: 0,
            toolbarHeight: 50,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                padding: EdgeInsets.symmetric(vertical: kSpacing / 2, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                decoration: BoxDecoration(
                  color: kPrimaryColor,
                ),
                alignment: Alignment.centerLeft,
                child: Row(
                  spacing: 10,
                  children: [
                    Image.asset("assets/images/raster/algeria_flag.png", height: 35),
                    Expanded(
                      child: Text(
                        'People\’s Democratic Republic of Algeria',
                        style: body(fontSize: 12, color: kSecondaryColor),
                      ),
                    ),
                    LanguageButton(),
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
            backgroundColor: Colors.transparent,
            elevation: 0,
            toolbarHeight: 70,
            flexibleSpace: FlexibleSpaceBar(
              background: Obx(
                () => Container(
                  // margin: EdgeInsets.symmetric(
                  //   vertical: kSpacing / 2,
                  //   horizontal: ResponsiveBuilder.isDesktop(context) ? (desktopContentPadding - kSpacing) : 0,
                  // ),
                  padding: EdgeInsets.symmetric(vertical: kSpacing / 5, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.9),
                    //borderRadius: BorderRadius.circular(50),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      ImageWidget(imageUrl: schoolSettingController.schoolSetting.value?.logo ?? '', height: 60),
                      SizedBox(width: 20),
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
                        icon: Icon(Icons.arrow_drop_down_sharp, color: Colors.black87),
                      ),
                      TextButton(
                        onPressed: () {},
                        style: ButtonStyle(
                          overlayColor: WidgetStateProperty.resolveWith<Color?>((states) => Colors.transparent),
                        ),
                        child: Text(
                          AppHelper.translate('gallery').toTitleCase(),
                          style: TextStyle(fontWeight: FontWeight.w600, color: Colors.black87, fontSize: 15),
                        ),
                      ),
                      TextButton(
                        onPressed: () {},
                        style: ButtonStyle(
                          overlayColor: WidgetStateProperty.resolveWith<Color?>((states) => Colors.transparent),
                        ),
                        child: Text(
                          AppHelper.translate('admission').toTitleCase(),
                          style: TextStyle(fontWeight: FontWeight.w600, color: Colors.black87, fontSize: 15),
                        ),
                      ),
                      TextButton.icon(
                        style: ButtonStyle(
                          overlayColor: WidgetStateProperty.resolveWith<Color?>((states) => Colors.transparent),
                        ),
                        iconAlignment: IconAlignment.end,
                        onPressed: () => context.go('/contact'),
                        label: Text(
                          AppHelper.translate('help').toTitleCase(),
                          style: TextStyle(
                            fontWeight: _getSelectedIndex() == 3 ? FontWeight.bold : FontWeight.w600,
                            color: _getSelectedIndex() == 3 ? Colors.black : Colors.black87,
                            fontSize: 15,
                          ),
                        ),
                        icon: Icon(Icons.arrow_drop_down_sharp, color: Colors.black87),
                      ),
                      Spacer(),
                      DynamicButton(
                        backgroundColor: kSecondaryColor,
                        hoverColor: kSecondaryColor,
                        minimumSize: Size(100, 48),
                        borderRadius: BorderRadius.circular(30),
                        onTap: () => context.go(AppUrl.dashboard),
                        builder: (isHovered) {
                          return Text(
                            AppHelper.translate(user.value == null ? 'login' : 'dashboard').toTitleCase(),
                            style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 14),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: widget.child,
          ),
        ],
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
              decoration: BoxDecoration(
                color: Colors.blue,
              ),
              child: Obx(
                () => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ImageWidget(imageUrl: schoolSettingController.schoolSetting.value?.logo ?? '', height: 60),
                    SizedBox(height: 10),
                    Text(
                      schoolSettingController.schoolSetting.value?.name?.toTitleCase() ?? 'School Name',
                      style: TextStyle(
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
      appBar: AppBar(
        title: Obx(
          () => ImageWidget(imageUrl: schoolSettingController.schoolSetting.value?.logo ?? '', height: 40),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.zero,
        child: widget.child,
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
