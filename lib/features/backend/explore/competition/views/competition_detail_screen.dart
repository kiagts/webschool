import 'dart:ui';

import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/competition/competition_participant_model.dart';
import 'package:skulhub/models/marketplace/competition/competition_stage_model.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/competition_detail_controller.dart';
import 'competition_participant_management_screen.dart';

class CompetitionDetailScreen extends StatefulWidget {
  final String competitionId;
  const CompetitionDetailScreen({super.key, required this.competitionId});

  @override
  State<CompetitionDetailScreen> createState() => _CompetitionDetailScreenState();
}

class _CompetitionDetailScreenState extends State<CompetitionDetailScreen> with SingleTickerProviderStateMixin {
  late final CompetitionDetailController controller;
  late TabController _tabController;

  final ScrollController _scrollController = ScrollController();
  final showAppBarTitle = RxBool(false);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.6);
  Color get _primaryColor => Theme.of(context).primaryColor;

  Color get _successColor => AppTheme.green;
  Color get _dangerColor => AppTheme.red;
  Color get _warningColor => AppTheme.orange;
  Color get _cyanColor => AppTheme.cyan;
  Color get _purpleColor => AppTheme.purple;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    controller = Get.put(CompetitionDetailController(competitionId: widget.competitionId), tag: widget.competitionId);

    _scrollController.addListener(() {
      if (_scrollController.hasClients) {
        bool shouldShow = _scrollController.offset > 200;
        if (showAppBarTitle.value != shouldShow) {
          showAppBarTitle.value = shouldShow;
        }
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _tabController.dispose();
    Get.delete<CompetitionDetailController>(tag: widget.competitionId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverToBoxAdapter(
            child: Obx(() {
              if (controller.isLoading.value) return const SizedBox(height: 300, child: LoadingAnimationWidget());
              if (controller.competition.value == null) {
                return SizedBox(
                  height: 300,
                  child: Center(
                    child: Text(AppHelper.translate("competition_not_found"), style: TextStyle(color: _textSub)),
                  ),
                );
              }

              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Container(
                    height: MediaQuery.of(context).size.height,
                    margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      boxShadow: [if (isDesktop && !_isDark) BoxShadow(color: _primaryColor.withOpacity(0.05), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10))],
                      border: Border.all(color: _borderColor, width: 1),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        shrinkWrap: true,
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
                                labelColor: _primaryColor,
                                unselectedLabelColor: _textSub,
                                indicatorColor: _primaryColor,
                                indicatorSize: TabBarIndicatorSize.label,
                                dividerColor: _borderColor,
                                labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                tabs: [
                                  Tab(text: AppHelper.translate('overview').toTitleCase()),
                                  const Tab(text: 'Stages & Rules'),
                                ],
                              ),
                              _cardBg,
                            ),
                          ),
                          SliverPadding(
                            padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                            sliver: _buildCurrentTabSliver(isDesktop),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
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
        onPressed: () {
          if (context.canPop())
            context.pop();
          else
            context.go(AppUrl.explore);
        },
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Obx(() {
        if (controller.isLoading.value) return const SizedBox.shrink();
        return AnimatedOpacity(
          opacity: showAppBarTitle.value ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 200),
          child: Text(
            (controller.competition.value?.title ?? 'COMPETITION').toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
          ),
        );
      }),
      actions: [
        Obx(() {
          final comp = controller.competition.value;
          final currentUserId = Get.isRegistered<UserController>() ? Get.find<UserController>().userData.value?.id : null;
          final bool isAdmin = comp?.isUserAdmin(currentUserId) ?? false;
          if (!isAdmin) return const SizedBox.shrink();

          // 🔹 Tombol khusus Admin (Sync + Kelola Peserta)
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: () => controller.syncParticipantCount(context),
                icon: Icon(Remix.refresh_line, size: 20, color: _textSub),
                tooltip: 'Sinkronisasi Total Peserta',
              ),
              IconButton(
                onPressed: () => AppRoutes.pushScreen(
                  context: context,
                  child: CompetitionParticipantManagementScreen(competitionId: widget.competitionId),
                ),
                icon: Icon(Remix.group_line, size: 20, color: _textSub),
                tooltip: 'Kelola Peserta',
              ),
            ],
          );
        }),
        Obx(() {
          if (controller.isLoading.value || controller.competition.value == null) return const SizedBox.shrink();
          if (controller.isSharing.value) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: _primaryColor)),
              ),
            );
          }
          return IconButton(
            onPressed: () => controller.shareCompetition(context),
            icon: Icon(Remix.share_line, size: 20, color: _textSub),
            tooltip: 'Bagikan Kompetisi',
          );
        }),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildHeaderInfo() {
    final comp = controller.competition.value!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 21 / 9,
            child: (comp.bannerImage != null && comp.bannerImage!.isNotEmpty) ? Image.network(comp.bannerImage!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _buildPlaceholderBanner()) : _buildPlaceholderBanner(),
          ),
        ),
        const SizedBox(height: 20),

        _buildStatusBadge(comp.status),
        const SizedBox(height: 8),

        Text(
          comp.title ?? 'Untitled Event',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: _textMain, height: 1.2, letterSpacing: -0.2),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Remix.ri_verified_badge_fill, size: 16, color: _cyanColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Organized by ${comp.organizer ?? 'Unknown'}',
                style: TextStyle(fontSize: 12, color: _textSub, fontWeight: FontWeight.w500),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              if (comp.isPremium == true) _buildCompactBadge(EvaIcons.star, 'Premium Event', _warningColor),
              if (comp.isPremium == true) const SizedBox(width: 8),
              if (comp.accessibility == 'private') _buildCompactBadge(Remix.lock_password_line, 'Private (Voucher)', const Color(0xFF9333EA)) else _buildCompactBadge(Remix.earth_line, 'Public Event', _successColor),
              if (comp.isRestrictedToSchools == true) ...[
                const SizedBox(width: 8),
                _buildCompactBadge(Remix.building_line, 'Restricted Access', _purpleColor),
              ],
              const SizedBox(width: 8),
              _buildCompactBadge(Remix.ticket_line, comp.isFree == true ? 'FREE REGISTRATION' : 'Rp ${controller.formatNumber(comp.fee)}', _primaryColor),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBadge(CompetitionStatus? status) {
    String text = 'UNKNOWN';
    Color color = Colors.grey;
    IconData icon = Remix.question_line;

    switch (status) {
      case CompetitionStatus.published:
        text = 'REGISTRASI DIBUKA';
        color = const Color(0xFF23C16B);
        icon = Remix.live_line;
        break;
      case CompetitionStatus.draft:
        text = 'BELUM DIBUKA';
        color = Colors.grey.shade600;
        icon = Remix.file_edit_line;
        break;
      case CompetitionStatus.completed:
        text = 'KOMPETISI SELESAI';
        color = const Color(0xFFF59E0B);
        icon = Remix.flag_2_fill;
        break;
      case CompetitionStatus.cancelled:
        text = 'DIBATALKAN';
        color = Colors.red;
        icon = Remix.close_circle_line;
        break;
      case CompetitionStatus.registration:
        text = 'PERSIAPAN';
        color = const Color(0xFF5B8DEF);
        icon = Remix.settings_3_line;
        break;
      default:
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderBanner() {
    return Container(
      color: _primaryColor.withOpacity(0.05),
      child: Center(child: Icon(Remix.trophy_line, color: _primaryColor.withOpacity(0.3), size: 48)),
    );
  }

  Widget _buildCompactBadge(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(_isDark ? 0.15 : 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          Text(
            text.toTitleCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTabSliver(bool isDesktop) {
    switch (_tabController.index) {
      case 0:
        return _buildOverviewSliver(isDesktop);
      case 1:
        return _buildStagesSliver();
      default:
        return const SliverToBoxAdapter(child: SizedBox());
    }
  }

  Widget _buildOverviewSliver(bool isDesktop) {
    final comp = controller.competition.value!;

    final openDate = comp.registrationStartDate?.toDate() ?? comp.startDate?.toDate();
    final closeDate = comp.registrationEndDate?.toDate() ?? comp.endDate?.toDate();

    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isDesktop)
            Row(
              children: [
                Expanded(
                  child: _buildInfoCard(icon: Remix.calendar_check_line, iconColor: _primaryColor, title: 'Registrasi Ditutup', value: closeDate != null ? DateFormat('dd MMM yyyy').format(closeDate) : '-'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildInfoCard(icon: Remix.flag_line, iconColor: _dangerColor, title: 'Event Start', value: comp.startDate != null ? DateFormat('dd MMM yyyy').format(comp.startDate!.toDate()) : '-'),
                ),
                const SizedBox(width: 12),
                Expanded(child: _buildCustomPrizePoolCard(comp)),
              ],
            )
          else
            Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoCard(icon: Remix.calendar_check_line, iconColor: _primaryColor, title: 'Registrasi Ditutup', value: closeDate != null ? DateFormat('dd MMM yyyy').format(closeDate) : '-'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildInfoCard(icon: Remix.flag_line, iconColor: _dangerColor, title: 'Event Start', value: comp.startDate != null ? DateFormat('dd MMM yyyy').format(comp.startDate!.toDate()) : '-'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildCustomPrizePoolCard(comp),
              ],
            ),
          const SizedBox(height: 32),
          Text(
            'About this Competition',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
          ),
          const SizedBox(height: 12),
          Text(comp.description ?? 'No description provided.', style: TextStyle(fontSize: 12, height: 1.6, color: _textSub)),
          const SizedBox(height: 24),
          if (comp.targetAudience != null && comp.targetAudience!.isNotEmpty) ...[
            Text(
              'Who can join?',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: comp.targetAudience!.map((aud) => _buildCompactBadge(Remix.user_smile_line, aud, _textSub)).toList(),
            ),
            const SizedBox(height: 32),
          ],
          _buildRegistrationCard(),
          const SizedBox(height: 60),
        ],
      ),
    );
  }

  Widget _buildInfoCard({required IconData icon, required Color iconColor, required String title, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: iconColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: iconColor, size: 14),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            title.toTitleCase(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textSub),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomPrizePoolCard(PublicCompetitionModel comp) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(colors: [_warningColor, _dangerColor], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: CustomPaint(
          painter: _PrizePoolBackgroundPainter(),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                  child: const Icon(Remix.trophy_fill, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PRIZE POOL',
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white.withOpacity(0.85), letterSpacing: 1.0),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Rp ${controller.formatNumber(comp.prizePool)}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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

  Widget _buildRegistrationCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              color: _cardBg,
              child: CustomPaint(painter: _AdvancedTechPainter(color: _primaryColor)),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _primaryColor.withOpacity(0.3)),
            ),
            child: Obx(() {
              final comp = controller.competition.value;
              if (comp == null) return const SizedBox.shrink();

              final currentUserId = Get.isRegistered<UserController>() ? Get.find<UserController>().userData.value?.id : null;
              final isAdmin = comp.isUserAdmin(currentUserId);

              final maxParts = comp.maxParticipants ?? 0;
              // 🔹 Ganti source registered dengan real-time count dari subcollection
              final registered = controller.actualParticipantCount.value;
              final isFull = maxParts > 0 && registered >= maxParts;
              final isReg = controller.isRegistering.value;
              final hasReg = controller.hasRegistered.value;
              final isPremiumUser = controller.isCurrentUserPremium;
              final bool hasFee = comp.isFree != true && (comp.fee ?? 0) > 0;

              final isPublished = comp.status == CompetitionStatus.published;
              final isCompleted = comp.status == CompetitionStatus.completed;
              final isCancelled = comp.status == CompetitionStatus.cancelled;

              String buttonText = 'DAFTAR SEKARANG';
              Color buttonBg = _primaryColor;
              IconData? buttonIcon;
              bool isButtonDisabled = false;

              if (isAdmin) {
                buttonText = 'ANDA ADALAH PANITIA';
                buttonBg = Theme.of(context).disabledColor;
                buttonIcon = Remix.shield_star_line;
                isButtonDisabled = true;
              } else if (isCompleted) {
                buttonText = 'KOMPETISI SELESAI';
                buttonBg = Colors.grey.shade500;
                buttonIcon = Remix.flag_2_fill;
                isButtonDisabled = true;
              } else if (isCancelled) {
                buttonText = 'DIBATALKAN';
                buttonBg = Colors.red.shade400;
                buttonIcon = Remix.close_circle_line;
                isButtonDisabled = true;
              } else if (!isPublished) {
                buttonText = 'BELUM DIBUKA';
                buttonBg = Colors.grey.shade500;
                buttonIcon = Remix.lock_line;
                isButtonDisabled = true;
              } else if (isFull) {
                buttonText = 'KUOTA PENUH';
                buttonBg = Colors.grey.shade400;
                isButtonDisabled = true;
              } else if (comp.accessibility == 'private') {
                buttonText = 'GUNAKAN VOUCHER';
                buttonIcon = Remix.coupon_3_line;
                buttonBg = const Color(0xFF9333EA); // Warna Ungu Voucher
              } else if (comp.isPremium == true) {
                if (!isPremiumUser) {
                  buttonText = 'KHUSUS MEMBER PREMIUM';
                  buttonBg = const Color(0xFFD97706);
                  buttonIcon = Remix.vip_crown_2_line;
                } else {
                  if (hasFee) {
                    buttonText = 'BAYAR & DAFTAR • Rp ${controller.formatNumber(comp.fee)}';
                    buttonIcon = Remix.ticket_line;
                    buttonBg = const Color(0xFFD97706);
                  } else {
                    buttonText = 'DAFTAR SEKARANG (GRATIS)';
                    buttonIcon = Remix.vip_crown_2_line;
                    buttonBg = const Color(0xFFD97706);
                  }
                }
              } else {
                if (hasFee) {
                  buttonText = 'BAYAR & DAFTAR • Rp ${controller.formatNumber(comp.fee)}';
                  buttonIcon = Remix.ticket_line;
                  buttonBg = _primaryColor;
                } else {
                  buttonText = 'DAFTAR SEKARANG (GRATIS)';
                  buttonIcon = Remix.trophy_line;
                  buttonBg = _primaryColor;
                }
              }

              if (isReg) isButtonDisabled = true;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Remix.pass_valid_line, color: _primaryColor, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Status Pendaftaran',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Biaya Pendaftaran',
                        style: TextStyle(color: _textSub, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                      Text(
                        comp.isFree == true ? 'GRATIS' : 'Rp ${controller.formatNumber(comp.fee)}',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _primaryColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (maxParts > 0) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Peserta Terdaftar',
                          style: TextStyle(color: _textSub, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          '$registered / $maxParts',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: registered / maxParts,
                        minHeight: 6,
                        backgroundColor: Theme.of(context).dividerColor.withOpacity(0.1),
                        valueColor: AlwaysStoppedAnimation<Color>(isFull ? _dangerColor : _primaryColor),
                      ),
                    ),
                  ] else ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Peserta Saat Ini',
                          style: TextStyle(color: _textSub, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          '$registered (Tanpa Batas)',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (hasReg && !isAdmin)
                    Container(
                      height: 50,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: LinearGradient(colors: [_primaryColor.withOpacity(0.15), _primaryColor.withOpacity(0.05)], begin: Alignment.centerLeft, end: Alignment.centerRight),
                        border: Border.all(color: _primaryColor.withOpacity(0.5), width: 1.5),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => controller.showArenaTerminalBottomSheet(context),
                          borderRadius: BorderRadius.circular(14),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Remix.radar_line, color: _primaryColor, size: 18),
                              const SizedBox(width: 10),
                              Text(
                                'MASUK KE ARENA KOMPETISI',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _primaryColor, letterSpacing: 0.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: buttonBg,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: isButtonDisabled ? null : () => controller.registerToCompetition(context),
                            child: isReg
                                ? const LoadingAnimationWidget()
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (buttonIcon != null) ...[Icon(buttonIcon, size: 15), const SizedBox(width: 8)],
                                      Text(buttonText, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                    ],
                                  ),
                          ),
                        ),
                        if (!hasReg && comp.isPremium == true && !isPremiumUser && !isAdmin) ...[
                          const SizedBox(height: 8),
                          Text(
                            "Kompetisi eksklusif. Hanya member Premium yang dapat mendaftar/berpartisipasi.",
                            style: TextStyle(fontSize: 11, color: _textSub, fontStyle: FontStyle.italic),
                            textAlign: TextAlign.center,
                          ),
                        ],

                        // KETERANGAN UNTUK PRIVATE COMPETITION
                        if (comp.accessibility == 'private') ...[
                          const SizedBox(height: 8),
                          Text(
                            "*Pendaftaran eksklusif menggunakan Voucher Code.",
                            style: TextStyle(fontSize: 11, color: _textSub, fontStyle: FontStyle.italic),
                            textAlign: TextAlign.center,
                          ),
                        ],

                        // 🔹 TOMBOL VOUCHER UNTUK PUBLIC COMPETITION 🔹
                        if (comp.accessibility != 'private' && !isAdmin && !isCompleted && !isCancelled && !hasReg) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            height: 40,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _primaryColor,
                                side: BorderSide(color: isButtonDisabled ? Colors.grey.shade300 : _primaryColor.withOpacity(0.5)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: isButtonDisabled ? null : () => controller.showVoucherInputDialog(context),
                              icon: const Icon(Remix.coupon_3_line, size: 15),
                              label: const Text('Gunakan Kode Voucher', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ],
                      ],
                    ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildStagesSliver() {
    return Obx(() {
      if (controller.stages.isEmpty) {
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Center(
              child: Text(AppHelper.translate("no_stages_configured"), style: TextStyle(fontSize: 12, color: _textSub)),
            ),
          ),
        );
      }

      return SliverToBoxAdapter(
        child: ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: controller.stages.length,
          itemBuilder: (context, index) {
            final stage = controller.stages[index];
            final bool isLast = index == controller.stages.length - 1;

            bool isLocked = stage.requirePreviousStage == true && index > 0;
            if (controller.currentParticipant.value != null && isLocked) {
              final prevStageId = controller.stages[index - 1].id;
              final prevLog = controller.currentParticipant.value!.stageLogs?.firstWhereOrNull((log) => log.stageId == prevStageId);
              if (prevLog != null && prevLog.status == ParticipantStageStatus.passed) isLocked = false;
            }

            return _TimelineStageCard(
              stage: stage,
              index: index,
              isLast: isLast,
              isLocked: isLocked,
              primaryColor: _primaryColor,
              highlightColor: _cyanColor,
              textMain: _textMain,
              textSub: _textSub,
              borderColor: _borderColor,
              isMobile: ResponsiveBuilder.isMobile(context),
              onTap: () => controller.navigateToStageDetail(context, stage.id!),
            );
          },
        ),
      );
    });
  }
}

