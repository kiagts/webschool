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
  final String? selectedId;

  const SupportTicketListScreen({super.key, this.selectedId});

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

  final RxnString selectedId = RxnString();

  @override
  void initState() {
    super.initState();
    controller = Get.put(SupportTicketListController(context: context));
    selectedId.value = widget.selectedId;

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
  void didUpdateWidget(covariant SupportTicketListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedId != oldWidget.selectedId) {
      selectedId.value = widget.selectedId;
    }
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
    final isMobile = ResponsiveBuilder.isMobile(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(20)),
          // Menghilangkan border agar lebih seamless dan clean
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
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: floatingButton(),
    );
  }

  Widget _buildSplitLayout(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 300, child: _buildListPanel(context)), // Dibuat lebih compact dari 320 ke 300
        // Mempertipis divider agar tidak harsh
        VerticalDivider(color: Theme.of(context).dividerColor.withOpacity(0.1), width: 1, thickness: 1),
        Expanded(
          child: Obx(() {
            if (selectedId.value == null) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: 140, // Dibuat lebih kecil & compact
                      // Menggunakan vektor lain agar tidak kembar dengan empty panel sebelah kiri
                      child: SvgPicture.asset(ImageVectorPath.lc, fit: BoxFit.contain),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppHelper.translate('select_ticket').toSentenceCase(),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600), // Teks lebih soft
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
            return SupportTicketDetailScreen(ticket: ticket, key: ValueKey(selectedId.value));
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
            children: [
              Icon(EvaIcons.questionMarkCircle, color: Theme.of(context).primaryColor, size: 20),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate('tickets').toTitleCase(),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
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
                    padding: const EdgeInsets.only(bottom: 80),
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

    final isSelected = !ResponsiveBuilder.isMobile(context) && ticket.id == selectedId.value;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2), // Margin lebih kecil (compact)
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () async {
            if (ResponsiveBuilder.isMobile(context)) {
              await context.push('${AppUrl.support}/${ticket.id}', extra: ticket);
              controller.refreshData();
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
              // Dihilangkan border samping agar terlihat lebih seamless & tidak harsh
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10), // Padding lebih compact
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ImageWidget(
                  width: 38, // Ukuran gambar lebih kecil
                  height: 38,
                  borderRadius: 12,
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              student.name ?? '',
                              style: TextStyle(
                                fontSize: 12, // Teks lebih kecil
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 6),
                            decoration: BoxDecoration(
                              color: controller.getStatusColor(ticket.status ?? 'open').withOpacity(0.1),
                              borderRadius: BorderRadius.circular(50),
                              // Menghilangkan garis border status agar bersih dan soft
                            ),
                            child: Text(
                              AppHelper.translate(ticket.status ?? 'open').toTitleCase(),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: controller.getStatusColor(ticket.status ?? 'open')),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        ticket.title,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500), // Tipis dan compact
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${department.name} | ${topic.name}',
                              style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            DateFormat('MMM dd').format(ticket.createdAt.toDate()),
                            style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor),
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

  // Helper untuk membuat modern soft icon di SpeedDial
  Widget _buildSoftIcon(IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: 18),
    );
  }

  Widget floatingButton() {
    return CustomFloatingMenuButton(
      animationController: _fabController,
      isVisible: isFabVisible,
      padding: ResponsiveBuilder.isDesktop(context) ? EdgeInsets.zero : const EdgeInsets.only(bottom: kBottomNavigationBarHeight + 30),
      items: [
        if (user.value?.role == 'admin')
          FloatingMenuItem(
            icon: _buildSoftIcon(Remix.book_open_line, Colors.blue),
            label: floatingText(AppHelper.translate('topics')),
            onTap: () => TopicsDialog(controller: controller, context: context).show(),
          ),
        FloatingMenuItem(
          icon: _buildSoftIcon(Remix.add_line, Colors.green),
          label: floatingText(AppHelper.translate('create_ticket')),
          onTap: () => CreateTicketDialog(controller: controller, context: context).show(),
        ),
        if (user.value?.role == 'admin')
          FloatingMenuItem(
            icon: _buildSoftIcon(Remix.filter_line, Colors.orange),
            label: floatingText(AppHelper.translate('filter_department')),
            onTap: () => DepartmentFilterDialog(controller: controller, context: context).show(),
          ),
        FloatingMenuItem(
          icon: _buildSoftIcon(Remix.bar_chart_2_line, Colors.purple),
          label: floatingText(AppHelper.translate('view_stats')),
          onTap: () => _showStatsDialog(),
        ),
      ],
    );
  }

  Widget floatingText(String text) => Text(
    text.toTitleCase(),
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w500, // Dari w600 ke w500 agar lebih tipis
      fontSize: 12, // Dari 13 ke 12
      color: Theme.of(context).colorScheme.onSurface,
    ),
  );

  Widget placeHolderEmptyTickets() => Padding(
    padding: const EdgeInsets.all(16),
    child: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 140, // Dibuat lebih kecil & compact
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
        mainAxisSpacing: 12, // Jarak lebih rapat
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
        // Border dihilangkan agar sangat clean & soft (tidak harsh)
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
          width: 320, // Lebih kecil (compact)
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
