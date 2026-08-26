import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/competition_participant_management_controller.dart';

class CompetitionParticipantManagementScreen extends StatefulWidget {
  final String competitionId;
  final String? stageId;

  const CompetitionParticipantManagementScreen({
    super.key,
    required this.competitionId,
    this.stageId,
  });

  @override
  State<CompetitionParticipantManagementScreen> createState() => _CompetitionParticipantManagementScreenState();
}

class _CompetitionParticipantManagementScreenState extends State<CompetitionParticipantManagementScreen> with SingleTickerProviderStateMixin {
  late final CompetitionParticipantManagementController controller;
  late TabController _tabController;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.6);
  Color get _primaryColor => Theme.of(context).primaryColor;

  @override
  void initState() {
    super.initState();
    final tag = widget.stageId != null ? 'part_mgmt_${widget.stageId}' : 'part_mgmt_all';

    controller = Get.put(
      CompetitionParticipantManagementController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: tag,
    );

    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      final filters = ['ALL', 'ALIVE', 'ELIMINATED', 'WINNER'];
      controller.selectedFilter.value = filters[_tabController.index];
    });
  }

  @override
  void dispose() {
    final tag = widget.stageId != null ? 'part_mgmt_${widget.stageId}' : 'part_mgmt_all';
    _tabController.dispose();
    Get.delete<CompetitionParticipantManagementController>(tag: tag);
    super.dispose();
  }

  Color _getStageStatusColor(ParticipantStageStatus status) {
    switch (status) {
      case ParticipantStageStatus.passed:
        return AppTheme.green;
      case ParticipantStageStatus.failed:
      case ParticipantStageStatus.eliminated:
        return AppTheme.red;
      case ParticipantStageStatus.in_progress:
        return AppTheme.blue;
      case ParticipantStageStatus.ready:
        return AppTheme.cyan;
      case ParticipantStageStatus.waiting:
      case ParticipantStageStatus.pending:
        return AppTheme.orange;
      default:
        return Colors.grey.shade500;
    }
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
          widget.stageId == null ? 'ALL PARTICIPANTS' : 'STAGE PARTICIPANTS',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.0, color: _textMain),
        ),
      ),
      body: Obx(() {
        final query = controller.searchQuery.value.toLowerCase();
        final filter = controller.selectedFilter.value;
        final allParticipants = controller.participants;

        Widget contentSliver;

        if (allParticipants.isEmpty) {
          contentSliver = SliverFillRemaining(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Remix.group_line, size: 48, color: _textSub.withOpacity(0.3)),
                  const SizedBox(height: 12),
                  Text(
                    'Belum ada data peserta yang tersedia.',
                    style: TextStyle(fontSize: 12, color: _textSub, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          );
        } else {
          final filteredParticipants = allParticipants.where((p) {
            bool matchesQuery = (p.name?.toLowerCase().contains(query) ?? false) || (p.schoolName?.toLowerCase().contains(query) ?? false) || (p.participantNumber?.toLowerCase().contains(query) ?? false);

            final statusStr = (p.survivalStatus ?? SurvivalStatus.alive).name.toUpperCase();
            final matchesFilter = filter == 'ALL' || statusStr == filter;

            return matchesQuery && matchesFilter;
          }).toList();

          if (filteredParticipants.isEmpty) {
            contentSliver = SliverFillRemaining(
              child: Center(
                child: Text(AppHelper.translate("no_participant_match"), style: TextStyle(fontSize: 12, color: _textSub)),
              ),
            );
          } else {
            contentSliver = SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), // Vertical padding diperkecil
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _buildParticipantCard(filteredParticipants[index]),
                  childCount: filteredParticipants.length,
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
                        child: _buildMetricsDashboard(allParticipants),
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
                            Tab(text: 'All'),
                            Tab(text: 'Alive'),
                            Tab(text: 'Eliminated'),
                            Tab(text: 'Winner'),
                          ],
                        ),
                        _cardBg,
                      ),
                    ),
                    contentSliver,
                    const SliverToBoxAdapter(child: SizedBox(height: 40)),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildMetricsDashboard(List<CompetitionParticipantModel> participants) {
    final total = participants.length;
    final alive = participants.where((p) => p.survivalStatus == SurvivalStatus.alive).length;
    final eliminated = participants.where((p) => p.survivalStatus == SurvivalStatus.eliminated).length;
    final winners = participants.where((p) => p.survivalStatus == SurvivalStatus.winner).length;

    final cards = [
      _buildMetricCard('Total Entities', total.toString(), Remix.group_line, _primaryColor),
      _buildMetricCard('Alive', alive.toString(), Remix.heart_pulse_line, AppTheme.green),
      _buildMetricCard('Eliminated', eliminated.toString(), Remix.skull_2_line, AppTheme.red),
      _buildMetricCard('Winners', winners.toString(), Remix.trophy_line, AppTheme.orange),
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
          hintText: 'Cari nama, instansi, atau ID...',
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

  // Desain Status Minimalis TANPA bungkus Container
  Widget _buildMinimalistBadge(String text, Color dotColor, {bool isWinner = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isWinner)
          const Icon(Remix.vip_crown_fill, size: 12, color: Color(0xFFFFD700))
        else
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
        const SizedBox(width: 6),
        Text(
          text.toTitleCase(),
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSub, fontStyle: FontStyle.italic),
        ),
      ],
    );
  }

  Widget _buildParticipantCard(CompetitionParticipantModel p) {
    final status = p.survivalStatus ?? SurvivalStatus.alive;

    Color statusColor;
    switch (status) {
      case SurvivalStatus.alive:
        statusColor = AppTheme.green;
        break;
      case SurvivalStatus.eliminated:
        statusColor = AppTheme.red;
        break;
      case SurvivalStatus.winner:
        statusColor = AppTheme.purple;
        break;
    }

    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color itemCardBg = isDesktop ? _scaffoldBg : (_isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB));

    return Container(
      margin: const EdgeInsets.only(bottom: 10), // Lebih rapat antar kartu
      decoration: BoxDecoration(
        color: itemCardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER KARTU DENGAN PADDING LEBIH KECIL
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 18, // Sedikit diperkecil
                      backgroundColor: _borderColor,
                      backgroundImage: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? NetworkImage(p.avatarUrl!) : null,
                      child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(Remix.user_smile_fill, size: 18, color: _textSub) : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 28),
                            child: Text(
                              p.name ?? 'Unknown',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain, letterSpacing: -0.2),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(height: 2), // Jarak sangat tipis
                          Row(
                            children: [
                              Icon(Remix.building_line, size: 12, color: _textSub),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  p.schoolName ?? 'No Institution',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textSub),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          if (p.statusNote != null && p.statusNote!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Remix.pushpin_line, size: 12, color: AppTheme.orange),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    p.statusNote!,
                                    style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: _textSub),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 8), // Jarak ke baris nilai diperkecil
                          // BARIS 3: GLOBAL STATUS & POIN
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildMinimalistBadge(
                                status.name,
                                statusColor,
                                isWinner: status == SurvivalStatus.winner,
                              ),
                              const Spacer(),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${p.accumulativeScore?.toStringAsFixed(1) ?? '0.0'} PTS',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _primaryColor),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'ID: ${p.participantNumber ?? '-'}',
                                    style: TextStyle(fontSize: 10, fontFamily: 'monospace', color: _textSub),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Divider(height: 1, color: _borderColor),

              // BAGIAN LOGS
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), // Vertical padding disesuaikan
                child: widget.stageId == null ? _buildAllStageLogs(p) : _buildSpecificStageLog(p),
              ),
            ],
          ),

          // Tombol Popup Menu
          Positioned(
            top: 2,
            right: 2,
            child: PopupMenuButton<String>(
              icon: Icon(Remix.more_2_fill, color: _textSub, size: 18),
              padding: EdgeInsets.zero,
              color: _cardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: _borderColor),
              ),
              onSelected: (val) {
                if (val == 'global_status') {
                  _showUpdateGlobalStatusDialog(p);
                } else if (val == 'stage_status') {
                  _showUpdateStageStatusDialog(p);
                } else if (val == 'delete') {
                  _confirmDelete(p);
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'global_status',
                  child: Row(
                    children: [
                      Icon(Remix.heart_pulse_line, size: 14),
                      SizedBox(width: 10),
                      Text(AppHelper.translate("update_global_status"), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
                if (widget.stageId != null)
                  PopupMenuItem(
                    value: 'stage_status',
                    child: Row(
                      children: [
                        Icon(Remix.flag_line, size: 14),
                        SizedBox(width: 10),
                        Text(AppHelper.translate("update_stage_log"), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Remix.delete_bin_line, size: 14, color: Colors.red),
                      SizedBox(width: 10),
                      Text(
                        AppHelper.translate("delete_permanent"),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.red),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // TAMPILAN JIKA STAGE ID NULL (Tanpa Container, Hanya Row)
  Widget _buildAllStageLogs(CompetitionParticipantModel p) {
    if (p.stageLogs == null || p.stageLogs!.isEmpty) {
      return Text(
        'Belum ada histori panggung (stage).',
        style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: _textSub),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: p.stageLogs!.map((log) {
          final st = log.status ?? ParticipantStageStatus.pending;
          final c = _getStageStatusColor(st);

          return Padding(
            padding: const EdgeInsets.only(right: 14.0), // Jarak antar item diperlebar sedikit karena tidak ada border
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                ),
                const SizedBox(width: 4),
                Text(
                  st.name.toUpperCase(),
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _textSub),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // TAMPILAN JIKA STAGE ID ADA (Tanpa Container, Hanya Row)
  Widget _buildSpecificStageLog(CompetitionParticipantModel p) {
    final log = p.stageLogs?.firstWhereOrNull((l) => l.stageId == widget.stageId);
    if (log == null) {
      return Text(
        'Belum ada interaksi pada panggung ini.',
        style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: _textSub),
      );
    }

    final st = log.status ?? ParticipantStageStatus.pending;
    final c = _getStageStatusColor(st);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(
                  'STATUS: ${st.name.toUpperCase()}',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 0.5),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Icon(Remix.copper_coin_line, size: 14, color: _textSub),
            const SizedBox(width: 4),
            Text(
              'Score: ${log.score?.toStringAsFixed(1) ?? '0'}',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textMain),
            ),
          ],
        ),
        if (log.note != null && log.note!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Remix.chat_quote_line, size: 12, color: _textSub),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  log.note!,
                  style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: _textSub, height: 1.4),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  void _showUpdateGlobalStatusDialog(CompetitionParticipantModel p) {
    SurvivalStatus selectedStatus = p.survivalStatus ?? SurvivalStatus.alive;
    final noteCtrl = TextEditingController(text: p.statusNote);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return Dialog(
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
                    AppHelper.translate("update_global_status"),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                  ),
                  const SizedBox(height: 16),

                  DropdownButtonFormField<SurvivalStatus>(
                    value: selectedStatus,
                    decoration: InputDecoration(
                      labelText: 'Survival Status',
                      labelStyle: TextStyle(fontSize: 12, color: _textSub),
                      filled: true,
                      fillColor: _isDark ? const Color(0xFF27272A) : _scaffoldBg,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: _borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: _borderColor),
                      ),
                    ),
                    dropdownColor: _cardBg,
                    isExpanded: true,
                    items: SurvivalStatus.values.map((s) {
                      return DropdownMenuItem(
                        value: s,
                        child: Text(
                          s.name.toUpperCase(),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => selectedStatus = val);
                    },
                  ),
                  const SizedBox(height: 16),

                  TextField(
                    controller: noteCtrl,
                    maxLines: 3,
                    style: TextStyle(fontSize: 13, color: _textMain, fontWeight: FontWeight.w500),
                    decoration: InputDecoration(
                      labelText: 'Administrative Note (Opsional)',
                      hintText: 'Misal: Diskualifikasi akibat pelanggaran integritas.',
                      alignLabelWithHint: true,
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
                      Obx(
                        () => ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryColor,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: controller.isLoading.value
                              ? null
                              : () {
                                  Navigator.pop(ctx);
                                  controller.updateSurvivalStatus(context, p.id!, selectedStatus, noteCtrl.text.trim());
                                },
                          child: controller.isLoading.value
                              ? const LoadingAnimationWidget()
                              : Text(
                                  AppHelper.translate("save_id"),
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showUpdateStageStatusDialog(CompetitionParticipantModel p) {
    if (widget.stageId == null) return;

    final log = p.stageLogs?.firstWhereOrNull((l) => l.stageId == widget.stageId);
    ParticipantStageStatus selectedStatus = log?.status ?? ParticipantStageStatus.pending;
    final noteCtrl = TextEditingController(text: log?.note);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return Dialog(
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
                    AppHelper.translate("update_stage_log"),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                  ),
                  const SizedBox(height: 16),

                  DropdownButtonFormField<ParticipantStageStatus>(
                    value: selectedStatus,
                    decoration: InputDecoration(
                      labelText: 'Stage Status',
                      labelStyle: TextStyle(fontSize: 12, color: _textSub),
                      filled: true,
                      fillColor: _isDark ? const Color(0xFF27272A) : _scaffoldBg,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: _borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: _borderColor),
                      ),
                    ),
                    dropdownColor: _cardBg,
                    isExpanded: true,
                    items: ParticipantStageStatus.values.map((s) {
                      return DropdownMenuItem(
                        value: s,
                        child: Text(
                          s.name.toUpperCase(),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => selectedStatus = val);
                    },
                  ),
                  const SizedBox(height: 16),

                  TextField(
                    controller: noteCtrl,
                    maxLines: 3,
                    style: TextStyle(fontSize: 13, color: _textMain, fontWeight: FontWeight.w500),
                    decoration: InputDecoration(
                      labelText: 'Stage Note (Opsional)',
                      hintText: 'Misal: Lolos jalur wildcard oleh Admin.',
                      alignLabelWithHint: true,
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
                      Obx(
                        () => ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryColor,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: controller.isLoading.value
                              ? null
                              : () {
                                  Navigator.pop(ctx);
                                  controller.updateStageStatus(context, p.id!, widget.stageId!, selectedStatus, noteCtrl.text.trim());
                                },
                          child: controller.isLoading.value
                              ? const LoadingAnimationWidget()
                              : Text(
                                  AppHelper.translate("save_id"),
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _confirmDelete(CompetitionParticipantModel p) {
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
                  Icon(Remix.delete_bin_fill, color: AppTheme.red),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate("delete_permanent"),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _textMain),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Data peserta "${p.name}" akan dihapus sepenuhnya dari kompetisi ini. Tindakan ini tidak dapat dibatalkan. Lanjutkan?', style: TextStyle(fontSize: 12, color: _textSub, height: 1.5)),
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
                      backgroundColor: AppTheme.red,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      controller.deleteParticipant(context, p.id!);
                    },
                    child: Text(
                      AppHelper.translate("delete_permanent"),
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
