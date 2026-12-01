import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/competition_room_management_controller.dart';

class CompetitionRoomManagementScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const CompetitionRoomManagementScreen({
    super.key,
    required this.competitionId,
    required this.stageId,
  });

  @override
  State<CompetitionRoomManagementScreen> createState() => _CompetitionRoomManagementScreenState();
}

class _CompetitionRoomManagementScreenState extends State<CompetitionRoomManagementScreen> with SingleTickerProviderStateMixin {
  late final CompetitionRoomManagementController controller;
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
  Color get _dangerColor => AppTheme.red;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CompetitionRoomManagementController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: 'room_mgmt_${widget.stageId}',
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
    Get.delete<CompetitionRoomManagementController>(tag: 'room_mgmt_${widget.stageId}');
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
          AppHelper.translate("arena_management"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.0, color: _textMain),
        ),
        actions: [
          IconButton(
            tooltip: 'Approve All Arenas',
            icon: Icon(Remix.check_double_line, color: _primaryColor, size: 20),
            onPressed: () => _confirmBatchApprove(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _dangerColor,
        foregroundColor: Colors.white,
        icon: const Icon(Remix.add_line, size: 18),
        label: Text(AppHelper.translate("generate_arena"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
        onPressed: () => _showAddRoomDialog(),
      ),
      body: StreamBuilder<List<StageRoomModel>>(
        stream: controller.getRoomsStream(),
        builder: (context, snapshot) {
          return Obx(() {
            final query = controller.searchQuery.value.toLowerCase();
            final filter = controller.selectedFilter.value;
            final rooms = snapshot.data ?? [];
            final isTeamBased = controller.stage.value?.isTeamBased ?? false;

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
              List<dynamic> orphanedList = [];
              if (isTeamBased) {
                orphanedList = controller.unassignedTeams.where((t) {
                  return (t.name?.toLowerCase().contains(query) ?? false) || (t.joinCode?.toLowerCase().contains(query) ?? false);
                }).toList();
              } else {
                orphanedList = controller.unassignedSoloParticipants.where((p) {
                  return (p.name?.toLowerCase().contains(query) ?? false) || (p.schoolName?.toLowerCase().contains(query) ?? false);
                }).toList();
              }

              if (orphanedList.isEmpty) {
                contentSliver = SliverFillRemaining(
                  child: Center(
                    child: Text(AppHelper.translate("no_entity_waiting_arena"), style: TextStyle(fontSize: 12, color: _textSub)),
                  ),
                );
              } else {
                contentSliver = SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildOrphanedItem(orphanedList[index], isTeamBased),
                      childCount: orphanedList.length,
                    ),
                  ),
                );
              }
            } else {
              final filteredRooms = rooms.where((room) {
                bool matchesQuery = (room.roomName?.toLowerCase().contains(query) ?? false) || (room.id?.toLowerCase().contains(query) ?? false);

                if (!matchesQuery && room.participants != null) {
                  for (var p in room.participants!) {
                    if (p.name?.toLowerCase().contains(query) == true) {
                      matchesQuery = true;
                      break;
                    }
                  }
                }

                final matchesFilter = filter == 'ALL' || room.registrationStatus?.name.toUpperCase() == filter;
                return matchesQuery && matchesFilter;
              }).toList();

              if (filteredRooms.isEmpty) {
                contentSliver = SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Remix.radar_line, size: 48, color: _textSub.withOpacity(0.3)),
                        const SizedBox(height: 12),
                        Text(
                          'Tidak ada arena yang tersedia.',
                          style: TextStyle(fontSize: 12, color: _textSub, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                );
              } else {
                contentSliver = SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _RoomCardWidget(
                        room: filteredRooms[index],
                        controller: controller,
                      ),
                      childCount: filteredRooms.length,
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
                          boxShadow: [if (!_isDark) BoxShadow(color: _dangerColor.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 5))],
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
                            child: _buildMetricsDashboard(rooms),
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
                              labelColor: _dangerColor,
                              unselectedLabelColor: _textSub,
                              indicatorColor: _dangerColor,
                              dividerColor: _borderColor,
                              indicatorSize: TabBarIndicatorSize.label,
                              labelPadding: const EdgeInsets.symmetric(horizontal: 16),
                              labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                              unselectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                              tabs: const [
                                Tab(text: 'All Arenas'),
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

  Widget _buildMetricsDashboard(List<StageRoomModel> rooms) {
    return Obx(() {
      final isTeamBased = controller.stage.value?.isTeamBased ?? false;

      final totalEligible = isTeamBased ? controller.teamsMap.values.where((t) => t.registrationStatus == TeamRegistrationStatus.approved).length : controller.participantsMap.length;

      final unassignedCount = isTeamBased ? controller.unassignedTeams.length : controller.unassignedSoloParticipants.length;

      final assignedCount = totalEligible - unassignedCount;
      final totalRooms = rooms.length;

      final cards = [
        _buildMetricCard('Total Arenas', totalRooms.toString(), Remix.radar_line, _dangerColor),
        _buildMetricCard('Eligible Entities', totalEligible.toString(), Remix.group_line, AppTheme.blue),
        _buildMetricCard('Deployed', assignedCount.toString(), Remix.sword_fill, _successColor),
        _buildMetricCard('Standby', unassignedCount.toString(), Remix.loader_4_line, _warningColor),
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
          hintText: 'Cari arena, kode, atau entitas...',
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
            borderSide: BorderSide(color: _dangerColor.withOpacity(0.5)),
          ),
        ),
      ),
    );
  }

  Widget _buildOrphanedItem(dynamic entity, bool isTeamBased) {
    String title;
    String subtitle;
    String? avatarUrl;

    if (isTeamBased) {
      final t = entity as CompetitionTeamModel;
      title = t.name ?? 'Unknown Squad';
      final leaderData = controller.participantsMap[t.leaderId];
      subtitle = 'Leader: ${leaderData?.name ?? 'Unknown'}';
      avatarUrl = leaderData?.avatarUrl;
    } else {
      final p = entity as CompetitionParticipantModel;
      title = p.name ?? 'Unknown';
      subtitle = p.schoolName ?? 'No Institution';
      avatarUrl = p.avatarUrl;
    }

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
            backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty) ? NetworkImage(avatarUrl) : null,
            child: (avatarUrl == null || avatarUrl.isEmpty) ? Icon(isTeamBased ? Remix.team_fill : Remix.user_fill, size: 14, color: _textSub) : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
              AppHelper.translate("standby_label"),
              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: _warningColor),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmBatchApprove() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _borderColor),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Remix.check_double_line, color: _primaryColor),
                    const SizedBox(width: 10),
                    Text(
                      AppHelper.translate("batch_approve"),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(AppHelper.translate("approve_all_arenas_confirm"), style: TextStyle(fontSize: 12, color: _textSub, height: 1.5)),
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
                        controller.batchApproveRooms(context);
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
      ),
    );
  }

  void _showAddRoomDialog() {
    final defaultCapacity = controller.stage.value?.roomCapacity ?? 2;
    int capacity = defaultCapacity;
    int count = 1;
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate("generate_arenas"),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                  ),
                  const SizedBox(height: 8),
                  Text(AppHelper.translate("auto_generate_arena_name"), style: TextStyle(fontSize: 11, color: _textSub)),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: countCtrl,
                          keyboardType: TextInputType.number,
                          style: TextStyle(fontSize: 13, color: _textMain, fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            labelText: 'Jumlah Arena',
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
                              borderSide: BorderSide(color: _dangerColor),
                            ),
                          ),
                          onChanged: (val) => count = int.tryParse(val) ?? 1,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: capacityCtrl,
                          keyboardType: TextInputType.number,
                          style: TextStyle(fontSize: 13, color: _textMain, fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            labelText: 'Maks. Entitas',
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
                              borderSide: BorderSide(color: _dangerColor),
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
                        activeColor: _dangerColor,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          AppHelper.translate("auto_deploy_entities"),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                        ),
                        subtitle: Text(AppHelper.translate("auto_distribute_entities_arena"), style: TextStyle(fontSize: 11, color: _textSub)),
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
                          backgroundColor: _dangerColor,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () {
                          if (count < 1 || capacity < 1) return;
                          Navigator.pop(ctx);
                          controller.batchGenerateRooms(context, count, capacity, controller.isAutoAssign.value);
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
      ),
    );
  }
}

