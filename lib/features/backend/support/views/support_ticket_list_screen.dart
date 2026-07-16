import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/support_ticket/support_ticket_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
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
  final String? selectedId;

  const SupportTicketListScreen({super.key, this.selectedId});

  @override
  State<SupportTicketListScreen> createState() => _SupportTicketListScreenState();
}

class _SupportTicketListScreenState extends State<SupportTicketListScreen> {
  Rxn<UserModel> user = Get.find<UserController>().userData;
  late SupportTicketListController controller;
  final ScrollController _scrollController = ScrollController();

  final RxnString selectedId = RxnString();

  @override
  void initState() {
    super.initState();
    controller = Get.put(SupportTicketListController(context: context));
    selectedId.value = widget.selectedId;
  }

  @override
  void didUpdateWidget(covariant SupportTicketListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedId != oldWidget.selectedId) {
      selectedId.value = widget.selectedId;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
    Get.delete<SupportTicketListController>();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBuilder.isMobile(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(20)),
          boxShadow: isMobile ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, -2))],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(20)),
          child: Container(
            color: theme.cardColor,
            child: ResponsiveBuilder(
              mobileBuilder: (context, constraints) => _buildListPanel(context),
              tabletBuilder: (context, constraints) => _buildSplitLayout(context),
              desktopBuilder: (context, constraints) => _buildSplitLayout(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSplitLayout(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 320, child: _buildListPanel(context)),
        VerticalDivider(color: Theme.of(context).dividerColor.withOpacity(0.1), width: 1, thickness: 1),
        Expanded(
          child: Obx(() {
            if (selectedId.value == null) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: 140,
                      child: SvgPicture.asset(ImageVectorPath.lc, fit: BoxFit.contain),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppHelper.translate('select_ticket').toSentenceCase(),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Text(AppHelper.translate('view_ticket_details_here').toSentenceCase(), style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)),
                  ],
                ),
              );
            }

            final ticket = controller.items.firstWhereOrNull((t) => t.id == selectedId.value);
            if (ticket == null) {
              return Center(
                child: Text('Ticket not found', style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor)),
              );
            }
            return SupportTicketDetailScreen(ticketId: ticket.id ?? '', key: ValueKey(selectedId.value));
          }),
        ),
      ],
    );
  }

  Widget _buildListPanel(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(EvaIcons.questionMarkCircle, color: Theme.of(context).primaryColor, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate('tickets').toTitleCase(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ],
              ),

              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _showMenuBottomSheet(context),
                  borderRadius: BorderRadius.circular(8),
                  hoverColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Row(
                      children: [
                        Icon(Remix.menu_add_line, size: 16, color: Theme.of(context).colorScheme.onSurface),
                        const SizedBox(width: 6),
                        Text(
                          AppHelper.translate('menu').toTitleCase(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Obx(
            () => controller.isLoading.value
                ? LoadingAnimationWidget()
                : controller.items.isEmpty
                ? placeHolderEmptyTickets()
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 20),
                    controller: ResponsiveBuilder.isMobile(context) ? _scrollController : controller.scrollController,
                    itemCount: controller.items.length + (controller.hasMore.value ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == controller.items.length && controller.hasMore.value) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        );
                      }
                      final ticket = controller.items[index];
                      return _buildTicketItem(ticket, context);
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildTicketItem(SupportTicketModel ticket, BuildContext context) {
    final department = controller.departments.firstWhere(
      (dept) => dept.id == ticket.departmentId,
      orElse: () => DepartmentModel(id: ticket.departmentId ?? '', name: 'General'),
    );
    final topic = controller.topics.firstWhere(
      (topic) => topic.id == ticket.topicId,
      orElse: () => SupportTopicModel(id: ticket.topicId, name: '-'),
    );

    final isSelected = !ResponsiveBuilder.isMobile(context) && ticket.id == selectedId.value;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () async {
            if (ResponsiveBuilder.isMobile(context)) {
              await context.push('${AppUrl.support}/${ticket.id}');
            } else {
              context.go('${AppUrl.support}?id=${ticket.id}');
            }
          },
          onLongPress: (user.value?.role == 'admin' || user.value?.role == 'adminDepartment') ? () => _showDeleteConfirmationDialog(ticket.id ?? '') : null,
          borderRadius: BorderRadius.circular(10),
          hoverColor: Theme.of(context).primaryColor.withOpacity(0.04),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.06) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ImageWidget(
                  width: 42,
                  height: 42,
                  borderRadius: 12,
                  imageUrl: ticket.userImage,
                  initial: AppHelper.getInitials(ticket.userName),
                  bgColor: AppHelper.getBgImageColor(ticket.userId),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // BARIS 1: Title & Tanggal
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              ticket.title,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('MMM dd').format(ticket.createdAt.toDate()),
                            style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),

                      // BARIS 2: Nama Pengirim
                      Text(
                        ticket.userName,
                        style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),

                      // BARIS 3: Status, Role, Dept/Topic ditaruh di bawah agar lega
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 6),
                            decoration: BoxDecoration(
                              color: controller.getStatusColor(ticket.status ?? 'open').withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              AppHelper.translate(ticket.status ?? 'open').toTitleCase(),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: controller.getStatusColor(ticket.status ?? 'open')),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Theme.of(context).disabledColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              ticket.userRole.toTitleCase(),
                              style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${department.name} | ${topic.name}',
                              style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMenuBottomSheet(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (bottomSheetContext) {
        return Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 16),
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppHelper.translate('menu').toTitleCase(),
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(bottomSheetContext),
                        icon: Icon(EvaIcons.close, size: 18, color: theme.disabledColor),
                        style: IconButton.styleFrom(backgroundColor: theme.scaffoldBackgroundColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (user.value?.role == 'admin') ...[
                        _buildBottomSheetItem(
                          context: context,
                          icon: Remix.book_open_line,
                          label: 'topics',
                          color: Colors.blue,
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            TopicsDialog(controller: controller, context: context).show();
                          },
                        ),
                        const SizedBox(height: 10),
                      ],

                      if (user.value?.role != 'admin' && user.value?.role != 'adminDepartment') ...[
                        _buildBottomSheetItem(
                          context: context,
                          icon: Remix.add_line,
                          label: 'create_ticket',
                          color: const Color(0xFFE56A63),
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            CreateTicketDialog(controller: controller, context: context).show();
                          },
                        ),
                        const SizedBox(height: 10),
                      ],

                      if (user.value?.role == 'admin') ...[
                        _buildBottomSheetItem(
                          context: context,
                          icon: Remix.filter_line,
                          label: 'filter_department',
                          color: Colors.orange,
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            DepartmentFilterDialog(controller: controller, context: context).show();
                          },
                        ),
                        const SizedBox(height: 10),
                      ],

                      _buildBottomSheetItem(
                        context: context,
                        icon: Remix.bar_chart_2_line,
                        label: 'view_stats',
                        color: Colors.purple,
                        onTap: () {
                          Navigator.pop(bottomSheetContext);
                          _showStatsDialog();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomSheetItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                AppHelper.translate(label).toTitleCase(),
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            Icon(EvaIcons.arrowIosForwardOutline, color: theme.disabledColor, size: 18),
          ],
        ),
      ),
    );
  }

  Widget placeHolderEmptyTickets() => Padding(
    padding: const EdgeInsets.all(16),
    child: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 140,
            child: SvgPicture.asset(ImageVectorPath.happy2, fit: BoxFit.contain),
          ),
          const SizedBox(height: 16),
          Text(
            AppHelper.translate('no_tickets').toSentenceCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            AppHelper.translate('create_or_view_tickets').toSentenceCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12, color: Theme.of(context).disabledColor),
          ),
        ],
      ),
    ),
  );

  Widget _buildStatsCards() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: StaggeredGrid.count(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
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
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: controller.getStatusColor(status).withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label.toTitleCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            count.toString(),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: controller.getStatusColor(status)),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmationDialog(String ticketId) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        title: Text(
          AppHelper.translate('delete_ticket').toTitleCase(),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        content: Text(
          AppHelper.translate('confirm_delete_ticket'),
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppHelper.translate('cancel').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
          TextButton(
            onPressed: () async {
              await controller.deleteTicket(ticketId);
              if (mounted) Navigator.pop(dialogContext);
            },
            child: Text(
              AppHelper.translate('delete').toTitleCase(),
              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w500),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        title: Text(
          AppHelper.translate('ticket_stats').toTitleCase(),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        content: SizedBox(
          width: 320,
          child: SingleChildScrollView(
            child: Obx(
              () => controller.stats.isNotEmpty
                  ? _buildStatsCards()
                  : Center(
                      child: Text(
                        AppHelper.translate('no_stats_available'),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppHelper.translate('close').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}
