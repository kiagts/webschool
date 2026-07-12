// learning_center_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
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
    return Obx(() {
      final role = user.value?.role;
      const allowedRoles = ['student', 'teacher', 'admin'];

      // --- ACCESS CONTROL CHECK ---
      if (!allowedRoles.contains(role)) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.error.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(EvaIcons.shieldOffOutline, size: 48, color: Theme.of(context).colorScheme.error),
                  ),
                  const SizedBox(height: 24),
                  Text(AppHelper.translate('access_restricted').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
                  const SizedBox(height: 8),
                  Text(
                    AppHelper.translate('you_dont_have_permission_to_access_this_page').toSentenceCase(),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).disabledColor),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: () => context.go(AppUrl.dashboard),
                    icon: const Icon(EvaIcons.arrowBackOutline, size: 18),
                    label: Text(AppHelper.translate('back_to_dashboard').toTitleCase()),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      // --- MAIN UI ---
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final isMobile = ResponsiveBuilder.isMobile(context);

      // Jika di mobile dan ada kelas yang dipilih, render halaman detailnya langsung tanpa membungkus card list
      if (isMobile && widget.selectedId != null) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: LearningCenterDetailScreen(learningCenterId: widget.selectedId!, key: ValueKey(widget.selectedId)),
        );
      }

      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // === GLOBAL HEADER ===
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Learning Community',
                    style: TextStyle(
                      fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('Connect, discuss, and learn together with your peers', style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor)),
                ],
              ),
            ),

            // === MAIN CONTENT CARD ===
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200, width: 1.5),
                  boxShadow: [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ResponsiveBuilder(
                    mobileBuilder: (context, constraints) => _buildListPanel(context),
                    tabletBuilder: (context, constraints) => _buildSplitLayout(context),
                    desktopBuilder: (context, constraints) => _buildSplitLayout(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildSplitLayout(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 320, child: _buildListPanel(context)),
        VerticalDivider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
        Expanded(
          child: Obx(
            () => controller.selectedId.value == null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(height: 200, child: SvgPicture.asset(ImageVectorPath.lc, fit: BoxFit.contain)),
                        const SizedBox(height: 24),
                        Text(AppHelper.translate('select_your_learning_community').toSentenceCase(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(AppHelper.translate('discuss_with_your_friends_and_teachers').toSentenceCase(), style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor)),
                      ],
                    ),
                  )
                : LearningCenterDetailScreen(learningCenterId: controller.selectedId.value!, key: ValueKey(controller.selectedId.value)),
          ),
        ),
      ],
    );
  }

  Widget _buildListPanel(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: buildSearch()),
        Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 12), child: buildTabsAndFilter(context)),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 16),
            child: listItem(context),
          ),
        ),
      ],
    );
  }

  Widget listItem(BuildContext context) => Obx(
    () => Column(
      children: controller.filteredLearningCenters.map((lc) {
        final isSelected = !ResponsiveBuilder.isMobile(context) && lc.id == controller.selectedId.value;
        final unreadCount = controller.unreadMessages[lc.id] ?? 0;

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                controller.selectedId.value = lc.id;
                context.go('${AppUrl.community}/${lc.id}');
              },
              borderRadius: BorderRadius.circular(10),
              hoverColor: Theme.of(context).primaryColor.withOpacity(0.05),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.08) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: isSelected ? Border(left: BorderSide(color: Theme.of(context).primaryColor, width: 3)) : null,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(
                  children: [
                    Stack(
                      children: [
                        ImageWidget(
                          imageUrl: lc.image ?? '',
                          height: 46,
                          width: 46,
                          borderRadius: 16,
                          bgColor: AppHelper.getBgImageColor(lc.id),
                          initial: AppHelper.getInitials(lc.name),
                        ),
                        Positioned(
                          bottom: -2,
                          right: -2,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                            ),
                            child: Icon(lc.visibility == 'public' ? Icons.public : Icons.lock, size: 12, color: lc.visibility == 'public' ? Theme.of(context).primaryColor : Theme.of(context).disabledColor),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lc.name,
                            style: TextStyle(fontSize: 13, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            lc.lastMessage ?? 'No message',
                            style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(LearningCenterHelper.formatTimestamp(lc.lastActivity ?? Timestamp.now()), style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
                        const SizedBox(height: 6),
                        if (unreadCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: Theme.of(context).colorScheme.error, borderRadius: BorderRadius.circular(10)),
                            child: Text(
                              '${unreadCount > 99 ? '99+' : unreadCount}',
                              style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    ),
  );

  Widget buildSearch() {
    return SizedBox(
      height: 40,
      child: TextField(
        controller: controller.searchController,
        onChanged: (_) => controller.filterList(),
        decoration: AppDecoration.customInputDecoration(
          context,
          hintText: AppHelper.translate('search').toTitleCase(),
          prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).disabledColor),
          borderRadius: 12,
        ),
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget buildTabsAndFilter(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _buildSortTab('all', AppHelper.translate('all').toSentenceCase()),
          const SizedBox(width: 8),
          _buildSortTab('public', AppHelper.translate('public').toSentenceCase()),
          const SizedBox(width: 8),
          _buildSortTab('private', AppHelper.translate('private').toSentenceCase()),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            itemBuilder: (context) => [
              if (user.value?.role == 'student')
                PopupMenuItem(
                  onTap: () => AppRoutes.pushGlobalScreen(child: LearningCenterJoinScreen()),
                  child: Row(
                    children: [
                      Icon(EvaIcons.plus, size: 18, color: Theme.of(context).disabledColor),
                      const SizedBox(width: 10),
                      Text(AppHelper.translate('join_community').toTitleCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              PopupMenuItem(
                onTap: () => controller.refreshData(context),
                child: Row(
                  children: [
                    Icon(EvaIcons.refreshOutline, size: 18, color: Theme.of(context).disabledColor),
                    const SizedBox(width: 10),
                    Text(AppHelper.translate('refresh').toTitleCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(EvaIcons.moreHorizontalOutline, size: 18, color: Theme.of(context).disabledColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSortTab(String value, String label) {
    return Obx(() {
      bool isActive = controller.selectedTab.value == value;
      return InkWell(
        onTap: () => controller.selectedTab.value = value,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: isActive ? Theme.of(context).primaryColor : Colors.transparent),
          ),
          child: Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: isActive ? FontWeight.bold : FontWeight.w500, color: isActive ? Colors.white : Theme.of(context).disabledColor),
          ),
        ),
      );
    });
  }
}
