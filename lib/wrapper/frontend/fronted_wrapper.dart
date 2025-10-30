import 'package:eva_icons_flutter/eva_icons_flutter.dart';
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
      case AppUrl.forum:
      case AppUrl.news:
      case AppUrl.noticeboard:
      case AppUrl.faq:
        return 1; // All "Blog & Info" sub-routes map to index 1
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
                  child: Obx(
                    () {
                      if ((schoolSettingController.schoolSetting.value?.phone ?? '') != '') {
                        return Row(
                          spacing: 10,
                          children: [
                            Icon(EvaIcons.phoneCall, color: kSecondaryColor),
                            Expanded(
                              child: Text(
                                schoolSettingController.schoolSetting.value!.phone!,
                                style: body(fontSize: 12, color: kSecondaryColor),
                              ),
                            ),
                            const LanguageButton(),
                          ],
                        );
                      }

                      return Row(
                        spacing: 10,
                        children: [
                          Icon(EvaIcons.email, color: kSecondaryColor),
                          Expanded(
                            child: Text(
                              schoolSettingController.schoolSetting.value?.email ?? '',
                              style: body(fontSize: 12, color: kSecondaryColor),
                            ),
                          ),
                          const LanguageButton(),
                        ],
                      );
                    },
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
                        // Blog & Info with MenuAnchor
                        // MenuAnchor(
                        //   menuChildren: [
                        //     Container(
                        //       width: 500, // Fixed width for the grid
                        //       padding: const EdgeInsets.all(kSpacing),
                        //       child: MouseRegion(
                        //         onExit: (event) {
                        //           // Optional: Add a delay before closing the menu
                        //           Future.delayed(const Duration(milliseconds: 200), () {
                        //             if (!context.mounted) return;
                        //             // Check if the mouse is still outside the menu
                        //             // This prevents immediate closing when moving to submenu
                        //           });
                        //         },
                        //         child: StaggeredGrid.count(
                        //           crossAxisCount: 2,
                        //           crossAxisSpacing: kSpacing,
                        //           mainAxisSpacing: kSpacing,
                        //           children: [
                        //             StaggeredGridTile.extent(
                        //               mainAxisExtent: 60,
                        //               crossAxisCellCount: 1,
                        //               child: _buildMenuItem(
                        //                 context: context,
                        //                 route: AppUrl.forum,
                        //                 icon: EvaIcons.messageSquareOutline,
                        //                 title: AppHelper.translate('forum').toTitleCase(),
                        //                 description: 'Join discussions and share ideas',
                        //                 isActive: widget.state.uri.path == AppUrl.forum,
                        //               ),
                        //             ),
                        //             StaggeredGridTile.extent(
                        //               mainAxisExtent: 60,
                        //               crossAxisCellCount: 1,
                        //               child: _buildMenuItem(
                        //                 context: context,
                        //                 route: AppUrl.news,
                        //                 icon: EvaIcons.fileTextOutline,
                        //                 title: AppHelper.translate('news').toTitleCase(),
                        //                 description: 'Latest updates and articles',
                        //                 isActive: widget.state.uri.path == AppUrl.news,
                        //               ),
                        //             ),
                        //             StaggeredGridTile.extent(
                        //               mainAxisExtent: 60,
                        //               crossAxisCellCount: 1,
                        //               child: _buildMenuItem(
                        //                 context: context,
                        //                 route: AppUrl.forum,
                        //                 icon: EvaIcons.radioOutline,
                        //                 title: AppHelper.translate('noticeboard').toTitleCase(),
                        //                 description: 'Official announcements and notices',
                        //                 isActive: widget.state.uri.path == AppUrl.noticeboard,
                        //               ),
                        //             ),
                        //             StaggeredGridTile.extent(
                        //               mainAxisExtent: 60,
                        //               crossAxisCellCount: 1,
                        //               child: _buildMenuItem(
                        //                 context: context,
                        //                 route: AppUrl.faq,
                        //                 icon: EvaIcons.questionMarkCircleOutline,
                        //                 title: AppHelper.translate('FAQ').toTitleCase(),
                        //                 description: 'Answers to common questions',
                        //                 isActive: widget.state.uri.path == AppUrl.faq,
                        //               ),
                        //             ),
                        //           ],
                        //         ),
                        //       ),
                        //     ),
                        //   ],
                        //   style: MenuStyle(
                        //     backgroundColor: WidgetStateProperty.all(Colors.white),
                        //     elevation: WidgetStateProperty.all(8),
                        //     shadowColor: WidgetStateProperty.all(Colors.black.withOpacity(0.1)),
                        //     surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
                        //     shape: WidgetStateProperty.all(
                        //       RoundedRectangleBorder(
                        //         borderRadius: BorderRadius.circular(8),
                        //         side: BorderSide(color: Colors.grey.shade200),
                        //       ),
                        //     ),
                        //   ),
                        //   builder: (context, controller, child) {
                        //     return MouseRegion(
                        //       onEnter: (_) => controller.open(),
                        //       // Remove onExit to prevent immediate closing
                        //       cursor: SystemMouseCursors.click,
                        //       child: GestureDetector(
                        //         onTap: () {
                        //           if (controller.isOpen) {
                        //             controller.close();
                        //           } else {
                        //             controller.open();
                        //           }
                        //         },
                        //         child: Container(
                        //           padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        //           child: Row(
                        //             mainAxisSize: MainAxisSize.min,
                        //             children: [
                        //               Text(
                        //                 AppHelper.translate('blog_&_info').toTitleCase(),
                        //                 style: TextStyle(
                        //                   fontWeight: _getSelectedIndex() == 1 ? FontWeight.bold : FontWeight.w600,
                        //                   color: _getSelectedIndex() == 1 ? Colors.black : Colors.black87,
                        //                   fontSize: 15,
                        //                 ),
                        //               ),
                        //               const SizedBox(width: 4),
                        //               Icon(
                        //                 controller.isOpen ? Icons.arrow_drop_up_sharp : Icons.arrow_drop_down_sharp,
                        //                 color: _getSelectedIndex() == 1 ? Colors.black : Colors.black87,
                        //                 size: 18,
                        //               ),
                        //             ],
                        //           ),
                        //         ),
                        //       ),
                        //     );
                        //   },
                        // ),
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
                          borderRadius: BorderRadius.circular(8),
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

  // Helper method to build each grid menu item
  Widget _buildMenuItem({
    required BuildContext context,
    required String route,
    required IconData icon,
    required String title,
    required String description,
    required bool isActive,
  }) {
    return GestureDetector(
      onTap: () => context.go(route),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 24, color: isActive ? kPrimaryColor : Colors.black87),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: isActive ? FontWeight.w600 : FontWeight.w500, color: isActive ? kPrimaryColor : Colors.black87, fontSize: 14),
                ),
                Text(
                  description,
                  style: TextStyle(fontWeight: FontWeight.normal, color: isActive ? kPrimaryColor.withOpacity(0.8) : Colors.black54, fontSize: 12),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobile(BuildContext context, BoxConstraints constraints) {
    // Define consistent TextStyle for menu items
    final selectedTextStyle = TextStyle(
      fontWeight: FontWeight.bold,
      color: Colors.black,
      fontSize: 14,
    );
    final unselectedTextStyle = TextStyle(
      fontWeight: FontWeight.w500,
      color: Colors.black87,
      fontSize: 14,
    );

    return Scaffold(
      backgroundColor: Colors.white,
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(
                color: kPrimaryColor,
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
              title: Text(
                AppHelper.translate('home').toTitleCase(),
                style: _getSelectedIndex() == 0 ? selectedTextStyle : unselectedTextStyle,
              ),
              selected: _getSelectedIndex() == 0,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              onTap: () {
                context.go(AppUrl.home);
                Navigator.pop(context);
              },
            ),
            // Theme(
            //   data: Theme.of(context).copyWith(
            //     dividerColor: Colors.transparent, // Remove border
            //     expansionTileTheme: const ExpansionTileThemeData(
            //       shape: Border(), // No border when collapsed
            //       collapsedShape: Border(), // No border when expanded
            //     ),
            //   ),
            //   child: ExpansionTile(
            //     title: Text(
            //       AppHelper.translate('blog_&_info').toTitleCase(),
            //       style: _getSelectedIndex() == 1 ? selectedTextStyle : unselectedTextStyle,
            //     ),
            //     initiallyExpanded: _getSelectedIndex() == 1, // Expand if a submenu item is active
            //     children: [
            //       ListTile(
            //         title: Text(
            //           AppHelper.translate('forum').toTitleCase(),
            //           style: widget.state.uri.path == AppUrl.forum ? selectedTextStyle : unselectedTextStyle,
            //         ),
            //         selected: widget.state.uri.path == AppUrl.forum,
            //         contentPadding: const EdgeInsets.only(left: 32, right: 16, top: 4, bottom: 4), // Indentation for submenu
            //         onTap: () {
            //           context.go(AppUrl.forum);
            //           Navigator.pop(context);
            //         },
            //       ),
            //       ListTile(
            //         title: Text(
            //           AppHelper.translate('news').toTitleCase(),
            //           style: widget.state.uri.path == AppUrl.news ? selectedTextStyle : unselectedTextStyle,
            //         ),
            //         selected: widget.state.uri.path == AppUrl.news,
            //         contentPadding: const EdgeInsets.only(left: 32, right: 16, top: 4, bottom: 4), // Indentation for submenu
            //         onTap: () {
            //           context.go(AppUrl.news);
            //           Navigator.pop(context);
            //         },
            //       ),
            //       ListTile(
            //         title: Text(
            //           AppHelper.translate('noticeboard').toTitleCase(),
            //           style: widget.state.uri.path == AppUrl.noticeboard ? selectedTextStyle : unselectedTextStyle,
            //         ),
            //         selected: widget.state.uri.path == AppUrl.noticeboard,
            //         contentPadding: const EdgeInsets.only(left: 32, right: 16, top: 4, bottom: 4), // Indentation for submenu
            //         onTap: () {
            //           context.go(AppUrl.noticeboard);
            //           Navigator.pop(context);
            //         },
            //       ),
            //       ListTile(
            //         title: Text(
            //           AppHelper.translate('faq').toTitleCase(),
            //           style: widget.state.uri.path == AppUrl.faq ? selectedTextStyle : unselectedTextStyle,
            //         ),
            //         selected: widget.state.uri.path == AppUrl.faq,
            //         contentPadding: const EdgeInsets.only(left: 32, right: 16, top: 4, bottom: 4), // Indentation for submenu
            //         onTap: () {
            //           context.go(AppUrl.faq);
            //           Navigator.pop(context);
            //         },
            //       ),
            //     ],
            //   ),
            // ),
            ListTile(
              title: Text(
                AppHelper.translate('feature').toTitleCase(),
                style: _getSelectedIndex() == 2 ? selectedTextStyle : unselectedTextStyle,
              ),
              selected: _getSelectedIndex() == 2,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              onTap: () {
                context.go(AppUrl.feature);
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: Text(
                AppHelper.translate('about').toTitleCase(),
                style: _getSelectedIndex() == 3 ? selectedTextStyle : unselectedTextStyle,
              ),
              selected: _getSelectedIndex() == 3,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              onTap: () {
                context.go(AppUrl.about);
                Navigator.pop(context);
              },
            ),
            ListTile(
              title: Text(
                AppHelper.translate('contact').toTitleCase(),
                style: _getSelectedIndex() == 4 ? selectedTextStyle : unselectedTextStyle,
              ),
              selected: _getSelectedIndex() == 4,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              onTap: () {
                context.go(AppUrl.contact);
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
