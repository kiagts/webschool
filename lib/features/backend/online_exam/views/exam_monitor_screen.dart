import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../components/student_monitor_card.dart';
import '../components/token_dialog.dart';
import '../controllers/exam_monitor_controller.dart';
import 'exam_question_statistic_screen.dart';

List<Color> _monitorSoftPair(String seed, {int fallbackIndex = 0}) {
  const pairs = [
    [Color(0xFF6366F1), Color(0xFF38BDF8)],
    [Color(0xFF14B8A6), Color(0xFF34D399)],
    [Color(0xFF8B5CF6), Color(0xFF60A5FA)],
    [Color(0xFF0EA5E9), Color(0xFF2DD4BF)],
    [Color(0xFFEC4899), Color(0xFFA78BFA)],
  ];
  final hash = seed.isNotEmpty ? seed.hashCode.abs() : fallbackIndex;
  return pairs[hash % pairs.length];
}

IconData _getMonitorWatermark(String seed) {
  const icons = [
    Remix.pulse_line,
    Remix.shield_check_line,
    Remix.computer_line,
    Remix.bar_chart_2_line,
    Remix.compass_3_line,
  ];
  final hash = seed.isNotEmpty ? seed.hashCode.abs() : 0;
  return icons[hash % icons.length];
}

class ExamMonitorScreen extends StatefulWidget {
  final String examId;
  const ExamMonitorScreen({super.key, required this.examId});

  @override
  State<ExamMonitorScreen> createState() => _ExamMonitorScreenState();
}

class _ExamMonitorScreenState extends State<ExamMonitorScreen> {
  late ExamMonitorController controller;

  final RxBool _isExportingReport = false.obs;
  final RxBool _isExportingPdf = false.obs;
  final RxString _exportStatusMessage = ''.obs;

  Color get _brandBlue => AppTheme.primary(context);
  Color get _ongoingGreen => AppTheme.successColor;
  Color get _amberWarn => AppTheme.warningColor;
  Color get _roseDanger => AppTheme.dangerColor;

  bool get _isDark => AppTheme.isDark(context);
  Color get _cardBg => AppTheme.cardBg(context);
  Color get _scaffoldBg => AppTheme.scaffoldBg(context);
  Color get _subtleBg => AppTheme.subtleBg(context);
  Color get _borderColor => AppTheme.borderColor(context);
  Color get _textMain => AppTheme.textMain(context);
  Color get _textSub => AppTheme.textSub(context);

  @override
  void initState() {
    super.initState();
    controller = Get.put(ExamMonitorController(examId: widget.examId));
  }

  @override
  void dispose() {
    Get.delete<ExamMonitorController>();
    super.dispose();
  }

  bool get _canViewAnyClassQuestionStats {
    if (controller.isAdmin) return true;
    return controller.monitoredClasses.any(
      (c) => controller.hasAcademicRights(c.id ?? ''),
    );
  }

  void _openQuestionStatisticsScreen(
    BuildContext context, {
    String? activeClassId,
  }) {
    AppRoutes.pushGlobalScreen(
      child: ExamQuestionStatisticScreen(
        controller: controller,
        initialClassId: activeClassId,
      ),
    );
  }

