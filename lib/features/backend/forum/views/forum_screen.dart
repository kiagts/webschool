import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/shared_components/backend/slivers/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import 'forum_bookmark_screen.dart';
import 'topics_screendart';

class ForumScreen extends StatefulWidget {
  const ForumScreen({super.key});

  @override
  State<ForumScreen> createState() => _ForumScreenState();
}

class _ForumScreenState extends State<ForumScreen> with TickerProviderStateMixin {
  late ForumController controller;
  final ScrollController _scrollController = ScrollController();
  String _selectedSort = 'newest';
  bool _isFilterPanelVisible = false;
  late final AnimationController _fabController;
  final ValueNotifier<bool> isFabVisible = ValueNotifier(true);
  bool _isUpdatingFab = false;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ForumController());

    _fabController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _scrollController.addListener(() {
      if (_isUpdatingFab) return;
      _isUpdatingFab = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final offset = _scrollController.offset;
        debugPrint('Parent scroll offset: $offset, FAB visible: ${isFabVisible.value}');
        if (offset <= 150 && !isFabVisible.value) {
          debugPrint('Showing FAB');
          isFabVisible.value = true;
        } else if (offset > 150 && isFabVisible.value) {
          debugPrint('Hiding FAB');
          isFabVisible.value = false;
        }
        _isUpdatingFab = false;
      });
    });

    controller.fetchPosts(sortBy: _selectedSort, page: 1);
  }

  @override
  void dispose() {
    _isDisposed = true;
    Get.delete<ForumController>();
    _scrollController.dispose();
    _fabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ResponsiveBuilder(
        mobileBuilder: mobileBuilder,
        tabletBuilder: mobileBuilder,
        desktopBuilder: desktopBuilder,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: floatingButton(),
    );
  }

  Widget mobileBuilder(BuildContext context, BoxConstraints constrain) => StickyHeader(
    child: CustomScrollView(
      controller: _scrollController,
      slivers: [
        MobileSliverAppbar(),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 1200,
          ),
        ),
        SliverToBoxAdapter(child: SafeArea(top: false, child: SizedBox())),
      ],
    ),
  );

  Widget desktopBuilder(BuildContext context, BoxConstraints constrain) => Container();

  Widget floatingButton() {
    final userController = Get.find<UserController>();
    String userRole = userController.userData.value?.role ?? 'student';
    final isMobile = ResponsiveBuilder.isMobile(context);
    final isAdmin = userRole == 'admin';
    return Padding(
      padding: const EdgeInsets.only(bottom: kBottomNavigationBarHeight + 30),
      child: SlideTransition(
        position:
            Tween<Offset>(
              begin: const Offset(0, 6),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(
                parent: _fabController,
                curve: Curves.easeInOut,
              ),
            ),
        child: ValueListenableBuilder(
          valueListenable: isFabVisible,
          builder: (context, visible, child) {
            if (visible) {
              _fabController.forward();
            } else {
              _fabController.reverse();
            }
            return SpeedDial(
              overlayOpacity: 0.8,
              activeIcon: EvaIcons.plus,
              icon: EvaIcons.plus,
              useRotationAnimation: true,
              elevation: 0,
              backgroundColor: Theme.of(context).colorScheme.primary,
              activeBackgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
              animationDuration: const Duration(milliseconds: 300),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              buttonSize: const Size(45, 45),
              direction: SpeedDialDirection.up,
              spaceBetweenChildren: 10,
              iconTheme: const IconThemeData(size: 36),
              childrenButtonSize: const Size(45, 45),
              childPadding: EdgeInsets.zero,
              children: [
                if (isAdmin)
                  _buildChildButton(
                    icon: EvaIcons.folder,
                    label: AppHelper.translate('topics'),
                    bgColor: Theme.of(context).colorScheme.surface,
                    iconColor: Theme.of(context).colorScheme.onSurface,
                    onTap: () {
                      AppRoutes.pushGlobalScreen(child: const TopicsScreen());
                    },
                  ),
                _buildChildButton(
                  icon: EvaIcons.email,
                  label: AppHelper.translate('my_posts'),
                  bgColor: Theme.of(context).colorScheme.surface,
                  iconColor: Theme.of(context).colorScheme.onSurface,
                  onTap: () {
                    AppRoutes.pushGlobalScreen(child: const ForumBookmarkScreen());
                  },
                ),
                _buildChildButton(
                  icon: EvaIcons.bookmark,
                  label: AppHelper.translate('bookmark'),
                  bgColor: Theme.of(context).colorScheme.surface,
                  iconColor: Theme.of(context).colorScheme.onSurface,
                  onTap: () {
                    AppRoutes.pushGlobalScreen(child: const ForumBookmarkScreen());
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  SpeedDialChild _buildChildButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required Color bgColor,
    Color? iconColor,
  }) {
    return SpeedDialChild(
      child: Icon(icon, color: iconColor),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      label: label.toSentenceCase(),
      elevation: 0,
      labelShadow: [],
      labelBackgroundColor: Colors.transparent,
      labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.bold,
        fontSize: 15,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      backgroundColor: bgColor,
      onTap: onTap,
    );
  }
}
