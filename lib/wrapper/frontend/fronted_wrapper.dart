import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/frontend/components/footer.dart';
import 'package:skulhub/features/frontend/constants.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/language_button.dart';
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

// Added SingleTickerProviderStateMixin for the animation controller
class _FrontedWrapperState extends State<FrontedWrapper> with SingleTickerProviderStateMixin {
  final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();
  Rxn<UserModel> user = Get.find<UserController>().userData;
  final RxBool _isLoading = false.obs;
  String? _previousPath;

  // Animation variables
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _previousPath = widget.state.uri.path;

    // --- SETUP PULSE ANIMATION ---
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true); // Repeats back and forth continuously

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    // Don't forget to dispose of the controller to prevent memory leaks!
    _animationController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant FrontedWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.uri.path != _previousPath) {
      _isLoading.value = true;
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) {
          _isLoading.value = false;
          _previousPath = widget.state.uri.path;
        }
      });
    }
  }

  int _getSelectedIndex() {
    final path = widget.state.uri.path;
    if (path == AppUrl.home) return 0;
    if (path.startsWith(AppUrl.article)) return 1;
    if (path == AppUrl.feature) return 2;
    if (path == AppUrl.about) return 3;
    if (path == AppUrl.contact) return 4;
    return 0;
  }

  // --- WHATSAPP LAUNCHER LOGIC ---
  Future<void> _launchWhatsApp() async {
    final phone = schoolSettingController.schoolSetting.value?.phone ?? '';
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppHelper.translate("phone_number_not_available"))),
      );
      return;
    }

    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    final url = Uri.parse('https://wa.me/$cleanPhone');

    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      debugPrint('Could not launch WhatsApp for $cleanPhone');
    }
  }

  // --- ANIMATED WHATSAPP FAB ---
  Widget _buildWhatsAppFAB() {
    return ScaleTransition(
      scale: _scaleAnimation, // Wraps the FAB in our bouncing animation
      child: FloatingActionButton(
        onPressed: _launchWhatsApp,
        backgroundColor: const Color(0xFF25D366),
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(50),
        ),
        child: const Icon(
          Remix.whatsapp_fill, // Using the real WhatsApp icon now!
          color: Colors.white,
          size: 30,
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

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktop(BuildContext context, BoxConstraints constraints) {
    return Scaffold(
      backgroundColor: Colors.white,
      floatingActionButton: _buildWhatsAppFAB(),
      body: Obx(
        () => CustomScrollView(
          slivers: [
            SliverAppBar(
              automaticallyImplyLeading: false,
              elevation: 0,
              toolbarHeight: 32,
              pinned: false,
              backgroundColor: kPrimaryColor,
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(EvaIcons.phoneCall, color: Colors.white70, size: 14),
                          const SizedBox(width: 6),
                          Text(
                            schoolSettingController.schoolSetting.value?.phone ?? '',
                            style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(width: 20),
                          const Icon(EvaIcons.email, color: Colors.white70, size: 14),
                          const SizedBox(width: 6),
                          Text(
                            schoolSettingController.schoolSetting.value?.email ?? '',
                            style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      Transform.scale(
                        scale: 0.85,
                        child: const LanguageButton(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SliverAppBar(
              pinned: true,
              floating: false,
              automaticallyImplyLeading: false,
              backgroundColor: Colors.white,
              elevation: 0,
              shape: Border(bottom: BorderSide(color: Colors.grey.withOpacity(0.15), width: 1)),
              toolbarHeight: 65,
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                  ),
                  alignment: Alignment.center,
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => context.go(AppUrl.home),
                        child: ImageWidget(
                          imageUrl: (schoolSettingController.schoolSetting.value?.textLogo != null && schoolSettingController.schoolSetting.value!.textLogo!.isNotEmpty) ? schoolSettingController.schoolSetting.value!.textLogo! : (schoolSettingController.schoolSetting.value?.logo ?? ''),
                          height: 40,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildDesktopNavItem(context, 'Home', AppUrl.home, 0),
                          _buildDesktopNavItem(context, 'Feature', AppUrl.feature, 2),
                          _buildDesktopNavItem(context, 'Article', AppUrl.article, 1),
                          _buildDesktopNavItem(context, 'About', AppUrl.about, 3),
                          _buildDesktopNavItem(context, 'Contact', AppUrl.contact, 4),
                        ],
                      ),
                      const SizedBox(width: 32),
                      SizedBox(
                        height: 38,
                        child: ElevatedButton(
                          onPressed: () => context.go(AppUrl.dashboard),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kPrimaryColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          child: Text(
                            AppHelper.translate(user.value == null ? 'login' : 'dashboard').toTitleCase(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_isLoading.value) SliverFillRemaining(child: LoadingAnimationWidget()) else SliverToBoxAdapter(child: widget.child),
            SliverToBoxAdapter(child: const Footer()),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopNavItem(BuildContext context, String titleKey, String route, int index) {
    final bool isActive = _getSelectedIndex() == index;
    final color = isActive ? kPrimaryColor : Colors.grey.shade700;

    return Padding(
      padding: const EdgeInsets.only(left: 32),
      child: InkWell(
        onTap: () => context.go(route),
        overlayColor: WidgetStateProperty.all(Colors.transparent),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 200),
          style: TextStyle(
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: color,
            fontFamily: 'Roboto',
          ),
          child: Text(
            AppHelper.translate(titleKey.toLowerCase()).toTitleCase(),
          ),
        ),
      ),
    );
  }

  // --- MOBILE LAYOUT ---
  Widget _buildMobile(BuildContext context, BoxConstraints constraints) {
    return Scaffold(
      backgroundColor: Colors.white,
      drawer: _buildMobileDrawer(context),
      floatingActionButton: _buildWhatsAppFAB(),
      body: Obx(
        () => CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: Colors.white,
              elevation: 2,
              shadowColor: Colors.black12,
              toolbarHeight: 56,
              leading: Builder(
                builder: (context) => IconButton(
                  icon: const Icon(EvaIcons.menu2Outline, color: kTextColor),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
              centerTitle: true,
              title: ImageWidget(imageUrl: schoolSettingController.schoolSetting.value?.logo ?? '', height: 32),
              actions: [
                IconButton(
                  icon: const Icon(EvaIcons.personOutline, color: kPrimaryColor),
                  onPressed: () => context.go(AppUrl.dashboard),
                ),
              ],
            ),
            if (_isLoading.value) SliverFillRemaining(child: LoadingAnimationWidget()) else SliverToBoxAdapter(child: widget.child),
            SliverToBoxAdapter(child: const Footer()),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileDrawer(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.white,
      width: MediaQuery.of(context).size.width * 0.6,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
            color: kPrimaryColor,
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: ImageWidget(
                    imageUrl: schoolSettingController.schoolSetting.value?.logo ?? '',
                    height: 40,
                    width: 40,
                    borderRadius: 40,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  schoolSettingController.schoolSetting.value?.name?.toTitleCase() ?? 'School Name',
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(10),
              children: [
                _buildDrawerItem(context, 'Home', AppUrl.home, 0, EvaIcons.homeOutline),
                _buildDrawerItem(context, 'Feature', AppUrl.feature, 2, EvaIcons.starOutline),
                _buildDrawerItem(context, 'Article', AppUrl.article, 1, EvaIcons.bookOpenOutline),
                _buildDrawerItem(context, 'About', AppUrl.about, 3, EvaIcons.infoOutline),
                _buildDrawerItem(context, 'Contact', AppUrl.contact, 4, EvaIcons.phoneOutline),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(BuildContext context, String titleKey, String route, int index, IconData icon) {
    final bool isActive = _getSelectedIndex() == index;
    return ListTile(
      leading: Icon(icon, color: isActive ? kPrimaryColor : Colors.grey[600], size: 20),
      title: Text(
        AppHelper.translate(titleKey.toLowerCase()).toTitleCase(),
        style: TextStyle(
          fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
          color: isActive ? kPrimaryColor : Colors.black87,
          fontSize: 13,
        ),
      ),
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      tileColor: isActive ? kPrimaryColor.withOpacity(0.05) : null,
      onTap: () {
        context.go(route);
        Navigator.pop(context);
      },
    );
  }
}
