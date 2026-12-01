import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:intl/intl.dart';
import 'package:universal_platform/universal_platform.dart'; // 🔹 IMPORT UNIVERSAL PLATFORM
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/features/backend/explore/competition/views/competition_participant_management_screen.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../components/leaderboard/stage_leaderboard_component.dart';
import '../controllers/competition_stage_detail_controller.dart';
import 'competition_monitoring_screen.dart';
import 'competition_team_lobby_screen.dart';
import 'competition_room_lobby_screen.dart';
import 'competition_team_management_screen.dart';
import 'competition_room_management_screen.dart';

class CompetitionStageDetailScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const CompetitionStageDetailScreen({super.key, required this.competitionId, required this.stageId});

  @override
  State<CompetitionStageDetailScreen> createState() => _CompetitionStageDetailScreenState();
}

class _CompetitionStageDetailScreenState extends State<CompetitionStageDetailScreen> with SingleTickerProviderStateMixin {
  late final CompetitionStageDetailController controller;
  late TabController _tabController;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    controller = Get.put(
      CompetitionStageDetailController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: widget.stageId,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    Get.delete<CompetitionStageDetailController>(tag: widget.stageId);
    super.dispose();
  }

  // 🔹 FUNGSI DETEKSI PLATFORM SAAT INI
  bool _isPlatformSupported(List<String>? supportedPlatforms) {
    if (supportedPlatforms == null || supportedPlatforms.isEmpty) return true;

    for (String p in supportedPlatforms) {
      String platform = p.toLowerCase();
      if (platform.contains('web') && UniversalPlatform.isWeb) return true;
      if (platform.contains('android') && UniversalPlatform.isAndroid) return true;
      if ((platform.contains('ios') || platform.contains('apple')) && UniversalPlatform.isIOS) return true;
      if (platform.contains('windows') && UniversalPlatform.isWindows) return true;
      if (platform.contains('macos') && UniversalPlatform.isMacOS) return true;
      if (platform.contains('linux') && UniversalPlatform.isLinux) return true;
    }
    return false;
  }

