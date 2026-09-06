import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/co_curriculum/views/co_curriculum_settings_screen.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/co_curriculum_detail_controller.dart';

class CoCurriculumDetailScreen extends StatefulWidget {
  final String coCurriculumId;

  const CoCurriculumDetailScreen({
    super.key,
    required this.coCurriculumId,
  });

  @override
  State<CoCurriculumDetailScreen> createState() => _CoCurriculumDetailScreenState();
}

class _CoCurriculumDetailScreenState extends State<CoCurriculumDetailScreen> with SingleTickerProviderStateMixin {
  CoCurriculumDetailController get controller => Get.put(
    CoCurriculumDetailController(coCurriculumId: widget.coCurriculumId),
    tag: widget.coCurriculumId,
  );

  late TabController _tabController;

  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFFB7185);
  final Color _orangeSoft = const Color(0xFFF9AC53);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<CoCurriculumDetailController>(tag: widget.coCurriculumId)) {
        Get.delete<CoCurriculumDetailController>(tag: widget.coCurriculumId);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      body: Obx(
        () => controller.isLoading.value
            ? const Center(child: LoadingAnimationWidget())
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Container(
                    height: double.infinity,
                    margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      boxShadow: [if (isDesktop && !_isDark) BoxShadow(color: _primarySoft.withOpacity(0.1), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10))],
                      border: Border.all(color: _borderColor, width: 1),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                              child: _buildHeaderInfo(),
                            ),
                          ),
                          SliverPersistentHeader(
                            pinned: true,
                            delegate: _SliverAppBarDelegate(
                              TabBar(
                                controller: _tabController,
                                labelColor: _primarySoft,
                                unselectedLabelColor: _textSub,
                                indicatorColor: _primarySoft,
                                indicatorSize: TabBarIndicatorSize.label,
                                dividerColor: _borderColor,
                                labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                tabs: [
                                  Tab(text: AppHelper.translate('overview').toTitleCase()),
                                  Tab(text: AppHelper.translate('curriculum').toTitleCase()),
                                  Tab(text: AppHelper.translate('statistics').toTitleCase()),
                                ],
                              ),
                              _cardBg,
                            ),
                          ),
                          SliverPadding(
                            padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                            sliver: _buildCurrentTabSliver(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Obx(() {
        if (controller.isLoading.value) return const SizedBox.shrink();
        return Text(
          (controller.coCurriculum.value?.name ?? AppHelper.translate('co_curriculum')).toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
        );
      }),
      actions: [
        Obx(() {
          if (controller.isLoading.value || !controller.canManage) return const SizedBox.shrink();
          return IconButton(
            onPressed: () async {
              await AppRoutes.pushGlobalScreen(
                child: CoCurriculumSettingsScreen(coCurriculum: controller.coCurriculum.value!),
              );
              controller.fetchDetailData();
            },
            icon: const Icon(Remix.settings_3_line, size: 20),
            tooltip: AppHelper.translate('settings').toTitleCase(),
          );
        }),
      ],
    );
  }

  Widget _buildHeaderInfo() {
    final data = controller.coCurriculum.value;
    if (data == null) return const SizedBox.shrink();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: AppHelper.getBgImageColor(data.id),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Center(
            child: Text(
              AppHelper.getInitials(data.name),
              style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.name,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _textMain, height: 1.2, letterSpacing: -0.2),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              if (controller.supervisors.isNotEmpty)
                Row(
                  children: [
                    ImageWidget(
                      imageUrl: controller.supervisors.first.image,
                      width: 18,
                      height: 18,
                      borderRadius: 18,
                      bgColor: AppHelper.getBgImageColor(controller.supervisors.first.id),
                      initialFontSize: 8,
                      initial: AppHelper.getInitials(controller.supervisors.first.name),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        "${AppHelper.translate('supervisor').toTitleCase()}: ${controller.supervisors.first.name ?? ''}",
                        style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w500),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (controller.supervisors.length > 1)
                      Text(
                        " +${controller.supervisors.length - 1}",
                        style: TextStyle(fontSize: 11, color: _primarySoft, fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildCompactBadge(Remix.price_tag_3_line, data.category, _primarySoft),
                    const SizedBox(width: 8),
                    _buildCompactBadge(
                      data.isActive ? Remix.check_line : Remix.close_line,
                      data.isActive ? 'Active' : 'Inactive',
                      data.isActive ? _emeraldSoft : Colors.grey,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactBadge(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(_isDark ? 0.15 : 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            text.toTitleCase(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTabSliver() {
    switch (_tabController.index) {
      case 0:
        return _buildOverviewSliver();
      case 1:
        return _buildCurriculumSliver();
      case 2:
        return _buildStatisticSliver();
      default:
        return const SliverToBoxAdapter(child: SizedBox());
    }
  }

  // 1. OVERVIEW SLIVER
  Widget _buildOverviewSliver() {
    final data = controller.coCurriculum.value;
    if (data == null) return const SliverToBoxAdapter(child: SizedBox());

    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('operational_details').toTitleCase(),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
          ),
          const SizedBox(height: 16),
          StaggeredGrid.count(
            crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
            crossAxisSpacing: 16,
            mainAxisSpacing: 12,
            children: [
              _buildInfoCard(
                icon: Remix.calendar_event_line,
                iconColor: _orangeSoft,
                title: AppHelper.translate('schedule'),
                value: data.schedule?.isNotEmpty == true ? data.schedule! : AppHelper.translate('not_set'),
                desc: AppHelper.translate('regular_meeting_time'),
              ),
              _buildInfoCard(
                icon: Remix.map_pin_line,
                iconColor: _roseSoft,
                title: AppHelper.translate('location'),
                value: data.location?.isNotEmpty == true ? data.location! : AppHelper.translate('not_set'),
                desc: AppHelper.translate('activity_venue'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 2. CURRICULUM SLIVER
  Widget _buildCurriculumSliver() {
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (controller.canManage)
            Align(
              alignment: Alignment.centerLeft, // Menghindari tombol merenggang secara penuh
              child: DynamicButton(
                onTap: () {
                  AppSnackbar.info(context, AppHelper.translate("curriculum_builder_coming_soon"));
                },
                // Menggunakan warna solid tanpa opacity agar tidak kotor saat di-shadow
                backgroundColor: Theme.of(context).primaryColor,
                hoverColor: Theme.of(context).primaryColorDark,
                borderRadius: BorderRadius.circular(8),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                builder: (isHovered) => Row(
                  mainAxisSize: MainAxisSize.min, // Agar lebarnya menyusuaikan konten
                  children: [
                    const Icon(Remix.add_circle_line, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate("add_learning_material"),
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Column(
                children: [
                  Icon(Remix.book_3_line, size: 48, color: _textSub.withOpacity(0.3)),
                  const SizedBox(height: 12),
                  Text(AppHelper.translate("no_curriculum_materials"), style: TextStyle(fontSize: 12, color: _textSub)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 3. STATISTIC SLIVER (DI GABUNG DENGAN MEMBERS)
  Widget _buildStatisticSliver() {
    return Obx(() {
      final totalMembers = controller.members.length;
      final activeMembers = controller.members.where((m) => m['status'] == 'active').length;
      final double activePercentage = totalMembers > 0 ? (activeMembers / totalMembers) : 0.0;

      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStatCard(
              title: AppHelper.translate('active_participation'),
              progress: activePercentage,
              subtitle: "$activeMembers / $totalMembers ${AppHelper.translate('active_members')}",
              color: _emeraldSoft,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildInfoCard(
                    icon: Remix.group_line,
                    iconColor: _primarySoft,
                    title: AppHelper.translate('total_members'),
                    value: totalMembers.toString(),
                    desc: AppHelper.translate('registered'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildInfoCard(
                    icon: Remix.star_smile_line,
                    iconColor: _orangeSoft,
                    title: AppHelper.translate('achievements'),
                    value: "0",
                    desc: AppHelper.translate('recorded'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // --- DAFTAR MEMBER & INVITE BUTTON ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppHelper.translate('members_list').toTitleCase(),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
                ),
                if (controller.canManage)
                  DynamicButton(
                    onTap: () => _showInviteDialog(context),
                    backgroundColor: Theme.of(context).primaryColor,
                    hoverColor: Theme.of(context).primaryColorDark,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    borderRadius: BorderRadius.circular(8),
                    builder: (isHovered) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Remix.user_add_line, color: Colors.white, size: 14),
                        const SizedBox(width: 6),
                        Text(
                          AppHelper.translate('invite').toTitleCase(),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (controller.members.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Text(AppHelper.translate('no_members_found'), style: TextStyle(fontSize: 12, color: _textSub)),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: controller.members.length,
                itemBuilder: (context, index) {
                  final member = controller.members[index];
                  final isActive = member['status'] == 'active';

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      children: [
                        ImageWidget(
                          imageUrl: member['user_image'],
                          width: 40,
                          height: 40,
                          borderRadius: 20,
                          bgColor: AppHelper.getBgImageColor(member['user_id']),
                          initialFontSize: 14,
                          initial: AppHelper.getInitials(member['user_name']),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                member['user_name'] ?? AppHelper.translate('unknown'),
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${(member['role'] ?? 'Member').toString().toTitleCase()} • ${member['user_class'] ?? '-'}',
                                style: TextStyle(color: _textSub, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isActive ? _emeraldSoft.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isActive ? 'Active' : 'Inactive',
                            style: TextStyle(
                              color: isActive ? _emeraldSoft : Colors.grey,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            const SizedBox(height: 50),
          ],
        ),
      );
    });
  }

  void _showInviteDialog(BuildContext context) {
    final emailController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppHelper.translate('invite_students').toTitleCase(),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _textMain),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppHelper.translate("enter_student_email_invite"), style: TextStyle(fontSize: 12, color: _textSub)),
            const SizedBox(height: 16),
            TextField(
              controller: emailController,
              decoration: InputDecoration(
                hintText: "Student Email",
                prefixIcon: Icon(Remix.mail_line, size: 18, color: _textSub),
                filled: true,
                fillColor: _scaffoldBg,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              style: TextStyle(fontSize: 13, color: _textMain),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate('cancel').toTitleCase(), style: TextStyle(color: _textSub)),
          ),
          DynamicButton(
            onTap: () async {
              if (emailController.text.isNotEmpty) {
                Navigator.pop(ctx);
                await controller.inviteStudent(context, emailController.text);
              }
            },
            backgroundColor: Theme.of(context).primaryColor,
            hoverColor: Theme.of(context).primaryColorDark,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            borderRadius: BorderRadius.circular(8),
            builder: (isHovered) => Text(
              AppHelper.translate('invite').toTitleCase(),
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({required String title, required double progress, required String subtitle, required Color color}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [if (!_isDark) BoxShadow(color: color.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 8))],
      ),
      child: Row(
        children: [
          CircularPercentIndicator(
            radius: 32,
            lineWidth: 6,
            animation: true,
            percent: progress.isNaN ? 0.0 : progress,
            center: Text(
              "${((progress.isNaN ? 0 : progress) * 100).toInt()}%",
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textMain),
            ),
            circularStrokeCap: CircularStrokeCap.round,
            progressColor: color,
            backgroundColor: Theme.of(context).dividerColor.withOpacity(0.1),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toTitleCase(),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
                ),
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(fontSize: 11, color: _textSub)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({required IconData icon, required Color iconColor, required String title, required String value, required String desc}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: iconColor.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: _textMain),
          ),
          const SizedBox(height: 2),
          Text(
            title.toTitleCase(),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
          ),
          Text(desc, style: TextStyle(fontSize: 10, color: _textSub)),
        ],
      ),
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar, this.backgroundColor);

  final TabBar _tabBar;
  final Color backgroundColor;

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: backgroundColor,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}
