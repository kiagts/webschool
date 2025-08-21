import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/shared_components/backend/slivers/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/custom_floating_menu_button.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import 'forum_bookmark_screen.dart';
import 'post_form_screen.dart';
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
        SliverPadding(
          padding: EdgeInsets.all(10),
          sliver: SliverToBoxAdapter(
            child: buildHeader(
              context,
              searchController: controller.searchController,
              onSearchChanged: (value) {
                controller.fetchPosts(
                  sortBy: _selectedSort,
                  searchQuery: value,
                  page: 1,
                );
              },
            ),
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
    final isAdmin = userRole == 'admin';
    final theme = Theme.of(context);

    return CustomFloatingMenuButton(
      animationController: _fabController,
      isVisible: isFabVisible,
      items: [
        if (isAdmin)
          FloatingMenuItem(
            icon: Icon(Icons.folder, color: theme.colorScheme.onSurface),
            label: Text(
              AppHelper.translate('topics'),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: theme.colorScheme.onSurface,
              ),
            ),
            onTap: () => AppRoutes.pushGlobalScreen(child: const TopicsScreen()),
          ),
        FloatingMenuItem(
          icon: Icon(Icons.email, color: theme.colorScheme.onSurface),
          label: Text(
            AppHelper.translate('my_posts'),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: theme.colorScheme.onSurface,
            ),
          ),
          onTap: () => AppRoutes.pushGlobalScreen(child: const ForumBookmarkScreen()),
        ),
        FloatingMenuItem(
          icon: Icon(Icons.bookmark, color: theme.colorScheme.onSurface),
          label: Text(
            AppHelper.translate('bookmark'),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: theme.colorScheme.onSurface,
            ),
          ),
          onTap: () => AppRoutes.pushGlobalScreen(child: const ForumBookmarkScreen()),
        ),
      ],
    );
  }

  Widget buildHeader(
    BuildContext context, {
    required TextEditingController searchController,
    required Function(String) onSearchChanged,
  }) {
    final theme = Theme.of(context);
    final isMobile = ResponsiveBuilder.isMobile(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SizedBox(
          width: isMobile ? 200 : 260,
          height: 40,
          child: FormBuilderTextField(
            name: 'search',
            controller: searchController,
            onChanged: (value) {
              onSearchChanged(value ?? '');
            },
            decoration: InputDecoration(
              hintText: AppHelper.translate('search').toTitleCase(),
              hintStyle: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 14,
                color: theme.colorScheme.onSurfaceVariant.withOpacity(0.6),
              ),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: theme.colorScheme.onSurfaceVariant,
                size: 20,
              ),
              filled: true,
              fillColor: theme.colorScheme.surface,
              contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(5),
                borderSide: BorderSide(color: theme.colorScheme.outlineVariant.withOpacity(0.4), width: 0.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(5),
                borderSide: BorderSide(color: theme.colorScheme.outlineVariant.withOpacity(0.4), width: 0.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(5),
                borderSide: BorderSide(color: theme.colorScheme.primary, width: 1),
              ),
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        DynamicButton(
          onTap: () => AppRoutes.pushGlobalScreen(
            child: const PostFormScreen(),
          ),
          minimumSize: Size(45, 46),
          backgroundColor: theme.colorScheme.primary,
          hoverColor: theme.colorScheme.primaryContainer,
          strokeColor: theme.colorScheme.primary,
          borderRadius: BorderRadius.circular(5),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          builder: (isHovered) => Text(
            AppHelper.translate('ask_question').toTitleCase(),
            style: theme.textTheme.labelLarge?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isHovered ? theme.colorScheme.onPrimaryContainer : theme.colorScheme.onPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