class _RoomCardWidget extends StatefulWidget {
  final StageRoomModel room;
  final CompetitionRoomManagementController controller;

  const _RoomCardWidget({
    required this.room,
    required this.controller,
  });

  @override
  State<_RoomCardWidget> createState() => _RoomCardWidgetState();
}

class _RoomCardWidgetState extends State<_RoomCardWidget> {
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

  Widget _buildMinimalistBadge(String text, Color dotColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          text.toUpperCase(),
          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: _textSub, fontStyle: FontStyle.italic),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final participantCount = room.participants?.length ?? 0;
    final capacity = room.roomCapacity ?? 2;

    final regStatus = room.registrationStatus ?? RoomRegistrationStatus.open;
    final gameStatus = room.status ?? RoomStatus.waiting;

    Color regColor;
    switch (regStatus) {
      case RoomRegistrationStatus.open:
        regColor = _successColor;
        break;
      case RoomRegistrationStatus.locked:
        regColor = _warningColor;
        break;
      case RoomRegistrationStatus.approved:
        regColor = _primaryColor;
        break;
    }

    Color gameColor;
    switch (gameStatus) {
      case RoomStatus.waiting:
        gameColor = Colors.grey;
        break;
      case RoomStatus.playing:
        gameColor = _dangerColor;
        break;
      case RoomStatus.finished:
        gameColor = _successColor;
        break;
    }

    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color itemCardBg = isDesktop ? _scaffoldBg : (_isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB));

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: itemCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: _dangerColor.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(Remix.sword_line, color: _dangerColor, size: 16),
                ),
                const SizedBox(width: 12),

                // 🔹 Solusi Overflow: Memindahkan Badge Status ke bawah Room Code
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: Text(
                          room.roomName ?? 'Unknown Arena',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain, letterSpacing: -0.2),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Remix.qr_code_line, size: 12, color: _textSub),
                          const SizedBox(width: 4),
                          Text(
                            'Code: ${room.id ?? '-'}',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textSub),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // BADGES DITAMBAHKAN DI SINI (Lebih Minimalis)
                      Row(
                        children: [
                          _buildMinimalistBadge(regStatus.name, regColor),
                          const SizedBox(width: 10),
                          _buildMinimalistBadge(gameStatus.name, gameColor),
                        ],
                      ),
                    ],
                  ),
                ),

                // 🔹 Opsi Action / Popup berada terpisah dari teks agar tidak memakan ruang
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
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
                          _confirmDeleteRoom(room);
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
                                AppHelper.translate("delete_arena"),
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _dangerColor),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '$participantCount / $capacity Entities',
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
                        'COMBATANTS ($participantCount)',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 0.5),
                      ),
                    ],
                  ),
                  if (participantCount < capacity)
                    InkWell(
                      onTap: () => _showAddMemberBottomSheet(room),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: _dangerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Remix.user_add_line, size: 10, color: _dangerColor),
                            const SizedBox(width: 4),
                            Text(
                              AppHelper.translate("deploy_label"),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _dangerColor),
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
                    child: participantCount == 0
                        ? Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text(
                              AppHelper.translate("empty_arena_deploy_entity"),
                              style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: _textSub),
                            ),
                          )
                        : Column(
                            children: room.participants!.map((p) => _buildParticipantItem(p, room)).toList(),
                          ),
                  )
                : const SizedBox.shrink(),
          ),

          Divider(height: 1, color: _borderColor),

          // 🔹 Solusi Overflow Tombol Akses: Scrollable / Wrap agar rapi di layar kecil
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _isDark ? Colors.white.withOpacity(0.01) : Colors.black.withOpacity(0.01),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(11)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 50,
                      child: Text(
                        AppHelper.translate("access_label"),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSub),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        reverse: true, // Merapatkan tombol ke sisi kanan
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            _buildActionBtn('OPEN', RoomRegistrationStatus.open, regStatus, room.id!, _successColor),
                            const SizedBox(width: 6),
                            _buildActionBtn('LOCK', RoomRegistrationStatus.locked, regStatus, room.id!, _warningColor),
                            const SizedBox(width: 6),
                            _buildActionBtn('APPROVE', RoomRegistrationStatus.approved, regStatus, room.id!, _primaryColor, isSolid: true),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    SizedBox(
                      width: 50,
                      child: Text(
                        AppHelper.translate("status_label_normal"),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSub),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        reverse: true, // Merapatkan tombol ke sisi kanan
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            _buildGameActionBtn('WAITING', RoomStatus.waiting, gameStatus, room.id!, Colors.grey),
                            const SizedBox(width: 6),
                            _buildGameActionBtn('PLAYING', RoomStatus.playing, gameStatus, room.id!, _dangerColor),
                            const SizedBox(width: 6),
                            _buildGameActionBtn('FINISHED', RoomStatus.finished, gameStatus, room.id!, _successColor),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildParticipantItem(RoomParticipantSnapshot p, StageRoomModel room) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: _borderColor,
            backgroundImage: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? NetworkImage(p.avatarUrl!) : null,
            child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(widget.controller.stage.value?.isTeamBased == true ? Remix.team_fill : Remix.user_smile_fill, size: 12, color: _textSub) : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name ?? 'Unknown',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textMain),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  p.schoolName ?? 'Entity',
                  style: TextStyle(fontSize: 10, color: _textSub),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            '${p.score ?? 0} PTS',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _textSub),
          ),
          const SizedBox(width: 12),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.status == RoomParticipantStatus.ready ? _primaryColor : _dangerColor),
          ),
          const SizedBox(width: 12),
          InkWell(
            onTap: () => _confirmRemoveEntity(room.id!, p.participantId!, p.name!),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _dangerColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(Remix.logout_circle_r_line, size: 14, color: _dangerColor),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteRoom(StageRoomModel room) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _borderColor),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Padding(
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
                      AppHelper.translate("delete_arena"),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Anda yakin ingin membongkar arena "${room.roomName}"? Semua entitas di dalamnya akan dikembalikan ke status standby.', style: TextStyle(fontSize: 12, color: _textSub, height: 1.5)),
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
                        widget.controller.deleteRoom(context, room);
                      },
                      child: Text(
                        AppHelper.translate("disassemble_arena"),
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

  void _confirmRemoveEntity(String roomId, String entityId, String entityName) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _borderColor),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Padding(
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
                      AppHelper.translate("remove_entity_en"),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Keluarkan Entitas "$entityName" dari arena ini secara paksa?', style: TextStyle(fontSize: 12, color: _textSub, height: 1.5)),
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
                        widget.controller.removeRoomEntity(context, roomId, entityId);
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
      ),
    );
  }

  Widget _buildActionBtn(String label, RoomRegistrationStatus targetStatus, RoomRegistrationStatus currentStatus, String roomId, Color color, {bool isSolid = false}) {
    final isActive = currentStatus == targetStatus;

    return Obx(() {
      final isProcessing = widget.controller.isLoading.value;

      return InkWell(
        onTap: (isActive || isProcessing) ? null : () => _confirmStatusUpdate(roomId, targetStatus),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isActive ? (isSolid ? color : color.withOpacity(0.1)) : Colors.transparent,
            border: Border.all(color: isActive ? Colors.transparent : (isSolid ? color : _borderColor)),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: isActive ? (isSolid ? Colors.white : color) : _textSub,
            ),
          ),
        ),
      );
    });
  }

  Widget _buildGameActionBtn(String label, RoomStatus targetStatus, RoomStatus currentStatus, String roomId, Color color) {
    final isActive = currentStatus == targetStatus;

    return Obx(() {
      final isProcessing = widget.controller.isLoading.value;

      return InkWell(
        onTap: (isActive || isProcessing) ? null : () => _confirmGameStatusUpdate(roomId, targetStatus),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isActive ? color : Colors.transparent,
            border: Border.all(color: isActive ? Colors.transparent : _borderColor),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: isActive ? Colors.white : _textSub,
            ),
          ),
        ),
      );
    });
  }

  void _confirmStatusUpdate(String roomId, RoomRegistrationStatus newStatus) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _borderColor),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("update_access"),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                ),
                const SizedBox(height: 16),
                Text(
                  AppHelper.translate("change_arena_access_confirm", args: [newStatus.name.toUpperCase().toString()]),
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
                        widget.controller.updateRoomRegistrationStatus(context, roomId, newStatus);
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
      ),
    );
  }

  void _confirmGameStatusUpdate(String roomId, RoomStatus newStatus) {
    String msg = '';
    if (newStatus == RoomStatus.playing) {
      msg = 'Memulai pertempuran? Semua entitas di dalam akan langsung diterjunkan.';
    } else if (newStatus == RoomStatus.finished) {
      msg = 'Selesaikan pertempuran di arena ini secara paksa?';
    } else {
      msg = 'Kembalikan arena ke status Standby?';
    }

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _borderColor),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(newStatus == RoomStatus.playing ? Remix.play_fill : (newStatus == RoomStatus.finished ? Remix.stop_circle_fill : Remix.time_line), color: newStatus == RoomStatus.playing ? _dangerColor : _textMain),
                    const SizedBox(width: 10),
                    Text(
                      AppHelper.translate("update_combat_status"),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(msg, style: TextStyle(fontSize: 12, color: _textSub, height: 1.5)),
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
                        widget.controller.updateRoomStatus(context, roomId, newStatus);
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
      ),
    );
  }

  void _showAddMemberBottomSheet(StageRoomModel targetRoom) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 500),
      builder: (ctx) {
        return _AddRoomMemberBottomSheet(
          controller: widget.controller,
          targetRoom: targetRoom,
          stageId: widget.room.stageId!,
        );
      },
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

