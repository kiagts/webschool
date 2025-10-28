import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/support_ticket/support_ticket_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/custom_floating_menu_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../components/create_ticket_dialog.dart';
import '../components/department_filter_dialog.dart';
import '../components/topics_dialog.dart';
import '../controllers/support_ticket_list_controller.dart';
import 'support_ticket_detail_screen.dart';

class SupportTicketListScreen extends StatefulWidget {
  const SupportTicketListScreen({super.key});

  @override
  State<SupportTicketListScreen> createState() => _SupportTicketListScreenState();
}

class _SupportTicketListScreenState extends State<SupportTicketListScreen> with TickerProviderStateMixin {
  Rxn<UserModel> user = Get.find<UserController>().userData;
  late SupportTicketListController controller;
  late final AnimationController _fabController;
  final ValueNotifier<bool> isFabVisible = ValueNotifier(true);
  bool _isUpdatingFab = false;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(SupportTicketListController(context: context));
    _fabController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _scrollController.addListener(() {
      if (_isUpdatingFab) return;
      _isUpdatingFab = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final offset = _scrollController.offset;
        if (offset <= 150 && !isFabVisible.value) {
          isFabVisible.value = true;
        } else if (offset > 150 && isFabVisible.value) {
          isFabVisible.value = false;
        }
        _isUpdatingFab = false;
      });
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _fabController.dispose();
    super.dispose();
    Get.delete<SupportTicketListController>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? null : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => mobileBuilder(),
        desktopBuilder: (context, constraints) => desktopBuilder(),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: floatingButton(),
    );
  }

  Widget floatingButton() {
    final theme = Theme.of(context);
    return CustomFloatingMenuButton(
      animationController: _fabController,
      isVisible: isFabVisible,
      padding: ResponsiveBuilder.isDesktop(context) ? EdgeInsets.zero : const EdgeInsets.only(bottom: kBottomNavigationBarHeight + 30),
      items: [
        if (user.value?.role == 'admin')
          FloatingMenuItem(
            icon: Icon(Remix.book_open_line, color: theme.colorScheme.onSurface),
            label: floatingText(AppHelper.translate('topics')),
            onTap: () => TopicsDialog(controller: controller, context: context).show(),
          ),
        FloatingMenuItem(
          icon: Icon(Remix.add_line, color: theme.colorScheme.onSurface),
          label: floatingText(AppHelper.translate('create_ticket')),
          onTap: () => CreateTicketDialog(controller: controller, context: context).show(),
        ),
        if (user.value?.role == 'admin')
          FloatingMenuItem(
            icon: Icon(Remix.filter_line, color: theme.colorScheme.onSurface),
            label: floatingText(AppHelper.translate('filter_department')),
            onTap: () => DepartmentFilterDialog(controller: controller, context: context).show(),
          ),
        FloatingMenuItem(
          icon: Icon(Remix.bar_chart_2_line, color: theme.colorScheme.onSurface),
          label: floatingText(AppHelper.translate('view_stats')),
          onTap: () => _showStatsDialog(),
        ),
      ],
    );
  }

  Widget floatingText(String text) => Text(
    text.toTitleCase(),
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
      fontSize: 13,
      color: Theme.of(context).colorScheme.onSurface,
    ),
  );

  Widget mobileBuilder() {
    return CustomScrollView(
      controller: _scrollController,
      cacheExtent: 10000,
      slivers: [
        MobileSliverAppbar(),
        SliverToBoxAdapter(
          child: Obx(
            () => controller.isLoading.value
                ? SizedBox(height: 400, child: LoadingAnimationWidget())
                : controller.items.isEmpty
                ? placeHolderEmptyTickets()
                : ListView.separated(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    physics: NeverScrollableScrollPhysics(),
                    controller: controller.scrollController,
                    itemCount: controller.items.length + (controller.hasMore.value ? 1 : 0),
                    separatorBuilder: (context, index) => Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                    itemBuilder: (context, index) {
                      if (index == controller.items.length && controller.hasMore.value) {
                        return Padding(
                          padding: EdgeInsets.all(kSpacing),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final ticket = controller.items[index];
                      return _buildTicketItem(ticket);
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      children: [
        DesktopAppBar(),
        SizedBox(height: kSpacing),
        Expanded(
          child: Obx(
            () => Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
                color: Theme.of(context).cardColor,
                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
                child: controller.isLoading.value
                    ? LoadingAnimationWidget()
                    : controller.items.isEmpty
                    ? placeHolderEmptyTickets()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(kSpacing),
                            child: Row(
                              spacing: kSpacing,
                              children: [
                                Icon(EvaIcons.questionMarkCircle, color: Theme.of(context).primaryColor),
                                Text(
                                  AppHelper.translate('tickets').toTitleCase(),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView.separated(
                              padding: EdgeInsets.zero,
                              controller: controller.scrollController,
                              itemCount: controller.items.length + (controller.hasMore.value ? 1 : 0),
                              separatorBuilder: (context, index) => Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                              itemBuilder: (context, index) {
                                if (index == controller.items.length && controller.hasMore.value) {
                                  return Padding(
                                    padding: EdgeInsets.all(kSpacing),
                                    child: Center(child: CircularProgressIndicator()),
                                  );
                                }
                                final ticket = controller.items[index];
                                return _buildTicketItem(ticket);
                              },
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget placeHolderEmptyTickets() => Padding(
    padding: const EdgeInsets.all(20),
    child: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: ResponsiveBuilder.isDesktop(context) ? 240 : 200,
            child: SvgPicture.asset(ImageVectorPath.happy2, fit: BoxFit.contain),
          ),
          SizedBox(height: kSpacing),
          Text(
            AppHelper.translate('no_tickets').toSentenceCase(),
            style: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).textTheme.titleLarge : Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 20),
          ),
          Text(
            AppHelper.translate('create_or_view_tickets').toSentenceCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13),
          ),
        ],
      ),
    ),
  );

  Widget _buildStatsCards() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: kSpacing),
      child: StaggeredGrid.count(
        crossAxisCount: 2,
        mainAxisSpacing: kSpacing,
        crossAxisSpacing: kSpacing,
        children: [
          _buildStatCard('open', AppHelper.translate('open'), controller.stats['open'] ?? 0),
          _buildStatCard('inProgress', AppHelper.translate('in_progress'), controller.stats['inProgress'] ?? 0),
          _buildStatCard('resolved', AppHelper.translate('resolved'), controller.stats['resolved'] ?? 0),
          _buildStatCard('closed', AppHelper.translate('closed'), controller.stats['closed'] ?? 0),
        ],
      ),
    );
  }

  Widget _buildStatCard(String status, String label, int count) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: controller.getStatusColor(status).withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: controller.getStatusColor(status)),
      ),
      child: Column(
        children: [
          Text(
            label.toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 5),
          Text(
            count.toString(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 18, color: controller.getStatusColor(status)),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketItem(SupportTicketModel ticket) {
    final student = controller.students.firstWhere(
      (user) => user.id == ticket.studentId,
      orElse: () => UserModel(id: ticket.studentId, name: '-'),
    );
    final department = controller.departments.firstWhere(
      (dept) => dept.id == ticket.departmentId,
      orElse: () => DepartmentModel(id: ticket.departmentId, name: '-'),
    );
    final topic = controller.topics.firstWhere(
      (topic) => topic.id == ticket.topicId,
      orElse: () => SupportTopicModel(id: ticket.topicId, name: '-'),
    );

    return InkWell(
      onTap: () async {
        await AppRoutes.pushGlobalScreen(
          child: SupportTicketDetailScreen(ticket: ticket),
        );
        controller.refreshData();
      },
      onLongPress: (user.value?.role == 'admin' || user.value?.role == 'adminDepartment') ? () => _showDeleteConfirmationDialog(ticket.id ?? '') : null, // Enable long press only for admins
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ImageWidget(
              width: 50,
              height: 50,
              borderRadius: 50,
              imageUrl: student.image,
              initial: AppHelper.getInitials(student.name),
              bgColor: AppHelper.getBgImageColor(student.id),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          '${department.name} | ${topic.name} - ${DateFormat('MMM dd, yyyy').format(ticket.createdAt.toDate())}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10),
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                        decoration: BoxDecoration(color: controller.getStatusColor(ticket.status ?? 'open'), borderRadius: BorderRadius.circular(50)),
                        child: Text(
                          AppHelper.translate(ticket.status ?? 'open').toTitleCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    student.name ?? '',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    ticket.title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    ticket.notice ?? '',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Add this new method in SupportTicketListScreen
  void _showDeleteConfirmationDialog(String ticketId) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
        backgroundColor: Theme.of(context).cardColor,
        title: Text(
          AppHelper.translate('delete_ticket').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          AppHelper.translate('confirm_delete_ticket'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppHelper.translate('cancel').toTitleCase()),
          ),
          TextButton(
            onPressed: () async {
              await controller.deleteTicket(ticketId);
              Navigator.pop(dialogContext);
            },
            child: Text(
              AppHelper.translate('delete').toTitleCase(),
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  void _showStatsDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
        backgroundColor: Theme.of(context).cardColor,
        title: Text(
          AppHelper.translate('ticket_stats').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Obx(
              () => controller.stats.isNotEmpty
                  ? _buildStatsCards()
                  : Text(
                      AppHelper.translate('no_stats_available'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppHelper.translate('close').toTitleCase()),
          ),
        ],
      ),
    );
  }
}
