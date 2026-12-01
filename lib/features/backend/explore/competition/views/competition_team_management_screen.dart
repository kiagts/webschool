import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/competition_team_management_controller.dart';

class CompetitionTeamManagementScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const CompetitionTeamManagementScreen({
    super.key,
    required this.competitionId,
    required this.stageId,
  });

  @override
  State<CompetitionTeamManagementScreen> createState() => _CompetitionTeamManagementScreenState();
}

class _CompetitionTeamManagementScreenState extends State<CompetitionTeamManagementScreen> with SingleTickerProviderStateMixin {
  late final CompetitionTeamManagementController controller;
  late TabController _tabController;

  // Dynamic Theme Colors
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.6);
  Color get _primaryColor => Theme.of(context).primaryColor;

  Color get _successColor => AppTheme.green;
  Color get _warningColor => AppTheme.orange;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CompetitionTeamManagementController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: 'team_mgmt_${widget.stageId}',
    );

    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      final filters = ['ALL', 'OPEN', 'LOCKED', 'APPROVED', 'ORPHANED'];
      controller.selectedFilter.value = filters[_tabController.index];
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    Get.delete<CompetitionTeamManagementController>(tag: 'team_mgmt_${widget.stageId}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final scaffoldBgColor = isDesktop ? _scaffoldBg : _cardBg;

    return Scaffold(
      backgroundColor: scaffoldBgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: _textMain),
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          AppHelper.translate("team_management"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.0, color: _textMain),
        ),
        actions: [
          Obx(() {
            final isProcessing = controller.isLoading.value;
            return TextButton.icon(
              onPressed: isProcessing ? null : () => _showBulkApproveDialog(),
              icon: Icon(Remix.check_double_line, size: 18, color: isProcessing ? _textSub : _primaryColor),
              label: Text(
                AppHelper.translate("bulk_approve"),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isProcessing ? _textSub : _primaryColor),
              ),
            );
          }),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Remix.add_line, size: 18),
        label: Text(AppHelper.translate("generate_team"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
        onPressed: () => _showAddTeamDialog(),
      ),
      body: StreamBuilder<List<CompetitionTeamModel>>(
        stream: controller.getTeamsStream(),
        builder: (context, snapshot) {
          return Obx(() {
            final query = controller.searchQuery.value.toLowerCase();
            final filter = controller.selectedFilter.value;
            final teams = snapshot.data ?? [];

            Widget contentSliver;

            if (snapshot.connectionState == ConnectionState.waiting) {
              contentSliver = const SliverFillRemaining(child: Center(child: LoadingAnimationWidget()));
            } else if (snapshot.hasError) {
              contentSliver = SliverFillRemaining(
                child: Center(
                  child: Text(
                    AppHelper.translate("error_snapshot", args: [snapshot.error.toString()]),
                    style: TextStyle(color: _textSub),
                  ),
                ),
              );
            } else if (filter == 'ORPHANED') {
              final orphanedList = controller.unassignedParticipants.where((p) {
                return (p.name?.toLowerCase().contains(query) ?? false) || (p.schoolName?.toLowerCase().contains(query) ?? false);
              }).toList();

              if (orphanedList.isEmpty) {
                contentSliver = SliverFillRemaining(
                  child: Center(
                    child: Text(AppHelper.translate("no_participant_without_squad"), style: TextStyle(fontSize: 12, color: _textSub)),
                  ),
                );
              } else {
                contentSliver = SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildOrphanedItem(orphanedList[index]),
                      childCount: orphanedList.length,
                    ),
                  ),
                );
              }
            } else {
              final filteredTeams = teams.where((team) {
                bool matchesQuery = (team.name?.toLowerCase().contains(query) ?? false) || (team.joinCode?.toLowerCase().contains(query) ?? false);

                if (!matchesQuery && team.memberIds != null) {
                  for (var mId in team.memberIds!) {
                    final p = controller.participantsMap[mId];
                    if (p?.name?.toLowerCase().contains(query) == true) {
                      matchesQuery = true;
                      break;
                    }
                  }
                }

                final matchesFilter = filter == 'ALL' || team.registrationStatus?.name.toUpperCase() == filter;
                return matchesQuery && matchesFilter;
              }).toList();

              if (filteredTeams.isEmpty) {
                contentSliver = SliverFillRemaining(
                  child: Center(
                    child: Text(AppHelper.translate("no_squad_match"), style: TextStyle(fontSize: 12, color: _textSub)),
                  ),
                );
              } else {
                contentSliver = SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _TeamCardWidget(
                        team: filteredTeams[index],
                        controller: controller,
                      ),
                      childCount: filteredTeams.length,
                    ),
                  ),
                );
              }
            }

            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Container(
                  height: isDesktop ? MediaQuery.of(context).size.height : null,
                  margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
                  decoration: isDesktop
                      ? BoxDecoration(
                          color: _cardBg,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                          boxShadow: [if (!_isDark) BoxShadow(color: _primaryColor.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 5))],
                          border: Border.all(color: _borderColor, width: 1),
                        )
                      : null,
                  child: ClipRRect(
                    borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(20)) : BorderRadius.zero,
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 16, bottom: 8),
                            child: _buildMetricsDashboard(teams),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                            child: _buildSearchBar(),
                          ),
                        ),
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _SliverAppBarDelegate(
                            TabBar(
                              controller: _tabController,
                              isScrollable: true,
                              tabAlignment: TabAlignment.start,
                              labelColor: _primaryColor,
                              unselectedLabelColor: _textSub,
                              indicatorColor: _primaryColor,
                              dividerColor: _borderColor,
                              indicatorSize: TabBarIndicatorSize.label,
                              labelPadding: const EdgeInsets.symmetric(horizontal: 16),
                              labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                              tabs: const [
                                Tab(text: 'All Teams'),
                                Tab(text: 'Open'),
                                Tab(text: 'Locked'),
                                Tab(text: 'Approved'),
                                Tab(text: 'Orphaned'),
                              ],
                            ),
                            _cardBg,
                          ),
                        ),
                        contentSliver,
                        const SliverToBoxAdapter(child: SizedBox(height: 80)),
                      ],
                    ),
                  ),
                ),
              ),
            );
          });
        },
      ),
    );
  }

  Widget _buildMetricsDashboard(List<CompetitionTeamModel> teams) {
    return Obx(() {
      final totalEligible = controller.participantsMap.length;
      final unassignedCount = controller.unassignedParticipants.length;
      final assignedCount = totalEligible - unassignedCount;
      final totalTeams = teams.length;

      final cards = [
        _buildMetricCard('Total Teams', totalTeams.toString(), Remix.team_line, _primaryColor),
        _buildMetricCard('Eligible Users', totalEligible.toString(), Remix.group_line, AppTheme.blue),
        _buildMetricCard('Assigned', assignedCount.toString(), Remix.user_received_line, _successColor),
        _buildMetricCard('Unassigned', unassignedCount.toString(), Remix.user_unfollow_line, _warningColor),
      ];

      return LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 660) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 8),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 8),
                  Expanded(child: cards[2]),
                  const SizedBox(width: 8),
                  Expanded(child: cards[3]),
                ],
              ),
            );
          } else {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  SizedBox(width: 150, child: cards[0]),
                  const SizedBox(width: 8),
                  SizedBox(width: 150, child: cards[1]),
                  const SizedBox(width: 8),
                  SizedBox(width: 150, child: cards[2]),
                  const SizedBox(width: 8),
                  SizedBox(width: 150, child: cards[3]),
                ],
              ),
            );
          }
        },
      );
    });
  }

  Widget _buildMetricCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color, size: 14),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSub),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textMain),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return SizedBox(
      height: 40,
      child: TextField(
        onChanged: (val) => controller.searchQuery.value = val,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _textMain),
        decoration: InputDecoration(
          hintText: 'Cari regu, kode, atau nama...',
          hintStyle: TextStyle(fontSize: 12, color: _textSub, fontWeight: FontWeight.w400),
          prefixIcon: Icon(Remix.search_2_line, size: 16, color: _textSub),
          filled: true,
          fillColor: _isDark ? const Color(0xFF27272A) : _scaffoldBg,
          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _primaryColor.withOpacity(0.5)),
          ),
        ),
      ),
    );
  }

  Widget _buildOrphanedItem(CompetitionParticipantModel p) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: _borderColor,
            backgroundImage: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? NetworkImage(p.avatarUrl!) : null,
            child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(Remix.user_fill, size: 14, color: _textSub) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name ?? 'Unknown',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  p.schoolName ?? 'No Institution',
                  style: TextStyle(fontSize: 11, color: _textSub),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: _warningColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
            child: Text(
              AppHelper.translate("unassigned_label"),
              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: _warningColor),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddTeamDialog() {
    final defaultCapacity = controller.stage.value?.teamSize ?? 5;
    int capacity = defaultCapacity;
    int teamCount = 1;
    final capacityCtrl = TextEditingController(text: defaultCapacity.toString());
    final countCtrl = TextEditingController(text: '1');

    controller.isAutoAssign.value = false;

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _borderColor),
        ),
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("generate_squads"),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                ),
                const SizedBox(height: 8),
                Text(AppHelper.translate("auto_generate_squad_name"), style: TextStyle(fontSize: 11, color: _textSub)),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: countCtrl,
                        keyboardType: TextInputType.number,
                        style: TextStyle(fontSize: 13, color: _textMain, fontWeight: FontWeight.w500),
                        decoration: InputDecoration(
                          labelText: 'Jumlah Regu',
                          labelStyle: TextStyle(fontSize: 12, color: _textSub),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: _borderColor),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: _borderColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: _primaryColor),
                          ),
                        ),
                        onChanged: (val) => teamCount = int.tryParse(val) ?? 1,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: capacityCtrl,
                        keyboardType: TextInputType.number,
                        style: TextStyle(fontSize: 13, color: _textMain, fontWeight: FontWeight.w500),
                        decoration: InputDecoration(
                          labelText: 'Maks. Anggota',
                          labelStyle: TextStyle(fontSize: 12, color: _textSub),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: _borderColor),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: _borderColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: _primaryColor),
                          ),
                        ),
                        onChanged: (val) => capacity = int.tryParse(val) ?? defaultCapacity,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Obx(
                  () => Container(
                    decoration: BoxDecoration(
                      color: _isDark ? const Color(0xFF27272A) : _scaffoldBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderColor),
                    ),
                    child: CheckboxListTile(
                      value: controller.isAutoAssign.value,
                      activeColor: _primaryColor,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        AppHelper.translate("auto_assign_participants"),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                      ),
                      subtitle: Text(AppHelper.translate("auto_distribute_participants_squad"), style: TextStyle(fontSize: 11, color: _textSub)),
                      onChanged: (val) => controller.isAutoAssign.value = val ?? false,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        AppHelper.translate("cancel_id"),
                        style: TextStyle(color: _textSub, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryColor,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () {
                        if (teamCount < 1 || capacity < 1) return;
                        Navigator.pop(ctx);
                        controller.batchGenerateTeams(context, teamCount, capacity, controller.isAutoAssign.value);
                      },
                      child: Text(
                        AppHelper.translate("generate_label"),
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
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
  }

  void _showBulkApproveDialog() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _borderColor),
        ),
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          width: 450,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Remix.check_double_fill, color: _primaryColor),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate("bulk_approve_teams"),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(AppHelper.translate("approve_all_squads_confirm"), style: TextStyle(fontSize: 12, color: _textSub, height: 1.5)),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      AppHelper.translate("cancel_id"),
                      style: TextStyle(color: _textSub, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      controller.bulkApproveTeams(context);
                    },
                    child: Text(
                      AppHelper.translate("approve_all_id"),
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeamCardWidget extends StatefulWidget {
  final CompetitionTeamModel team;
  final CompetitionTeamManagementController controller;

  const _TeamCardWidget({
    required this.team,
    required this.controller,
  });

  @override
  State<_TeamCardWidget> createState() => _TeamCardWidgetState();
}

class _TeamCardWidgetState extends State<_TeamCardWidget> {
  bool _isExpanded = false;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.6);
  Color get _primaryColor => Theme.of(context).primaryColor;

  Color get _successColor => AppTheme.green;
  Color get _warningColor => AppTheme.orange;
  Color get _dangerColor => AppTheme.red;

  @override
  Widget build(BuildContext context) {
    final team = widget.team;
    final memberCount = team.memberIds?.length ?? 0;
    final maxMembers = team.maxMembers ?? 5;
    final status = team.registrationStatus ?? TeamRegistrationStatus.open;

    Color statusColor;
    String statusText;

    switch (status) {
      case TeamRegistrationStatus.open:
        statusColor = _successColor;
        statusText = 'OPEN';
        break;
      case TeamRegistrationStatus.locked:
        statusColor = _warningColor;
        statusText = 'LOCKED';
        break;
      case TeamRegistrationStatus.approved:
        statusColor = _primaryColor;
        statusText = 'APPROVED';
        break;
    }

    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color itemCardBg = isDesktop ? _scaffoldBg : (_isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: itemCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: statusColor.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(Remix.shield_star_fill, color: statusColor, size: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        team.name ?? 'Unknown Squad',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain, letterSpacing: -0.2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Remix.qr_code_line, size: 12, color: _textSub),
                          const SizedBox(width: 4),
                          Text(
                            'Code: ${team.joinCode ?? '-'}',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textSub),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                          child: Text(
                            statusText,
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: statusColor, letterSpacing: 0.5),
                          ),
                        ),
                        const SizedBox(width: 4),
                        PopupMenuButton<String>(
                          icon: Icon(Remix.more_2_fill, color: _textSub, size: 16),
                          padding: EdgeInsets.zero,
                          color: _cardBg,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: _borderColor),
                          ),
                          onSelected: (val) {
                            if (val == 'delete') {
                              _confirmDeleteTeam(team);
                            }
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Remix.delete_bin_line, size: 14, color: _dangerColor),
                                  const SizedBox(width: 10),
                                  Text(
                                    AppHelper.translate("delete_team"),
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _dangerColor),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$memberCount / $maxMembers Members',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSub),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Divider(height: 1, color: _borderColor),

          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(_isExpanded ? Remix.arrow_down_s_line : Remix.arrow_right_s_line, size: 14, color: _textSub),
                      const SizedBox(width: 8),
                      Text(
                        'PERSONNEL ($memberCount)',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 0.5),
                      ),
                    ],
                  ),
                  if (memberCount < maxMembers)
                    InkWell(
                      onTap: () => _showAddMemberBottomSheet(team),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: _primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Remix.user_add_line, size: 10, color: _primaryColor),
                            const SizedBox(width: 4),
                            Text(
                              AppHelper.translate("assign_label"),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _primaryColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: _isExpanded
                ? Container(
                    padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                    child: memberCount == 0
                        ? Text(
                            AppHelper.translate("empty_squad_assign_members"),
                            style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: _textSub),
                          )
                        : Obx(() {
                            return Column(
                              children: team.memberIds!.map((mId) => _buildMemberItem(mId, team)).toList(),
                            );
                          }),
                  )
                : const SizedBox.shrink(),
          ),

          Divider(height: 1, color: _borderColor),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildActionBtn('OPEN', TeamRegistrationStatus.open, status, team.id!),
                const SizedBox(width: 6),
                _buildActionBtn('LOCK', TeamRegistrationStatus.locked, status, team.id!),
                const SizedBox(width: 6),
                _buildActionBtn('APPROVE', TeamRegistrationStatus.approved, status, team.id!, isPrimary: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemberItem(String memberId, CompetitionTeamModel team) {
    final participant = widget.controller.participantsMap[memberId];
    final isLeader = team.leaderId == memberId;
    final name = participant?.name ?? 'Loading...';
    final avatarUrl = participant?.avatarUrl;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Row(
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: _borderColor,
            backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty) ? NetworkImage(avatarUrl) : null,
            child: (avatarUrl == null || avatarUrl.isEmpty) ? Icon(Remix.user_smile_fill, size: 10, color: _textSub) : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textMain),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isLeader) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(color: _warningColor.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
              child: Row(
                children: [
                  Icon(Remix.vip_crown_fill, size: 8, color: _warningColor),
                  const SizedBox(width: 4),
                  Text(
                    AppHelper.translate("leader_caps"),
                    style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: _warningColor, letterSpacing: 0.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
          ],

          PopupMenuButton<String>(
            icon: Icon(Remix.settings_4_line, color: _textSub, size: 14),
            padding: EdgeInsets.zero,
            color: _cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: _borderColor),
            ),
            onSelected: (val) {
              if (val == 'leader') {
                widget.controller.changeTeamLeader(context, team.id!, memberId);
              } else if (val == 'kick') {
                _confirmKickMember(team.id!, memberId, name);
              }
            },
            itemBuilder: (context) => [
              if (!isLeader)
                PopupMenuItem(
                  value: 'leader',
                  child: Row(
                    children: [
                      Icon(Remix.vip_crown_line, size: 14),
                      SizedBox(width: 10),
                      Text(AppHelper.translate("make_leader"), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              PopupMenuItem(
                value: 'kick',
                child: Row(
                  children: [
                    Icon(Remix.logout_circle_r_line, size: 14, color: _dangerColor),
                    const SizedBox(width: 10),
                    Text(
                      AppHelper.translate("kick_out_id"),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _dangerColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _confirmDeleteTeam(CompetitionTeamModel team) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _borderColor),
        ),
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Remix.delete_bin_fill, color: _dangerColor),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate("delete_squad"),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Anda yakin ingin membongkar regu "${team.name}"? Ini akan menghapus regu secara permanen dan mengeluarkan semua anggota di dalamnya.', style: TextStyle(fontSize: 12, color: _textSub, height: 1.5)),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      AppHelper.translate("cancel_id"),
                      style: TextStyle(color: _textSub, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _dangerColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      widget.controller.deleteTeam(context, team);
                    },
                    child: Text(
                      AppHelper.translate("disassemble_squad"),
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmKickMember(String teamId, String memberId, String memberName) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _borderColor),
        ),
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Remix.alert_fill, color: _dangerColor),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate("kick_member"),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Keluarkan Operative "$memberName" dari regu ini secara paksa?', style: TextStyle(fontSize: 12, color: _textSub, height: 1.5)),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      AppHelper.translate("cancel_id"),
                      style: TextStyle(color: _textSub, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _dangerColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      widget.controller.removeTeamMember(context, teamId, memberId);
                    },
                    child: Text(
                      AppHelper.translate("kick_out_id"),
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddMemberBottomSheet(CompetitionTeamModel targetTeam) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return _AddMemberBottomSheet(
          controller: widget.controller,
          targetTeam: targetTeam,
          stageId: widget.team.stageId!,
        );
      },
    );
  }

  Widget _buildActionBtn(String label, TeamRegistrationStatus targetStatus, TeamRegistrationStatus currentStatus, String teamId, {bool isPrimary = false}) {
    final isActive = currentStatus == targetStatus;

    return Obx(() {
      final isProcessing = widget.controller.isLoading.value;

      return InkWell(
        onTap: (isActive || isProcessing) ? null : () => _confirmStatusUpdate(teamId, targetStatus),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isActive ? (isPrimary ? _primaryColor : _textSub.withOpacity(0.5)) : Colors.transparent,
            border: Border.all(color: isActive ? Colors.transparent : (isPrimary ? _primaryColor : _borderColor)),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: isActive ? Colors.white : (isPrimary ? _primaryColor : _textSub),
            ),
          ),
        ),
      );
    });
  }

  void _confirmStatusUpdate(String teamId, TeamRegistrationStatus newStatus) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _borderColor),
        ),
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("update_status"),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
              ),
              const SizedBox(height: 16),
              Text(
                AppHelper.translate("change_squad_status_confirm", args: [newStatus.name.toUpperCase().toString()]),
                style: TextStyle(fontSize: 12, color: _textSub, height: 1.5),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      AppHelper.translate("cancel_id"),
                      style: TextStyle(color: _textSub, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      widget.controller.updateTeamRegistrationStatus(context, teamId, newStatus);
                    },
                    child: Text(
                      AppHelper.translate("confirm_id"),
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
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
    return Container(color: backgroundColor, padding: const EdgeInsets.symmetric(horizontal: 16), child: _tabBar);
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}

class _AddMemberBottomSheet extends StatefulWidget {
  final CompetitionTeamManagementController controller;
  final CompetitionTeamModel targetTeam;
  final String stageId;

  const _AddMemberBottomSheet({
    required this.controller,
    required this.targetTeam,
    required this.stageId,
  });

  @override
  State<_AddMemberBottomSheet> createState() => _AddMemberBottomSheetState();
}

class _AddMemberBottomSheetState extends State<_AddMemberBottomSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<CompetitionParticipantModel> _availableParticipants = [];
  List<CompetitionParticipantModel> _filteredParticipants = [];

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
  Color get _primaryColor => Theme.of(context).primaryColor;

  @override
  void initState() {
    super.initState();
    _loadAvailableParticipants();
  }

  void _loadAvailableParticipants() {
    final allParticipants = widget.controller.getAllAvailableParticipants();

    _availableParticipants = allParticipants.where((p) {
      final existingTeam = p.assignedTeams?.firstWhereOrNull((t) => t.stageId == widget.stageId);
      return existingTeam == null;
    }).toList();

    _filteredParticipants = List.from(_availableParticipants);
  }

  void _onSearch(String query) {
    final lowerQuery = query.toLowerCase();
    setState(() {
      _filteredParticipants = _availableParticipants.where((p) {
        return p.name?.toLowerCase().contains(lowerQuery) == true || p.schoolName?.toLowerCase().contains(lowerQuery) == true;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      height: screenHeight * 0.85,
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 12, bottom: 16),
              decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppHelper.translate("assign_personnel"),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                ),
                IconButton(icon: const Icon(Remix.close_line, size: 20), onPressed: () => Navigator.pop(context)),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _onSearch,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _textMain),
              decoration: InputDecoration(
                hintText: 'Cari nama atau instansi...',
                hintStyle: TextStyle(fontSize: 12, color: _textSub, fontWeight: FontWeight.w400),
                prefixIcon: Icon(Remix.search_2_line, size: 16, color: _textSub),
                filled: true,
                fillColor: _isDark ? const Color(0xFF27272A) : Theme.of(context).scaffoldBackgroundColor,
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: _borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: _borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: _primaryColor.withOpacity(0.5)),
                ),
              ),
            ),
          ),

          Divider(height: 1, color: _borderColor),

          Expanded(
            child: _filteredParticipants.isEmpty
                ? Center(
                    child: Text(AppHelper.translate("no_operatives_available"), style: TextStyle(color: _textSub, fontSize: 12)),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    physics: const BouncingScrollPhysics(),
                    itemCount: _filteredParticipants.length,
                    itemBuilder: (context, index) {
                      final p = _filteredParticipants[index];
                      return InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          widget.controller.addOrMoveParticipantToTeam(context, widget.targetTeam.id!, p.id!);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: _borderColor,
                                backgroundImage: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? NetworkImage(p.avatarUrl!) : null,
                                child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(Remix.user_fill, size: 14, color: _textSub) : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name ?? 'Unknown',
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      p.schoolName ?? 'No Institution',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: _textSub),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Remix.add_circle_fill, color: _primaryColor, size: 20),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
