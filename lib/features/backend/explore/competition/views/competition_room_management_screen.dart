import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/competition_team_model.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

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

  final Color _primaryColor = const Color(0xFF6A82FB);
  final Color _secondaryColor = const Color(0xFFFC5C7D);
  final Color _successColor = const Color(0xFF38ef7d);
  final Color _warningColor = const Color(0xFFFF9966);
  final Color _dangerColor = const Color(0xFFE56A63);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.6);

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
          'ARENA MANAGEMENT',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.0, color: _textMain),
        ),
        actions: [
          IconButton(
            tooltip: 'Approve All Arenas',
            icon: Icon(Remix.check_double_line, color: _primaryColor, size: 22),
            onPressed: () => _confirmBatchApprove(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _dangerColor,
        foregroundColor: Colors.white,
        icon: const Icon(Remix.add_line, size: 18),
        label: const Text('Generate Arena', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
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
                  child: Text('Error: ${snapshot.error}', style: TextStyle(color: _textSub)),
                ),
              );
            } else if (filter == 'ORPHANED') {
              // 🔹 PERBAIKAN LOGIKA DAFTAR ORPHANED BERDASARKAN MODE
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
                    child: Text('Tidak ada entitas yang menunggu arena.', style: TextStyle(fontSize: 12, color: _textSub)),
                  ),
                );
              } else {
                contentSliver = SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _RoomCardWidget(
                        room: filteredRooms[index],
                        controller: controller,
                        isDark: _isDark,
                        cardBg: _cardBg,
                        scaffoldBg: _scaffoldBg,
                        borderColor: _borderColor,
                        textMain: _textMain,
                        textSub: _textSub,
                        primaryColor: _primaryColor,
                        secondaryColor: _secondaryColor,
                        successColor: _successColor,
                        warningColor: _warningColor,
                        dangerColor: _dangerColor,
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
        _buildMetricCard('Eligible Entities', totalEligible.toString(), Remix.group_line, Colors.blueGrey),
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

  // 🔹 PERBAIKAN: Menangani tipe dynamic entitas (Team atau Individu)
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
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF27272A) : Colors.white,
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
              'Standby',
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
                  Icon(Remix.check_double_line, color: _primaryColor),
                  const SizedBox(width: 10),
                  Text(
                    'Batch Approve',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _textMain),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Apakah Anda yakin ingin menyetujui (APPROVE) semua arena sekaligus? Tindakan ini akan mengizinkan peserta mengakses arena-arena tersebut.', style: TextStyle(fontSize: 12, color: _textSub, height: 1.5)),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      'Batal',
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
                    child: const Text(
                      'Approve Semua',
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
                  'Generate Arenas',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _textMain),
                ),
                const SizedBox(height: 8),
                Text('Sistem akan secara otomatis men-generate nama arena menggunakan kombinasi kode alfanumerik yang unik.', style: TextStyle(fontSize: 11, color: _textSub)),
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
                const SizedBox(height: 12),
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
                        'Auto-Deploy Entities',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                      ),
                      subtitle: Text('Otomatis distribusikan entitas yang menunggu ke dalam arena.', style: TextStyle(fontSize: 11, color: _textSub)),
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
                        'Batal',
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
                      child: const Text(
                        'Generate',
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
}

class _RoomCardWidget extends StatefulWidget {
  final StageRoomModel room;
  final CompetitionRoomManagementController controller;
  final bool isDark;
  final Color cardBg, scaffoldBg, borderColor, textMain, textSub;
  final Color primaryColor, secondaryColor, successColor, warningColor, dangerColor;

  const _RoomCardWidget({
    required this.room,
    required this.controller,
    required this.isDark,
    required this.cardBg,
    required this.scaffoldBg,
    required this.borderColor,
    required this.textMain,
    required this.textSub,
    required this.primaryColor,
    required this.secondaryColor,
    required this.successColor,
    required this.warningColor,
    required this.dangerColor,
  });

  @override
  State<_RoomCardWidget> createState() => _RoomCardWidgetState();
}