  // 🔹 BUILDER CHIP PLATFORM
  Widget _buildPlatformChip(BuildContext context, String platform) {
    IconData icon;
    switch (platform.toLowerCase()) {
      case 'web':
        icon = Icons.web;
        break;
      case 'android':
        icon = Icons.android;
        break;
      case 'ios':
      case 'apple':
        icon = Icons.apple;
        break;
      case 'windows':
        icon = Remix.windows_fill;
        break;
      default:
        icon = Remix.device_line;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _textMain.withOpacity(0.7)),
          const SizedBox(width: 6),
          Text(
            platform,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textMain),
          ),
        ],
      ),
    );
  }

  void _showFuturisticInfoDialog(String title, String content, IconData icon, Color neonColor) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                width: 340,
                padding: EdgeInsets.all(isMobile ? 24 : 32),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: neonColor.withOpacity(0.3), width: 1.5),
                  boxShadow: [BoxShadow(color: neonColor.withOpacity(0.1), blurRadius: 40, spreadRadius: 5)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: neonColor.withOpacity(0.1),
                        boxShadow: [BoxShadow(color: neonColor.withOpacity(0.2), blurRadius: 20)],
                      ),
                      child: Icon(icon, color: neonColor, size: 32),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textMain),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      content,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7), height: 1.5),
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: neonColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: Text(AppHelper.translate("acknowledge"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutQuart)),
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildLabelWithFuturisticInfo(String label, String infoTitle, String infoDesc, IconData icon, Color neonColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: () => _showFuturisticInfoDialog(infoTitle, infoDesc, icon, neonColor),
          borderRadius: BorderRadius.circular(50),
          child: Icon(Remix.information_line, size: 16, color: Theme.of(context).primaryColor.withOpacity(0.8)),
        ),
      ],
    );
  }

  void _openBarcodeScanner(BuildContext context) async {
    final MobileScannerController scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );

    String? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (scannerContext) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            title: Text(AppHelper.translate("scan_qr_code"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () => Navigator.pop(scannerContext),
            ),
          ),
          extendBodyBehindAppBar: true,
          body: Stack(
            children: [
              MobileScanner(
                controller: scannerController,
                onDetect: (capture) {
                  if (capture.barcodes.isNotEmpty && capture.barcodes.first.rawValue != null) {
                    Navigator.pop(scannerContext, capture.barcodes.first.rawValue!);
                  }
                },
              ),
              Center(
                child: Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.8), width: 4),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Center(
                    child: Text(
                      AppHelper.translate("point_qr_here"),
                      style: TextStyle(color: Colors.white.withOpacity(0.7), fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 40,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.flash_on, color: Colors.white, size: 28),
                      onPressed: () => scannerController.toggleTorch(),
                    ),
                    const SizedBox(width: 40),
                    IconButton(
                      icon: const Icon(Icons.flip_camera_ios, color: Colors.white, size: 28),
                      onPressed: () => scannerController.switchCamera(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    scannerController.dispose();
    if (result != null && result.isNotEmpty) {
      if (!context.mounted) return;
      controller.startExecution(context, enteredToken: result);
    }
  }

  void _openManualEntry(BuildContext context) {
    final TextEditingController tokenController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(AppHelper.translate("exam_token"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          content: SizedBox(
            height: 45,
            child: TextField(
              controller: tokenController,
              textAlignVertical: TextAlignVertical.center,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Masukkan token misi...',
                hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                filled: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
                prefixIcon: const Icon(Remix.key_2_fill, size: 18),
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.all(16),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              style: TextButton.styleFrom(minimumSize: const Size(80, 45)),
              child: Text(AppHelper.translate("cancel_id"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
                minimumSize: const Size(100, 45),
              ),
              onPressed: () {
                final code = tokenController.text.trim();
                if (code.isNotEmpty) {
                  Navigator.pop(dialogContext);
                  controller.startExecution(context, enteredToken: code);
                }
              },
              child: Text(AppHelper.translate("send_id"), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final primaryColor = Theme.of(context).primaryColor;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: _textMain),
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('${AppUrl.explore}/competition?id=${widget.competitionId}');
            }
          },
        ),
        title: Text(
          AppHelper.translate("mission_hub"),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain, letterSpacing: 1.0),
        ),
        actions: [
          Obx(() {
            final stage = controller.stage.value;
            if (stage == null) return const SizedBox.shrink();

            final isAdmin = controller.isCurrentUserAdmin;

            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controller.isSharing.value)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  )
                else
                  IconButton(
                    onPressed: () => controller.shareStage(context),
                    icon: Icon(Remix.share_line, size: 20, color: _textMain),
                    tooltip: 'Bagikan Stage',
                  ),
                PopupMenuButton<String>(
                  icon: Icon(Remix.more_2_fill, color: _textMain),
                  color: _cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: _borderColor),
                  ),
                  onSelected: (val) {
                    if (val == 'stream') {
                      context.push('/competition-stage-stream?compId=${widget.competitionId}&stageId=${widget.stageId}');
                    } else if (val == 'monitor') {
                      AppRoutes.pushScreen(
                        context: context,
                        child: CompetitionMonitoringScreen(stageId: widget.stageId, competitionId: widget.competitionId),
                      );
                    } else if (val == 'participant') {
                      AppRoutes.pushScreen(
                        context: context,
                        child: CompetitionParticipantManagementScreen(stageId: widget.stageId, competitionId: widget.competitionId),
                      );
                    } else if (val == 'team') {
                      AppRoutes.pushScreen(
                        context: context,
                        child: CompetitionTeamManagementScreen(stageId: widget.stageId, competitionId: widget.competitionId),
                      );
                    } else if (val == 'arena') {
                      AppRoutes.pushScreen(
                        context: context,
                        child: CompetitionRoomManagementScreen(stageId: widget.stageId, competitionId: widget.competitionId),
                      );
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'stream',
                      child: Row(
                        children: [
                          const Icon(Remix.tv_2_line, size: 16),
                          const SizedBox(width: 12),
                          Text(AppHelper.translate("live_stream"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                    if (isAdmin) ...[
                      PopupMenuItem(
                        value: 'monitor',
                        child: Row(
                          children: [
                            const Icon(Remix.dashboard_line, size: 16),
                            const SizedBox(width: 12),
                            Text(AppHelper.translate("monitor_stage"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'participant',
                        child: Row(
                          children: [
                            const Icon(Remix.user_settings_line, size: 16),
                            const SizedBox(width: 12),
                            Text(AppHelper.translate("manage_participants"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                      if (stage.isTeamBased == true)
                        PopupMenuItem(
                          value: 'team',
                          child: Row(
                            children: [
                              const Icon(Remix.team_line, size: 16),
                              const SizedBox(width: 12),
                              Text(AppHelper.translate("manage_teams"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                      if (stage.isMultiplayer == true)
                        PopupMenuItem(
                          value: 'arena',
                          child: Row(
                            children: [
                              const Icon(Remix.radar_line, size: 16),
                              const SizedBox(width: 12),
                              Text(AppHelper.translate("manage_arenas"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ],
            );
          }),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
        if (controller.stage.value == null) return Center(child: Text(AppHelper.translate("stage_data_corrupted"), style: const TextStyle(fontSize: 13)));

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [if (isDesktop && !_isDark) BoxShadow(color: primaryColor.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 5))],
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(child: _buildStageHeaderTop()),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _SliverAppBarDelegate(
                        TabBar(
                          controller: _tabController,
                          labelColor: primaryColor,
                          unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                          indicatorColor: primaryColor,
                          dividerColor: _borderColor,
                          labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                          tabs: const [
                            Tab(text: 'Briefing'),
                            Tab(text: 'Live Leaderboard'),
                          ],
                        ),
                        _cardBg,
                      ),
                    ),
                    SliverFillRemaining(
                      child: TabBarView(
                        controller: _tabController,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          _buildBriefingTab(),
                          StageLeaderboardComponent(competitionId: widget.competitionId, stageId: widget.stageId),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildStageHeaderTop() {
    final stage = controller.stage.value!;
    final primaryColor = Theme.of(context).primaryColor;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primaryColor.withOpacity(0.1),
              border: Border.all(color: primaryColor.withOpacity(0.2), width: 1.5),
              image: (stage.imageUrl != null && stage.imageUrl!.isNotEmpty) ? DecorationImage(image: NetworkImage(stage.imageUrl!), fit: BoxFit.cover) : null,
            ),
            child: (stage.imageUrl == null || stage.imageUrl!.isEmpty) ? Icon(Remix.radar_line, color: primaryColor.withOpacity(0.8), size: 24) : null,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
            child: Text(
              'Stage 0${stage.stageOrder}',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: primaryColor, letterSpacing: 0.5),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            stage.title ?? 'Unknown Stage',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildBriefingTab() {
    final stage = controller.stage.value!;
    final isMobile = MediaQuery.of(context).size.width < 600;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: isMobile ? 20 : 32),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSquadCardWrapper(),
          _buildArenaCardWrapper(),
          _buildArenaVSPanel(),

          Text(
            AppHelper.translate("mission_objective"),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(isMobile ? 16 : 20),
            decoration: BoxDecoration(
              color: _isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor),
            ),
            child: Text(
              stage.description ?? 'Awaiting protocol assignment. Standby.',
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8), height: 1.6),
            ),
          ),

          // 🔹 TAMPILAN SUPPORTED PLATFORMS
          const SizedBox(height: 24),
          Text(
            'SUPPORTED PLATFORMS',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.grey.shade500, letterSpacing: 1.2),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: (stage.supportedPlatforms ?? ['web', 'android', 'ios', 'windows'])
                .map<String>((p) {
                  final lower = p.toString().toLowerCase();
                  if (lower.contains('web')) return 'Web';
                  if (lower.contains('android')) return 'Android';
                  if (lower.contains('ios') || lower.contains('apple')) return 'iOS';
                  if (lower.contains('windows')) return 'Windows';
                  return p.toString();
                })
                .toSet()
                .where((String p) => p.isNotEmpty)
                .map<Widget>((p) => _buildPlatformChip(context, p))
                .toList(),
          ),

          const SizedBox(height: 32),
          _buildQuickParameterMenu(),

          const SizedBox(height: 40),
          Center(child: _buildMissionStatusPanel()),

          const SizedBox(height: 60),
        ],
      ),
    );
  }

  Widget _buildArenaCardWrapper() {
    final stage = controller.stage.value!;
    final isMultiplayer = stage.isMultiplayer ?? false;
    final roomAssignment = stage.roomAssignmentMethod;
    final isMobile = MediaQuery.of(context).size.width < 600;

    if (!isMultiplayer || roomAssignment != RoomAssignmentMethod.self_select) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabelWithFuturisticInfo(
          'Arena Status',
          'Arena Deployment Protocol',
          'Tahapan operasi ini mewajibkan Anda untuk memasuki ruang pertempuran (Arena). Anda dapat membuat arena baru atau bergabung ke arena yang sudah ada menggunakan kode.',
          Remix.sword_line,
          AppTheme.red,
        ),
        const SizedBox(height: 12),
        Obx(() {
          final participant = controller.currentParticipant.value;
          final room = controller.fullCurrentRoom.value;

          final hasRoom = room != null && room.id != null && room.id!.isNotEmpty;
          final canInteract = controller.canInteractWithStage;
          final isRegistered = participant != null;

          final isTeamBased = stage.isTeamBased ?? false;
          final isLeader = !isTeamBased || (controller.fullCurrentTeam.value?.leaderId == participant?.id);

          if (!hasRoom) {
            return CustomPaint(
              painter: _ModernSoftCardPainter(
                accentColor: Theme.of(context).disabledColor,
                bgColor: _cardBg,
                borderColor: _borderColor,
                isDark: _isDark,
              ),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.all(isMobile ? 16 : 20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).disabledColor.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Remix.radar_line, color: Theme.of(context).disabledColor, size: 16),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate("status_standby"),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isRegistered ? AppHelper.translate("waiting_arena_allocation") : "Daftar kompetisi untuk memasuki arena",
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (canInteract)
                      if (isTeamBased && !isLeader)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(color: AppTheme.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            AppHelper.translate("waiting_for_leader"),
                            style: TextStyle(fontSize: 10, color: AppTheme.orange, fontWeight: FontWeight.w600),
                          ),
                        )
                      else
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.red,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () async {
                            final currentParticipantId = participant?.id;
                            if (currentParticipantId == null) return;

                            await AppRoutes.pushScreen(
                              context: context,
                              child: CompetitionRoomLobbyScreen(
                                competitionId: widget.competitionId,
                                stageId: widget.stageId,
                                participantId: currentParticipantId,
                              ),
                            );
                          },
                          child: Text(AppHelper.translate("join_arena"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        )
                    else
                      Icon(Remix.lock_2_fill, color: Theme.of(context).disabledColor, size: 20),
                  ],
                ),
              ),
            );
          }

          return CustomPaint(
            painter: _ModernSoftCardPainter(
              accentColor: AppTheme.red,
              bgColor: AppTheme.red.withOpacity(0.02),
              borderColor: AppTheme.red.withOpacity(0.2),
              isDark: _isDark,
            ),
            child: Container(
              padding: EdgeInsets.all(isMobile ? 12 : 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.red.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Remix.sword_fill, color: AppTheme.red, size: 16),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("arena_active"),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.red),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          room.roomName ?? 'Arena ${room.id}',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: room.id ?? ''));
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate("arena_code_copied")), behavior: SnackBarBehavior.floating));
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: AppTheme.red, borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Remix.file_copy_line, color: Colors.white, size: 14),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildArenaVSPanel() {
    final stage = controller.stage.value!;
    if (stage.isMultiplayer != true) return const SizedBox.shrink();
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Obx(() {
      final isTeamBased = stage.isTeamBased ?? false;
      final room = controller.fullCurrentRoom.value;

      final hasRoom = room != null && room.id != null && room.id!.isNotEmpty;
      if (!hasRoom) return const SizedBox.shrink();

      double myScore = controller.myCurrentScore.value;
      String myName = isTeamBased ? (controller.fullCurrentTeam.value?.name ?? 'My Squad') : (controller.currentParticipant.value?.name ?? 'Me');

      double oppScore = 0.0;
      String oppName = 'Scanning...';

      if (controller.myRoomOpponents.isNotEmpty) {
        final topOpp = controller.myRoomOpponents.first;
        oppScore = topOpp.accumulativeScore ?? 0.0;
        oppName = topOpp.name ?? (isTeamBased ? 'Enemy Squad' : 'Enemy Op');
      }

      Color statusColor = AppTheme.orange;
      String statusText = "Standby / Tie";

      if (myScore > oppScore) {
        statusColor = AppTheme.green;
        statusText = "Dominating";
      } else if (myScore < oppScore) {
        statusColor = AppTheme.red;
        statusText = "Critical";
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLabelWithFuturisticInfo(
            'Live Combat Telemetry',
            'Arena Heads-Up Display',
            'Menampilkan perbandingan langsung antara akumulasi skor Anda/Regu Anda dengan lawan terkuat di arena yang sama. Indikator Hijau (Unggul), Merah (Tertinggal), Kuning (Seri/Standby).',
            Remix.radar_line,
            statusColor,
          ),
          const SizedBox(height: 12),
          CustomPaint(
            painter: _ArenaVSPainter(color: statusColor, isDark: _isDark),
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 20, vertical: isMobile ? 20 : 24),
              child: Column(
                children: [
                  Text(
                    'Status: $statusText',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: statusColor, letterSpacing: 1.0),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              myName,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textMain),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              myScore.toStringAsFixed(myScore.truncateToDouble() == myScore ? 0 : 1),
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: _isDark ? Colors.white : Colors.black87),
                            ),
                            Text(
                              AppHelper.translate("pts_caps"),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _cardBg,
                          shape: BoxShape.circle,
                          border: Border.all(color: statusColor.withOpacity(0.5), width: 1.5),
                          boxShadow: [BoxShadow(color: statusColor.withOpacity(0.2), blurRadius: 10)],
                        ),
                        child: Center(
                          child: Text(
                            AppHelper.translate("vs_label"),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: statusColor, fontStyle: FontStyle.italic),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              oppName,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textMain),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              oppScore.toStringAsFixed(oppScore.truncateToDouble() == oppScore ? 0 : 1),
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: _isDark ? Colors.white : Colors.black87),
                            ),
                            Text(
                              AppHelper.translate("pts_caps"),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      );
    });
  }

  Widget _buildSquadCardWrapper() {
    final stage = controller.stage.value!;
    final isTeamBased = stage.isTeamBased ?? false;
    final teamAssignment = stage.teamAssignmentMethod;
    final isMobile = MediaQuery.of(context).size.width < 600;
    final primaryColor = Theme.of(context).primaryColor;

    if (!isTeamBased || teamAssignment != TeamAssignmentMethod.self_select) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabelWithFuturisticInfo(
          'Squad Status',
          'Squad Deployment Protocol',
          'Tahapan operasi ini mewajibkan Anda untuk bergabung dalam sebuah formasi regu tempur (Maksimal ${stage.teamSize ?? 'tak terbatas'} anggota). Anda dapat men-generate kode referensi arena Anda sendiri, atau menyusup menggunakan kode rujukan dari rekan Anda.',
          Remix.team_line,
          primaryColor,
        ),
        const SizedBox(height: 12),
        Obx(() {
          final participant = controller.currentParticipant.value;
          final currentTeam = controller.currentStageTeam;
          final fullTeam = controller.fullCurrentTeam.value;
          final members = controller.myTeamMembers.toList();

          final hasSquad = participant != null && currentTeam != null && currentTeam.teamId != null;
          final canInteract = controller.canInteractWithStage;
          final isRegistered = participant != null;
          final bool isLeader = fullTeam?.leaderId == participant?.id;

          if (!hasSquad) {
            return CustomPaint(
              painter: _ModernSoftCardPainter(
                accentColor: Theme.of(context).disabledColor,
                bgColor: _cardBg,
                borderColor: _borderColor,
                isDark: _isDark,
              ),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.all(isMobile ? 16 : 20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).disabledColor.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Remix.shield_star_fill, color: Theme.of(context).disabledColor, size: 16),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate("status_lone_wolf"),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).disabledColor),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isRegistered ? AppHelper.translate("not_joined_squad") : "Daftar kompetisi untuk bergabung ke regu",
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (canInteract)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () async {
                          final currentParticipantId = participant?.id;
                          if (currentParticipantId == null) return;

                          await AppRoutes.pushScreen(
                            context: context,
                            child: CompetitionTeamLobbyScreen(
                              competitionId: widget.competitionId,
                              stageId: widget.stageId,
                              participantId: currentParticipantId,
                            ),
                          );
                        },
                        child: Text(AppHelper.translate("join_squad"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      )
                    else
                      Icon(Remix.lock_2_fill, color: Theme.of(context).disabledColor, size: 20),
                  ],
                ),
              ),
            );
          }

          return CustomPaint(
            painter: _ModernSoftCardPainter(
              accentColor: primaryColor,
              bgColor: _cardBg,
              borderColor: _borderColor,
              isDark: _isDark,
            ),
            child: Container(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.all(isMobile ? 16 : 20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Remix.team_fill, color: primaryColor, size: 18),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                fullTeam?.name ?? currentTeam?.teamName ?? 'Unnamed Squad',
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textMain),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppHelper.translate("active_squad_operation"),
                                style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isLeader && fullTeam?.joinCode != null && fullTeam!.joinCode!.isNotEmpty)
                    Container(
                      margin: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 20),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: primaryColor.withOpacity(0.2)),
                      ),
                      child: Row(
                        children: [
                          Icon(Remix.vip_crown_fill, color: AppTheme.orange, size: 16),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate("invite_code_leader"),
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textMain.withOpacity(0.4)),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  fullTeam.joinCode ?? '',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: _textMain),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: fullTeam.joinCode ?? ''));
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate("join_code_copied")), behavior: SnackBarBehavior.floating));
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: primaryColor, borderRadius: BorderRadius.circular(8)),
                              child: const Icon(Remix.file_copy_line, color: Colors.white, size: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (isLeader && fullTeam?.joinCode != null) const SizedBox(height: 16),
                  Divider(height: 1, color: _borderColor),
                  Padding(
                    padding: EdgeInsets.all(isMobile ? 16 : 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppHelper.translate("squad_members"),
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                            ),
                            Text(
                              '${members.length}/${fullTeam?.maxMembers ?? stage.teamSize ?? 5}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: members.length,
                          padding: EdgeInsets.zero,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (ctx, i) {
                            final member = members[i];
                            final isMemberLeader = member.id == fullTeam?.leaderId;

                            return Row(
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: _borderColor,
                                  backgroundImage: (member.avatarUrl != null && member.avatarUrl!.isNotEmpty) ? NetworkImage(member.avatarUrl!) : null,
                                  child: (member.avatarUrl == null || member.avatarUrl!.isEmpty) ? Icon(Remix.user_line, size: 14, color: Theme.of(context).disabledColor) : null,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    member.name ?? 'Unknown Warrior',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _textMain),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isMemberLeader)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                    decoration: BoxDecoration(color: AppTheme.orange.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                                    child: Row(
                                      children: [
                                        Icon(Remix.vip_crown_fill, size: 10, color: AppTheme.orange),
                                        const SizedBox(width: 4),
                                        Text(
                                          AppHelper.translate("leader_caps"),
                                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppTheme.orange),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildQuickParameterMenu() {
    final stage = controller.stage.value!;
    final primaryColor = Theme.of(context).primaryColor;

    String requirementText = 'Score Based';
    String requirementDesc = 'Misi ini menggunakan sistem evaluasi absolut. Anda harus berhasil mengumpulkan nilai untuk memenuhi standar kualifikasi.';
    final criteria = stage.passingCriteriaType;
    final minScore = stage.minimumScore ?? 0;
    final quota = stage.passingQuota ?? 0;

    switch (criteria) {
      case PassingCriteriaType.global_score:
        requirementText = 'Min. Score: $minScore';
        requirementDesc = 'Sistem kelulusan mutlak. Anda diwajibkan untuk mengumpulkan minimal $minScore poin dari total evaluasi agar dianggap berhasil melewati operasi ini.';
        break;
      case PassingCriteriaType.global_quota:
        requirementText = 'Top $quota Global';
        requirementDesc = 'Misi ini sangat kompetitif dan bersistem kuota. Hanya $quota Operative dengan akumulasi nilai tertinggi secara global yang akan mendapatkan izin untuk melanjutkan.';
        break;
      case PassingCriteriaType.global_quota_time_sorted:
        requirementText = 'Top $quota (Time)';
        requirementDesc = 'Kecepatan adalah kunci. Sistem akan memprioritaskan $quota Operative dengan nilai tertinggi. Jika ada nilai seri, Operative dengan waktu penyelesaian tercepat akan keluar sebagai pemenang.';
        break;
      case PassingCriteriaType.room_winner:
        requirementText = 'Arena Winner';
        requirementDesc = 'Mode Battle Royale ketat. Anda akan diterjunkan ke dalam sebuah arena. Hanya 1 Operative yang berhasil meraih peringkat puncak di arena tersebut yang akan bertahan hidup.';
        break;
      case PassingCriteriaType.room_quota:
        requirementText = 'Top $quota in Arena';
        requirementDesc = 'Di dalam arena pertempuran Anda, sistem akan mengeksekusi peserta dengan performa terendah dan hanya menyisakan $quota Operative terbaik di ruangan tersebut.';
        break;
      case PassingCriteriaType.final_winner:
        requirementText = 'Champion Only';
        requirementDesc = 'Tahap akhir dari rentetan kompetisi. Kerahkan seluruh kemampuan Anda, karena misi ini didesain khusus untuk menobatkan 1 Juara Utama (Ultimate Champion).';
        break;
      default:
        break;
    }

    final scoringMethodName = stage.teamScoringMethod?.name ?? 'UNKNOWN';

    final String modeText = stage.isTeamBased == true ? 'Squad (Max ${stage.teamSize ?? '?'})' : 'Solo Operative';
    final String modeDesc = stage.isTeamBased == true
        ? 'Nilai evaluasi Anda akan digabungkan secara sistem dengan rekan satu regu Anda. Metode perhitungan regu yang digunakan pada terminal ini adalah: ${scoringMethodName.toUpperCase()}.'
        : 'Ujian operasi bersifat individu. Anda dilarang bekerja sama dan harus mengandalkan kemampuan Anda sendiri.';

    final String combatText = stage.isMultiplayer == true ? 'Arena (Cap: ${stage.roomCapacity ?? '?'})' : 'Standard Exam';
    final String combatDesc = stage.isMultiplayer == true
        ? 'Sistem Live Matchmaking akan mengumpulkan Anda ke dalam sebuah arena tempur virtual bersama maksimal ${stage.roomCapacity} kombatan lain secara real-time.'
        : 'Ujian standar tertutup (Offline-like environment). Evaluasi dan perankingan baru akan dilakukan setelah Anda menyelesaikan sesi.';

    final String questionText = '${stage.numberOfQuestion ?? stage.questionIds?.length ?? 0} Datapoints';

    final bool isProctoring = stage.enableAiObjectDetection == true || stage.disableScreenshot == true || stage.enableSuspiciousActivity == true;
    final String proctorText = isProctoring ? 'Overwatch Active' : 'Standard Security';
    final String proctorDesc = isProctoring
        ? 'Terminal ini diawasi secara ketat oleh sistem. Segala bentuk kecurangan (seperti tangkapan layar, berpindah aplikasi, atau anomali yang terdeteksi AI Kamera) akan memicu peringatan berujung eliminasi otomatis.'
        : 'Sistem pengawasan berjalan di tingkat standar tanpa pengawasan Kamera AI.';

    final String timeDesc =
        "Sinkronisasi Waktu Terminal: Operasi ini mulai dapat diakses pada ${stage.startDate != null ? DateFormat('dd MMM yyyy, HH:mm').format(stage.startDate!.toDate()) : 'kapan saja'}, dan akan ditutup secara permanen pada ${stage.endDate != null ? DateFormat('dd MMM yyyy, HH:mm').format(stage.endDate!.toDate()) : 'kapan saja'}.";

    return Obx(() {
      final now = controller.currentTime.value ?? DateTime.now();
      final start = stage.startDate?.toDate();
      final end = stage.endDate?.toDate();

      String timeStatusText = "Open 24/7";
      Color timeStatusColor = primaryColor;

      if (stage.startDate != null || stage.endDate != null) {
        if (end != null && now.isAfter(end)) {
          timeStatusText = "Expired";
          timeStatusColor = Colors.grey;
        } else if (start != null && now.isBefore(start)) {
          final diff = start.difference(now);
          timeStatusText = "T-${diff.inHours}h ${diff.inMinutes % 60}m ${diff.inSeconds % 60}s";
          timeStatusColor = AppTheme.orange;
        } else if (end != null) {
          timeStatusText = "Until ${DateFormat('dd MMM HH:mm').format(end)}";
          timeStatusColor = AppTheme.green;
        }
      }

      final menuItems = [
        _QuickMenuData(title: modeText, icon: Remix.team_line, color: AppTheme.cyan, infoTitle: 'Deployment Mode', infoDesc: modeDesc),
        _QuickMenuData(title: combatText, icon: Remix.sword_line, color: AppTheme.red, infoTitle: 'Combat Protocol', infoDesc: combatDesc),
        _QuickMenuData(title: requirementText, icon: Remix.medal_line, color: AppTheme.purple, infoTitle: 'Passing Rule', infoDesc: requirementDesc),
        _QuickMenuData(title: questionText, icon: Remix.database_2_line, color: primaryColor, infoTitle: 'Data Extraction', infoDesc: 'Terdapat ${stage.numberOfQuestion ?? stage.questionIds?.length ?? 0} data atau permasalahan taktis yang harus Anda pecahkan untuk menyelesaikan operasi ini.'),
        _QuickMenuData(title: proctorText, icon: Remix.shield_check_line, color: AppTheme.green, infoTitle: 'Security Protocol', infoDesc: proctorDesc),
        _QuickMenuData(title: timeStatusText, icon: Remix.time_line, color: timeStatusColor, infoTitle: 'Server Sync Timeline', infoDesc: timeDesc),
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate("tactical_parameters"),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final double itemWidth = (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: menuItems.map((item) {
                  return _buildQuickMenuCard(
                    title: item.title,
                    icon: item.icon,
                    color: item.color,
                    width: itemWidth,
                    onTap: () => _showFuturisticInfoDialog(item.infoTitle, item.infoDesc, item.icon, item.color),
                  );
                }).toList(),
              );
            },
          ),
        ],
      );
    });
  }

  Widget _buildQuickMenuCard({required String title, required IconData icon, required Color color, required double width, required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            color: _isDark ? const Color(0xFF27272A) : const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 14),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11, color: _textMain),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMissionStatusPanel() {
    return Obx(() {
      final status = controller.stageAccessStatus;
      final stageLog = controller.userStageLog;
      final currentStage = controller.stage.value;
      final primaryColor = Theme.of(context).primaryColor;

      if (controller.isStarting.value) {
        return const LoadingAnimationWidget();
      }

      // 🔹 PENGECEKAN PLATFORM PADA LEVEL UI
      if (!_isPlatformSupported(currentStage?.supportedPlatforms)) {
        return _buildWarningCard(
          title: 'Platform Restricted',
          message: 'Perangkat atau sistem operasi yang Anda gunakan saat ini tidak didukung untuk menjalankan misi ini.',
          color: AppTheme.red,
          icon: Remix.macbook_line,
        );
      }

      switch (status) {
        case StageAccessStatus.notLoggedIn:
          return _buildActionInfoCard(
            title: 'Autentikasi Diperlukan',
            message: 'Anda belum masuk ke akun SkulHub. Silakan masuk untuk melihat status pendaftaran dan mengakses sesi operasi.',
            color: AppTheme.orange,
            icon: Remix.login_box_line,
            actionButtonText: 'Masuk Akun',
            onAction: () => context.push(AppUrl.login),
          );

        case StageAccessStatus.notRegistered:
          return _buildActionInfoCard(
            title: 'Akses Dibatasi: Bukan Peserta',
            message: 'Anda belum terdaftar sebagai peserta dalam kompetisi ini. Hanya peserta resmi yang memiliki otorisasi untuk memulai penugasan stage.',
            color: AppTheme.orange,
            icon: Remix.user_unfollow_line,
            actionButtonText: 'Daftar Kompetisi Sekarang',
            onAction: () => context.go('${AppUrl.explore}/competition?id=${widget.competitionId}'),
          );

        case StageAccessStatus.adminSpectator:
          return _buildActionInfoCard(
            title: 'Mode Administrator / Pengawas',
            message: 'Anda masuk dengan hak akses panitia/penyelenggara. Anda tidak terdaftar sebagai kombatan, namun dapat memantau seluruh proses stage secara realtime.',
            color: AppTheme.cyan,
            icon: Remix.shield_user_fill,
            actionButtonText: 'Buka Terminal Monitoring',
            onAction: () {
              AppRoutes.pushScreen(
                context: context,
                child: CompetitionMonitoringScreen(stageId: widget.stageId, competitionId: widget.competitionId),
              );
            },
          );

        case StageAccessStatus.globallyEliminated:
          return _buildWarningCard(
            title: 'Global Status: Eliminated',
            message: 'Status tempur Anda telah dicabut secara keseluruhan. Akses terminal telah ditutup permanen.',
            color: Theme.of(context).disabledColor,
            icon: Remix.prohibited_line,
          );

        case StageAccessStatus.stagePendingAdmin:
          return _buildWarningCard(
            title: 'Standby: Pending Authorization',
            message: 'Terminal operasi ini masih dikunci oleh Panitia. Silakan tunggu hingga status stage diubah menjadi "Active".',
            color: AppTheme.orange,
            icon: Remix.lock_line,
          );

        case StageAccessStatus.stageFinishedAdmin:
          return _buildWarningCard(
            title: 'Mission Closed',
            message: 'Panitia telah menutup sesi operasi ini secara manual. Anda tidak dapat lagi memasuki terminal ujian.',
            color: Theme.of(context).disabledColor,
            icon: Remix.flag_2_line,
          );

        case StageAccessStatus.prerequisiteLocked:
          return _buildWarningCard(
            title: 'Mission Locked (Prasyarat)',
            message: 'Otorisasi ditolak. Anda wajib mencapai standar kelulusan pada misi sebelumnya untuk membuka terminal operasi ini.',
            color: Colors.grey.shade600,
            icon: Remix.lock_2_fill,
          );

        case StageAccessStatus.stageCompleted:
          if (stageLog != null) {
            return _buildResultCard(stageLog);
          }
          return _buildWarningCard(
            title: 'Sesi Selesai',
            message: 'Anda telah menyelesaikan sesi pada stage ini.',
            color: AppTheme.green,
            icon: Remix.checkbox_circle_fill,
          );

        case StageAccessStatus.timeNotStarted:
          return _buildWarningCard(
            title: 'Mission Restricted',
            message: 'Terminal misi ini belum diotorisasi untuk dibuka. Tunggu hitung mundur pada parameter taktis.',
            color: AppTheme.orange,
            icon: Remix.calendar_check_line,
          );

        case StageAccessStatus.timeExpired:
          return _buildWarningCard(
            title: 'Mission Expired',
            message: 'Jendela waktu pengerjaan operasi ini telah ditutup permanen.',
            color: Colors.grey.shade600,
            icon: Remix.time_line,
          );

        case StageAccessStatus.missingSquad:
          return _buildWarningCard(
            title: 'Deployment Blocked: Squad Required',
            message: 'Operasi ini diwajibkan dalam bentuk regu. Silakan bergabung atau buat tim melalui panel SQUAD STATUS di atas.',
            color: AppTheme.red,
            icon: Remix.team_fill,
          );

        case StageAccessStatus.squadPendingApproval:
          return _buildWarningCard(
            title: 'Deployment Blocked: Squad Pending',
            message: 'Regu Anda belum disetujui (APPROVED) oleh panitia. Akses untuk masuk ke dalam ujian ditahan sementara.',
            color: AppTheme.orange,
            icon: Remix.lock_2_fill,
          );

        case StageAccessStatus.missingArena:
          return _buildWarningCard(
            title: 'Deployment Blocked: Arena Required',
            message: 'Operasi ini mewajibkan Anda untuk memasuki Arena pertempuran. Silakan bergabung atau buat arena melalui panel ARENA STATUS di atas.',
            color: AppTheme.red,
            icon: Remix.sword_fill,
          );

        case StageAccessStatus.arenaPendingApproval:
          return _buildWarningCard(
            title: 'Deployment Blocked: Arena Pending',
            message: 'Arena pertempuran belum disetujui (APPROVED) oleh panitia. Akses untuk masuk ke dalam ujian ditahan sementara.',
            color: AppTheme.orange,
            icon: Remix.lock_2_fill,
          );

        case StageAccessStatus.stageReady:
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _buildWarningCard(
                  title: 'Standby Mode Active',
                  message: 'Sistem siap. Buka Radar Sinkronisasi untuk menunggu sinyal dari Panitia/Regu Anda.',
                  color: AppTheme.red,
                  icon: Remix.radar_fill,
                ),
              ),
              _buildActionDeploymentButton(ParticipantStageStatus.ready, currentStage, primaryColor),
            ],
          );

        case StageAccessStatus.stageInProgress:
          return _buildActionDeploymentButton(ParticipantStageStatus.in_progress, currentStage, primaryColor);

        case StageAccessStatus.eligibleToDeploy:
          return _buildActionDeploymentButton(null, currentStage, primaryColor);
      }
    });
  }

  Widget _buildActionInfoCard({
    required String title,
    required String message,
    required Color color,
    required IconData icon,
    required String actionButtonText,
    required VoidCallback onAction,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3), width: 1.2),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(shape: BoxShape.circle, color: color.withOpacity(0.1)),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      message,
                      style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.75), height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: onAction,
              child: Text(actionButtonText, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(ParticipantStageLogModel log) {
    final status = log.status;
    final isMobile = MediaQuery.of(context).size.width < 600;
    final primaryColor = Theme.of(context).primaryColor;

    final currentStage = controller.stage.value;
    final isTeamBased = currentStage?.isTeamBased ?? false;

    String scoreLabel = 'Combat Score';
    double displayScore = log.score ?? 0.0;
    String timeLabel = 'Time Log';
    int displayTimeSeconds = log.completionTimeSeconds ?? 0;

    if (isTeamBased) {
      displayScore = controller.myCurrentScore.value;
      final method = currentStage?.teamScoringMethod;
      if (method == TeamScoringMethod.highest) {
        scoreLabel = 'Squad Score (Max)';
      } else if (method == TeamScoringMethod.sum) {
        scoreLabel = 'Squad Score (Sum)';
      } else {
        scoreLabel = 'Squad Score (Avg)';
      }

      if (controller.myTeamMembers.isNotEmpty) {
        displayTimeSeconds = 0;
        for (var member in controller.myTeamMembers) {
          final memberLog = member.stageLogs?.firstWhereOrNull((l) => l.stageId == controller.stageId);
          displayTimeSeconds += (memberLog?.completionTimeSeconds ?? 0);
        }
        timeLabel = 'Total Squad Time';
      }
    }

    final String timeStr = '${(displayTimeSeconds ~/ 60).toString().padLeft(2, '0')}:${(displayTimeSeconds % 60).toString().padLeft(2, '0')}';

    Color cardColor;
    IconData cardIcon;
    String statusTitle;
    String statusSubtitle;

    if (status == ParticipantStageStatus.passed) {
      cardColor = AppTheme.green;
      cardIcon = Remix.medal_fill;
      statusTitle = 'Mission Passed';
      statusSubtitle = 'Kriteria terpenuhi. Laporan diekstraksi ke server.';
    } else if (status == ParticipantStageStatus.failed) {
      cardColor = AppTheme.red;
      cardIcon = Remix.close_circle_fill;
      statusTitle = 'Mission Failed';
      statusSubtitle = 'Target gagal dicapai. Operasi dihentikan.';
    } else if (status == ParticipantStageStatus.eliminated) {
      cardColor = Theme.of(context).disabledColor;
      cardIcon = Remix.skull_2_fill;
      statusTitle = 'Stage Eliminated';
      statusSubtitle = 'Anda tereliminasi pada fase operasi ini.';
    } else {
      cardColor = AppTheme.orange;
      cardIcon = Remix.time_fill;
      statusTitle = 'Awaiting Evaluation';
      statusSubtitle = 'Data disubmit. Menunggu perankingan kuota global dari pusat.';
    }

    return CustomPaint(
      painter: _ResultCardBackgroundPainter(color: cardColor, isDark: _isDark, cardBg: _cardBg, borderColor: _borderColor),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(isMobile ? 24 : 32),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(cardIcon, color: cardColor, size: 20),
                const SizedBox(width: 10),
                Text(
                  statusTitle,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: cardColor),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              statusSubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    Text(
                      scoreLabel,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          displayScore.toStringAsFixed(displayScore.truncateToDouble() == displayScore ? 0 : 1),
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: _isDark ? Colors.white : Colors.black87),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '%',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: cardColor),
                        ),
                      ],
                    ),
                  ],
                ),
                Column(
                  children: [
                    Text(
                      timeLabel,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(Remix.timer_line, size: 16, color: _textMain.withOpacity(0.5)),
                        const SizedBox(width: 6),
                        Text(
                          timeStr,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: _isDark ? Colors.white : Colors.black87),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            if (currentStage?.isTeamBased == true && controller.myTeamMembers.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  AppHelper.translate("squad_performance_stats"),
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                ),
              ),
              const SizedBox(height: 12),
              ...controller.myTeamMembers.map((member) => _buildMiniParticipantRow(member, primaryColor)),
            ],
            if (currentStage?.isMultiplayer == true && controller.myRoomOpponents.isNotEmpty) ...[
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  AppHelper.translate("arena_combatants"),
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                ),
              ),
              const SizedBox(height: 12),
              ...controller.myRoomOpponents.map((opponent) => _buildMiniParticipantRow(opponent, primaryColor)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMiniParticipantRow(CompetitionParticipantModel p, Color primaryColor) {
    final isMe = p.userId == controller.userId;
    final score = p.accumulativeScore ?? 0.0;
    final log = p.stageLogs?.firstWhereOrNull((l) => l.stageId == controller.stageId);
    final timeSeconds = log?.completionTimeSeconds ?? 0;
    final String timeStr = '${(timeSeconds ~/ 60).toString().padLeft(2, '0')}:${(timeSeconds % 60).toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isMe ? primaryColor.withOpacity(0.05) : _borderColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isMe ? primaryColor.withOpacity(0.2) : Colors.transparent),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _cardBg,
              border: Border.all(color: isMe ? primaryColor : _borderColor),
              image: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty) ? DecorationImage(image: NetworkImage(p.avatarUrl!)) : null,
            ),
            child: (p.avatarUrl == null || p.avatarUrl!.isEmpty) ? Icon(Remix.user_smile_line, size: 12, color: Theme.of(context).disabledColor) : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    p.name ?? 'Unknown Operative',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isMe ? primaryColor : _textMain),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: primaryColor, borderRadius: BorderRadius.circular(4)),
                    child: Text(
                      AppHelper.translate("you_caps"),
                      style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _isDark ? Colors.white12 : Colors.black.withOpacity(0.05),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              children: [
                Icon(Remix.timer_line, size: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                const SizedBox(width: 4),
                Text(
                  timeStr,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${score.toStringAsFixed(score.truncateToDouble() == score ? 0 : 1)} %',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isMe ? primaryColor : _textMain),
          ),
        ],
      ),
    );
  }

  Widget _buildWarningCard({required String title, required String message, required Color color, required IconData icon}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
                ),
                const SizedBox(height: 2),
                Text(message, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7), height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionDeploymentButton(ParticipantStageStatus? logStatus, CompetitionStageModel? currentStage, Color primaryColor) {
    final bool isResume = logStatus == ParticipantStageStatus.in_progress;
    final bool isReady = logStatus == ParticipantStageStatus.ready;

    final bool requiresToken = currentStage?.startToken != null && currentStage!.startToken!.trim().isNotEmpty;

    String btnText = 'Start Deployment';
    IconData btnIcon = Remix.play_fill;

    if (isResume) {
      btnText = 'Resume Mission';
      btnIcon = Remix.play_circle_fill;
    } else if (isReady) {
      btnText = (currentStage?.isMultiplayer == true) ? 'Open Arena Radar' : 'Open Sync Radar';
      btnIcon = Remix.radar_line;
    }

    if (requiresToken && !isReady) {
      return Row(
        children: [
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: primaryColor.withOpacity(0.2), blurRadius: 15, offset: const Offset(0, 5))],
              ),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor.withOpacity(0.1),
                  foregroundColor: primaryColor,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => _openManualEntry(context),
                icon: const Icon(Remix.key_fill, size: 18),
                label: const Text("Token Manual", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: AppTheme.orange.withOpacity(0.2), blurRadius: 15, offset: const Offset(0, 5))],
              ),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.orange,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => _openBarcodeScanner(context),
                icon: const Icon(Remix.qr_scan_2_line, size: 18),
                label: const Text("Scan QR", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      );
    }

    return Container(
      width: double.infinity,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: primaryColor.withOpacity(0.2), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: () => controller.startExecution(context),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(btnIcon, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Text(btnText, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ],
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
    return Container(color: backgroundColor, child: _tabBar);
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}

class _QuickMenuData {
  final String title;
  final IconData icon;
  final Color color;
  final String infoTitle;
  final String infoDesc;
  _QuickMenuData({required this.title, required this.icon, required this.color, required this.infoTitle, required this.infoDesc});
}

class _ArenaVSPainter extends CustomPainter {
  final Color color;
  final bool isDark;

  _ArenaVSPainter({required this.color, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withOpacity(0.05)
      ..style = PaintingStyle.fill;

    final path = Path();
    const double cut = 16.0;

    path.moveTo(cut, 0);
    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height - cut);
    path.lineTo(size.width - cut, size.height);
    path.lineTo(0, size.height);
    path.lineTo(0, cut);
    path.close();

    canvas.drawPath(path, paint);

    final borderPaint = Paint()
      ..color = color.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawPath(path, borderPaint);

    final accentPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawLine(const Offset(cut, 0), const Offset(cut + 30, 0), accentPaint);
    canvas.drawLine(Offset(size.width - cut, size.height), Offset(size.width - cut - 30, size.height), accentPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ResultCardBackgroundPainter extends CustomPainter {
  final Color color;
  final bool isDark;
  final Color cardBg;
  final Color borderColor;
  _ResultCardBackgroundPainter({required this.color, required this.isDark, required this.cardBg, required this.borderColor});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint basePaint = Paint()
      ..color = cardBg
      ..style = PaintingStyle.fill;
    final RRect rrect = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height), const Radius.circular(16));
    canvas.drawRRect(rrect, basePaint);

    final Paint fillPaint = Paint()
      ..color = color.withOpacity(0.05)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, fillPaint);

    final borderP = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(rrect, borderP);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ModernSoftCardPainter extends CustomPainter {
  final Color accentColor;
  final Color bgColor;
  final Color borderColor;
  final bool isDark;

  _ModernSoftCardPainter({
    required this.accentColor,
    required this.bgColor,
    required this.borderColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const radius = Radius.circular(12);
    final RRect rrect = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height), radius);

    final bgPaint = Paint()
      ..color = bgColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, bgPaint);

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(rrect, borderPaint);

    final RRect accentRRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, 16, 4, size.height - 32),
      topRight: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );

    final accentFill = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(accentRRect, accentFill);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
