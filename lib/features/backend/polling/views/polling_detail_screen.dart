import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/polling/polling_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';

import '../controllers/polling_detail_controller.dart';
import 'polling_vote_screen.dart';
import '../../../../controller/user_controller.dart';

class PollingDetailScreen extends StatefulWidget {
  final String pollingId;
  const PollingDetailScreen({super.key, required this.pollingId});

  @override
  State<PollingDetailScreen> createState() => _PollingDetailScreenState();
}

class _PollingDetailScreenState extends State<PollingDetailScreen> {
  late PollingDetailController controller;
  final userController = Get.find<UserController>();

  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFFB7185);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(PollingDetailController(pollingId: widget.pollingId));
  }

  @override
  void dispose() {
    Get.delete<PollingDetailController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());
        final polling = controller.pollingData.value;
        if (polling == null) {
          return Center(
            child: Text(AppHelper.translate("data_not_found"), style: TextStyle(fontSize: 12, color: _textSub)),
          );
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Stack(
              children: [
                Container(
                  height: double.infinity,
                  margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
                  decoration: BoxDecoration(
                    color: _cardBg,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                    boxShadow: [
                      if (isDesktop && !_isDark) BoxShadow(color: _primarySoft.withOpacity(0.05), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
                    ],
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
                            child: _buildHeaderInfo(polling),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: Divider(height: 1, color: _borderColor),
                        ),
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(hPadding, 24, hPadding, 100),
                          sliver: SliverToBoxAdapter(
                            child: _buildMainContent(polling),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (polling.status == PollingStatus.active)
                  Positioned(
                    bottom: 24,
                    left: 24,
                    right: 24,
                    child: Center(
                      child: DynamicButton(
                        onTap: () {
                          if (userController.userData.value == null) {
                            _showAuthGuardDialog(context);
                            return;
                          }

                          if (polling.token != null && polling.token!.trim().isNotEmpty) {
                            controller.showTokenValidationDialog(context, polling);
                          } else {
                            AppRoutes.pushGlobalScreen(child: PollingVoteScreen(pollingId: polling.id!));
                          }
                        },
                        backgroundColor: _primarySoft,
                        borderRadius: BorderRadius.circular(16),
                        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                        builder: (isHovered) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.how_to_vote_rounded, color: Colors.white, size: 20),
                            SizedBox(width: 12),
                            Text(
                              "Vote",
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1.0),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      }),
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
        onPressed: () => AppRoutes.goBack(context: context),
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Obx(() {
        if (controller.isLoading.value) return const SizedBox.shrink();
        return Text(
          AppHelper.translate("polling_detail_caps"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
        );
      }),
    );
  }

  void _showAuthGuardDialog(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black.withOpacity(0.6),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, anim1, anim2) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 320,
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: _borderColor),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 40, spreadRadius: 5)],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(EvaIcons.shieldOutline, color: _primarySoft, size: 40),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    AppHelper.translate("limited_access"),
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _textMain, letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppHelper.translate("credential_authorization_required"),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: _textSub, height: 1.5),
                  ),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            side: BorderSide(color: _borderColor),
                          ),
                          child: Text(
                            AppHelper.translate("cancel_id"),
                            style: TextStyle(color: _textSub, fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DynamicButton(
                          onTap: () {
                            Navigator.pop(ctx);
                            context.push(AppUrl.login);
                          },
                          backgroundColor: _primarySoft,
                          borderRadius: BorderRadius.circular(16),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          builder: (isHovered) => Center(
                            child: Text(
                              AppHelper.translate("login_id"),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderInfo(PollingModel polling) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: 80,
            height: 80,
            child: PhotoViewerImage(
              placeholder: (_, __) => const Center(child: LoadingAnimationWidget(height: 20)),
              imageUrl: (polling.bannerImage ?? '').isNotEmpty ? polling.bannerImage! : 'assets/images/raster/course_bg.webp',
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                polling.title ?? 'Tidak Ada Judul',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _textMain, height: 1.2, letterSpacing: -0.2),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              if (polling.description != null && polling.description!.isNotEmpty) ...[
                Text(
                  polling.description!,
                  style: TextStyle(fontSize: 11, color: _textSub, height: 1.4),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),
              ],
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildStatusBadge(polling.status),
                    const SizedBox(width: 8),
                    _buildCompactBadge(EvaIcons.calendarOutline, "${polling.startDate != null ? DateFormat('dd MMM yy').format(polling.startDate!.toDate()) : '-'} - ${polling.endDate != null ? DateFormat('dd MMM yy').format(polling.endDate!.toDate()) : '-'}", Colors.orange),
                    const SizedBox(width: 8),
                    _buildCompactBadge(EvaIcons.peopleOutline, "${polling.options?.length ?? 0} Paslon", _emeraldSoft),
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
            text,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(PollingStatus? status) {
    Color color;
    String text;
    IconData icon;
    switch (status) {
      case PollingStatus.active:
        color = _primarySoft;
        text = "Active";
        icon = EvaIcons.radioOutline;
        break;
      case PollingStatus.completed:
        color = _emeraldSoft;
        text = "Completed";
        icon = EvaIcons.checkmarkCircle2Outline;
        break;
      case PollingStatus.cancelled:
        color = _roseSoft;
        text = "Cancelled";
        icon = EvaIcons.slashOutline;
        break;
      default:
        color = Colors.grey;
        text = "Draft";
        icon = EvaIcons.edit2Outline;
    }
    return _buildCompactBadge(icon, text, color);
  }

  Widget _buildMainContent(PollingModel polling) {
    if (polling.status == PollingStatus.draft || polling.status == PollingStatus.cancelled) {
      return _buildDraftOrCancelledState(polling);
    }
    return _buildGeneralShowcase(polling);
  }

  Widget _buildGeneralShowcase(PollingModel polling) {
    int totalVotes = controller.calculateTotalVotes(polling);
    bool isCompleted = polling.status == PollingStatus.completed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isCompleted ? _emeraldSoft.withOpacity(0.05) : _primarySoft.withOpacity(0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: isCompleted ? _emeraldSoft.withOpacity(0.2) : _primarySoft.withOpacity(0.2), width: 1.5),
          ),
          child: Row(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: isCompleted ? _emeraldSoft.withOpacity(0.2) : _primarySoft.withOpacity(0.2)),
                  ),
                  Icon(isCompleted ? Remix.check_double_line : Remix.broadcast_line, color: isCompleted ? _emeraldSoft : Colors.blueAccent, size: 24),
                  if (!isCompleted)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Colors.redAccent, blurRadius: 4)],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isCompleted ? "TOTAL SUARA MASUK" : "LIVE: TOTAL SUARA MASUK",
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: isCompleted ? _emeraldSoft : _primarySoft, letterSpacing: 1.0),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      NumberFormat.compact(locale: 'id').format(totalVotes),
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _textMain, letterSpacing: -1.0),
                    ),
                  ],
                ),
              ),

              DynamicButton(
                onTap: () {
                  _showFullScreenResultDialog(context);
                },
                backgroundColor: isCompleted ? _emeraldSoft : Colors.blueAccent,
                borderRadius: BorderRadius.circular(12),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                builder: (isHovered) => Row(
                  children: [
                    const Icon(Remix.tv_2_line, color: Colors.white, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate("details_label"),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 40),

        Text(
          AppHelper.translate("candidate_list"),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
        ),
        const SizedBox(height: 4),
        Text(AppHelper.translate("tap_candidate_for_details"), style: TextStyle(fontSize: 12, color: _textSub, height: 1.5)),
        const SizedBox(height: 16),

        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: polling.options?.length ?? 0,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (ctx, index) {
            final opt = polling.options![index];
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => controller.showCandidateDetail(context, opt, index + 1),
                borderRadius: BorderRadius.circular(16),
                hoverColor: _textMain.withOpacity(0.02),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _isDark ? const Color(0xFF1E1E1E) : _scaffoldBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    children: [
                      Text(
                        "#${index + 1}",
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _textSub.withOpacity(0.3)),
                      ),
                      const SizedBox(width: 16),
                      ImageWidget(imageUrl: opt.image, width: 56, height: 56, borderRadius: 56, bgColor: _primarySoft.withOpacity(0.1), initialFontSize: 16, initial: AppHelper.getInitials(opt.name)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              opt.name,
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _textMain),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              opt.description != null && opt.description!.isNotEmpty ? opt.description! : "Ketuk untuk melihat detail...",
                              style: TextStyle(color: _textSub, fontSize: 11),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                        child: Icon(Remix.arrow_right_s_line, size: 16, color: _primarySoft),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildDraftOrCancelledState(PollingModel polling) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: _borderColor, shape: BoxShape.circle),
              child: Icon(polling.status == PollingStatus.draft ? Remix.edit_2_line : Remix.forbid_2_line, size: 40, color: _textSub.withOpacity(0.5)),
            ),
            const SizedBox(height: 16),
            Text(polling.status == PollingStatus.draft ? "Polling ini masih dalam status DRAFT." : "Polling ini telah DIBATALKAN.", style: TextStyle(color: _textSub, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  void _showFullScreenResultDialog(BuildContext context) {
    showGeneralDialog(
      context: context,
      barrierColor: Colors.black,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, animation, secondaryAnimation) {
        return Scaffold(
          backgroundColor: const Color(0xFF0F172A),
          body: Stack(
            children: [
              Obx(() {
                final polling = controller.pollingData.value;
                if (polling == null) return const SizedBox.shrink();

                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 1000),
                  switchInCurve: Curves.easeInOutCubic,
                  switchOutCurve: Curves.easeInOutCubic,
                  child: polling.status == PollingStatus.active
                      ? _LiveActiveBlindViewer(
                          key: const ValueKey('active'),
                          polling: polling,
                          onShowDetail: controller.showCandidateDetail,
                        )
                      : _LiveTabulationViewer(
                          key: const ValueKey('completed'),
                          polling: polling,
                          onShowDetail: controller.showCandidateDetail,
                        ),
                );
              }),

              Positioned(
                top: MediaQuery.of(context).padding.top + 16,
                right: 24,
                child: IconButton(
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), shape: BoxShape.circle),
                    child: const Icon(EvaIcons.close, color: Colors.white, size: 20),
                  ),
                  onPressed: () => Navigator.pop(context),
                  tooltip: "Tutup Details",
                ),
              ),
            ],
          ),
        );
      },
      transitionBuilder: (context, anim, secondaryAnim, child) {
        return FadeTransition(opacity: anim, child: child);
      },
    );
  }
}