class _AddRoomMemberBottomSheet extends StatefulWidget {
  final CompetitionRoomManagementController controller;
  final StageRoomModel targetRoom;
  final String stageId;

  const _AddRoomMemberBottomSheet({
    required this.controller,
    required this.targetRoom,
    required this.stageId,
  });

  @override
  State<_AddRoomMemberBottomSheet> createState() => _AddRoomMemberBottomSheetState();
}

class _AddRoomMemberBottomSheetState extends State<_AddRoomMemberBottomSheet> {
  final TextEditingController _searchCtrl = TextEditingController();

  List<dynamic> _availableEntities = [];
  List<dynamic> _filteredEntities = [];

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  Color get _dangerColor => AppTheme.red;

  @override
  void initState() {
    super.initState();
    _loadAvailableEntities();
  }

  void _loadAvailableEntities() {
    final isTeamBased = widget.controller.stage.value?.isTeamBased ?? false;

    if (isTeamBased) {
      _availableEntities = widget.controller.unassignedTeams;
    } else {
      _availableEntities = widget.controller.unassignedSoloParticipants;
    }

    _filteredEntities = List.from(_availableEntities);
  }

  void _onSearch(String query) {
    final lowerQuery = query.toLowerCase();
    final isTeamBased = widget.controller.stage.value?.isTeamBased ?? false;

    setState(() {
      _filteredEntities = _availableEntities.where((entity) {
        if (isTeamBased) {
          final t = entity as CompetitionTeamModel;
          return t.name?.toLowerCase().contains(lowerQuery) == true || t.joinCode?.toLowerCase().contains(lowerQuery) == true;
        } else {
          final p = entity as CompetitionParticipantModel;
          return p.name?.toLowerCase().contains(lowerQuery) == true || p.schoolName?.toLowerCase().contains(lowerQuery) == true;
        }
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final isTeamBased = widget.controller.stage.value?.isTeamBased ?? false;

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
                  AppHelper.translate("deploy_entities"),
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
                hintText: isTeamBased ? 'Cari nama regu...' : 'Cari nama entitas...',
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
                  borderSide: BorderSide(color: _dangerColor.withOpacity(0.5)),
                ),
              ),
            ),
          ),

          Divider(height: 1, color: _borderColor),

          Expanded(
            child: _filteredEntities.isEmpty
                ? Center(
                    child: Text(AppHelper.translate("no_entities_available"), style: TextStyle(color: _textSub, fontSize: 12)),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    physics: const BouncingScrollPhysics(),
                    itemCount: _filteredEntities.length,
                    itemBuilder: (context, index) {
                      final entity = _filteredEntities[index];

                      String entityId;
                      String title;
                      String subtitle;
                      String? avatarUrl;

                      if (isTeamBased) {
                        final t = entity as CompetitionTeamModel;
                        entityId = t.id!;
                        title = t.name ?? 'Unknown Squad';
                        final leaderData = widget.controller.participantsMap[t.leaderId];
                        subtitle = 'Leader: ${leaderData?.name ?? 'Unknown'}';
                        avatarUrl = leaderData?.avatarUrl;
                      } else {
                        final p = entity as CompetitionParticipantModel;
                        entityId = p.id!;
                        title = p.name ?? 'Unknown';
                        subtitle = p.schoolName ?? 'No Institution';
                        avatarUrl = p.avatarUrl;
                      }

                      return InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          widget.controller.addOrMoveEntityToRoom(context, widget.targetRoom.id!, entityId);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: _borderColor,
                                backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty) ? NetworkImage(avatarUrl) : null,
                                child: (avatarUrl == null || avatarUrl.isEmpty) ? Icon(isTeamBased ? Remix.team_fill : Remix.user_fill, size: 14, color: _textSub) : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      subtitle,
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: _textSub),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Remix.add_circle_fill, color: _dangerColor, size: 20),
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
