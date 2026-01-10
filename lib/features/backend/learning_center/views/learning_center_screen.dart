import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:badges/badges.dart' as badges;

import '../controllers/learning_center_controller.dart';
import '../helpers/learning_center_helper.dart';
import 'learning_center_detail_screen.dart';
import 'learning_center_join_screen.dart';

class LearningCenterScreen extends StatefulWidget {
  final Widget child;
  final String? selectedId;

  const LearningCenterScreen({super.key, required this.child, this.selectedId});

  @override
  State<LearningCenterScreen> createState() => _LearningCenterScreenState();
}

class _LearningCenterScreenState extends State<LearningCenterScreen> {
  Rxn<UserModel> user = Get.find<UserController>().userData;

  final LearningCenterController controller = Get.find<LearningCenterController>();

  @override
  void initState() {
    super.initState();

    if (widget.selectedId != null) {
      controller.selectedId.value = widget.selectedId!;
    } else {
      controller.selectedId.value = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // --- ACCESS CONTROL CHECK ---
    return Obx(() {
      final role = user.value?.role;
      const allowedRoles = ['student', 'teacher', 'admin'];

      // If user role is NOT in the allowed list, show unauthorized screen
      if (!allowedRoles.contains(role)) {
        return Scaffold(
          backgroundColor: Theme.of(context).colorScheme.background,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.error.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      EvaIcons.shieldOffOutline,
                      size: 48,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    AppHelper.translate('access_restricted').toTitleCase(),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppHelper.translate('you_dont_have_permission_to_access_this_page').toSentenceCase(),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: () => context.go(AppUrl.dashboard),
                    icon: const Icon(EvaIcons.arrowBackOutline, size: 18),
                    label: Text(AppHelper.translate('back_to_dashboard').toTitleCase()),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Theme.of(context).dividerColor),
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      // --- AUTHORIZED CONTENT ---
      return Scaffold(
        backgroundColor: ResponsiveBuilder.isDesktop(context) ? null : Theme.of(context).cardColor,
        body: ResponsiveBuilder(
          mobileBuilder: (context, constraints) => mobileBuilder(context, widget.child),
          tabletBuilder: (context, constraints) => tabletBuilder(context, widget.child),
          desktopBuilder: (context, constraints) => desktopBuilder(context, widget.child),
        ),
      );
    });
  }

  Widget mobileBuilder(BuildContext context, Widget child) {
    final isList = widget.selectedId == null; // If no id, show list; else show child (detail)
    if (!isList) {
      return LearningCenterDetailScreen(
        learningCenterId: widget.selectedId!,
        key: ValueKey(widget.selectedId),
      ); // Full screen detail on mobile
    }
    return CustomScrollView(
      slivers: [
        MobileSliverAppbar(),
        SliverToBoxAdapter(
          child: Container(color: Theme.of(context).cardColor, padding: EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0), child: buildSearch()),
        ),
        SliverStickyHeader.builder(
          builder: (context, state) {
            return Container(color: Theme.of(context).cardColor, padding: EdgeInsets.fromLTRB(kSpacing, kSpacing * 2, kSpacing, kSpacing), child: buildTabsAndFilter(context));
          },
          sliver: SliverToBoxAdapter(
            child: listItem(context),
          ),
        ),
      ],
    );
  }

  Widget tabletBuilder(BuildContext context, Widget child) {
    return Column(
      children: [
        MobileAppbar(),
        SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 250,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(padding: EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0), child: buildSearch()),
                        Padding(padding: EdgeInsets.fromLTRB(kSpacing, kSpacing * 2, kSpacing, kSpacing), child: buildTabsAndFilter(context)),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.zero,
                            child: listItem(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  VerticalDivider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
                  Expanded(
                    child: Obx(
                      () => controller.selectedId.value == null
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(height: 240, child: SvgPicture.asset(ImageVectorPath.lc, fit: BoxFit.contain)),
                                  SizedBox(height: kSpacing),
                                  Text(
                                    AppHelper.translate('select_your_learning_community').toSentenceCase(),
                                    style: Theme.of(context).textTheme.titleLarge,
                                  ),
                                  Text(
                                    AppHelper.translate('discuss_with_your_friends_and_teachers').toSentenceCase(),
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            )
                          : LearningCenterDetailScreen(
                              learningCenterId: controller.selectedId.value!,
                              key: ValueKey(controller.selectedId.value),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget desktopBuilder(BuildContext context, Widget child) {
    return Column(
      children: [
        DesktopAppBar(),
        SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 300,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(padding: EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0), child: buildSearch()),
                        Padding(padding: EdgeInsets.fromLTRB(kSpacing, kSpacing * 2, kSpacing, kSpacing), child: buildTabsAndFilter(context)),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.zero,
                            child: listItem(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  VerticalDivider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
                  Expanded(
                    child: Obx(
                      () => controller.selectedId.value == null
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(height: 240, child: SvgPicture.asset(ImageVectorPath.lc, fit: BoxFit.contain)),
                                  SizedBox(height: kSpacing),
                                  Text(
                                    AppHelper.translate('select_your_learning_community').toSentenceCase(),
                                    style: Theme.of(context).textTheme.titleLarge,
                                  ),
                                  Text(
                                    AppHelper.translate('discuss_with_your_friends_and_teachers').toSentenceCase(),
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            )
                          : LearningCenterDetailScreen(
                              learningCenterId: controller.selectedId.value!,
                              key: ValueKey(controller.selectedId.value),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget listItem(BuildContext context) => Obx(
    () => Column(
      children: controller.filteredLearningCenters.map((lc) {
        final isSelected = ResponsiveBuilder.isDesktop(context) && lc.id == controller.selectedId.value;
        final unreadCount = controller.unreadMessages[lc.id] ?? 0;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: kSpacing),
          child: InkWell(
            splashColor: Colors.transparent,
            hoverColor: Colors.transparent,
            onTap: () {
              controller.selectedId.value = lc.id;
              context.go('${AppUrl.community}/${lc.id}');
            },
            child: Container(
              decoration: isSelected ? BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)) : null,
              padding: EdgeInsets.all(8),
              child: Row(
                children: [
                  Stack(
                    children: [
                      ImageWidget(
                        imageUrl: lc.image ?? '',
                        height: 50,
                        width: 50,
                        borderRadius: 40,
                        bgColor: AppHelper.getBgImageColor(lc.id),
                        initial: AppHelper.getInitials(lc.name),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.background,
                            shape: BoxShape.circle,
                            border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
                          ),
                          child: Icon(
                            lc.visibility == 'public' ? Icons.public : Icons.lock,
                            size: 16,
                            color: lc.visibility == 'public' ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lc.name,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 5),
                        Text(
                          lc.lastMessage ?? 'No message',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        LearningCenterHelper.formatTimestamp(lc.lastActivity ?? Timestamp.now()),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 5),
                      badges.Badge(
                        showBadge: unreadCount > 0,
                        badgeStyle: badges.BadgeStyle(shape: badges.BadgeShape.circle, badgeColor: Theme.of(context).colorScheme.error),
                        badgeContent: Text(
                          '${unreadCount > 99 ? '99+' : unreadCount}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    ),
  );

  Widget buildSearch() {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller.searchController,
        onChanged: (value) {
          controller.filterList();
        },
        decoration: AppDecoration.customInputDecoration(
          context,
          hintText: AppHelper.translate('search').toTitleCase(),
          prefixIcon: Icon(Icons.search, size: 20),
          borderRadius: 30,
        ),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
      ),
    );
  }

  Widget buildTabsAndFilter(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          _buildSortTab('all', AppHelper.translate('all').toSentenceCase()),
          const SizedBox(width: 8),
          _buildSortTab('public', AppHelper.translate('public').toSentenceCase()),
          const SizedBox(width: 8),
          _buildSortTab('private', AppHelper.translate('private').toSentenceCase()),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            itemBuilder: (context) {
              TextStyle? textStyle() => Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6));
              return [
                if (user.value?.role == 'student')
                  PopupMenuItem(
                    onTap: () => AppRoutes.pushGlobalScreen(child: LearningCenterJoinScreen()),
                    child: Row(
                      children: [
                        Icon(EvaIcons.plus, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                        SizedBox(width: 8),
                        Text(AppHelper.translate('join_community').toTitleCase(), style: textStyle()),
                      ],
                    ),
                  ),
                PopupMenuItem(
                  onTap: () => controller.refreshData(context),
                  child: Row(
                    children: [
                      Icon(EvaIcons.refreshOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                      SizedBox(width: 8),
                      Text(AppHelper.translate('refresh').toTitleCase(), style: textStyle()),
                    ],
                  ),
                ),
              ];
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2)),
                borderRadius: BorderRadius.circular(kBorderRadius),
              ),
              child: Icon(
                Icons.add,
                size: 20,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSortTab(String value, String label) {
    return Obx(
      () => InkWell(
        splashColor: Colors.transparent,
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        onTap: () {
          controller.selectedTab.value = value;
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: controller.selectedTab.value == value ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.transparent,
            border: Border.all(color: controller.selectedTab.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            borderRadius: BorderRadius.circular(kBorderRadius),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              color: controller.selectedTab.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ),
      ),
    );
  }
}