  Future<void> _runReportExport({
    required bool isPdf,
    required bool exportAll,
    required String activeClassId,
  }) async {
    if (_isExportingReport.value) return;
    _isExportingReport.value = true;
    _isExportingPdf.value = isPdf;
    _exportStatusMessage.value = isPdf ? AppHelper.translate('compiling_exam_pdf_vector_status') : AppHelper.translate('compiling_exam_excel_modern_status');

    try {
      await _ExamMonitorReportExporter.exportReport(
        context: context,
        controller: controller,
        isPdf: isPdf,
        exportAll: exportAll,
        specificClassId: activeClassId,
        onProgress: (msg) {
          if (mounted) _exportStatusMessage.value = msg;
        },
      );
    } finally {
      if (mounted) {
        _isExportingReport.value = false;
        _isExportingPdf.value = false;
        _exportStatusMessage.value = '';
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Scaffold(body: Center(child: LoadingAnimationWidget()));
      }
      if (controller.errorMessage.value.isNotEmpty) {
        return _buildErrorState(context, controller.errorMessage.value);
      }

      final exam = controller.exam.value!;

      return DefaultTabController(
        length: controller.monitoredClasses.length,
        child: Scaffold(
          backgroundColor: _scaffoldBg,
          appBar: _buildCompactModernAppBar(context, exam),
          body: Stack(
            children: [
              TabBarView(
                physics: const NeverScrollableScrollPhysics(),
                children: controller.monitoredClasses
                    .map(
                      (c) => _ClassMonitorTab(
                        classId: c.id ?? '',
                        className: c.name ?? AppHelper.translate('classroom'),
                        controller: controller,
                        onOpenQuestionStats: () => _openQuestionStatisticsScreen(
                          context,
                          activeClassId: c.id ?? '',
                        ),
                        onOpenStaffInfo: () => _showClassStaffInfo(
                          context,
                          controller,
                          c.id ?? '',
                        ),
                      ),
                    )
                    .toList(),
              ),

              // Isolated Export Loading Overlay
              Obx(() {
                if (!_isExportingReport.value) return const SizedBox.shrink();
                final isPdf = _isExportingPdf.value;
                final msg = _exportStatusMessage.value;
                final accent = isPdf ? _brandBlue : _ongoingGreen;

                return Positioned.fill(
                  child: Container(
                    color: Colors.black.withOpacity(0.38),
                    alignment: Alignment.center,
                    child: Container(
                      width: 270,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 18,
                      ),
                      decoration: BoxDecoration(
                        color: _cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _borderColor, width: 0.8),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: accent.withOpacity(0.10),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const SizedBox(
                              width: 22,
                              height: 22,
                              child: LoadingAnimationWidget(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                isPdf ? Remix.printer_line : Remix.file_excel_2_line,
                                size: 14.5,
                                color: accent,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  isPdf
                                      ? AppHelper.translate(
                                          'preparing_vector_pdf',
                                        )
                                      : AppHelper.translate(
                                          'preparing_modern_excel',
                                        ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: _textMain,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            msg.isNotEmpty ? msg : AppHelper.translate('please_wait_a_moment'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: _textSub,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      );
    });
  }

  // ── COMPACT FUTURISTIC FLAT APPBAR ────────────────────────────────────────
  PreferredSizeWidget _buildCompactModernAppBar(
    BuildContext context,
    OnlineExamModel exam,
  ) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final hasToken = exam.startToken != null && exam.startToken!.trim().isNotEmpty;

    return AppBar(
      backgroundColor: _cardBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 0,
      toolbarHeight: 52,
      leading: IconButton(
        icon: Icon(Remix.arrow_left_line, color: _textMain, size: 19),
        onPressed: () => Navigator.pop(context),
      ),
      title: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    AppHelper.translate("live_monitor"),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: _textMain,
                      letterSpacing: -0.15,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _buildLiveBadge(),
              ],
            ),
            const SizedBox(height: 1),
            Text(
              exam.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: _textSub,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      actions: [
        // 0. Quick Token Pill on Desktop / Icon on Mobile
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: isDesktop && hasToken
              ? Center(
                  child: InkWell(
                    onTap: () => TokenDialog.show(context, exam, controller),
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: _subtleBg,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: _borderColor, width: 0.8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.key, size: 13.5, color: _textSub),
                          const SizedBox(width: 5),
                          Text(
                            exam.startToken!,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _textMain,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : Center(
                  child: _buildMinimalistIconAction(
                    icon: Icons.key,
                    tooltip: AppHelper.translate("show_exam_token"),
                    color: _textMain,
                    bgColor: _subtleBg,
                    borderColor: _borderColor,
                    onTap: () => TokenDialog.show(context, exam, controller),
                  ),
                ),
        ),

        // 1. Question Statistics Button
        if (_canViewAnyClassQuestionStats)
          Builder(
            builder: (btnCtx) {
              void handleOpenStats() {
                final tabController = DefaultTabController.maybeOf(btnCtx);
                final activeClassId = controller.monitoredClasses.isNotEmpty ? controller.monitoredClasses[tabController?.index ?? 0].id ?? '' : '';
                _openQuestionStatisticsScreen(
                  context,
                  activeClassId: activeClassId,
                );
              }

              if (isDesktop) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Center(
                    child: InkWell(
                      onTap: handleOpenStats,
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        height: 32,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: _subtleBg,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: _borderColor, width: 0.8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Remix.bar_chart_2_line,
                              size: 13.5,
                              color: _textSub,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              AppHelper.translate('question_statistics'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: _textMain,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }

              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Center(
                  child: _buildMinimalistIconAction(
                    icon: Remix.bar_chart_2_line,
                    tooltip: AppHelper.translate('exam_question_item_analysis'),
                    color: _textMain,
                    bgColor: _subtleBg,
                    borderColor: _borderColor,
                    onTap: handleOpenStats,
                  ),
                ),
              );
            },
          ),

        // 2. Print PDF / Export Excel Button
        Builder(
          builder: (btnCtx) {
            void handleOpenExport() {
              if (_isExportingReport.value) return;
              final tabController = DefaultTabController.maybeOf(btnCtx);
              final activeClassId = controller.monitoredClasses.isNotEmpty ? controller.monitoredClasses[tabController?.index ?? 0].id ?? '' : '';
              _showExportAndPrintBottomSheet(context, activeClassId);
            }

            if (isDesktop) {
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Center(
                  child: InkWell(
                    onTap: handleOpenExport,
                    borderRadius: BorderRadius.circular(7),
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: _brandBlue.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: _brandBlue.withOpacity(0.4),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Remix.download_2_line,
                            size: 13.5,
                            color: _brandBlue,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            AppHelper.translate('pdf_or_excel'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _brandBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Center(
                child: _buildMinimalistIconAction(
                  icon: Remix.download_2_line,
                  tooltip: AppHelper.translate(
                    'print_vector_pdf_or_export_excel',
                  ),
                  color: _brandBlue,
                  bgColor: _brandBlue.withOpacity(0.08),
                  borderColor: _brandBlue.withOpacity(0.35),
                  onTap: handleOpenExport,
                ),
              ),
            );
          },
        ),

        // 3. More Popup Menu
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Center(
            child: Builder(
              builder: (builderContext) {
                return PopupMenuButton<String>(
                  tooltip: AppHelper.translate("manage_exam"),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: _borderColor, width: 0.8),
                  ),
                  color: _cardBg,
                  elevation: 3,
                  offset: const Offset(0, 38),
                  child: Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _subtleBg,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: _borderColor, width: 0.8),
                    ),
                    child: Icon(
                      EvaIcons.moreVerticalOutline,
                      size: 15.5,
                      color: _textMain,
                    ),
                  ),
                  onSelected: (val) {
                    final tabController = DefaultTabController.maybeOf(builderContext);
                    final activeClassId = controller.monitoredClasses.isNotEmpty ? controller.monitoredClasses[tabController?.index ?? 0].id ?? '' : '';

                    if (val == 'question_stats') {
                      _openQuestionStatisticsScreen(
                        context,
                        activeClassId: activeClassId,
                      );
                    } else if (val == 'export') {
                      _showExportAndPrintBottomSheet(context, activeClassId);
                    } else if (val == 'resync') {
                      _showBulkResyncConfirmation(context, activeClassId);
                    } else if (val == 'staff_info') {
                      _showClassStaffInfo(context, controller, activeClassId);
                    }
                  },
                  itemBuilder: (ctx) {
                    final tabController = DefaultTabController.maybeOf(builderContext);
                    final activeClassId = controller.monitoredClasses.isNotEmpty ? controller.monitoredClasses[tabController?.index ?? 0].id ?? '' : '';

                    return [
                      PopupMenuItem(
                        value: 'staff_info',
                        height: 36,
                        child: Row(
                          children: [
                            Icon(
                              EvaIcons.peopleOutline,
                              size: 14.5,
                              color: _textSub,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              AppHelper.translate("class_staff_info"),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w400,
                                color: _textMain,
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuDivider(height: 1, color: _borderColor),
                      PopupMenuItem(
                        value: 'export',
                        height: 36,
                        child: Row(
                          children: [
                            Icon(
                              Remix.printer_line,
                              size: 14.5,
                              color: _brandBlue,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              AppHelper.translate(
                                'print_vector_pdf_or_export_excel',
                              ),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: _textMain,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (controller.hasAcademicRights(activeClassId)) ...[
                        PopupMenuDivider(height: 1, color: _borderColor),
                        PopupMenuItem(
                          value: 'question_stats',
                          height: 36,
                          child: Row(
                            children: [
                              Icon(
                                EvaIcons.pieChartOutline,
                                size: 14.5,
                                color: _ongoingGreen,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AppHelper.translate(
                                  'exam_question_item_analysis',
                                ),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: _ongoingGreen,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuDivider(height: 1, color: _borderColor),
                        PopupMenuItem(
                          value: 'resync',
                          height: 36,
                          child: Row(
                            children: [
                              Icon(
                                EvaIcons.syncOutline,
                                size: 14.5,
                                color: _amberWarn,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AppHelper.translate("resync_class_scores"),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: _amberWarn,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ];
                  },
                );
              },
            ),
          ),
        ),
      ],
      bottom: controller.monitoredClasses.length > 1
          ? PreferredSize(
              preferredSize: const Size.fromHeight(38),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: _cardBg,
                  border: Border(
                    top: BorderSide(color: _borderColor.withOpacity(0.5), width: 0.5),
                    bottom: BorderSide(color: _borderColor, width: 0.8),
                  ),
                ),
                child: TabBar(
                  isScrollable: true,
                  dividerColor: Colors.transparent,
                  tabAlignment: TabAlignment.start,
                  indicatorSize: TabBarIndicatorSize.label,
                  indicatorWeight: 2.0,
                  indicatorColor: _brandBlue,
                  labelColor: _brandBlue,
                  unselectedLabelColor: _textSub,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 11.5,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontWeight: FontWeight.w400,
                    fontSize: 11.5,
                  ),
                  tabs: controller.monitoredClasses.map((c) => Tab(height: 36, text: c.name)).toList(),
                ),
              ),
            )
          : PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 0.8, color: _borderColor),
            ),
    );
  }

  Widget _buildMinimalistIconAction({
    required IconData icon,
    required String tooltip,
    required Color color,
    required Color bgColor,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: borderColor, width: 0.8),
          ),
          child: Icon(icon, size: 15, color: color),
        ),
      ),
    );
  }

  Widget _buildLiveBadge() {
    final badge = AppTheme.softBadge(context, AppStatusTone.success);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: badge.bg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: badge.border, width: 0.6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 4.5,
            height: 4.5,
            decoration: BoxDecoration(
              color: badge.dot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            AppHelper.translate("live"),
            style: TextStyle(
              color: badge.text,
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String msg) {
    return Scaffold(
      appBar: AppBar(elevation: 0, backgroundColor: Colors.transparent),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              EvaIcons.alertCircleOutline,
              size: 40,
              color: _roseDanger.withOpacity(0.6),
            ),
            const SizedBox(height: 12),
            Text(
              msg,
              style: TextStyle(
                color: _textMain,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── EXPORT & PRINT BOTTOM SHEET ───────────────────────────────────────────
  void _showExportAndPrintBottomSheet(
    BuildContext context,
    String activeClassId,
  ) {
    final ValueNotifier<bool> exportAllNotifier = ValueNotifier<bool>(controller.monitoredClasses.length > 1);
    final activeClassObj = controller.monitoredClasses.firstWhereOrNull(
      (c) => c.id == activeClassId,
    );
    final String activeClassName = activeClassObj?.name ?? AppHelper.translate('active_class');

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (sheetCtx) {
        return ValueListenableBuilder<bool>(
          valueListenable: exportAllNotifier,
          builder: (ctx, exportAllClasses, _) {
            return Container(
              constraints: const BoxConstraints(maxWidth: 460),
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                border: Border.all(color: _borderColor, width: 0.8),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 32,
                        height: 3.5,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: _borderColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppHelper.translate(
                                  'print_vector_pdf_and_export_excel_title',
                                ),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: _textMain,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppHelper.translate(
                                  'exam_export_modal_subtitle',
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _textSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () => Navigator.pop(sheetCtx),
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Remix.close_line,
                              size: 18,
                              color: _textSub,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (controller.monitoredClasses.length > 1) ...[
                      const SizedBox(height: 12),
                      Text(
                        AppHelper.translate('report_class_scope'),
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: _textSub,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: _buildScopePill(
                              label: '${AppHelper.translate('active_class')} ($activeClassName)',
                              selected: !exportAllClasses,
                              onTap: () => exportAllNotifier.value = false,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildScopePill(
                              label: '${AppHelper.translate('all_classes')} (${controller.monitoredClasses.length} ${AppHelper.translate('classroom')})',
                              selected: exportAllClasses,
                              onTap: () => exportAllNotifier.value = true,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Divider(height: 1, thickness: 0.6, color: _borderColor),
                    const SizedBox(height: 12),
                    _buildExportOptionTile(
                      icon: Remix.printer_line,
                      color: _brandBlue,
                      title: AppHelper.translate(
                        'print_download_vector_pdf_report',
                      ),
                      subtitle: AppHelper.translate('exam_pdf_option_subtitle'),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _runReportExport(
                          isPdf: true,
                          exportAll: exportAllClasses,
                          activeClassId: activeClassId,
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    _buildExportOptionTile(
                      icon: Remix.file_excel_2_line,
                      color: _ongoingGreen,
                      title: AppHelper.translate(
                        'export_modern_excel_spreadsheet',
                      ),
                      subtitle: AppHelper.translate(
                        'exam_excel_option_subtitle',
                      ),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        _runReportExport(
                          isPdf: false,
                          exportAll: exportAllClasses,
                          activeClassId: activeClassId,
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildScopePill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? _brandBlue.withOpacity(0.08) : _subtleBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? _brandBlue : _borderColor,
            width: selected ? 1.0 : 0.7,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? _brandBlue : _textSub,
          ),
        ),
      ),
    );
  }

  Widget _buildExportOptionTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: _subtleBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor, width: 0.7),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 17),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _textMain,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: _textSub,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Remix.arrow_right_s_line, size: 16, color: _textSub),
          ],
        ),
      ),
    );
  }

  // ── BULK RESYNC DIALOG ────────────────────────────────────────────────────
  void _showBulkResyncConfirmation(BuildContext parentContext, String classId) {
    showDialog(
      context: parentContext,
      builder: (dialogContext) => Dialog(
        constraints: const BoxConstraints(maxWidth: 400),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: _borderColor, width: 0.8),
        ),
        backgroundColor: _cardBg,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: _amberWarn.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      EvaIcons.syncOutline,
                      color: _amberWarn,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      AppHelper.translate("resync_class_scores"),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _textMain,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                AppHelper.translate("resync_confirmation_desc"),
                style: TextStyle(
                  height: 1.4,
                  fontSize: 12,
                  color: _textSub,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text(
                      AppHelper.translate("cancel"),
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 11.5,
                        color: _textSub,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _amberWarn,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      controller.bulkResyncClassScores(
                        parentContext,
                        classId,
                      );
                    },
                    child: Text(
                      AppHelper.translate("resync_now"),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 11.5,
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
  }

  // ── BOTTOM SHEET: CLASS STAFF INFO ────────────────────────────────────────
  void _showClassStaffInfo(
    BuildContext context,
    ExamMonitorController controller,
    String classId,
  ) {
    final exam = controller.exam.value;
    if (exam == null) return;

    final teacherIds = (exam.classTeachers[classId]?.isNotEmpty ?? false) ? exam.classTeachers[classId]! : exam.teacherIds;
    final proctorIds = (exam.classProctors[classId]?.isNotEmpty ?? false) ? exam.classProctors[classId]! : exam.proctorIds;
    final pengawasIds = (exam.classPengawas[classId]?.isNotEmpty ?? false) ? exam.classPengawas[classId]! : exam.pengawasIds;

    final List<String> allStaffIds = {
      ...teacherIds,
      ...proctorIds,
      ...pengawasIds,
    }.toList();

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (sheetContext) {
        return Container(
          constraints: BoxConstraints(
            maxWidth: 460,
            maxHeight: MediaQuery.of(context).size.height * 0.78,
          ),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            border: Border.all(color: _borderColor, width: 0.8),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 32,
                    height: 3.5,
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: _borderColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: _brandBlue.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          EvaIcons.peopleOutline,
                          color: _brandBlue,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate("class_staff_info"),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: _textMain,
                              ),
                            ),
                            Text(
                              AppHelper.translate("staff_list_in_class"),
                              style: TextStyle(
                                color: _textSub,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(sheetContext),
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Remix.close_line,
                            size: 18,
                            color: _textSub,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Divider(height: 1, thickness: 0.6, color: _borderColor),
                Flexible(
                  child: FutureBuilder<List<UserModel>>(
                    future: UserService.getUserByListId(allStaffIds),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const SizedBox(
                          height: 160,
                          child: LoadingAnimationWidget(height: 22),
                        );
                      }

                      final staffList = snapshot.data ?? [];
                      final Map<String, UserModel> staffMap = {
                        for (var staff in staffList)
                          if (staff.id != null) staff.id!: staff,
                      };

                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildStaffGroupList(
                              AppHelper.translate("subject_teacher"),
                              teacherIds,
                              EvaIcons.bookOpenOutline,
                              _brandBlue,
                              staffMap,
                            ),
                            const SizedBox(height: 10),
                            _buildStaffGroupList(
                              AppHelper.translate("technical_proctor"),
                              proctorIds,
                              EvaIcons.monitorOutline,
                              _ongoingGreen,
                              staffMap,
                            ),
                            const SizedBox(height: 10),
                            _buildStaffGroupList(
                              AppHelper.translate("room_supervisor"),
                              pengawasIds,
                              EvaIcons.eyeOutline,
                              AppTheme.purple,
                              staffMap,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStaffGroupList(
    String title,
    List<String> ids,
    IconData icon,
    Color accentColor,
    Map<String, UserModel> staffMap,
  ) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: _subtleBg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: _borderColor, width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 11.5,
                    color: _textMain,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _borderColor, width: 0.5),
                ),
                child: Text(
                  '${ids.length} ${AppHelper.translate('staff_count_unit')}',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: _textSub,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (ids.isEmpty)
            Text(
              AppHelper.translate("no_staff_assigned"),
              style: TextStyle(
                fontSize: 11,
                color: _textSub,
              ),
            )
          else
            ...ids.map((id) {
              final name = staffMap[id]?.name ?? AppHelper.translate("unknown_staff", args: [id]);
              return Padding(
                padding: const EdgeInsets.only(top: 3.5),
                child: Row(
                  children: [
                    Container(
                      width: 4.5,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        name,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: _textMain,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

// =============================================================================
// CATCHY, MODERN MINIMALIST & COMPACT CLASS MONITOR TAB
// =============================================================================

class _ClassMonitorTab extends StatefulWidget {
  final String classId;
  final String className;
  final ExamMonitorController controller;
  final VoidCallback onOpenQuestionStats;
  final VoidCallback onOpenStaffInfo;

  const _ClassMonitorTab({
    required this.classId,
    required this.className,
    required this.controller,
    required this.onOpenQuestionStats,
    required this.onOpenStaffInfo,
  });

  @override
  State<_ClassMonitorTab> createState() => _ClassMonitorTabState();
}

class _ExamClassLiveCache {
  static final Map<String, List<UserModel>> studentsByClass = {};
  static final Map<String, List<ExamResultModel>> resultsByClass = {};
}

class _ClassMonitorTabState extends State<_ClassMonitorTab> with AutomaticKeepAliveClientMixin {
  late Future<List<UserModel>> _studentsFuture;
  late Stream<List<ExamResultModel>> _resultsStream;
  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<String> _searchQueryNotifier = ValueNotifier<String>('');
  Timer? _searchDebounce;
  // 'name', 'score', 'progress', 'flags'
  final ValueNotifier<String> _sortModeNotifier = ValueNotifier<String>('name');

  String get classId => widget.classId;
  ExamMonitorController get controller => widget.controller;
  VoidCallback get onOpenQuestionStats => widget.onOpenQuestionStats;

  Color get _brandBlue => AppTheme.primary(context);
  Color get _ongoingGreen => AppTheme.successColor;
  Color get _amberWarn => AppTheme.warningColor;
  Color get _roseDanger => AppTheme.dangerColor;
  Color get _slateNeutral => AppTheme.neutralColor;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _studentsFuture = controller.getStudentsForClass(classId).then((list) {
      _ExamClassLiveCache.studentsByClass[classId] = list;
      return list;
    });
    _resultsStream = controller.streamClassExamResults(classId);
  }

  @override
  void didUpdateWidget(covariant _ClassMonitorTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.classId != widget.classId) {
      _studentsFuture = controller.getStudentsForClass(classId).then((list) {
        _ExamClassLiveCache.studentsByClass[classId] = list;
        return list;
      });
      _resultsStream = controller.streamClassExamResults(classId);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchQueryNotifier.dispose();
    _sortModeNotifier.dispose();
    super.dispose();
  }

  bool _matchesFilter(String activeFilter, ExamResultModel? liveData) {
    final norm = activeFilter.trim().toLowerCase();
    if (norm.isEmpty || norm == 'total' || norm == AppHelper.translate('total').trim().toLowerCase()) {
      return true;
    }
    if (norm == 'working' || norm == AppHelper.translate('working').trim().toLowerCase()) {
      return liveData != null && liveData.status == ExamResultStatus.working && !liveData.isPaused;
    }
    if (norm == 'submitted' || norm == AppHelper.translate('submitted').trim().toLowerCase()) {
      return liveData != null && (liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted);
    }
    if (norm == 'pending' || norm == AppHelper.translate('pending').trim().toLowerCase()) {
      return liveData == null || liveData.status == ExamResultStatus.pending;
    }
    if (norm == 'issues' || norm == AppHelper.translate('issues').trim().toLowerCase()) {
      return liveData != null && (liveData.isPaused || liveData.status == ExamResultStatus.paused || liveData.status == ExamResultStatus.disconnected || liveData.status == ExamResultStatus.suspended);
    }
    return true;
  }

  bool _isFilterKeySelected(String activeFilter, String key) {
    final norm = activeFilter.trim().toLowerCase();
    if (key == 'total') {
      return norm.isEmpty || norm == 'total' || norm == AppHelper.translate('total').trim().toLowerCase();
    }
    return norm == key || norm == AppHelper.translate(key).trim().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = AppTheme.isDark(context);
    final cardBg = AppTheme.cardBg(context);
    final subtleBg = AppTheme.subtleBg(context);
    final borderColor = AppTheme.borderColor(context);
    final textMain = AppTheme.textMain(context);
    final textSub = AppTheme.textSub(context);

    final bool hasAcadRights = controller.isAdmin || controller.hasAcademicRights(classId);
    final exam = controller.exam.value;
    final sched = exam?.classSchedules[classId];
    final bannerColors = _monitorSoftPair(classId);
    final bannerWatermark = _getMonitorWatermark(classId);

    String scheduleWindow = AppHelper.translate("not_set");
    String scheduleState = 'ONGOING';
    if (sched != null) {
      final now = controller.trueTimeNowUtc;
      if (now.isBefore(sched.start)) {
        scheduleState = 'UPCOMING';
      } else if (now.isAfter(sched.end)) {
        scheduleState = 'FINISHED';
      }
      final startSchool = AppService.toSchoolTime(sched.start);
      final endSchool = AppService.toSchoolTime(sched.end);
      final sameDay = startSchool.year == endSchool.year && startSchool.month == endSchool.month && startSchool.day == endSchool.day;
      scheduleWindow = sameDay ? '${DateFormat('dd MMM yyyy').format(startSchool)} • ${DateFormat('HH:mm').format(startSchool)} - ${DateFormat('HH:mm').format(endSchool)}' : '${DateFormat('dd MMM HH:mm').format(startSchool)} - ${DateFormat('dd MMM HH:mm').format(endSchool)}';
    }

    return FutureBuilder<List<UserModel>>(
      future: _studentsFuture,
      initialData: _ExamClassLiveCache.studentsByClass[classId],
      builder: (context, userSnapshot) {
        final cachedStudents = _ExamClassLiveCache.studentsByClass[classId];
        if (userSnapshot.connectionState == ConnectionState.waiting && !userSnapshot.hasData && cachedStudents == null) {
          return const Center(child: LoadingAnimationWidget());
        }
        final students = userSnapshot.data ?? cachedStudents ?? [];
        if (students.isNotEmpty) {
          _ExamClassLiveCache.studentsByClass[classId] = students;
        }
        if (students.isEmpty) return _buildEmptyState(context);

        return StreamBuilder<List<ExamResultModel>>(
          stream: _resultsStream,
          initialData: _ExamClassLiveCache.resultsByClass[classId],
          builder: (context, resultSnapshot) {
            final liveResults = resultSnapshot.data ?? _ExamClassLiveCache.resultsByClass[classId] ?? [];
            if (resultSnapshot.hasData) {
              _ExamClassLiveCache.resultsByClass[classId] = liveResults;
            }
            final resultByStudentMap = {
              for (var result in liveResults) result.studentId: result,
            };

            final int total = students.length;
            int submitted = 0, working = 0, pending = 0, issues = 0;
            int totalFlags = 0;
            double sumSubmittedScore = 0.0;

            for (var student in students) {
              final liveData = resultByStudentMap[student.id];
              if (liveData == null) {
                pending++;
              } else {
                totalFlags += liveData.suspiciousAttempts + liveData.aiSuspiciousAttempts + liveData.violationLogs.length;
                if (liveData.isPaused || liveData.status == ExamResultStatus.paused || liveData.status == ExamResultStatus.disconnected || liveData.status == ExamResultStatus.suspended) {
                  issues++;
                } else if (liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted) {
                  submitted++;
                  sumSubmittedScore += liveData.markPercentage;
                } else if (liveData.status == ExamResultStatus.working) {
                  working++;
                } else {
                  pending++;
                }
              }
            }

            final double classCompletionRatio = total > 0 ? (submitted / total).clamp(0.0, 1.0) : 0.0;
            final int classCompletionPercent = (classCompletionRatio * 100).round();
            final double avgSubmittedScore = submitted > 0 ? (sumSubmittedScore / submitted) : 0.0;

            return Obx(() {
              final activeFilter = controller.selectedFilter.value;

              return ValueListenableBuilder<String>(
                valueListenable: _searchQueryNotifier,
                builder: (context, searchQuery, _) {
                  return ValueListenableBuilder<String>(
                    valueListenable: _sortModeNotifier,
                    builder: (context, sortMode, _) {
                      final String cleanQuery = searchQuery.trim().toLowerCase();

                      final filteredStudents = students.where((student) {
                        final liveData = resultByStudentMap[student.id];
                        if (!_matchesFilter(activeFilter, liveData)) {
                          return false;
                        }
                        if (cleanQuery.isNotEmpty) {
                          final name = (student.name ?? '').toLowerCase();
                          final regId = (student.regId ?? '').toLowerCase();
                          if (!name.contains(cleanQuery) && !regId.contains(cleanQuery)) {
                            return false;
                          }
                        }
                        return true;
                      }).toList();

                      // Sort filtered students
                      filteredStudents.sort((a, b) {
                        final ra = resultByStudentMap[a.id];
                        final rb = resultByStudentMap[b.id];
                        if (sortMode == 'score') {
                          final sa = ra?.markPercentage ?? -1.0;
                          final sb = rb?.markPercentage ?? -1.0;
                          final cmp = sb.compareTo(sa);
                          if (cmp != 0) return cmp;
                        } else if (sortMode == 'progress') {
                          final pa = ra?.answeredCount ?? -1;
                          final pb = rb?.answeredCount ?? -1;
                          final cmp = pb.compareTo(pa);
                          if (cmp != 0) return cmp;
                        } else if (sortMode == 'flags') {
                          final fa = (ra?.suspiciousAttempts ?? 0) + (ra?.aiSuspiciousAttempts ?? 0) + (ra?.violationLogs.length ?? 0);
                          final fb = (rb?.suspiciousAttempts ?? 0) + (rb?.aiSuspiciousAttempts ?? 0) + (rb?.violationLogs.length ?? 0);
                          final cmp = fb.compareTo(fa);
                          if (cmp != 0) return cmp;
                        }
                        return (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
                      });

                      final bool isFilterActive = !_isFilterKeySelected(activeFilter, 'total');

                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 960),
                          child: CustomScrollView(
                            physics: const BouncingScrollPhysics(),
                            slivers: [
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      // 1. GOOGLE CLASSROOM FUTURISTIC FLAT TELEMETRY BANNER + MULTI-SEGMENT PROGRESS BAR
                                      _buildCatchyClassTelemetryCard(
                                        bannerColors: bannerColors,
                                        bannerWatermark: bannerWatermark,
                                        scheduleWindow: scheduleWindow,
                                        scheduleState: scheduleState,
                                        total: total,
                                        submitted: submitted,
                                        working: working,
                                        pending: pending,
                                        issues: issues,
                                        totalFlags: totalFlags,
                                        avgScore: avgSubmittedScore,
                                        completionPercent: classCompletionPercent,
                                        hasAcadRights: hasAcadRights,
                                        isDark: isDark,
                                        cardBg: cardBg,
                                        subtleBg: subtleBg,
                                        borderColor: borderColor,
                                        textMain: textMain,
                                        textSub: textSub,
                                      ),
                                      const SizedBox(height: 10),

                                      // 2. ARCHITECTURAL FLAT 5-STATUS INTERACTIVE FILTER STRIP
                                      _buildCompactStatusFilterRow(
                                        activeFilter: activeFilter,
                                        total: total,
                                        working: working,
                                        submitted: submitted,
                                        pending: pending,
                                        issues: issues,
                                        isDark: isDark,
                                        cardBg: cardBg,
                                        subtleBg: subtleBg,
                                        borderColor: borderColor,
                                        textMain: textMain,
                                        textSub: textSub,
                                      ),
                                      const SizedBox(height: 10),

                                      // 3. COMPACT SEARCH BAR + SORT PILLS + CLEAR FILTER
                                      _buildSearchAndSortToolbar(
                                        cleanQuery: cleanQuery,
                                        sortMode: sortMode,
                                        isFilterActive: isFilterActive,
                                        filteredCount: filteredStudents.length,
                                        totalCount: total,
                                        cardBg: cardBg,
                                        subtleBg: subtleBg,
                                        borderColor: borderColor,
                                        textMain: textMain,
                                        textSub: textSub,
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // 4. RESPONSIVE STUDENT CARDS (2-Column Paired Rows on Desktop, 1-Column on Mobile)
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                sliver: filteredStudents.isEmpty
                                    ? SliverToBoxAdapter(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 36,
                                            horizontal: 20,
                                          ),
                                          decoration: BoxDecoration(
                                            color: cardBg,
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(
                                              color: borderColor,
                                              width: 0.8,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            AppHelper.translate("empty_data"),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: textSub,
                                            ),
                                          ),
                                        ),
                                      )
                                    : SliverList(
                                        delegate: SliverChildBuilderDelegate(
                                          (context, index) {
                                            final student = filteredStudents[index];
                                            return RepaintBoundary(
                                              key: ValueKey('monitor_student_${student.id}'),
                                              child: Padding(
                                                padding: const EdgeInsets.only(bottom: 9),
                                                child: StudentMonitorCard(
                                                  student: student,
                                                  liveData: resultByStudentMap[student.id],
                                                  controller: controller,
                                                  classId: classId,
                                                ),
                                              ),
                                            );
                                          },
                                          childCount: filteredStudents.length,
                                          addAutomaticKeepAlives: false,
                                          addRepaintBoundaries: false,
                                        ),
                                      ),
                              ),
                              const SliverPadding(
                                padding: EdgeInsets.only(bottom: 36),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            });
          },
        );
      },
    );
  }

  // ── 1. GOOGLE CLASSROOM FUTURISTIC FLAT TELEMETRY CARD ────────────────────
  Widget _buildCatchyClassTelemetryCard({
    required List<Color> bannerColors,
    required IconData bannerWatermark,
    required String scheduleWindow,
    required String scheduleState,
    required int total,
    required int submitted,
    required int working,
    required int pending,
    required int issues,
    required int totalFlags,
    required double avgScore,
    required int completionPercent,
    required bool hasAcadRights,
    required bool isDark,
    required Color cardBg,
    required Color subtleBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: bannerColors.first.withOpacity(isDark ? 0.28 : 0.18),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: bannerColors.first.withOpacity(isDark ? 0.10 : 0.06),
            blurRadius: 16,
            spreadRadius: -4,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14.2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Soft Colorful Futuristic Telemetry Header
            Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          bannerColors.first.withOpacity(isDark ? 0.18 : 0.09),
                          bannerColors.last.withOpacity(isDark ? 0.08 : 0.04),
                          Colors.transparent,
                        ],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 14,
                  bottom: -4,
                  child: Icon(
                    bannerWatermark,
                    size: 56,
                    color: bannerColors.first.withOpacity(isDark ? 0.10 : 0.06),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 13, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bannerColors.first.withOpacity(isDark ? 0.22 : 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: bannerColors.first.withOpacity(0.28),
                                      width: 0.7,
                                    ),
                                  ),
                                  child: Text(
                                    widget.className,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: bannerColors.first,
                                    ),
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Remix.calendar_event_line,
                                      size: 12,
                                      color: textSub,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        scheduleWindow,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: textSub,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  AppHelper.translate(
                                    "class_completion_overview",
                                  ),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: textMain,
                                  ),
                                ),
                                Text(
                                  '• ${AppHelper.translate("students_completed_ratio", args: [submitted.toString(), total.toString()])}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: textSub,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: bannerColors.first.withOpacity(isDark ? 0.22 : 0.11),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: bannerColors.first.withOpacity(0.30),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          '$completionPercent%',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: bannerColors.first,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Bottom Clean Neutral Telemetry Bar + Multi-Segment Progress Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Multi-Segment Live Distribution Bar (Submitted / Working / Issues / Pending)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 6.5,
                      child: total <= 0
                          ? Container(color: subtleBg)
                          : Row(
                              children: [
                                if (submitted > 0)
                                  Expanded(
                                    flex: submitted,
                                    child: Container(color: _ongoingGreen),
                                  ),
                                if (working > 0)
                                  Expanded(
                                    flex: working,
                                    child: Container(color: _brandBlue),
                                  ),
                                if (issues > 0)
                                  Expanded(
                                    flex: issues,
                                    child: Container(color: _roseDanger),
                                  ),
                                if (pending > 0)
                                  Expanded(
                                    flex: pending,
                                    child: Container(
                                      color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Compact Telemetry Metadata & Action Strip (Wrap prevents mobile overflow)
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _buildMiniTelemetryChip(
                            icon: Remix.bar_chart_box_line,
                            label: '${AppHelper.translate("average")}: ${avgScore.toStringAsFixed(1)}%',
                            textSub: textSub,
                          ),
                          _buildMiniTelemetryChip(
                            icon: Remix.shield_keyhole_line,
                            label: '${AppHelper.translate("violations")}: $totalFlags',
                            textSub: totalFlags > 0 ? _roseDanger : textSub,
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          InkWell(
                            onTap: widget.onOpenStaffInfo,
                            borderRadius: BorderRadius.circular(5),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    EvaIcons.peopleOutline,
                                    size: 12.5,
                                    color: textSub,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    AppHelper.translate("class_staff_info"),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: textSub,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (hasAcadRights)
                            InkWell(
                              onTap: onOpenQuestionStats,
                              borderRadius: BorderRadius.circular(5),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Remix.bar_chart_grouped_line,
                                      size: 12.5,
                                      color: _brandBlue,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      AppHelper.translate('question_statistics'),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: _brandBlue,
                                      ),
                                    ),
                                    Icon(
                                      Remix.arrow_right_s_line,
                                      size: 13.5,
                                      color: _brandBlue,
                                    ),
                                  ],
                                ),
                              ),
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
    );
  }

  Widget _buildMiniTelemetryChip({
    required IconData icon,
    required String label,
    required Color textSub,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: textSub),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: textSub,
          ),
        ),
      ],
    );
  }

  // ── 2. ARCHITECTURAL FLAT 5-STATUS INTERACTIVE FILTER ROW ─────────────────
  Widget _buildCompactStatusFilterRow({
    required String activeFilter,
    required int total,
    required int working,
    required int submitted,
    required int pending,
    required int issues,
    required bool isDark,
    required Color cardBg,
    required Color subtleBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final cards = [
      _buildFlatStatusFilterCard(
        label: AppHelper.translate('total'),
        count: total,
        accentColor: const Color(0xFF6366F1),
        isSelected: _isFilterKeySelected(activeFilter, 'total'),
        onTap: () => controller.setFilter('total'),
        cardBg: cardBg,
        subtleBg: subtleBg,
        borderColor: borderColor,
        textMain: textMain,
        textSub: textSub,
      ),
      _buildFlatStatusFilterCard(
        label: AppHelper.translate('working'),
        count: working,
        accentColor: _brandBlue,
        hasLiveDot: working > 0,
        isSelected: _isFilterKeySelected(activeFilter, 'working'),
        onTap: () => controller.setFilter(
          _isFilterKeySelected(activeFilter, 'working') ? 'total' : 'working',
        ),
        cardBg: cardBg,
        subtleBg: subtleBg,
        borderColor: borderColor,
        textMain: textMain,
        textSub: textSub,
      ),
      _buildFlatStatusFilterCard(
        label: AppHelper.translate('submitted'),
        count: submitted,
        accentColor: _ongoingGreen,
        isSelected: _isFilterKeySelected(activeFilter, 'submitted'),
        onTap: () => controller.setFilter(
          _isFilterKeySelected(activeFilter, 'submitted') ? 'total' : 'submitted',
        ),
        cardBg: cardBg,
        subtleBg: subtleBg,
        borderColor: borderColor,
        textMain: textMain,
        textSub: textSub,
      ),
      _buildFlatStatusFilterCard(
        label: AppHelper.translate('pending'),
        count: pending,
        accentColor: _slateNeutral,
        isSelected: _isFilterKeySelected(activeFilter, 'pending'),
        onTap: () => controller.setFilter(
          _isFilterKeySelected(activeFilter, 'pending') ? 'total' : 'pending',
        ),
        cardBg: cardBg,
        subtleBg: subtleBg,
        borderColor: borderColor,
        textMain: textMain,
        textSub: textSub,
      ),
      _buildFlatStatusFilterCard(
        label: AppHelper.translate('issues'),
        count: issues,
        accentColor: _roseDanger,
        hasLiveDot: issues > 0,
        isSelected: _isFilterKeySelected(activeFilter, 'issues'),
        onTap: () => controller.setFilter(
          _isFilterKeySelected(activeFilter, 'issues') ? 'total' : 'issues',
        ),
        cardBg: cardBg,
        subtleBg: subtleBg,
        borderColor: borderColor,
        textMain: textMain,
        textSub: textSub,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 620) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                for (int i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  SizedBox(width: 112, child: cards[i]),
                ],
              ],
            ),
          );
        }

        return Row(
          children: [
            for (int i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: cards[i]),
            ],
          ],
        );
      },
    );
  }

  Widget _buildFlatStatusFilterCard({
    required String label,
    required int count,
    required Color accentColor,
    required bool isSelected,
    required VoidCallback onTap,
    required Color cardBg,
    required Color subtleBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
    bool hasLiveDot = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 11,
          ),
          decoration: BoxDecoration(
            color: isSelected ? accentColor.withOpacity(0.11) : cardBg,
            borderRadius: BorderRadius.circular(12),
            gradient: LinearGradient(
              colors: [
                accentColor.withOpacity(isSelected ? 0.14 : 0.055),
                Colors.transparent,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: isSelected ? accentColor.withOpacity(0.65) : accentColor.withOpacity(0.20),
              width: isSelected ? 1.0 : 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected ? accentColor : textSub,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: textMain,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── 3. COMPACT SEARCH BAR & SORT TOOLBAR ──────────────────────────────────
  Widget _buildSearchAndSortToolbar({
    required String cleanQuery,
    required String sortMode,
    required bool isFilterActive,
    required int filteredCount,
    required int totalCount,
    required Color cardBg,
    required Color subtleBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 36,
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                _searchDebounce?.cancel();
                _searchDebounce = Timer(const Duration(milliseconds: 220), () {
                  if (mounted) _searchQueryNotifier.value = val;
                });
              },
              style: TextStyle(fontSize: 11.5, color: textMain),
              decoration: InputDecoration(
                hintText: AppHelper.translate("search_student_monitor_hint"),
                hintStyle: TextStyle(fontSize: 11.5, color: textSub),
                prefixIcon: Icon(
                  Remix.search_line,
                  size: 14,
                  color: textSub,
                ),
                suffixIcon: cleanQuery.isNotEmpty
                    ? IconButton(
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          _searchController.clear();
                          _searchQueryNotifier.value = '';
                        },
                        icon: Icon(
                          Remix.close_circle_fill,
                          size: 14,
                          color: textSub,
                        ),
                      )
                    : null,
                filled: true,
                fillColor: cardBg,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 0,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: borderColor, width: 0.8),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: _brandBlue, width: 1.0),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Sort Selector Popup
        Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: sortMode != 'name' ? _brandBlue : borderColor,
              width: 0.8,
            ),
          ),
          child: PopupMenuButton<String>(
            offset: const Offset(0, 38),
            color: cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(color: borderColor, width: 0.8),
            ),
            onSelected: (val) => _sortModeNotifier.value = val,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'name',
                height: 32,
                child: Text(
                  AppHelper.translate('student_name'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: sortMode == 'name' ? FontWeight.w600 : FontWeight.w400,
                    color: sortMode == 'name' ? _brandBlue : textMain,
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'score',
                height: 32,
                child: Text(
                  AppHelper.translate('highest_score'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: sortMode == 'score' ? FontWeight.w600 : FontWeight.w400,
                    color: sortMode == 'score' ? _brandBlue : textMain,
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'progress',
                height: 32,
                child: Text(
                  AppHelper.translate('col_answered'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: sortMode == 'progress' ? FontWeight.w600 : FontWeight.w400,
                    color: sortMode == 'progress' ? _brandBlue : textMain,
                  ),
                ),
              ),
              PopupMenuItem(
                value: 'flags',
                height: 32,
                child: Text(
                  AppHelper.translate('violations'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: sortMode == 'flags' ? FontWeight.w600 : FontWeight.w400,
                    color: sortMode == 'flags' ? _brandBlue : textMain,
                  ),
                ),
              ),
            ],
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Remix.filter_3_line,
                  size: 13.5,
                  color: sortMode != 'name' ? _brandBlue : textSub,
                ),
                const SizedBox(width: 4),
                Text(
                  '$filteredCount/$totalCount',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: sortMode != 'name' ? _brandBlue : textSub,
                  ),
                ),
              ],
            ),
          ),
        ),

        if (isFilterActive || cleanQuery.isNotEmpty) ...[
          const SizedBox(width: 6),
          InkWell(
            onTap: () {
              controller.setFilter('total');
              _searchController.clear();
              _searchQueryNotifier.value = '';
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                color: _brandBlue.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _brandBlue.withOpacity(0.35),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Remix.filter_off_line,
                    size: 13.5,
                    color: _brandBlue,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    AppHelper.translate("clear_filter"),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _brandBlue,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            EvaIcons.peopleOutline,
            size: 36,
            color: Theme.of(context).disabledColor.withOpacity(0.45),
          ),
          const SizedBox(height: 10),
          Text(
            AppHelper.translate("no_students_in_class"),
            style: TextStyle(
              color: Theme.of(context).disabledColor,
              fontWeight: FontWeight.w500,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// DATA MODELS & ENGINE UNTUK EXPORT EXCEL MODERN + CETAK PDF VEKTOR EXAM MONITOR
// =============================================================================
class _ExamClassReportBundle {
  final String classId;
  final String className;
  final String scheduleLabel;
  final String teacherNames;
  final String proctorNames;
  final String pengawasNames;
  final List<UserModel> students;
  final Map<String, ExamResultModel> resultByStudentId;

  final int totalStudents;
  final int submittedCount;
  final int passedCount;
  final int failedCount;
  final int workingCount;
  final int issueCount;
  final int pendingCount;
  final int totalFlags;
  final double avgScore;
  final double passRate;

  _ExamClassReportBundle({
    required this.classId,
    required this.className,
    required this.scheduleLabel,
    required this.teacherNames,
    required this.proctorNames,
    required this.pengawasNames,
    required this.students,
    required this.resultByStudentId,
    required this.totalStudents,
    required this.submittedCount,
    required this.passedCount,
    required this.failedCount,
    required this.workingCount,
    required this.issueCount,
    required this.pendingCount,
    required this.totalFlags,
    required this.avgScore,
    required this.passRate,
  });
}

class _ExamQuestionAggregate {
  final int number;
  final String questionId;
  final String questionPreview;
  final double maxMark;
  final int attempts;
  final int correct;
  final int partial;
  final int wrong;
  final int skipped;

  _ExamQuestionAggregate({
    required this.number,
    required this.questionId,
    required this.questionPreview,
    required this.maxMark,
    required this.attempts,
    required this.correct,
    required this.partial,
    required this.wrong,
    required this.skipped,
  });

  double get correctRate => attempts > 0 ? (correct / attempts) * 100.0 : 0.0;
  double get wrongRate => attempts > 0 ? ((wrong + partial) / attempts) * 100.0 : 0.0;
  double get skippedRate => attempts > 0 ? (skipped / attempts) * 100.0 : 0.0;

  String get difficultyLabel {
    if (attempts == 0) return AppHelper.translate('unanswered');
    if (correctRate >= 75.0) return AppHelper.translate('easy');
    if (correctRate >= 45.0) return AppHelper.translate('medium');
    return AppHelper.translate('hard');
  }
}

class _ExamMonitorReportExporter {
  static String _buildUnicodeBar(double percent, {int width = 10}) {
    final clamped = percent.clamp(0.0, 100.0);
    final filled = ((clamped / 100.0) * width).round().clamp(0, width);
    final empty = width - filled;
    return '${'█' * filled}${'░' * empty} ${clamped.toStringAsFixed(1)}%';
  }

  static Future<void> exportReport({
    required BuildContext context,
    required ExamMonitorController controller,
    required bool isPdf,
    required bool exportAll,
    required String specificClassId,
    required void Function(String msg) onProgress,
  }) async {
    final exam = controller.exam.value;
    if (exam == null) return;

    final targetClasses = exportAll ? controller.monitoredClasses.toList() : controller.monitoredClasses.where((c) => c.id == specificClassId).toList();

    if (targetClasses.isEmpty) {
      if (context.mounted) {
        AppSnackbar.warning(
          context,
          AppHelper.translate('no_classes_to_export'),
        );
      }
      return;
    }

    onProgress(AppHelper.translate('loading_exam_staff_list'));
    final Set<String> allStaffIds = {
      ...exam.teacherIds,
      ...exam.proctorIds,
      ...exam.pengawasIds,
    };
    for (final list in exam.classTeachers.values) {
      allStaffIds.addAll(list);
    }
    for (final list in exam.classProctors.values) {
      allStaffIds.addAll(list);
    }
    for (final list in exam.classPengawas.values) {
      allStaffIds.addAll(list);
    }

    Map<String, UserModel> staffMap = {};
    if (allStaffIds.isNotEmpty) {
      try {
        final users = await UserService.getUserByListId(allStaffIds.toList());
        staffMap = {
          for (final u in users)
            if (u.id != null) u.id!: u,
        };
      } catch (_) {}
    }

    String resolveNames(List<String> ids) {
      if (ids.isEmpty) return '-';
      final names = ids.map((id) => staffMap[id]?.name ?? id).where((s) => s.trim().isNotEmpty).toList();
      return names.isEmpty ? '-' : names.join(', ');
    }

    final List<_ExamClassReportBundle> bundles = [];
    final List<ExamResultModel> allCollectedResults = [];

    for (final cls in targetClasses) {
      final String cid = cls.id ?? '';
      final String cname = cls.name ?? AppHelper.translate('classroom');
      onProgress(
        '${AppHelper.translate('fetching_class_participants_and_results')} $cname...',
      );

      final List<UserModel> students = List<UserModel>.from(
        _ExamClassLiveCache.studentsByClass[cid] ?? await controller.getStudentsForClass(cid),
      );
      students.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

      List<ExamResultModel> liveResults = _ExamClassLiveCache.resultsByClass[cid] ?? [];
      if (liveResults.isEmpty) {
        try {
          liveResults = await controller.streamClassExamResults(cid).first.timeout(const Duration(seconds: 6));
        } catch (_) {}
      }

      final Map<String, ExamResultModel> resMap = {
        for (final r in liveResults) r.studentId: r,
      };
      allCollectedResults.addAll(liveResults);

      final tIds = (exam.classTeachers[cid]?.isNotEmpty ?? false) ? exam.classTeachers[cid]! : exam.teacherIds;
      final pIds = (exam.classProctors[cid]?.isNotEmpty ?? false) ? exam.classProctors[cid]! : exam.proctorIds;
      final wIds = (exam.classPengawas[cid]?.isNotEmpty ?? false) ? exam.classPengawas[cid]! : exam.pengawasIds;

      final sched = exam.classSchedules[cid];
      final String schedStr = sched != null ? '${DateFormat('dd MMM yyyy, HH:mm').format(AppService.toSchoolTime(sched.start))} - ${DateFormat('HH:mm').format(AppService.toSchoolTime(sched.end))}' : '-';

      int sub = 0, pass = 0, fail = 0, work = 0, issue = 0, pend = 0, flags = 0;
      double sumScore = 0.0;

      for (final st in students) {
        final r = resMap[st.id];
        if (r == null || r.status == ExamResultStatus.pending) {
          pend++;
          continue;
        }
        flags += r.suspiciousAttempts + r.aiSuspiciousAttempts + r.violationLogs.length;

        if (r.status == ExamResultStatus.submitted || r.status == ExamResultStatus.auto_submitted) {
          sub++;
          sumScore += r.markPercentage;
          final bool isPassed = r.passingStatus == ExamPassingStatus.passed || r.markPercentage >= exam.passingGrade;
          if (isPassed) {
            pass++;
          } else {
            fail++;
          }
        } else if (r.isPaused || r.status == ExamResultStatus.paused || r.status == ExamResultStatus.disconnected || r.status == ExamResultStatus.suspended) {
          issue++;
        } else {
          work++;
        }
      }

      final double avg = sub > 0 ? sumScore / sub : 0.0;
      final double pRate = sub > 0 ? (pass / sub) * 100.0 : 0.0;

      bundles.add(
        _ExamClassReportBundle(
          classId: cid,
          className: cname,
          scheduleLabel: schedStr,
          teacherNames: resolveNames(tIds),
          proctorNames: resolveNames(pIds),
          pengawasNames: resolveNames(wIds),
          students: students,
          resultByStudentId: resMap,
          totalStudents: students.length,
          submittedCount: sub,
          passedCount: pass,
          failedCount: fail,
          workingCount: work,
          issueCount: issue,
          pendingCount: pend,
          totalFlags: flags,
          avgScore: avg,
          passRate: pRate,
        ),
      );
    }

    final questionAggs = await _computeQuestionAggregates(exam, allCollectedResults);

    final String scopeSlug = exportAll ? 'Semua_Kelas' : bundles.first.className.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    final String examSlug = exam.title.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    final String dateSlug = DateFormat('yyyyMMdd_HHmm').format(AppService.toSchoolTime(DateTime.now()));

    if (isPdf) {
      onProgress(AppHelper.translate('rendering_vector_pages_to_pdf'));
      await Future.delayed(const Duration(milliseconds: 50));

      final pdfBytes = _PureDartExamMonitorPdfBuilder(
        exam: exam,
        bundles: bundles,
        questionAggs: questionAggs,
      ).buildPdfBytes();

      final fileName = 'Laporan_Ujian_PDF_${examSlug}_${scopeSlug}_$dateSlug';
      if (kIsWeb) {
        await FileSaver.instance.saveFile(
          name: fileName,
          bytes: pdfBytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
      } else {
        await FileSaver.instance.saveAs(
          name: fileName,
          bytes: pdfBytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
      }
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('exam_vector_pdf_downloaded'),
        );
      }
    } else {
      onProgress(AppHelper.translate('compiling_modern_excel_sheets'));
      await Future.delayed(const Duration(milliseconds: 50));

      final excelBytes = _buildModernExcelBytes(
        exam: exam,
        bundles: bundles,
        questionAggs: questionAggs,
      );

      if (excelBytes != null) {
        final fileName = 'Laporan_Ujian_Excel_${examSlug}_${scopeSlug}_$dateSlug';
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: fileName,
            bytes: excelBytes,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        } else {
          await FileSaver.instance.saveAs(
            name: fileName,
            bytes: excelBytes,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        }
        if (context.mounted) {
          AppSnackbar.success(
            context,
            AppHelper.translate('exam_modern_excel_downloaded'),
          );
        }
      }
    }
  }

  static Future<List<_ExamQuestionAggregate>> _computeQuestionAggregates(
    OnlineExamModel exam,
    List<ExamResultModel> results,
  ) async {
    final List<String> orderedIds = [];
    final Map<String, QuestionModel> questionMap = {};

    for (final raw in (exam.questions ?? const [])) {
      if (raw is QuestionModel) {
        if (raw.id.isNotEmpty) {
          questionMap[raw.id] = raw;
          if (!orderedIds.contains(raw.id)) orderedIds.add(raw.id);
        }
      } else if (raw is String && raw.trim().isNotEmpty) {
        final qId = raw.trim();
        if (!orderedIds.contains(qId)) orderedIds.add(qId);
      } else if (raw is Map) {
        final qId = (raw['id'] ?? raw['questionId'] ?? '').toString().trim();
        if (qId.isNotEmpty && !orderedIds.contains(qId)) orderedIds.add(qId);
      }
    }

    for (final r in results) {
      for (final q in r.questions) {
        final String qId = q is String ? q : (q is Map ? (q['id'] ?? q['questionId'] ?? '').toString() : '');
        if (qId.isNotEmpty && !orderedIds.contains(qId)) {
          orderedIds.add(qId);
        }
      }
      for (final a in r.answers) {
        if (a.questionId.isNotEmpty && !orderedIds.contains(a.questionId)) {
          orderedIds.add(a.questionId);
        }
      }
    }

    // Ambil QuestionModel dari Firestore untuk menampilkan teks soal & poin asli
    final missingIds = orderedIds.where((id) => !questionMap.containsKey(id)).toList();
    if (missingIds.isNotEmpty) {
      try {
        final dbRefs = Get.find<FirestoreReferences>();
        final fetched = await FirebaseService.getItemsByListId<QuestionModel>(
          collectionRef: dbRefs.questionRef,
          listIds: missingIds,
          fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
        );
        for (final q in fetched) {
          if (q.id.isNotEmpty) {
            questionMap[q.id] = q;
          }
        }
      } catch (_) {}
    }

    final submittedResults = results
        .where(
          (r) => r.status == ExamResultStatus.submitted || r.status == ExamResultStatus.auto_submitted || r.status == ExamResultStatus.working,
        )
        .toList();

    final List<_ExamQuestionAggregate> list = [];
    for (int i = 0; i < orderedIds.length; i++) {
      final qId = orderedIds[i];
      final qModel = questionMap[qId];
      int att = 0, cor = 0, part = 0, wrg = 0, skp = 0;
      double maxM = (qModel?.mark ?? 1).toDouble();

      for (final r in submittedResults) {
        final bool assigned =
            r.questions.isEmpty ||
            r.questions.any((item) {
              if (item is String) return item == qId;
              if (item is Map) return (item['id'] ?? item['questionId']) == qId;
              return false;
            }) ||
            r.answers.any((a) => a.questionId == qId);

        if (!assigned) continue;
        att++;

        ExamResultAnswerModel? ans;
        for (final a in r.answers) {
          if (a.questionId == qId) {
            ans = a;
            break;
          }
        }
        if (ans != null && ans.maxMark > 0) maxM = ans.maxMark;

        final bool answered = ans != null && (ans.mcqAnswer.isNotEmpty || ans.subjectiveAnswer.trim().isNotEmpty || ans.answerFile.trim().isNotEmpty || ans.crosswordAnswer.isNotEmpty);

        if (!answered) {
          skp++;
        } else if (ans.isCorrect || (ans.maxMark > 0 && ans.mark >= ans.maxMark)) {
          cor++;
        } else if (ans.mark > 0 && ans.mark < ans.maxMark) {
          part++;
        } else {
          wrg++;
        }
      }

      final String preview = ExamQuestionStatisticScreen.extractQuestionPlainText(
        qModel,
        number: i + 1,
      );

      list.add(
        _ExamQuestionAggregate(
          number: i + 1,
          questionId: qId,
          questionPreview: preview,
          maxMark: maxM,
          attempts: att,
          correct: cor,
          partial: part,
          wrong: wrg,
          skipped: skp,
        ),
      );
    }
    return list;
  }

  // ── MODERN MULTI-SHEET EXCEL BUILDER WITH GRAPHS & COMPACT STAFF INFO ─────
  static Uint8List? _buildModernExcelBytes({
    required OnlineExamModel exam,
    required List<_ExamClassReportBundle> bundles,
    required List<_ExamQuestionAggregate> questionAggs,
  }) {
    final excel = excel_package.Excel.createExcel();
    const String sheet1Name = 'Statistik_&_Grafik_Kelas';
    const String sheet2Name = 'Rekap_Nilai_Per_Kelas';
    const String sheet3Name = 'Analisis_Butir_Soal';

    final excel_package.Sheet statSheet = excel[sheet1Name];
    final excel_package.Sheet studentSheet = excel[sheet2Name];
    final excel_package.Sheet questionSheet = excel[sheet3Name];

    excel.setDefaultSheet(sheet1Name);
    if (excel.tables.keys.contains('Sheet1')) {
      excel.delete('Sheet1');
    }

    final bannerTitleStyle = excel_package.CellStyle(
      bold: true,
      fontSize: 13,
      backgroundColorHex: excel_package.ExcelColor.fromHexString('#1E1B4B'),
      fontColorHex: excel_package.ExcelColor.white,
      verticalAlign: excel_package.VerticalAlign.Center,
    );
    final subBannerStyle = excel_package.CellStyle(
      italic: true,
      fontSize: 9,
      backgroundColorHex: excel_package.ExcelColor.fromHexString('#EEF2FF'),
      fontColorHex: excel_package.ExcelColor.fromHexString('#312E81'),
      verticalAlign: excel_package.VerticalAlign.Center,
    );
    final smallStaffInfoStyle = excel_package.CellStyle(
      fontSize: 9,
      backgroundColorHex: excel_package.ExcelColor.fromHexString('#F8FAFC'),
      fontColorHex: excel_package.ExcelColor.fromHexString('#475569'),
      verticalAlign: excel_package.VerticalAlign.Center,
    );
    final headerStyle = excel_package.CellStyle(
      bold: true,
      fontSize: 10,
      horizontalAlign: excel_package.HorizontalAlign.Center,
      verticalAlign: excel_package.VerticalAlign.Center,
      backgroundColorHex: excel_package.ExcelColor.fromHexString('#4F46E5'),
      fontColorHex: excel_package.ExcelColor.white,
    );
    final classGroupHeaderStyle = excel_package.CellStyle(
      bold: true,
      fontSize: 10,
      horizontalAlign: excel_package.HorizontalAlign.Left,
      verticalAlign: excel_package.VerticalAlign.Center,
      backgroundColorHex: excel_package.ExcelColor.fromHexString('#E0E7FF'),
      fontColorHex: excel_package.ExcelColor.fromHexString('#1E1B4B'),
    );
    final classFooterStyle = excel_package.CellStyle(
      bold: true,
      fontSize: 10,
      horizontalAlign: excel_package.HorizontalAlign.Center,
      verticalAlign: excel_package.VerticalAlign.Center,
      backgroundColorHex: excel_package.ExcelColor.fromHexString('#F1F5F9'),
      fontColorHex: excel_package.ExcelColor.fromHexString('#0F172A'),
    );
    final centerStyle = excel_package.CellStyle(
      fontSize: 10,
      horizontalAlign: excel_package.HorizontalAlign.Center,
      verticalAlign: excel_package.VerticalAlign.Center,
    );
    final leftStyle = excel_package.CellStyle(
      fontSize: 10,
      horizontalAlign: excel_package.HorizontalAlign.Left,
      verticalAlign: excel_package.VerticalAlign.Center,
    );
    final smallStaffCellStyle = excel_package.CellStyle(
      fontSize: 8,
      horizontalAlign: excel_package.HorizontalAlign.Left,
      verticalAlign: excel_package.VerticalAlign.Center,
      fontColorHex: excel_package.ExcelColor.fromHexString('#334155'),
    );
    final greenTextStyle = excel_package.CellStyle(
      bold: true,
      fontSize: 10,
      horizontalAlign: excel_package.HorizontalAlign.Left,
      verticalAlign: excel_package.VerticalAlign.Center,
      fontColorHex: excel_package.ExcelColor.fromHexString('#059669'),
    );
    final amberTextStyle = excel_package.CellStyle(
      bold: true,
      fontSize: 10,
      horizontalAlign: excel_package.HorizontalAlign.Left,
      verticalAlign: excel_package.VerticalAlign.Center,
      fontColorHex: excel_package.ExcelColor.fromHexString('#D97706'),
    );
    final redTextStyle = excel_package.CellStyle(
      bold: true,
      fontSize: 10,
      horizontalAlign: excel_package.HorizontalAlign.Left,
      verticalAlign: excel_package.VerticalAlign.Center,
      fontColorHex: excel_package.ExcelColor.fromHexString('#E11D48'),
    );

    final greenBlockCell = excel_package.CellStyle(
      backgroundColorHex: excel_package.ExcelColor.fromHexString('#10B981'),
      fontColorHex: excel_package.ExcelColor.white,
      horizontalAlign: excel_package.HorizontalAlign.Center,
    );
    final amberBlockCell = excel_package.CellStyle(
      backgroundColorHex: excel_package.ExcelColor.fromHexString('#F59E0B'),
      fontColorHex: excel_package.ExcelColor.white,
      horizontalAlign: excel_package.HorizontalAlign.Center,
    );
    final redBlockCell = excel_package.CellStyle(
      backgroundColorHex: excel_package.ExcelColor.fromHexString('#F43F5E'),
      fontColorHex: excel_package.ExcelColor.white,
      horizontalAlign: excel_package.HorizontalAlign.Center,
    );
    final emptyBlockCell = excel_package.CellStyle(
      backgroundColorHex: excel_package.ExcelColor.fromHexString('#F1F5F9'),
      horizontalAlign: excel_package.HorizontalAlign.Center,
    );

    // =========================================================================
    // SHEET 1: STATISTIK & GRAFIK PER KELAS (+ INFO KECIL GURU, PROKTOR, PENGAWAS)
    // =========================================================================
    statSheet.setColumnWidth(0, 5.0);
    statSheet.setColumnWidth(1, 16.0);
    statSheet.setColumnWidth(2, 22.0);
    statSheet.setColumnWidth(3, 20.0);
    statSheet.setColumnWidth(4, 20.0);
    for (int c = 5; c <= 13; c++) {
      statSheet.setColumnWidth(c, 12.5);
    }
    statSheet.setColumnWidth(14, 22.0);
    for (int c = 15; c <= 24; c++) {
      statSheet.setColumnWidth(c, 4.5);
    }

    statSheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue(
      "${AppHelper.translate('online_exam_monitoring_and_result_report')}: ${exam.title.toUpperCase()}",
    );
    for (int c = 0; c <= 24; c++) {
      statSheet
              .cell(
                excel_package.CellIndex.indexByColumnRow(
                  columnIndex: c,
                  rowIndex: 0,
                ),
              )
              .cellStyle =
          bannerTitleStyle;
    }

    statSheet.cell(excel_package.CellIndex.indexByString("A2")).value = excel_package.TextCellValue(
      "${AppHelper.translate('category_label')}: ${exam.category}  |  ${AppHelper.translate('academic_year_label')}: ${exam.academicYear} (${exam.semester})  |  ${AppHelper.translate('duration_label')}: ${exam.durationMinutes} ${AppHelper.translate('minutes_label')}  |  ${AppHelper.translate('passing_grade_kkm')}: ${exam.passingGrade}  |  ${AppHelper.translate('start_token')}: ${exam.startToken ?? '-'}  |  ${AppHelper.translate('end_token')}: ${exam.endToken ?? '-'}",
    );
    for (int c = 0; c <= 24; c++) {
      statSheet
              .cell(
                excel_package.CellIndex.indexByColumnRow(
                  columnIndex: c,
                  rowIndex: 1,
                ),
              )
              .cellStyle =
          subBannerStyle;
    }

    int sRow = 3;
    final statHeaders = [
      'No',
      AppHelper.translate('classroom'),
      AppHelper.translate('subject_teacher'),
      AppHelper.translate('technical_proctor'),
      AppHelper.translate('room_supervisor'),
      AppHelper.translate('participants'),
      AppHelper.translate('finished'),
      AppHelper.translate('passed'),
      AppHelper.translate('failed'),
      AppHelper.translate('working'),
      AppHelper.translate('issues'),
      AppHelper.translate('average'),
      AppHelper.translate('pass_percentage'),
      AppHelper.translate('total_flags'),
      AppHelper.translate('average_score_chart'),
      '10%',
      '20%',
      '30%',
      '40%',
      '50%',
      '60%',
      '70%',
      '80%',
      '90%',
      '100%',
    ];

    for (int c = 0; c < statHeaders.length; c++) {
      final cell = statSheet.cell(
        excel_package.CellIndex.indexByColumnRow(
          columnIndex: c,
          rowIndex: sRow,
        ),
      );
      cell.value = excel_package.TextCellValue(statHeaders[c]);
      cell.cellStyle = headerStyle;
    }
    sRow++;

    for (int i = 0; i < bundles.length; i++) {
      final b = bundles[i];
      final rowVals = [
        '${i + 1}',
        b.className,
        b.teacherNames,
        b.proctorNames,
        b.pengawasNames,
        '${b.totalStudents}',
        '${b.submittedCount}',
        '${b.passedCount}',
        '${b.failedCount}',
        '${b.workingCount}',
        '${b.issueCount}',
        b.avgScore.toStringAsFixed(1),
        '${b.passRate.toStringAsFixed(1)}%',
        '${b.totalFlags}',
        _buildUnicodeBar(b.avgScore),
      ];

      for (int c = 0; c < rowVals.length; c++) {
        final cell = statSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: c,
            rowIndex: sRow,
          ),
        );
        cell.value = excel_package.TextCellValue(rowVals[c]);
        if (c >= 2 && c <= 4) {
          cell.cellStyle = smallStaffCellStyle;
        } else if (c == 14) {
          cell.cellStyle = b.avgScore >= exam.passingGrade ? greenTextStyle : (b.avgScore >= 55 ? amberTextStyle : redTextStyle);
        } else {
          cell.cellStyle = (c == 1) ? leftStyle : centerStyle;
        }
      }

      final int blocks = ((b.avgScore / 10.0).round()).clamp(0, 10);
      final blockStyle = b.avgScore >= exam.passingGrade ? greenBlockCell : (b.avgScore >= 55 ? amberBlockCell : redBlockCell);
      for (int k = 0; k < 10; k++) {
        final bCell = statSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: 15 + k,
            rowIndex: sRow,
          ),
        );
        bCell.value = excel_package.TextCellValue(k < blocks ? '■' : '');
        bCell.cellStyle = k < blocks ? blockStyle : emptyBlockCell;
      }
      sRow++;
    }

    // =========================================================================
    // SHEET 2: REKAP NILAI PER KELAS (+ BARIS KECIL GURU MAPEL, PROKTOR, PENGAWAS)
    // =========================================================================
    studentSheet.setColumnWidth(0, 5.0);
    studentSheet.setColumnWidth(1, 28.0);
    studentSheet.setColumnWidth(2, 13.0);
    studentSheet.setColumnWidth(3, 15.0);
    for (int c = 4; c <= 11; c++) {
      studentSheet.setColumnWidth(c, 12.5);
    }
    studentSheet.setColumnWidth(12, 20.0);
    studentSheet.setColumnWidth(13, 22.0);
    for (int c = 14; c <= 23; c++) {
      studentSheet.setColumnWidth(c, 4.2);
    }

    studentSheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue(
      "${AppHelper.translate('student_score_and_activity_recap_per_class')}: ${exam.title.toUpperCase()}",
    );
    for (int c = 0; c <= 23; c++) {
      studentSheet
              .cell(
                excel_package.CellIndex.indexByColumnRow(
                  columnIndex: c,
                  rowIndex: 0,
                ),
              )
              .cellStyle =
          bannerTitleStyle;
    }

    int rRow = 2;
    final studentHeaders = [
      'No',
      AppHelper.translate('participants'),
      AppHelper.translate('classroom'),
      AppHelper.translate('exam_status'),
      AppHelper.translate('answered'),
      AppHelper.translate('score_points'),
      AppHelper.translate('final_score'),
      AppHelper.translate('graduation_status'),
      AppHelper.translate('time_minutes'),
      AppHelper.translate('app_flags'),
      AppHelper.translate('ai_flags'),
      AppHelper.translate('evidence_logs'),
      AppHelper.translate('device'),
      AppHelper.translate('score_chart'),
      '10%',
      '20%',
      '30%',
      '40%',
      '50%',
      '60%',
      '70%',
      '80%',
      '90%',
      '100%',
    ];

    for (final b in bundles) {
      studentSheet
          .cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: 0,
              rowIndex: rRow,
            ),
          )
          .value = excel_package.TextCellValue(
        "${AppHelper.translate('classroom').toUpperCase()}: ${b.className} (${b.totalStudents} ${AppHelper.translate('participants')})  |  ${AppHelper.translate('average')}: ${b.avgScore.toStringAsFixed(1)}  |  ${AppHelper.translate('pass_percentage')}: ${b.passRate.toStringAsFixed(1)}%  |  ${AppHelper.translate('implementation_schedule')}: ${b.scheduleLabel}",
      );
      for (int c = 0; c <= 23; c++) {
        studentSheet
                .cell(
                  excel_package.CellIndex.indexByColumnRow(
                    columnIndex: c,
                    rowIndex: rRow,
                  ),
                )
                .cellStyle =
            classGroupHeaderStyle;
      }
      rRow++;

      // Baris Info Kecil Petugas (Guru Mapel, Proktor, Pengawas)
      studentSheet
          .cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: 0,
              rowIndex: rRow,
            ),
          )
          .value = excel_package.TextCellValue(
        "${AppHelper.translate('subject_teacher')}: ${b.teacherNames}   •   ${AppHelper.translate('technical_proctor')}: ${b.proctorNames}   •   ${AppHelper.translate('room_supervisor')}: ${b.pengawasNames}",
      );
      for (int c = 0; c <= 23; c++) {
        studentSheet
                .cell(
                  excel_package.CellIndex.indexByColumnRow(
                    columnIndex: c,
                    rowIndex: rRow,
                  ),
                )
                .cellStyle =
            smallStaffInfoStyle;
      }
      rRow++;

      for (int c = 0; c < studentHeaders.length; c++) {
        final cell = studentSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: c,
            rowIndex: rRow,
          ),
        );
        cell.value = excel_package.TextCellValue(studentHeaders[c]);
        cell.cellStyle = headerStyle;
      }
      rRow++;

      for (int idx = 0; idx < b.students.length; idx++) {
        final st = b.students[idx];
        final res = b.resultByStudentId[st.id];

        String statusStr = AppHelper.translate('not_started');
        String passStr = '-';
        double scoreVal = 0.0;
        String markRatio = '-';
        String answeredStr = '0/0';
        String timeSpentStr = '-';

        if (res != null) {
          scoreVal = res.markPercentage;
          markRatio = '${res.totalMark.toStringAsFixed(1)}/${res.maxMark.toStringAsFixed(0)}';
          answeredStr = '${res.answeredCount}/${res.totalQuestionsCount}';
          timeSpentStr = (res.timeSpentSeconds / 60.0).toStringAsFixed(1);

          if (res.status == ExamResultStatus.submitted || res.status == ExamResultStatus.auto_submitted) {
            statusStr = res.status == ExamResultStatus.auto_submitted ? AppHelper.translate('auto_finished') : AppHelper.translate('finished');
            final bool isPassed = res.passingStatus == ExamPassingStatus.passed || res.markPercentage >= exam.passingGrade;
            passStr = isPassed ? AppHelper.translate('passed_upper') : AppHelper.translate('failed_upper');
          } else if (res.status == ExamResultStatus.suspended) {
            statusStr = AppHelper.translate('suspended_status');
            passStr = AppHelper.translate('disqualified_upper');
          } else if (res.isPaused || res.status == ExamResultStatus.paused) {
            statusStr = AppHelper.translate('paused_status');
          } else if (res.status == ExamResultStatus.disconnected) {
            statusStr = AppHelper.translate('disconnected_status');
          } else if (res.status == ExamResultStatus.working) {
            statusStr = AppHelper.translate('working_status');
          }
        }

        final rowData = [
          '${idx + 1}',
          st.name ?? '-',
          b.className,
          statusStr,
          answeredStr,
          markRatio,
          res != null ? scoreVal.toStringAsFixed(1) : '-',
          passStr,
          timeSpentStr,
          '${res?.suspiciousAttempts ?? 0}',
          '${res?.aiSuspiciousAttempts ?? 0}',
          '${res?.violationLogs.length ?? 0}',
          res?.deviceInfo ?? '-',
          res != null ? _buildUnicodeBar(scoreVal) : '-',
        ];

        for (int c = 0; c < rowData.length; c++) {
          final cell = studentSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: rRow,
            ),
          );
          cell.value = excel_package.TextCellValue(rowData[c]);
          if (c == 13 && res != null) {
            cell.cellStyle = scoreVal >= exam.passingGrade ? greenTextStyle : (scoreVal >= 55 ? amberTextStyle : redTextStyle);
          } else {
            cell.cellStyle = (c == 1 || c == 12) ? leftStyle : centerStyle;
          }
        }

        final int blocks = res != null ? ((scoreVal / 10.0).round()).clamp(0, 10) : 0;
        final blockStyle = scoreVal >= exam.passingGrade ? greenBlockCell : (scoreVal >= 55 ? amberBlockCell : redBlockCell);
        for (int k = 0; k < 10; k++) {
          final bCell = studentSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: 14 + k,
              rowIndex: rRow,
            ),
          );
          bCell.value = excel_package.TextCellValue(k < blocks ? '■' : '');
          bCell.cellStyle = k < blocks ? blockStyle : emptyBlockCell;
        }

        rRow++;
      }

      final footerVals = [
        '',
        '${AppHelper.translate('class_average_and_summary')} ${b.className}',
        '${b.totalStudents}',
        '${b.submittedCount} ${AppHelper.translate('finished')}',
        '-',
        '-',
        b.avgScore.toStringAsFixed(1),
        '${b.passedCount} ${AppHelper.translate('passed')} (${b.passRate.toStringAsFixed(0)}%)',
        '-',
        '-',
        '-',
        '${b.totalFlags}',
        '-',
        _buildUnicodeBar(b.avgScore),
      ];
      for (int c = 0; c < footerVals.length; c++) {
        final cell = studentSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: c,
            rowIndex: rRow,
          ),
        );
        cell.value = excel_package.TextCellValue(footerVals[c]);
        cell.cellStyle = classFooterStyle;
      }
      rRow += 2;
    }

    // =========================================================================
    // SHEET 3: ANALISIS BUTIR SOAL UJIAN (+ TEKS SOAL & GRAFIK KETEPATAN)
    // =========================================================================
    questionSheet.setColumnWidth(0, 6.0);
    questionSheet.setColumnWidth(1, 38.0);
    for (int c = 2; c <= 8; c++) {
      questionSheet.setColumnWidth(c, 14.0);
    }
    questionSheet.setColumnWidth(9, 22.0);
    for (int c = 10; c <= 19; c++) {
      questionSheet.setColumnWidth(c, 4.2);
    }

    questionSheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue(
      "${AppHelper.translate('question_accuracy_and_difficulty_analysis')}: ${exam.title.toUpperCase()}",
    );
    for (int c = 0; c <= 19; c++) {
      questionSheet
              .cell(
                excel_package.CellIndex.indexByColumnRow(
                  columnIndex: c,
                  rowIndex: 0,
                ),
              )
              .cellStyle =
          bannerTitleStyle;
    }

    int qRow = 2;
    final qHeaders = [
      'No',
      AppHelper.translate('question_item_identity'),
      AppHelper.translate('point_weight'),
      AppHelper.translate('appeared'),
      AppHelper.translate('correct'),
      AppHelper.translate('wrong'),
      AppHelper.translate('skipped'),
      AppHelper.translate('accuracy'),
      AppHelper.translate('difficulty_level'),
      AppHelper.translate('accuracy_chart'),
      '10%',
      '20%',
      '30%',
      '40%',
      '50%',
      '60%',
      '70%',
      '80%',
      '90%',
      '100%',
    ];

    for (int c = 0; c < qHeaders.length; c++) {
      final cell = questionSheet.cell(
        excel_package.CellIndex.indexByColumnRow(
          columnIndex: c,
          rowIndex: qRow,
        ),
      );
      cell.value = excel_package.TextCellValue(qHeaders[c]);
      cell.cellStyle = headerStyle;
    }
    qRow++;

    for (final q in questionAggs) {
      final rowVals = [
        '${q.number}',
        q.questionPreview,
        q.maxMark.toStringAsFixed(0),
        '${q.attempts}',
        '${q.correct}',
        '${q.wrong + q.partial}',
        '${q.skipped}',
        '${q.correctRate.toStringAsFixed(1)}%',
        q.difficultyLabel,
        _buildUnicodeBar(q.correctRate),
      ];

      for (int c = 0; c < rowVals.length; c++) {
        final cell = questionSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: c,
            rowIndex: qRow,
          ),
        );
        cell.value = excel_package.TextCellValue(rowVals[c]);
        if (c == 9) {
          cell.cellStyle = q.correctRate >= 75 ? greenTextStyle : (q.correctRate >= 45 ? amberTextStyle : redTextStyle);
        } else {
          cell.cellStyle = (c == 1) ? leftStyle : centerStyle;
        }
      }

      final int blocks = ((q.correctRate / 10.0).round()).clamp(0, 10);
      final blockStyle = q.correctRate >= 75 ? greenBlockCell : (q.correctRate >= 45 ? amberBlockCell : redBlockCell);
      for (int k = 0; k < 10; k++) {
        final bCell = questionSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: 10 + k,
            rowIndex: qRow,
          ),
        );
        bCell.value = excel_package.TextCellValue(k < blocks ? '■' : '');
        bCell.cellStyle = k < blocks ? blockStyle : emptyBlockCell;
      }
      qRow++;
    }

    final saved = excel.save();
    return saved != null ? Uint8List.fromList(saved) : null;
  }
}

// =============================================================================
// PURE DART PDF 1.4 VECTOR GENERATOR ENGINE UNTUK EXAM MONITOR (A4 LANDSCAPE)
// =============================================================================
class _PureDartExamMonitorPdfBuilder {
  final OnlineExamModel exam;
  final List<_ExamClassReportBundle> bundles;
  final List<_ExamQuestionAggregate> questionAggs;

  static const double pageW = 841.89; // A4 Landscape width
  static const double pageH = 595.28; // A4 Landscape height
  static const double margin = 24.0;

  final List<StringBuffer> _pages = [];

  _PureDartExamMonitorPdfBuilder({
    required this.exam,
    required this.bundles,
    required this.questionAggs,
  });

  StringBuffer _newPage() {
    final buf = StringBuffer();
    _pages.add(buf);
    return buf;
  }

  static double _py(double topY, [double h = 0]) => pageH - topY - h;

  static String _esc(String text) {
    final sanitized = text.replaceAll('•', '-').replaceAll('–', '-').replaceAll('—', '-').replaceAll('≥', '>=').replaceAll('≤', '<=').replaceAll(RegExp(r'[^\x20-\x7E\xA0-\xFF]'), '');
    return sanitized.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
  }

  static String _trunc(String s, int maxChars) {
    final clean = s.trim();
    if (clean.length <= maxChars) return clean;
    if (maxChars <= 3) return clean.substring(0, maxChars);
    return '${clean.substring(0, maxChars - 2)}..';
  }

  static double _estTextW(String text, double fontSize) => text.length * fontSize * 0.50;

  void _fillRect(
    StringBuffer b,
    double x,
    double topY,
    double w,
    double h,
    String rgb,
  ) {
    b.writeln(
      '$rgb rg ${x.toStringAsFixed(2)} ${_py(topY, h).toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re f',
    );
  }

  void _fillAndStrokeRect(
    StringBuffer b,
    double x,
    double topY,
    double w,
    double h,
    String fillRgb,
    String strokeRgb, [
    double lineW = 0.5,
  ]) {
    b.writeln(
      '${lineW.toStringAsFixed(2)} w $fillRgb rg $strokeRgb RG ${x.toStringAsFixed(2)} ${_py(topY, h).toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re B',
    );
  }

  void _drawLine(
    StringBuffer b,
    double x1,
    double topY1,
    double x2,
    double topY2,
    String rgb, [
    double lineW = 0.5,
  ]) {
    b.writeln(
      '${lineW.toStringAsFixed(2)} w $rgb RG ${x1.toStringAsFixed(2)} ${_py(topY1).toStringAsFixed(2)} m ${x2.toStringAsFixed(2)} ${_py(topY2).toStringAsFixed(2)} l S',
    );
  }

  void _drawText(
    StringBuffer b,
    String text,
    double x,
    double topY, {
    double size = 8.0,
    bool bold = false,
    String rgb = '0.06 0.09 0.16',
    String align = 'left',
    double? maxW,
  }) {
    String display = text;
    if (maxW != null && maxW > 0) {
      final int maxChars = (maxW / (size * 0.50)).floor();
      if (maxChars > 0 && display.length > maxChars) {
        display = _trunc(display, maxChars);
      }
    }
    double drawX = x;
    if (align == 'center' || align == 'right') {
      final double tw = _estTextW(display, size);
      if (align == 'center') drawX = x - (tw / 2.0);
      if (align == 'right') drawX = x - tw;
    }
    final String fontRef = bold ? '/F2' : '/F1';
    final double baselineY = _py(topY) - (size * 0.78);
    b.writeln(
      'BT $fontRef ${size.toStringAsFixed(2)} Tf $rgb rg ${drawX.toStringAsFixed(2)} ${baselineY.toStringAsFixed(2)} Td (${_esc(display)}) Tj ET',
    );
  }

  void _drawVectorArc(
    StringBuffer b,
    double cx,
    double topCy,
    double r,
    double startAngle,
    double sweepAngle,
    String strokeRgb,
    double strokeWidth,
  ) {
    if (sweepAngle.abs() < 0.001) return;
    final double cy = _py(topCy);
    final int segments = (sweepAngle.abs() / (math.pi / 2)).ceil().clamp(1, 16);
    final double segAngle = sweepAngle / segments;

    b.writeln('${strokeWidth.toStringAsFixed(2)} w 0 J $strokeRgb RG');

    for (int i = 0; i < segments; i++) {
      final double a0 = startAngle + i * segAngle;
      final double a1 = a0 + segAngle;
      final double k = (4.0 / 3.0) * math.tan((a1 - a0) / 4.0);

      final double x0 = cx + r * math.cos(a0);
      final double y0 = cy - r * math.sin(a0);
      final double x3 = cx + r * math.cos(a1);
      final double y3 = cy - r * math.sin(a1);

      final double x1 = x0 - k * r * math.sin(a0);
      final double y1 = y0 - k * r * math.cos(a0);
      final double x2 = x3 + k * r * math.sin(a1);
      final double y2 = y3 + k * r * math.cos(a1);

      if (i == 0) {
        b.writeln('${x0.toStringAsFixed(2)} ${y0.toStringAsFixed(2)} m');
      }
      b.writeln(
        '${x1.toStringAsFixed(2)} ${y1.toStringAsFixed(2)} ${x2.toStringAsFixed(2)} ${y2.toStringAsFixed(2)} ${x3.toStringAsFixed(2)} ${y3.toStringAsFixed(2)} c',
      );
    }
    b.writeln('S');
  }

  void _drawInlineVectorBar(
    StringBuffer b,
    double x,
    double topY,
    double w,
    double h,
    double pct,
    int passingGrade,
  ) {
    _fillRect(b, x, topY, w, h, '0.91 0.93 0.96');
    final double ratio = (pct / 100.0).clamp(0.0, 1.0);
    if (ratio > 0) {
      final String fillRgb = pct >= passingGrade ? '0.06 0.73 0.51' : (pct >= 55.0 ? '0.96 0.62 0.04' : '0.96 0.25 0.37');
      _fillRect(b, x, topY, w * ratio, h, fillRgb);
    }
  }

  void _drawTopBanner(
    StringBuffer b,
    String subtitle,
    double globalAvgScore,
  ) {
    const double x = margin;
    const double y = margin;
    const double w = pageW - (margin * 2);
    const double h = 48.0;

    _fillRect(b, x, y, w, h, '0.12 0.16 0.36');
    _fillRect(b, x, y + h - 3.0, w, 3.0, '0.39 0.40 0.95');

    _drawText(
      b,
      exam.title.toUpperCase(),
      x + 12,
      y + 7,
      size: 11.0,
      bold: true,
      rgb: '1 1 1',
    );
    _drawText(
      b,
      '${AppHelper.translate('online_exam_monitoring_and_evaluation_report')} - $subtitle',
      x + 12,
      y + 21,
      size: 8.2,
      bold: true,
      rgb: '0.78 0.82 0.99',
    );
    _drawText(
      b,
      '${AppHelper.translate('category_label')}: ${exam.category}  |  ${AppHelper.translate('academic_year_label')}: ${exam.academicYear} (${exam.semester})  |  ${AppHelper.translate('duration_label')}: ${exam.durationMinutes} ${AppHelper.translate('minutes_label')}  |  ${AppHelper.translate('passing_grade_kkm')}: ${exam.passingGrade}  |  Token: ${exam.startToken ?? "-"} / ${exam.endToken ?? "-"}',
      x + 12,
      y + 34,
      size: 6.8,
      rgb: '0.80 0.84 0.94',
      maxW: w - 155,
    );

    const double badgeW = 132.0;
    const double badgeH = 34.0;
    final double badgeX = x + w - badgeW - 10;
    const double badgeY = y + 6.0;
    _fillAndStrokeRect(
      b,
      badgeX,
      badgeY,
      badgeW,
      badgeH,
      '0.19 0.23 0.48',
      '0.39 0.40 0.95',
      0.8,
    );
    _drawText(
      b,
      AppHelper.translate('average_exam_score'),
      badgeX + badgeW / 2,
      badgeY + 5,
      size: 6.2,
      bold: true,
      rgb: '0.78 0.82 0.99',
      align: 'center',
    );
    _drawText(
      b,
      globalAvgScore.toStringAsFixed(1),
      badgeX + badgeW / 2,
      badgeY + 15,
      size: 13.0,
      bold: true,
      rgb: globalAvgScore >= exam.passingGrade ? '0.20 0.83 0.60' : '0.98 0.75 0.14',
      align: 'center',
    );
  }

  void _drawPageFooter(StringBuffer b, int pageNum, int totalPages) {
    const double y = pageH - 18.0;
    _drawLine(b, margin, y - 3, pageW - margin, y - 3, '0.84 0.87 0.92', 0.5);
    _drawText(
      b,
      '${exam.title} (${exam.category}) • ${AppHelper.translate('printed_at_label')}: ${DateFormat('dd MMM yyyy HH:mm').format(AppService.toSchoolTime(DateTime.now()))}',
      margin,
      y,
      size: 6.5,
      rgb: '0.45 0.50 0.60',
    );
    _drawText(
      b,
      '${AppHelper.translate('page_label')} $pageNum ${AppHelper.translate('of_label')} $totalPages',
      pageW - margin,
      y,
      size: 6.8,
      bold: true,
      rgb: '0.25 0.31 0.42',
      align: 'right',
    );
  }

  void _buildExecutiveAndClassComparisonPages(double globalAvgScore) {
    StringBuffer b = _newPage();
    _drawTopBanner(
      b,
      AppHelper.translate('executive_summary_vector_charts_and_staff'),
      globalAvgScore,
    );

    int totStudents = 0, totSub = 0, totPass = 0, totFail = 0, totWork = 0, totIssue = 0, totPend = 0, totFlags = 0;
    final List<double> allScores = [];

    for (final bundle in bundles) {
      totStudents += bundle.totalStudents;
      totSub += bundle.submittedCount;
      totPass += bundle.passedCount;
      totFail += bundle.failedCount;
      totWork += bundle.workingCount;
      totIssue += bundle.issueCount;
      totPend += bundle.pendingCount;
      totFlags += bundle.totalFlags;
      for (final r in bundle.resultByStudentId.values) {
        if (r.status == ExamResultStatus.submitted || r.status == ExamResultStatus.auto_submitted) {
          allScores.add(r.markPercentage);
        }
      }
    }

    const double cardsY = margin + 54.0;
    const double cardsH = 132.0;
    const double totalW = pageW - (margin * 2);
    const double leftW = 355.0;
    final double rightW = totalW - leftW - 10.0;

    // LEFT CARD: Vector Donut Status & Pass Breakdown
    _fillAndStrokeRect(
      b,
      margin,
      cardsY,
      leftW,
      cardsH,
      '0.98 0.98 0.99',
      '0.84 0.87 0.92',
      0.7,
    );
    _fillRect(b, margin, cardsY, leftW, 19.0, '0.19 0.23 0.48');
    _drawText(
      b,
      AppHelper.translate('vector_chart_working_and_graduation_status'),
      margin + 10,
      cardsY + 5.2,
      size: 7.6,
      bold: true,
      rgb: '1 1 1',
    );

    final double cx = margin + 62.0;
    final double cy = cardsY + 75.0;
    const double radius = 35.0;
    const double strokeW = 11.0;

    _drawVectorArc(
      b,
      cx,
      cy,
      radius,
      0,
      math.pi * 2,
      '0.89 0.91 0.95',
      strokeW,
    );
    final int safeTot = math.max(1, totStudents);
    final segments = <({int count, String rgb})>[
      (count: totPass, rgb: '0.06 0.73 0.51'),
      (count: totFail, rgb: '0.96 0.25 0.37'),
      (count: totWork, rgb: '0.23 0.51 0.96'),
      (count: totIssue, rgb: '0.96 0.62 0.04'),
      (count: totPend, rgb: '0.65 0.70 0.78'),
    ];
    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.count <= 0) continue;
      final sweep = (seg.count / safeTot) * (math.pi * 2);
      _drawVectorArc(b, cx, cy, radius, startAngle, sweep, seg.rgb, strokeW);
      startAngle += sweep;
    }

    final double completionPct = (totSub / safeTot) * 100.0;
    _drawText(
      b,
      '${completionPct.toStringAsFixed(0)}%',
      cx,
      cy - 8,
      size: 10.5,
      bold: true,
      rgb: '0.06 0.09 0.16',
      align: 'center',
    );
    _drawText(
      b,
      AppHelper.translate('finished'),
      cx,
      cy + 4,
      size: 6.2,
      rgb: '0.39 0.45 0.55',
      align: 'center',
    );

    final legX = margin + 122.0;
    final legW = leftW - 132.0;
    final legendItems = <({String label, int val, String rgb})>[
      (
        label: '${AppHelper.translate('passed_kkm')} (>=${exam.passingGrade})',
        val: totPass,
        rgb: '0.06 0.73 0.51',
      ),
      (
        label: '${AppHelper.translate('failed_kkm')} (<${exam.passingGrade})',
        val: totFail,
        rgb: '0.96 0.25 0.37',
      ),
      (
        label: AppHelper.translate('working_status'),
        val: totWork,
        rgb: '0.23 0.51 0.96',
      ),
      (
        label: AppHelper.translate('paused_issue_suspend'),
        val: totIssue,
        rgb: '0.96 0.62 0.04',
      ),
      (
        label: AppHelper.translate('not_started_pending'),
        val: totPend,
        rgb: '0.58 0.64 0.72',
      ),
    ];
    double ly = cardsY + 26.0;
    for (final it in legendItems) {
      final double pct = (it.val / safeTot) * 100.0;
      _fillRect(b, legX, ly + 1.5, 6.5, 6.5, it.rgb);
      _drawText(
        b,
        it.label,
        legX + 10,
        ly,
        size: 6.8,
        bold: true,
        rgb: '0.12 0.16 0.23',
      );
      _drawText(
        b,
        '${it.val} (${pct.toStringAsFixed(0)}%)',
        legX + legW,
        ly,
        size: 6.8,
        bold: true,
        rgb: '0.20 0.25 0.33',
        align: 'right',
      );
      _fillRect(b, legX + 10, ly + 9.5, legW - 10, 3.2, '0.89 0.91 0.95');
      if (pct > 0) {
        _fillRect(
          b,
          legX + 10,
          ly + 9.5,
          (legW - 10) * (pct / 100.0).clamp(0.0, 1.0),
          3.2,
          it.rgb,
        );
      }
      ly += 19.5;
    }

    // RIGHT CARD: Score Distribution Vector Histogram + KPI Boxes
    final double rx = margin + leftW + 10.0;
    _fillAndStrokeRect(
      b,
      rx,
      cardsY,
      rightW,
      cardsH,
      '0.98 0.98 0.99',
      '0.84 0.87 0.92',
      0.7,
    );
    _fillRect(b, rx, cardsY, rightW, 19.0, '0.19 0.23 0.48');
    _drawText(
      b,
      AppHelper.translate('vector_chart_score_distribution_and_kpi'),
      rx + 10,
      cardsY + 5.2,
      size: 7.6,
      bold: true,
      rgb: '1 1 1',
    );

    final double passRateGlobal = totSub > 0 ? (totPass / totSub) * 100.0 : 0.0;
    final kpis = <({String title, String val, String sub, String rgb})>[
      (
        title: AppHelper.translate('total_participants_upper'),
        val: '$totStudents ${AppHelper.translate('participants')}',
        sub: '${bundles.length} ${AppHelper.translate('exam_classes_unit')}',
        rgb: '0.31 0.27 0.90',
      ),
      (
        title: AppHelper.translate('average_score_upper'),
        val: globalAvgScore.toStringAsFixed(1),
        sub: '${AppHelper.translate('passing_grade_kkm')}: ${exam.passingGrade}',
        rgb: '0.05 0.65 0.91',
      ),
      (
        title: AppHelper.translate('pass_rate_upper'),
        val: '${passRateGlobal.toStringAsFixed(1)}%',
        sub: '$totPass / $totSub ${AppHelper.translate('passed')}',
        rgb: '0.06 0.73 0.51',
      ),
      (
        title: AppHelper.translate('total_flags_upper'),
        val: '$totFlags Flag',
        sub: 'App & AI Proctoring',
        rgb: '0.96 0.25 0.37',
      ),
    ];

    final double kpiW = (rightW - 28.0) / 4.0;
    for (int i = 0; i < kpis.length; i++) {
      final double kx = rx + 8.0 + i * (kpiW + 4.0);
      final k = kpis[i];
      _fillAndStrokeRect(
        b,
        kx,
        cardsY + 24.0,
        kpiW,
        30.0,
        '1 1 1',
        '0.86 0.89 0.94',
        0.5,
      );
      _fillRect(b, kx, cardsY + 24.0, 2.5, 30.0, k.rgb);
      _drawText(
        b,
        k.title,
        kx + 6,
        cardsY + 27.5,
        size: 5.6,
        bold: true,
        rgb: '0.39 0.45 0.55',
      );
      _drawText(
        b,
        k.val,
        kx + 6,
        cardsY + 35.5,
        size: 8.4,
        bold: true,
        rgb: k.rgb,
        maxW: kpiW - 8,
      );
      _drawText(
        b,
        k.sub,
        kx + 6,
        cardsY + 45.5,
        size: 5.6,
        rgb: '0.45 0.50 0.60',
        maxW: kpiW - 8,
      );
    }

    final buckets = <({String label, int count, String rgb})>[
      (
        label: AppHelper.translate('very_good_86_100'),
        count: allScores.where((s) => s >= 86).length,
        rgb: '0.06 0.73 0.51',
      ),
      (
        label: AppHelper.translate('good_71_85'),
        count: allScores.where((s) => s >= 71 && s < 86).length,
        rgb: '0.23 0.51 0.96',
      ),
      (
        label: AppHelper.translate('fair_56_70'),
        count: allScores.where((s) => s >= 56 && s < 71).length,
        rgb: '0.96 0.62 0.04',
      ),
      (
        label: AppHelper.translate('needs_remedial_lte_55'),
        count: allScores.where((s) => s < 56).length,
        rgb: '0.96 0.25 0.37',
      ),
    ];
    final int maxBucket = math.max(
      1,
      buckets.map((e) => e.count).fold<int>(0, math.max),
    );
    double by = cardsY + 62.0;
    for (final bk in buckets) {
      _drawText(
        b,
        bk.label,
        rx + 10,
        by,
        size: 6.5,
        bold: true,
        rgb: '0.20 0.25 0.33',
      );
      final double barX = rx + 115.0;
      final double barMaxW = rightW - 175.0;
      _fillRect(b, barX, by + 1.0, barMaxW, 7.0, '0.90 0.92 0.96');
      if (bk.count > 0) {
        _fillRect(
          b,
          barX,
          by + 1.0,
          barMaxW * (bk.count / maxBucket).clamp(0.0, 1.0),
          7.0,
          bk.rgb,
        );
      }
      _drawText(
        b,
        '${bk.count}',
        rx + rightW - 10,
        by,
        size: 6.5,
        bold: true,
        rgb: '0.12 0.16 0.23',
        align: 'right',
      );
      by += 16.0;
    }

    // TABLE 1: CLASS COMPARISON WITH SMALL GURU MAPEL, PROCTOR, & PENGAWAS INFO
    double curY = cardsY + cardsH + 10.0;
    _fillRect(b, margin, curY, totalW, 16.0, '0.12 0.16 0.36');
    _drawText(
      b,
      AppHelper.translate('table_1_class_stats_staff_and_vector_chart'),
      margin + 8,
      curY + 4.0,
      size: 7.4,
      bold: true,
      rgb: '1 1 1',
    );
    curY += 16.0;

    final cols = <({String label, double w, String align})>[
      (label: 'No', w: 20, align: 'center'),
      (label: AppHelper.translate('classroom'), w: 54, align: 'left'),
      (label: AppHelper.translate('subject_teacher'), w: 98, align: 'left'),
      (label: AppHelper.translate('technical_proctor'), w: 94, align: 'left'),
      (label: AppHelper.translate('room_supervisor'), w: 94, align: 'left'),
      (label: AppHelper.translate('participants'), w: 34, align: 'center'),
      (label: AppHelper.translate('finished'), w: 38, align: 'center'),
      (label: AppHelper.translate('passed'), w: 34, align: 'center'),
      (label: AppHelper.translate('failed'), w: 34, align: 'center'),
      (label: 'Flag', w: 32, align: 'center'),
      (label: AppHelper.translate('average'), w: 38, align: 'center'),
      (label: AppHelper.translate('pass_percentage'), w: 42, align: 'center'),
      (
        label: AppHelper.translate('class_average_vector_chart'),
        w: totalW - 612,
        align: 'left',
      ),
    ];

    _fillAndStrokeRect(
      b,
      margin,
      curY,
      totalW,
      15.0,
      '0.91 0.93 0.98',
      '0.78 0.82 0.90',
      0.5,
    );
    double thx = margin;
    for (final c in cols) {
      final double tx = c.align == 'center' ? thx + c.w / 2 : thx + 4;
      _drawText(
        b,
        c.label,
        tx,
        curY + 4.0,
        size: 6.2,
        bold: true,
        rgb: '0.12 0.16 0.36',
        align: c.align,
      );
      thx += c.w;
    }
    curY += 15.0;

    const double rowH = 15.0;
    for (int i = 0; i < bundles.length; i++) {
      if (curY + rowH > pageH - 34) {
        b = _newPage();
        _drawTopBanner(
          b,
          AppHelper.translate('class_stats_continued'),
          globalAvgScore,
        );
        curY = margin + 54.0;
      }
      final bd = bundles[i];
      _fillAndStrokeRect(
        b,
        margin,
        curY,
        totalW,
        rowH,
        i.isEven ? '1 1 1' : '0.97 0.98 1.00',
        '0.88 0.90 0.95',
        0.35,
      );

      double rxCell = margin;
      _drawText(
        b,
        '${i + 1}',
        rxCell + 10,
        curY + 4.2,
        size: 6.2,
        rgb: '0.35 0.41 0.52',
        align: 'center',
      );
      rxCell += 20;
      _drawText(
        b,
        bd.className,
        rxCell + 4,
        curY + 4.2,
        size: 6.5,
        bold: true,
        rgb: '0.06 0.09 0.16',
        maxW: 48,
      );
      rxCell += 54;
      _drawText(
        b,
        bd.teacherNames,
        rxCell + 4,
        curY + 4.5,
        size: 5.7,
        rgb: '0.12 0.32 0.68',
        maxW: 92,
      );
      rxCell += 98;
      _drawText(
        b,
        bd.proctorNames,
        rxCell + 4,
        curY + 4.5,
        size: 5.7,
        rgb: '0.68 0.40 0.02',
        maxW: 88,
      );
      rxCell += 94;
      _drawText(
        b,
        bd.pengawasNames,
        rxCell + 4,
        curY + 4.5,
        size: 5.7,
        rgb: '0.38 0.20 0.68',
        maxW: 88,
      );
      rxCell += 94;
      _drawText(
        b,
        '${bd.totalStudents}',
        rxCell + 17,
        curY + 4.2,
        size: 6.3,
        align: 'center',
      );
      rxCell += 34;
      _drawText(
        b,
        '${bd.submittedCount}',
        rxCell + 19,
        curY + 4.2,
        size: 6.3,
        bold: true,
        align: 'center',
      );
      rxCell += 38;
      _drawText(
        b,
        '${bd.passedCount}',
        rxCell + 17,
        curY + 4.2,
        size: 6.3,
        bold: true,
        rgb: '0.04 0.55 0.38',
        align: 'center',
      );
      rxCell += 34;
      _drawText(
        b,
        '${bd.failedCount}',
        rxCell + 17,
        curY + 4.2,
        size: 6.3,
        rgb: '0.88 0.18 0.30',
        align: 'center',
      );
      rxCell += 34;
      _drawText(
        b,
        '${bd.totalFlags}',
        rxCell + 16,
        curY + 4.2,
        size: 6.3,
        rgb: bd.totalFlags > 0 ? '0.85 0.35 0.05' : '0.45 0.50 0.60',
        align: 'center',
      );
      rxCell += 32;
      _drawText(
        b,
        bd.avgScore.toStringAsFixed(1),
        rxCell + 19,
        curY + 4.2,
        size: 6.5,
        bold: true,
        align: 'center',
      );
      rxCell += 38;
      _drawText(
        b,
        '${bd.passRate.toStringAsFixed(0)}%',
        rxCell + 21,
        curY + 4.2,
        size: 6.4,
        bold: true,
        rgb: bd.passRate >= 75 ? '0.04 0.55 0.38' : '0.82 0.48 0.02',
        align: 'center',
      );
      rxCell += 42;

      final double barColW = totalW - 612;
      _drawInlineVectorBar(
        b,
        rxCell + 6,
        curY + 4.5,
        barColW - 14,
        5.8,
        bd.avgScore,
        exam.passingGrade,
      );
      curY += rowH;
    }
  }

  void _buildPerClassStudentPages(double globalAvgScore) {
    const double totalW = pageW - (margin * 2);
    const double rowH = 14.5;
    const double maxBottomY = pageH - 34.0;

    for (final bd in bundles) {
      StringBuffer b = _newPage();
      _drawTopBanner(
        b,
        '${AppHelper.translate('score_and_supervision_recap_class')} ${bd.className}',
        bd.avgScore,
      );

      double curY = _drawClassStudentHeader(b, margin + 54.0, bd, isCont: false);

      for (int i = 0; i < bd.students.length; i++) {
        if (curY + rowH > maxBottomY) {
          b = _newPage();
          _drawTopBanner(
            b,
            '${AppHelper.translate('score_and_supervision_recap_class')} ${bd.className} (${AppHelper.translate('continued_upper')})',
            bd.avgScore,
          );
          curY = _drawClassStudentHeader(b, margin + 54.0, bd, isCont: true);
        }

        final st = bd.students[i];
        final res = bd.resultByStudentId[st.id];
        _fillAndStrokeRect(
          b,
          margin,
          curY,
          totalW,
          rowH,
          i.isEven ? '1 1 1' : '0.97 0.98 1.00',
          '0.88 0.90 0.95',
          0.35,
        );

        String statusStr = AppHelper.translate('not_started');
        String passStr = '-';
        double scoreVal = 0.0;
        String markRatio = '-';
        String answeredStr = '0/0';
        String durationStr = '-';
        int flags = 0;

        if (res != null) {
          scoreVal = res.markPercentage;
          markRatio = '${res.totalMark.toStringAsFixed(1)}/${res.maxMark.toStringAsFixed(0)}';
          answeredStr = '${res.answeredCount}/${res.totalQuestionsCount}';
          durationStr = '${(res.timeSpentSeconds / 60.0).toStringAsFixed(0)}m';
          flags = res.suspiciousAttempts + res.aiSuspiciousAttempts + res.violationLogs.length;

          if (res.status == ExamResultStatus.submitted || res.status == ExamResultStatus.auto_submitted) {
            statusStr = AppHelper.translate('finished');
            final bool isPassed = res.passingStatus == ExamPassingStatus.passed || res.markPercentage >= exam.passingGrade;
            passStr = isPassed ? AppHelper.translate('passed_upper') : AppHelper.translate('failed_upper');
          } else if (res.status == ExamResultStatus.suspended) {
            statusStr = AppHelper.translate('suspended_status');
            passStr = AppHelper.translate('disqualified_upper');
          } else if (res.isPaused || res.status == ExamResultStatus.paused) {
            statusStr = AppHelper.translate('paused_status');
          } else if (res.status == ExamResultStatus.working) {
            statusStr = AppHelper.translate('working_status');
          }
        }

        double cx = margin;
        _drawText(
          b,
          '${i + 1}',
          cx + 12,
          curY + 3.8,
          size: 6.3,
          rgb: '0.35 0.41 0.52',
          align: 'center',
        );
        cx += 24;
        _drawText(
          b,
          st.name ?? '-',
          cx + 5,
          curY + 3.8,
          size: 6.5,
          bold: true,
          rgb: '0.06 0.09 0.16',
          maxW: 170,
        );
        cx += 178;
        _drawText(
          b,
          bd.className,
          cx + 26,
          curY + 3.8,
          size: 6.3,
          align: 'center',
          maxW: 48,
        );
        cx += 52;
        _drawText(
          b,
          statusStr,
          cx + 38,
          curY + 3.8,
          size: 6.3,
          bold: statusStr == AppHelper.translate('finished'),
          rgb: statusStr == AppHelper.translate('finished') ? '0.04 0.55 0.38' : '0.35 0.41 0.52',
          align: 'center',
        );
        cx += 76;
        _drawText(
          b,
          answeredStr,
          cx + 26,
          curY + 3.8,
          size: 6.3,
          align: 'center',
        );
        cx += 52;
        _drawText(
          b,
          markRatio,
          cx + 30,
          curY + 3.8,
          size: 6.3,
          align: 'center',
        );
        cx += 60;
        _drawText(
          b,
          res != null ? scoreVal.toStringAsFixed(1) : '-',
          cx + 24,
          curY + 3.8,
          size: 6.6,
          bold: true,
          align: 'center',
        );
        cx += 48;
        _drawText(
          b,
          passStr,
          cx + 34,
          curY + 3.8,
          size: 6.2,
          bold: true,
          rgb: passStr == AppHelper.translate('passed_upper') ? '0.04 0.55 0.38' : (passStr == '-' ? '0.45 0.50 0.60' : '0.88 0.18 0.30'),
          align: 'center',
        );
        cx += 68;
        _drawText(
          b,
          durationStr,
          cx + 24,
          curY + 3.8,
          size: 6.2,
          align: 'center',
        );
        cx += 48;
        _drawText(
          b,
          '$flags',
          cx + 18,
          curY + 3.8,
          size: 6.3,
          bold: flags > 0,
          rgb: flags > 0 ? '0.88 0.18 0.30' : '0.45 0.50 0.60',
          align: 'center',
        );
        cx += 36;

        final double barW = totalW - 642;
        if (res != null) {
          _drawInlineVectorBar(
            b,
            cx + 6,
            curY + 4.2,
            barW - 14,
            5.6,
            scoreVal,
            exam.passingGrade,
          );
        }
        curY += rowH;
      }
    }
  }

  double _drawClassStudentHeader(
    StringBuffer b,
    double topY,
    _ExamClassReportBundle bd, {
    required bool isCont,
  }) {
    const double totalW = pageW - (margin * 2);

    _fillRect(b, margin, topY, totalW, 16.0, '0.19 0.23 0.48');
    _drawText(
      b,
      isCont
          ? '${AppHelper.translate('classroom').toUpperCase()}: ${bd.className} (${AppHelper.translate('continued_upper')})  |  ${AppHelper.translate('implementation_schedule')}: ${bd.scheduleLabel}'
          : '${AppHelper.translate('classroom').toUpperCase()}: ${bd.className} (${bd.totalStudents} ${AppHelper.translate('participants')})  |  ${AppHelper.translate('average')}: ${bd.avgScore.toStringAsFixed(1)}  |  ${AppHelper.translate('passed')}: ${bd.passedCount}/${bd.submittedCount} (${bd.passRate.toStringAsFixed(0)}%)',
      margin + 8,
      topY + 4.2,
      size: 7.4,
      bold: true,
      rgb: '1 1 1',
    );

    final double staffBarY = topY + 16.0;
    _fillAndStrokeRect(
      b,
      margin,
      staffBarY,
      totalW,
      14.0,
      '0.95 0.96 0.99',
      '0.82 0.85 0.92',
      0.4,
    );
    _drawText(
      b,
      '${AppHelper.translate('subject_teacher')}: ${bd.teacherNames}    •    ${AppHelper.translate('technical_proctor')}: ${bd.proctorNames}    •    ${AppHelper.translate('room_supervisor')}: ${bd.pengawasNames}',
      margin + 8,
      staffBarY + 3.6,
      size: 6.1,
      bold: true,
      rgb: '0.22 0.28 0.42',
      maxW: totalW - 16,
    );

    final double hy = staffBarY + 14.0;
    const double hh = 15.0;
    _fillAndStrokeRect(
      b,
      margin,
      hy,
      totalW,
      hh,
      '0.91 0.93 0.98',
      '0.78 0.82 0.90',
      0.5,
    );

    final cols = <({String label, double w, String align})>[
      (label: 'No', w: 24, align: 'center'),
      (label: AppHelper.translate('participants'), w: 178, align: 'left'),
      (label: AppHelper.translate('classroom'), w: 52, align: 'center'),
      (label: AppHelper.translate('exam_status'), w: 76, align: 'center'),
      (label: AppHelper.translate('answered'), w: 52, align: 'center'),
      (label: AppHelper.translate('points'), w: 60, align: 'center'),
      (label: AppHelper.translate('final_score'), w: 48, align: 'center'),
      (label: AppHelper.translate('graduation_status'), w: 68, align: 'center'),
      (label: AppHelper.translate('duration_label'), w: 48, align: 'center'),
      (label: 'Flag', w: 36, align: 'center'),
      (
        label: AppHelper.translate('score_chart'),
        w: totalW - 642,
        align: 'left',
      ),
    ];

    double cx = margin;
    for (final c in cols) {
      final double tx = c.align == 'center' ? cx + c.w / 2 : cx + 5;
      _drawText(
        b,
        c.label,
        tx,
        hy + 4.0,
        size: 6.3,
        bold: true,
        rgb: '0.12 0.16 0.36',
        align: c.align,
      );
      cx += c.w;
    }
    return hy + hh;
  }

  void _buildQuestionAnalysisPages(double globalAvgScore) {
    if (questionAggs.isEmpty) return;

    const double totalW = pageW - (margin * 2);
    const double rowH = 14.5;
    const double maxBottomY = pageH - 34.0;

    StringBuffer b = _newPage();
    _drawTopBanner(
      b,
      AppHelper.translate('question_accuracy_and_difficulty_analysis'),
      globalAvgScore,
    );
    double curY = _drawQuestionTableHeader(b, margin + 54.0);

    for (int i = 0; i < questionAggs.length; i++) {
      if (curY + rowH > maxBottomY) {
        b = _newPage();
        _drawTopBanner(
          b,
          '${AppHelper.translate('question_accuracy_and_difficulty_analysis')} (${AppHelper.translate('continued_upper')})',
          globalAvgScore,
        );
        curY = _drawQuestionTableHeader(b, margin + 54.0);
      }

      final q = questionAggs[i];
      _fillAndStrokeRect(
        b,
        margin,
        curY,
        totalW,
        rowH,
        i.isEven ? '1 1 1' : '0.97 0.98 1.00',
        '0.88 0.90 0.95',
        0.35,
      );

      double cx = margin;
      _drawText(
        b,
        '#${q.number}',
        cx + 16,
        curY + 3.8,
        size: 6.4,
        bold: true,
        align: 'center',
      );
      cx += 32;
      _drawText(
        b,
        q.questionPreview,
        cx + 6,
        curY + 3.8,
        size: 6.4,
        bold: true,
        maxW: 198,
      );
      cx += 210;
      _drawText(
        b,
        q.maxMark.toStringAsFixed(0),
        cx + 24,
        curY + 3.8,
        size: 6.4,
        align: 'center',
      );
      cx += 48;
      _drawText(
        b,
        '${q.attempts}',
        cx + 26,
        curY + 3.8,
        size: 6.4,
        align: 'center',
      );
      cx += 52;
      _drawText(
        b,
        '${q.correct} (${q.correctRate.toStringAsFixed(0)}%)',
        cx + 38,
        curY + 3.8,
        size: 6.4,
        bold: true,
        rgb: '0.04 0.55 0.38',
        align: 'center',
      );
      cx += 76;
      _drawText(
        b,
        '${q.wrong + q.partial} (${q.wrongRate.toStringAsFixed(0)}%)',
        cx + 38,
        curY + 3.8,
        size: 6.4,
        rgb: '0.88 0.18 0.30',
        align: 'center',
      );
      cx += 76;
      _drawText(
        b,
        '${q.skipped} (${q.skippedRate.toStringAsFixed(0)}%)',
        cx + 34,
        curY + 3.8,
        size: 6.4,
        rgb: '0.45 0.50 0.60',
        align: 'center',
      );
      cx += 68;

      final String diffRgb = q.correctRate >= 75.0 ? '0.04 0.55 0.38' : (q.correctRate >= 45.0 ? '0.82 0.48 0.02' : '0.88 0.18 0.30');
      _drawText(
        b,
        q.difficultyLabel,
        cx + 34,
        curY + 3.8,
        size: 6.4,
        bold: true,
        rgb: diffRgb,
        align: 'center',
      );
      cx += 68;

      final double barW = totalW - 630;
      _drawInlineVectorBar(
        b,
        cx + 6,
        curY + 4.2,
        barW - 14,
        5.6,
        q.correctRate,
        75,
      );
      curY += rowH;
    }
  }

  double _drawQuestionTableHeader(StringBuffer b, double topY) {
    const double totalW = pageW - (margin * 2);
    _fillRect(b, margin, topY, totalW, 16.0, '0.19 0.23 0.48');
    _drawText(
      b,
      '${AppHelper.translate('question_accuracy_and_difficulty_analysis')} (${questionAggs.length} ${AppHelper.translate('items')})',
      margin + 8,
      topY + 4.2,
      size: 7.4,
      bold: true,
      rgb: '1 1 1',
    );

    final double hy = topY + 16.0;
    const double hh = 15.0;
    _fillAndStrokeRect(
      b,
      margin,
      hy,
      totalW,
      hh,
      '0.91 0.93 0.98',
      '0.78 0.82 0.90',
      0.5,
    );

    final cols = <({String label, double w, String align})>[
      (label: 'No', w: 32, align: 'center'),
      (
        label: AppHelper.translate('question_item_identity'),
        w: 210,
        align: 'left',
      ),
      (label: AppHelper.translate('points'), w: 48, align: 'center'),
      (label: AppHelper.translate('appeared'), w: 52, align: 'center'),
      (label: AppHelper.translate('correct'), w: 76, align: 'center'),
      (label: AppHelper.translate('wrong'), w: 76, align: 'center'),
      (label: AppHelper.translate('skipped'), w: 68, align: 'center'),
      (label: AppHelper.translate('difficulty_level'), w: 68, align: 'center'),
      (
        label: AppHelper.translate('question_accuracy_vector_chart'),
        w: totalW - 630,
        align: 'left',
      ),
    ];

    double cx = margin;
    for (final c in cols) {
      final double tx = c.align == 'center' ? cx + c.w / 2 : cx + 6;
      _drawText(
        b,
        c.label,
        tx,
        hy + 4.0,
        size: 6.3,
        bold: true,
        rgb: '0.12 0.16 0.36',
        align: c.align,
      );
      cx += c.w;
    }
    return hy + hh;
  }

  Uint8List buildPdfBytes() {
    double sumWeighted = 0.0;
    int sumSub = 0;
    for (final bd in bundles) {
      sumWeighted += bd.avgScore * bd.submittedCount;
      sumSub += bd.submittedCount;
    }
    final double globalAvg = sumSub > 0 ? sumWeighted / sumSub : 0.0;

    _buildExecutiveAndClassComparisonPages(globalAvg);
    _buildPerClassStudentPages(globalAvg);
    _buildQuestionAnalysisPages(globalAvg);

    final int totalPages = _pages.length;
    for (int i = 0; i < totalPages; i++) {
      _drawPageFooter(_pages[i], i + 1, totalPages);
    }

    final out = StringBuffer();
    final offsets = <int>[0];
    void writeObj(int id, String body) {
      offsets.add(out.toString().length);
      out.write('$id 0 obj\n$body\nendobj\n');
    }

    out.write('%PDF-1.4\n');
    writeObj(1, '<< /Type /Catalog /Pages 2 0 R >>');

    const int firstPageObjId = 5;
    final pageObjIds = <int>[];
    for (int i = 0; i < totalPages; i++) {
      pageObjIds.add(firstPageObjId + (i * 2));
    }

    final kidsRef = pageObjIds.map((id) => '$id 0 R').join(' ');
    writeObj(2, '<< /Type /Pages /Kids [$kidsRef] /Count $totalPages >>');
    writeObj(
      3,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    );
    writeObj(
      4,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    );

    for (int i = 0; i < totalPages; i++) {
      final int pageId = firstPageObjId + (i * 2);
      final int contentId = pageId + 1;
      final String streamContent = _pages[i].toString();

      writeObj(
        pageId,
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pageW.toStringAsFixed(2)} ${pageH.toStringAsFixed(2)}] '
        '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents $contentId 0 R >>',
      );
      writeObj(
        contentId,
        '<< /Length ${streamContent.length} >>\nstream\n$streamContent\nendstream',
      );
    }

    final int xrefOffset = out.toString().length;
    final int totalObjs = offsets.length;
    out.write('xref\n0 $totalObjs\n0000000000 65535 f \n');
    for (int i = 1; i < totalObjs; i++) {
      out.write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    out.write(
      'trailer\n<< /Size $totalObjs /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF\n',
    );

    return Uint8List.fromList(latin1.encode(out.toString()));
  }
}