class _RoomCardWidgetState extends State<_RoomCardWidget> {
  bool _isExpanded = false;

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
        regColor = widget.successColor;
        break;
      case RoomRegistrationStatus.locked:
        regColor = widget.warningColor;
        break;
      case RoomRegistrationStatus.approved:
        regColor = widget.primaryColor;
        break;
    }

    Color gameColor;
    switch (gameStatus) {
      case RoomStatus.waiting:
        gameColor = Colors.grey;
        break;
      case RoomStatus.playing:
        gameColor = widget.dangerColor;
        break;
      case RoomStatus.finished:
        gameColor = widget.successColor;
        break;
    }

    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color itemCardBg = isDesktop ? widget.scaffoldBg : (widget.isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB));

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: itemCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: widget.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: widget.dangerColor.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(Remix.sword_line, color: widget.dangerColor, size: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        room.roomName ?? 'Unknown Arena',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: widget.textMain, letterSpacing: -0.2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Remix.qr_code_line, size: 12, color: widget.textSub),
                          const SizedBox(width: 4),
                          Text(
                            'Code: ${room.id ?? '-'}',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: widget.textSub),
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
                          decoration: BoxDecoration(color: regColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                          child: Text(
                            regStatus.name.toUpperCase(),
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: regColor, letterSpacing: 0.5),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: gameColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                          child: Text(
                            gameStatus.name.toUpperCase(),
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: gameColor, letterSpacing: 0.5),
                          ),
                        ),
                        const SizedBox(width: 4),
                        PopupMenuButton<String>(
                          icon: Icon(Remix.more_2_fill, color: widget.textSub, size: 16),
                          padding: EdgeInsets.zero,
                          color: widget.cardBg,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: widget.borderColor),
                          ),
                          onSelected: (val) {
                            if (val == 'delete') {
                              _confirmDeleteRoom(room);
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Remix.delete_bin_line, size: 14, color: Colors.red),
                                  SizedBox(width: 10),
                                  Text(
                                    'Delete Arena',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.red),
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
                      '$participantCount / $capacity Entities',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: widget.textSub),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Divider(height: 1, color: widget.borderColor),

          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(_isExpanded ? Remix.arrow_down_s_line : Remix.arrow_right_s_line, size: 14, color: widget.textSub),
                      const SizedBox(width: 8),
                      Text(
                        'COMBATANTS ($participantCount)',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: widget.textSub, letterSpacing: 0.5),
                      ),
                    ],
                  ),
                  if (participantCount < capacity)
                    InkWell(
                      onTap: () => _showAddMemberBottomSheet(room),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(color: widget.dangerColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Remix.user_add_line, size: 10, color: widget.dangerColor),
                            const SizedBox(width: 4),
                            Text(
                              'Deploy',
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: widget.dangerColor),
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
                        ? Text(
                            'Arena kosong. Silakan deploy entitas.',
                            style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: widget.textSub),
                          )
                        : Column(
                            children: room.participants!.map((p) => _buildParticipantItem(p, room)).toList(),
                          ),
                  )
                : const SizedBox.shrink(),
          ),

          Divider(height: 1, color: widget.borderColor),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    _buildActionBtn('OPEN', RoomRegistrationStatus.open, regStatus, room.id!, widget.successColor),
                    const SizedBox(width: 6),
                    _buildActionBtn('LOCK', RoomRegistrationStatus.locked, regStatus, room.id!, widget.warningColor),
                    const SizedBox(width: 6),
                    _buildActionBtn('APPROVE', RoomRegistrationStatus.approved, regStatus, room.id!, widget.primaryColor, isSolid: true),
                  ],
                ),
                if (gameStatus == RoomStatus.waiting)
                  IconButton(
                    tooltip: 'Force Start Match',
                    icon: Icon(Remix.play_fill, color: widget.dangerColor, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => _confirmForceStart(room.id!),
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
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Row(
        children: [
          CircleAvatar(
            radius: 10,
            backgroundColor: widget.borderColor,
            backgroundImage: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? NetworkImage(p.avatarUrl!) : null,
            child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(widget.controller.stage.value?.isTeamBased == true ? Remix.team_fill : Remix.user_smile_fill, size: 10, color: widget.textSub) : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name ?? 'Unknown',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: widget.textMain),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  p.schoolName ?? 'Entity',
                  style: TextStyle(fontSize: 9, color: widget.textSub),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            '${p.score ?? 0} PTS',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: widget.textSub),
          ),
          const SizedBox(width: 8),
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.status == RoomParticipantStatus.ready ? widget.primaryColor : widget.dangerColor),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => _confirmRemoveEntity(room.id!, p.participantId!, p.name!),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: widget.secondaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(Remix.logout_circle_r_line, size: 14, color: widget.secondaryColor),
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
        backgroundColor: widget.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: widget.borderColor),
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
                  Icon(Remix.delete_bin_fill, color: widget.secondaryColor),
                  const SizedBox(width: 10),
                  Text(
                    'Delete Arena',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: widget.textMain),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Anda yakin ingin membongkar arena "${room.roomName}"? Semua entitas di dalamnya akan dikembalikan ke status standby.', style: TextStyle(fontSize: 12, color: widget.textSub, height: 1.5)),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      'Batal',
                      style: TextStyle(color: widget.textSub, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.secondaryColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      widget.controller.deleteRoom(context, room);
                    },
                    child: const Text(
                      'Bongkar Arena',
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

  void _confirmRemoveEntity(String roomId, String entityId, String entityName) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: widget.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: widget.borderColor),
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
                  Icon(Remix.alert_fill, color: widget.secondaryColor),
                  const SizedBox(width: 10),
                  Text(
                    'Remove Entity',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: widget.textMain),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Keluarkan Entitas "$entityName" dari arena ini secara paksa?', style: TextStyle(fontSize: 12, color: widget.textSub, height: 1.5)),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      'Batal',
                      style: TextStyle(color: widget.textSub, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.secondaryColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      widget.controller.removeRoomEntity(context, roomId, entityId);
                    },
                    child: const Text(
                      'Keluarkan',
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

  void _confirmForceStart(String roomId) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: widget.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: widget.borderColor),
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
                  Icon(Remix.play_fill, color: widget.dangerColor),
                  const SizedBox(width: 10),
                  Text(
                    'FORCE START',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: widget.textMain),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Apakah Anda yakin ingin memulai pertandingan secara paksa? Semua peserta di dalam akan langsung diterjunkan.', style: TextStyle(fontSize: 12, color: widget.textSub, height: 1.5)),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      'Batal',
                      style: TextStyle(color: widget.textSub, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.dangerColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      widget.controller.forceStartRoom(context, roomId);
                    },
                    child: const Text(
                      'Mulai Sekarang',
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

  void _showAddMemberBottomSheet(StageRoomModel targetRoom) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return _AddRoomMemberBottomSheet(
          controller: widget.controller,
          targetRoom: targetRoom,
          stageId: widget.room.stageId!,
        );
      },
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
            border: Border.all(color: isActive ? Colors.transparent : (isSolid ? color : widget.borderColor)),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: isActive ? (isSolid ? Colors.white : color) : widget.textSub,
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
        backgroundColor: widget.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: widget.borderColor),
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
                'Update Access',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: widget.textMain),
              ),
              const SizedBox(height: 16),
              Text('Apakah Anda yakin ingin mengubah akses masuk arena ini menjadi ${newStatus.name.toUpperCase()}?', style: TextStyle(fontSize: 12, color: widget.textSub, height: 1.5)),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      'Batal',
                      style: TextStyle(color: widget.textSub, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.primaryColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      widget.controller.updateRoomRegistrationStatus(context, roomId, newStatus);
                    },
                    child: const Text(
                      'Konfirmasi',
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

  // 🔹 Tipe list diubah ke dynamic agar fleksibel menampung Team atau Participant
  List<dynamic> _availableEntities = [];
  List<dynamic> _filteredEntities = [];

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);
  final Color _dangerColor = const Color(0xFFE56A63);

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
                  'Deploy Entities',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _textMain),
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
                    child: Text('Tidak ada entitas yang tersedia.', style: TextStyle(color: _textSub, fontSize: 12)),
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