class _AdvancedTechPainter extends CustomPainter {
  final Color color;
  _AdvancedTechPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withOpacity(0.05)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    for (double i = 0; i < size.width; i += 20) canvas.drawLine(Offset(i, 0), Offset(i, size.height), paint);
    for (double i = 0; i < size.height; i += 20) canvas.drawLine(Offset(0, i), Offset(size.width, i), paint);

    final accentPaint = Paint()
      ..color = color.withOpacity(0.2)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(size.width - 40, 0)
        ..lineTo(size.width - 10, 0)
        ..lineTo(size.width, 10)
        ..lineTo(size.width, 40),
      accentPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(40, size.height)
        ..lineTo(10, size.height)
        ..lineTo(0, size.height - 10)
        ..lineTo(0, size.height - 40),
      accentPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PrizePoolBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.1)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(size.width, 0), size.height * 0.8, paint);
    canvas.drawCircle(Offset(0, size.height), size.height * 0.5, paint);
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.4, 0)
        ..lineTo(size.width * 0.6, 0)
        ..lineTo(size.width * 0.3, size.height)
        ..lineTo(size.width * 0.1, size.height)
        ..close(),
      paint..color = Colors.white.withOpacity(0.05),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(color: backgroundColor, child: _tabBar);
  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}

class _TimelineStageCard extends StatelessWidget {
  final CompetitionStageModel stage;
  final int index;
  final bool isLast;
  final bool isLocked;
  final Color primaryColor;
  final Color highlightColor;
  final Color textMain;
  final Color textSub;
  final Color borderColor;
  final bool isMobile;
  final VoidCallback onTap;