// ============================================================================
// 1. ACTIVE BLIND VIEWER
// ============================================================================
class _LiveActiveBlindViewer extends StatefulWidget {
  final PollingModel polling;
  final void Function(BuildContext, PollingOption, int) onShowDetail;
  const _LiveActiveBlindViewer({Key? key, required this.polling, required this.onShowDetail}) : super(key: key);

  @override
  State<_LiveActiveBlindViewer> createState() => _LiveActiveBlindViewerState();
}

class _LiveActiveBlindViewerState extends State<_LiveActiveBlindViewer> with TickerProviderStateMixin {
  late AnimationController _pulseController;
  int _currentTotal = 0;

  final List<Color> _chartColors = [
    const Color(0xFFE87722),
    const Color(0xFF1C2C70),
    const Color(0xFF0D253F),
    const Color(0xFFC78933),
    const Color(0xFFD41045),
    const Color(0xFF86105A),
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _currentTotal = _calculateTotal(widget.polling);
  }

  int _calculateTotal(PollingModel p) {
    return p.options?.fold(0, (sum, opt) => (sum ?? 0) + opt.voteCount) ?? 0;
  }

  @override
  void didUpdateWidget(covariant _LiveActiveBlindViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    int newTotal = _calculateTotal(widget.polling);
    if (newTotal > _currentTotal) {
      _currentTotal = newTotal;
      _pulseController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.polling.options ?? [];
    double screenWidth = MediaQuery.of(context).size.width;
    double maxContainerWidth = ResponsiveBuilder.isDesktop(context) ? 1000.0 : screenWidth;
    double availableWidth = maxContainerWidth - 64;
    double calculatedItemWidth = (availableWidth - (20.0 * (options.length - 1))) / options.length;
    double itemWidth = calculatedItemWidth.clamp(80.0, 160.0);
    double barWidth = itemWidth * 0.8;

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.greenAccent.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.greenAccent.withOpacity(0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Remix.broadcast_line, color: Colors.greenAccent, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate("live_election_ongoing"),
                      style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 48),

              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
                    decoration: BoxDecoration(
                      color: Color.lerp(Colors.white.withOpacity(0.05), Colors.greenAccent.withOpacity(0.2), _pulseController.value),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: Color.lerp(Colors.white.withOpacity(0.1), Colors.greenAccent, _pulseController.value)!, width: 2),
                      boxShadow: [BoxShadow(color: Color.lerp(Colors.transparent, Colors.greenAccent.withOpacity(0.4), _pulseController.value)!, blurRadius: 40, spreadRadius: 10)],
                    ),
                    child: Column(
                      children: [
                        Text(
                          AppHelper.translate("total_votes_in"),
                          style: TextStyle(color: Colors.white54, fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 3.0),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          NumberFormat.compact(locale: 'id').format(_currentTotal),
                          style: const TextStyle(fontSize: 80, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -2.0),
                        ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 80),

              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: options.asMap().entries.map((entry) {
                    int index = entry.key;
                    PollingOption opt = entry.value;
                    Color barColor = _chartColors[index % _chartColors.length];

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            width: barWidth,
                            height: 60.0,
                            decoration: BoxDecoration(
                              color: barColor.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: barColor.withOpacity(0.5)),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              "0%",
                              style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w900, fontSize: 16),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => widget.onShowDetail(context, opt, index + 1),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  color: barColor.withOpacity(0.5),
                                  borderRadius: BorderRadius.circular(16),
                                  image: opt.image != null ? DecorationImage(image: NetworkImage(opt.image!), fit: BoxFit.cover, colorFilter: ColorFilter.mode(Colors.black.withOpacity(0.2), BlendMode.darken)) : null,
                                ),
                                child: opt.image == null
                                    ? Center(
                                        child: Text(
                                          AppHelper.getInitials(opt.name),
                                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: itemWidth,
                            child: Text(
                              opt.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.white70),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 2. COMPLETED VIEWER: TABULATION (SMOOTH RACING OR DIRECT FINAL WITH CURVE)
// ============================================================================
class _LiveTabulationViewer extends StatefulWidget {
  final PollingModel polling;
  final void Function(BuildContext, PollingOption, int) onShowDetail;
  const _LiveTabulationViewer({Key? key, required this.polling, required this.onShowDetail}) : super(key: key);

  @override
  State<_LiveTabulationViewer> createState() => _LiveTabulationViewerState();
}

class _LiveTabulationViewerState extends State<_LiveTabulationViewer> {
  Timer? _timer;
  Timer? _waitTimer;
  bool _isPreparing = true;
  bool _isWaitingCountdown = false;
  Duration _waitDuration = Duration.zero;

  int _totalFinalVotes = 0;
  int _currentCountedVotes = 0;

  final Map<String, int> _currentVotesMap = {};
  final Map<String, int> _remainingVotes = {};
  bool _isFinished = false;

  final List<Color> _chartColors = [
    const Color(0xFFE87722),
    const Color(0xFF1C2C70),
    const Color(0xFF0D253F),
    const Color(0xFFC78933),
    const Color(0xFFD41045),
    const Color(0xFF86105A),
    const Color(0xFF13B583),
    const Color(0xFF2563EB),
    const Color(0xFF059669),
  ];

  @override
  void initState() {
    super.initState();
    _prepareSimulation();
  }

  @override
  void didUpdateWidget(covariant _LiveTabulationViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    int newFinalVotes = widget.polling.options?.fold(0, (sum, opt) => (sum ?? 0) + opt.voteCount) ?? 0;
    if (newFinalVotes > _totalFinalVotes) {
      if (!_isPreparing && !_isWaitingCountdown) {
        _timer?.cancel();
        _prepareSimulation();
      }
    }
  }

  Future<void> _prepareSimulation() async {
    if (mounted) {
      setState(() {
        _isPreparing = true;
        _isWaitingCountdown = false;
      });
    }

    DateTime? netTime = await AppService.getInternetTime();
    DateTime now = netTime ?? DateTime.now();
    DateTime countedAtDate = widget.polling.countedAt?.toDate() ?? now;

    // 1. Kondisi: Belum masuk waktu tabulasi
    if (now.isBefore(countedAtDate)) {
      if (mounted) {
        setState(() {
          _isPreparing = false;
          _isWaitingCountdown = true;
          _waitDuration = countedAtDate.difference(now);
        });
      }

      _waitTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {
          if (_waitDuration.inSeconds <= 1) {
            timer.cancel();
            _isWaitingCountdown = false;
            _prepareSimulation();
          } else {
            _waitDuration -= const Duration(seconds: 1);
          }
        });
      });
      return;
    }

    DateTime targetFinishTime = countedAtDate.add(const Duration(minutes: 10));

    // 2. Kondisi: Sudah lewat 10 menit -> Langsung tampilkan hasil akhir dengan transisi halus
    if (now.isAfter(targetFinishTime)) {
      _initDirectFinalResult();
      return;
    }

    // 3. Kondisi: Masih di dalam jendela 10 menit -> Jalankan Racing Simulation
    Duration calcTime = targetFinishTime.difference(now);
    _initSimulation(calcTime);
  }

  void _initDirectFinalResult() {
    _currentVotesMap.clear();
    _remainingVotes.clear();
    _totalFinalVotes = 0;

    for (var opt in widget.polling.options ?? []) {
      String strId = opt.id.toString();
      _currentVotesMap[strId] = 0; // Beri nilai 0 sesaat agar AnimatedContainer memanjang dengan kurva
      _remainingVotes[strId] = 0;
      _totalFinalVotes += int.tryParse('${opt.voteCount}') ?? 0;
    }

    if (mounted) {
      setState(() {
        _isPreparing = false;
        _isFinished = true;
        _currentCountedVotes = _totalFinalVotes;
      });

      // Menembakkan nilai akhir di frame berikutnya untuk memicu animasi pertumbuhan bar chart
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          for (var opt in widget.polling.options ?? []) {
            _currentVotesMap[opt.id.toString()] = opt.voteCount;
          }
        });
      });
    }
  }

  void _initSimulation(Duration calcTime) {
    _currentVotesMap.clear();
    _remainingVotes.clear();
    _totalFinalVotes = 0;
    _currentCountedVotes = 0;
    _isFinished = false;

    String ultimateWinnerId = '';
    int maxFinalVote = -1;

    for (var opt in widget.polling.options ?? []) {
      String strId = opt.id.toString();
      _currentVotesMap[strId] = 0;
      _remainingVotes[strId] = opt.voteCount;
      _totalFinalVotes += int.tryParse('${opt.voteCount}') ?? 0;

      if (opt.voteCount > maxFinalVote) {
        maxFinalVote = opt.voteCount;
        ultimateWinnerId = strId;
      }
    }

    if (_totalFinalVotes == 0) {
      if (mounted) {
        setState(() {
          _isFinished = true;
          _isPreparing = false;
        });
      }
      return;
    }

    int timerIntervalMs = 200;
    double totalTicks = (calcTime.inMilliseconds / timerIntervalMs);
    if (totalTicks < 1) totalTicks = 1;

    double votesPerTick = _totalFinalVotes / totalTicks;
    double accumulator = 0;

    if (mounted) setState(() => _isPreparing = false);

    _timer = Timer.periodic(Duration(milliseconds: timerIntervalMs), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_currentCountedVotes >= _totalFinalVotes) {
        timer.cancel();
        setState(() => _isFinished = true);
        return;
      }

      accumulator += votesPerTick;
      int popCount = accumulator.floor();
      accumulator -= popCount;

      if (popCount > 0) {
        setState(() {
          int remainingTotal = _totalFinalVotes - _currentCountedVotes;
          popCount = math.min(popCount, remainingTotal);

          for (int i = 0; i < popCount; i++) {
            double t = _totalFinalVotes > 0 ? (_currentCountedVotes / _totalFinalVotes) : 0.0;
            t = t.clamp(0.0, 1.0);

            Map<String, double> weights = {};
            double totalWeight = 0.0;

            final optionsList = widget.polling.options ?? [];

            for (var opt in optionsList) {
              String id = opt.id.toString();
              int remain = _remainingVotes[id] ?? 0;
              if (remain <= 0) continue;

              int finalVotes = opt.voteCount;
              int currentVotes = _currentVotesMap[id] ?? 0;
              int idx = optionsList.indexOf(opt);

              double idealProgress;
              if (id == ultimateWinnerId && optionsList.length > 1) {
                idealProgress = math.pow(t, 1.45).toDouble();
              } else {
                double phaseOffset = idx * (math.pi / (optionsList.length > 1 ? optionsList.length : 1));
                double wave = 0.04 * math.sin(t * math.pi * 4 + phaseOffset);
                idealProgress = (math.pow(t, 0.75) + wave).clamp(0.0, 1.0);
              }

              double targetVotes = finalVotes * idealProgress;
              double deficit = (targetVotes - currentVotes).clamp(-5.0, 50.0);
              double remainingRatio = (remain / (finalVotes > 0 ? finalVotes : 1)).clamp(0.01, 1.0);
              double jitter = 0.8 + (math.Random().nextDouble() * 0.4);

              double w = (math.max(0.1, remain * 0.15) + math.max(0.0, deficit * 2.0)) * remainingRatio * jitter;

              weights[id] = math.max(w, 0.001);
              totalWeight += weights[id]!;
            }

            if (weights.isEmpty || totalWeight <= 0) {
              for (var entry in _remainingVotes.entries) {
                if (entry.value > 0) {
                  weights[entry.key] = entry.value.toDouble();
                  totalWeight += entry.value;
                }
              }
            }

            String selectedId = weights.keys.first;
            double rand = math.Random().nextDouble() * totalWeight;
            double cumulative = 0.0;
            for (var entry in weights.entries) {
              cumulative += entry.value;
              if (rand <= cumulative) {
                selectedId = entry.key;
                break;
              }
            }

            _currentVotesMap[selectedId] = (_currentVotesMap[selectedId] ?? 0) + 1;
            _remainingVotes[selectedId] = (_remainingVotes[selectedId] ?? 0) - 1;
            _currentCountedVotes++;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _waitTimer?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String hours = twoDigits(d.inHours);
    String minutes = twoDigits(d.inMinutes.remainder(60));
    String seconds = twoDigits(d.inSeconds.remainder(60));
    return "$hours : $minutes : $seconds";
  }

  @override
  Widget build(BuildContext context) {
    List<PollingOption> options = List.from(widget.polling.options ?? []);
    double screenWidth = MediaQuery.of(context).size.width;
    double maxContainerWidth = ResponsiveBuilder.isDesktop(context) ? 1000.0 : screenWidth;
    double availableWidth = maxContainerWidth - 64;
    double calculatedItemWidth = (availableWidth - (20.0 * (options.length - 1))) / options.length;
    double itemWidth = calculatedItemWidth.clamp(80.0, 160.0);
    double barWidth = itemWidth * 0.8;

    if (_isPreparing) {
      return SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CupertinoActivityIndicator(color: Colors.white, radius: 20),
              SizedBox(height: 16),
              Text(AppHelper.translate("satellite_time_sync"), style: TextStyle(color: Colors.white54, letterSpacing: 2.0)),
            ],
          ),
        ),
      );
    }

    if (_isWaitingCountdown) {
      return SafeArea(
        child: Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.amberAccent.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.amberAccent.withOpacity(0.5)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(EvaIcons.clockOutline, color: Colors.amberAccent, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate("waiting_for_tabulation_time"),
                        style: TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  AppHelper.translate("vote_counting_starts_in"),
                  style: TextStyle(color: Colors.white54, fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 3.0),
                ),
                const SizedBox(height: 12),
                Text(
                  _formatDuration(_waitDuration),
                  style: const TextStyle(
                    fontSize: 72,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 4.0,
                    shadows: [Shadow(color: Colors.amberAccent, blurRadius: 40)],
                  ),
                ),
                const SizedBox(height: 64),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: options.asMap().entries.map((entry) {
                      int index = entry.key;
                      PollingOption opt = entry.value;
                      Color barColor = _chartColors[index % _chartColors.length];

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              width: barWidth,
                              height: 60.0,
                              decoration: BoxDecoration(
                                color: barColor.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: barColor.withOpacity(0.5)),
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                "0%",
                                style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w900, fontSize: 16),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => widget.onShowDetail(context, opt, index + 1),
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: barColor.withOpacity(0.5),
                                    borderRadius: BorderRadius.circular(16),
                                    image: opt.image != null ? DecorationImage(image: NetworkImage(opt.image!), fit: BoxFit.cover, colorFilter: ColorFilter.mode(Colors.black.withOpacity(0.2), BlendMode.darken)) : null,
                                  ),
                                  child: opt.image == null
                                      ? Center(
                                          child: Text(
                                            AppHelper.getInitials(opt.name),
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: itemWidth,
                              child: Text(
                                opt.name,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.white70),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    int finalMaxVote = 1;
    for (var o in options) {
      if (o.voteCount > finalMaxVote) finalMaxVote = o.voteCount;
    }

    String currentLeaderId = '';
    int highestVote = -1;
    for (var entry in _currentVotesMap.entries) {
      if (entry.value > highestVote) {
        highestVote = entry.value;
        currentLeaderId = entry.key;
      }
    }

    final double maxBarHeight = ResponsiveBuilder.isDesktop(context) ? 280.0 : 200.0;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: [
                Text(
                  _isFinished ? "HASIL AKHIR PEMILIHAN" : "LIVE: MENGHITUNG SUARA...",
                  style: TextStyle(color: _isFinished ? Colors.amberAccent : Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2.0),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  widget.polling.title ?? '',
                  style: const TextStyle(color: Colors.white70, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),

                if (_isFinished && widget.polling.countedAt != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: Text("Tabulasi selesai pada: ${DateFormat('dd MMM yyyy, HH:mm').format(widget.polling.countedAt!.toDate())}", style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12)),
                  ),

                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.blueAccent.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.blueAccent.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_isFinished ? EvaIcons.doneAll : Remix.loader_4_line, color: Colors.blueAccent, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        "SUARA TERHITUNG: $_currentCountedVotes / $_totalFinalVotes",
                        style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.0),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 48),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: options.asMap().entries.map((entry) {
                      int index = entry.key;
                      PollingOption opt = entry.value;
                      Color barColor = _chartColors[index % _chartColors.length];

                      int myCurrentVotes = _currentVotesMap[opt.id.toString()] ?? 0;
                      double percentage = _totalFinalVotes == 0 ? 0 : (myCurrentVotes / _totalFinalVotes) * 100;

                      double fillRatio = myCurrentVotes / finalMaxVote;
                      double targetHeight = (maxBarHeight * fillRatio).clamp(64.0, maxBarHeight);

                      bool isWinner = _isFinished && opt.id.toString() == currentLeaderId && myCurrentVotes > 0;

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: _SimulatedBarChartItem(
                          opt: opt,
                          currentVotes: myCurrentVotes,
                          percentage: percentage,
                          targetHeight: targetHeight,
                          maxBarHeight: maxBarHeight,
                          barColor: barColor,
                          itemWidth: itemWidth,
                          barWidth: barWidth,
                          isFinished: _isFinished,
                          isWinner: isWinner,
                          onTapDetail: () => widget.onShowDetail(context, opt, index + 1),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 64),

                if (_isFinished) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withOpacity(0.1)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(color: Colors.blueAccent.withOpacity(0.2), shape: BoxShape.circle),
                                child: const Icon(EvaIcons.pieChartOutline, color: Colors.blueAccent, size: 28),
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate("total_votes"),
                                      style: TextStyle(fontSize: 12, color: Colors.white54, fontWeight: FontWeight.w600, letterSpacing: 1.0),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      NumberFormat.compact(locale: 'id').format(_totalFinalVotes),
                                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.5),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (ResponsiveBuilder.isDesktop(context)) const SizedBox(width: 24),
                      if (ResponsiveBuilder.isDesktop(context))
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white.withOpacity(0.1)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(color: Colors.amber.withOpacity(0.2), shape: BoxShape.circle),
                                  child: const Icon(EvaIcons.awardOutline, color: Colors.amber, size: 28),
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppHelper.translate("winner_caps"),
                                        style: TextStyle(fontSize: 12, color: Colors.white54, fontWeight: FontWeight.w600, letterSpacing: 1.0),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        options.firstWhere((o) => o.id.toString() == currentLeaderId, orElse: () => options.first).name,
                                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.5),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 40),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      AppHelper.translate("complete_tabulation"),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: Colors.white.withOpacity(0.5)),
                    ),
                  ),
                  const SizedBox(height: 16),

                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: options.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (ctx, idx) {
                      var sortedList = List.from(options)..sort((a, b) => (_currentVotesMap[b.id.toString()] ?? 0).compareTo(_currentVotesMap[a.id.toString()] ?? 0));
                      final opt = sortedList[idx];
                      final Color barColor = _chartColors[options.indexOf(opt) % _chartColors.length];
                      final int candVotes = _currentVotesMap[opt.id.toString()] ?? 0;
                      final double perc = _totalFinalVotes == 0 ? 0 : (candVotes / _totalFinalVotes);

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => widget.onShowDetail(context, opt, options.indexOf(opt) + 1),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.03),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white.withOpacity(0.05)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(color: barColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                                  child: Text(
                                    "#${idx + 1}",
                                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: barColor),
                                  ),
                                ),
                                const SizedBox(width: 20),
                                ImageWidget(imageUrl: opt.image, width: 48, height: 48, borderRadius: 12, bgColor: barColor.withOpacity(0.1), initialFontSize: 16, initial: AppHelper.getInitials(opt.name)),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        opt.name,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Colors.white),
                                      ),
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: LinearProgressIndicator(value: perc, minHeight: 6, backgroundColor: Colors.white.withOpacity(0.05), color: barColor),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 32),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      "${(perc * 100).toStringAsFixed(1)}%",
                                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: barColor),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "$candVotes Suara",
                                      style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// ANIMATED BAR CHART ITEM WIDGET (DENGAN PERSENTASE + JUMLAH SUARA)
// ============================================================================
class _SimulatedBarChartItem extends StatefulWidget {
  final PollingOption opt;
  final int currentVotes;
  final double percentage;
  final double targetHeight;
  final double maxBarHeight;
  final Color barColor;
  final double itemWidth;
  final double barWidth;
  final bool isFinished;
  final bool isWinner;
  final VoidCallback onTapDetail;

  const _SimulatedBarChartItem({
    Key? key,
    required this.opt,
    required this.currentVotes,
    required this.percentage,
    required this.targetHeight,
    required this.maxBarHeight,
    required this.barColor,
    required this.itemWidth,
    required this.barWidth,
    required this.isFinished,
    required this.isWinner,
    required this.onTapDetail,
  }) : super(key: key);

  @override
  State<_SimulatedBarChartItem> createState() => _SimulatedBarChartItemState();
}

class _SimulatedBarChartItemState extends State<_SimulatedBarChartItem> with TickerProviderStateMixin {
  late AnimationController _sparkController;
  late AnimationController _wiggleController;

  late AnimationController _plusOneController;
  late Animation<double> _plusOneOpacity;
  late Animation<double> _plusOneDy;

  @override
  void initState() {
    super.initState();
    _sparkController = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
    _wiggleController = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));
    _wiggleController.repeat(reverse: true);

    _plusOneController = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _plusOneOpacity = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.0), weight: 30),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 50),
    ]).animate(_plusOneController);
    _plusOneDy = Tween(begin: 0.0, end: -40.0).animate(CurvedAnimation(parent: _plusOneController, curve: Curves.easeOut));
  }

  @override
  void didUpdateWidget(covariant _SimulatedBarChartItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isWinner && !oldWidget.isWinner) {
      _sparkController.repeat(reverse: true);
    } else if (!widget.isWinner) {
      _sparkController.stop();
    }

    if (widget.currentVotes > oldWidget.currentVotes && !widget.isFinished) {
      _plusOneController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _sparkController.dispose();
    _wiggleController.dispose();
    _plusOneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_sparkController, _wiggleController]),
      builder: (context, child) {
        final wiggleAngle = math.sin(_wiggleController.value * math.pi * 2) * 0.03;

        return Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SizedBox(
              height: widget.maxBarHeight + 32,
              width: widget.itemWidth,
              child: Stack(
                alignment: Alignment.bottomCenter,
                clipBehavior: Clip.none,
                children: [
                  // Bayangan Belakang (Accent Background Bar)
                  Positioned(
                    bottom: 12,
                    child: Transform.translate(
                      offset: const Offset(8, 0),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 800),
                        curve: Curves.fastOutSlowIn,
                        width: widget.barWidth,
                        height: widget.targetHeight,
                        decoration: BoxDecoration(color: widget.barColor.withOpacity(0.2), borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),

                  // Batang Utama (Front Colored Bar)
                  Positioned(
                    bottom: 0,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      width: widget.barWidth,
                      height: widget.targetHeight,
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      decoration: BoxDecoration(
                        color: widget.barColor,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: widget.barColor.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 4))],
                      ),
                      alignment: Alignment.center,
                      child: widget.currentVotes > 0
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "${widget.percentage.toStringAsFixed(1)}%",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "${NumberFormat.compact(locale: 'id').format(widget.currentVotes)} Suara",
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.85),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),

                  // Teks Animasi Melayang +1
                  Positioned(
                    bottom: widget.targetHeight + 20,
                    child: AnimatedBuilder(
                      animation: _plusOneController,
                      builder: (context, child) {
                        if (_plusOneController.isDismissed) return const SizedBox.shrink();
                        return Transform.translate(
                          offset: Offset(0, _plusOneDy.value),
                          child: Opacity(
                            opacity: _plusOneOpacity.value,
                            child: Text(
                              "+1",
                              style: TextStyle(
                                color: widget.barColor,
                                fontWeight: FontWeight.w900,
                                fontSize: 20,
                                shadows: [Shadow(color: widget.barColor.withOpacity(0.8), blurRadius: 10)],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  if (widget.isFinished && widget.isWinner)
                    Positioned(
                      bottom: widget.targetHeight - 16,
                      right: (widget.itemWidth / 2) - 30,
                      child: Transform.scale(
                        scale: 0.8 + (_sparkController.value * 0.4),
                        child: Transform.rotate(
                          angle: _sparkController.value * math.pi / 4,
                          child: Icon(
                            EvaIcons.star,
                            color: Colors.amberAccent,
                            size: 32,
                            shadows: [Shadow(color: Colors.amberAccent.withOpacity(0.8), blurRadius: 10)],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onTapDetail,
                borderRadius: BorderRadius.circular(16),
                child: Transform.rotate(
                  angle: wiggleAngle,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: widget.barColor,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: widget.barColor.withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 6))],
                      image: widget.opt.image != null ? DecorationImage(image: NetworkImage(widget.opt.image!), fit: BoxFit.cover) : null,
                    ),
                    child: widget.opt.image == null
                        ? Center(
                            child: Text(
                              AppHelper.getInitials(widget.opt.name),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),
            SizedBox(
              width: widget.itemWidth,
              child: Text(
                widget.opt.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.white70),
              ),
            ),
          ],
        );
      },
    );
  }
}