  const _TimelineStageCard({required this.stage, required this.index, required this.isLast, required this.isLocked, required this.primaryColor, required this.highlightColor, required this.textMain, required this.textSub, required this.borderColor, required this.isMobile, required this.onTap});

  String _formatCriteria(CompetitionStageModel stage) {
    final criteria = stage.passingCriteriaType ?? PassingCriteriaType.global_score;
    if (CompetitionStageModel.passingCriteriaTypeString(criteria)!.contains('score')) return 'Score ${stage.minimumScore ?? 0}';
    if (CompetitionStageModel.passingCriteriaTypeString(criteria)!.contains('quota')) return 'Top ${stage.passingQuota ?? 0}';
    if (criteria == PassingCriteriaType.room_winner) return 'Winner Only';
    if (criteria == PassingCriteriaType.final_winner) return 'Finalist';
    return 'Must Pass';
  }

  @override
  Widget build(BuildContext context) {
    final double stepWidth = isMobile ? 24.0 : 32.0;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color treeLineColor = isDark ? const Color(0xFF374151) : Colors.grey.shade300;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: stepWidth,
            child: CustomPaint(
              painter: _VerticalTimelinePainter(isLast: isLast, lineColor: treeLineColor, nodeColor: isLocked ? Theme.of(context).disabledColor.withOpacity(0.5) : highlightColor, isGlow: !isLocked),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20.0, right: 4.0),
              child: Opacity(
                opacity: isLocked ? 0.6 : 1.0,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor, width: 1),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(isMobile ? 12.0 : 16.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: isMobile ? 56 : 64,
                                height: isMobile ? 56 : 64,
                                child: (stage.imageUrl != null && stage.imageUrl!.isNotEmpty)
                                    ? Image.network(stage.imageUrl!, fit: BoxFit.cover, color: isLocked ? Colors.grey : null, colorBlendMode: isLocked ? BlendMode.saturation : null)
                                    : Container(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(colors: [primaryColor.withOpacity(0.15), primaryColor.withOpacity(0.05)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                                        ),
                                        child: Icon(Remix.sword_line, color: primaryColor.withOpacity(0.5), size: 20),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(color: isLocked ? Theme.of(context).dividerColor.withOpacity(0.1) : primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                                        child: Text(
                                          'STAGE 0${index + 1}',
                                          style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: isLocked ? textSub : primaryColor, letterSpacing: 0.5),
                                        ),
                                      ),
                                      if (isLocked)
                                        Row(
                                          children: [
                                            Icon(Remix.lock_2_fill, size: 10, color: textSub),
                                            const SizedBox(width: 4),
                                            Text(
                                              AppHelper.translate("locked_caps"),
                                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: textSub),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    stage.title ?? 'Stage ${index + 1}',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textMain),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (stage.startDate != null || stage.endDate != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4.0),
                                      child: Row(
                                        children: [
                                          Icon(Remix.calendar_event_line, size: 10, color: textSub),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              '${stage.startDate != null ? DateFormat('dd MMM yyyy').format(stage.startDate!.toDate()) : 'TBA'} - ${stage.endDate != null ? DateFormat('dd MMM yyyy').format(stage.endDate!.toDate()) : 'TBA'}',
                                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: textSub),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (stage.description != null && stage.description!.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      stage.description!,
                                      style: TextStyle(fontSize: 11, color: textSub, height: 1.4),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      if (stage.isTeamBased == true) _buildCompactBadge('Team', Remix.team_line, const Color(0xFF00B4DB)),
                                      if (stage.isMultiplayer == true) _buildCompactBadge('Arena', Remix.sword_line, const Color(0xFFFF5E62)),
                                      if (stage.numberOfQuestion != null) _buildCompactBadge('${stage.numberOfQuestion} Q', Remix.question_answer_line, highlightColor),
                                      _buildCompactBadge(_formatCriteria(stage), Remix.medal_line, const Color(0xFFFF9966)),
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
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactBadge(String text, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }
}

class _VerticalTimelinePainter extends CustomPainter {
  final bool isLast;
  final Color lineColor;
  final Color nodeColor;
  final bool isGlow;
  _VerticalTimelinePainter({required this.isLast, required this.lineColor, required this.nodeColor, required this.isGlow});

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    final nodePaint = Paint()
      ..color = nodeColor
      ..style = PaintingStyle.fill;
    final double nodeY = 32.0;
    final double centerX = size.width / 2;

    canvas.drawLine(Offset(centerX, 0), Offset(centerX, size.height), linePaint);
    if (isLast) {
      canvas.drawLine(
        Offset(centerX, nodeY),
        Offset(centerX, size.height),
        linePaint
          ..color = Colors.transparent
          ..blendMode = BlendMode.clear,
      );
      canvas.drawLine(
        Offset(centerX, 0),
        Offset(centerX, nodeY),
        linePaint
          ..color = lineColor
          ..blendMode = BlendMode.srcOver,
      );
    }
    if (isGlow)
      canvas.drawCircle(
        Offset(centerX, nodeY),
        6.0,
        Paint()
          ..color = nodeColor.withOpacity(0.3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    canvas.drawCircle(Offset(centerX, nodeY), 4.0, nodePaint);
    canvas.drawCircle(Offset(centerX, nodeY), 1.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
