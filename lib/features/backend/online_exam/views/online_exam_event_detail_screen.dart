import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/online_exam_event_detail_controller.dart';

List<Color> _softColorfulPair(String seed, {int fallbackIndex = 0}) {
  const pairs = [
    [Color(0xFF6366F1), Color(0xFF38BDF8)], // Soft Indigo -> Sky
    [Color(0xFF14B8A6), Color(0xFF34D399)], // Soft Teal -> Mint
    [Color(0xFFEC4899), Color(0xFFA78BFA)], // Soft Rose -> Lavender
    [Color(0xFFF59E0B), Color(0xFFFB7185)], // Soft Amber -> Coral
    [Color(0xFF8B5CF6), Color(0xFF60A5FA)], // Soft Violet -> Periwinkle
    [Color(0xFF0EA5E9), Color(0xFF2DD4BF)], // Soft Azure -> Aqua
  ];
  final hash = seed.isNotEmpty ? seed.hashCode.abs() : fallbackIndex;
  return pairs[hash % pairs.length];
}

IconData _getEventHeroWatermark(String eventId) {
  const icons = [
    Remix.book_read_line,
    Remix.compass_3_line,
    Remix.award_line,
    Remix.computer_line,
    Remix.file_list_3_line,
    Remix.calendar_check_line,
  ];
  final hash = eventId.isNotEmpty ? eventId.hashCode.abs() : 0;
  return icons[hash % icons.length];
}

({Color bg, Color border, Color text, Color dot}) _getExamStatusBadge(
  BuildContext context,
  ExamStatus status,
) {
  switch (status) {
    case ExamStatus.active:
      return AppTheme.softBadge(context, AppStatusTone.success);
    case ExamStatus.upcoming:
      return AppTheme.softBadge(context, AppStatusTone.info);
    case ExamStatus.completed:
      return AppTheme.softBadge(context, AppStatusTone.neutral);
  }
}

class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyTabBarDelegate({required this.child, this.height = 42.0});

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(child: child);
  }

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  bool shouldRebuild(covariant _StickyTabBarDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}

class OnlineExamEventDetailScreen extends StatefulWidget {
  final String eventId;
  const OnlineExamEventDetailScreen({super.key, required this.eventId});

  @override
  State<OnlineExamEventDetailScreen> createState() => _OnlineExamEventDetailScreenState();
}

class _OnlineExamEventDetailScreenState extends State<OnlineExamEventDetailScreen> with SingleTickerProviderStateMixin {
  late OnlineExamEventDetailController controller;
  late TabController _tabController;
  final ValueNotifier<int> _activeTabIndex = ValueNotifier<int>(0);
  final dateFormat = DateFormat('dd MMM yyyy');

  final ValueNotifier<String> _reportClassId = ValueNotifier<String>('all');
  final ValueNotifier<String> _reportSubjectName = ValueNotifier<String>(
    OnlineExamEventDetailController.allSubjectsKey,
  );
  final ValueNotifier<String> _reportPdfMode = ValueNotifier<String>('full');
  final bool _reportIncludeCharts = true;
  final bool _reportIncludeRanking = true;
  final bool _reportIncludeStaff = true;

  final TextEditingController _searchCtrl = TextEditingController();

  Worker? _exportWorker;
  Worker? _printWorker;
  BuildContext? _exportDialogContext;
  bool _isExportDialogShowing = false;

  Color get _brandBlue => AppTheme.primary(context);
  Color get _ongoingGreen => AppTheme.successColor;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      OnlineExamEventDetailController(context: context, eventId: widget.eventId),
    );

    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (_activeTabIndex.value != _tabController.index) {
        _activeTabIndex.value = _tabController.index;
      }
    });

    _exportWorker = ever(controller.isExporting, (_) => _syncExportLoadingDialog());
    _printWorker = ever(controller.isPrinting, (_) => _syncExportLoadingDialog());
  }

  @override
  void dispose() {
    _exportWorker?.dispose();
    _printWorker?.dispose();
    if (_isExportDialogShowing && _exportDialogContext != null) {
      try {
        Navigator.of(_exportDialogContext!, rootNavigator: true).pop();
      } catch (_) {}
    }
    _tabController.dispose();
    _activeTabIndex.dispose();
    _reportClassId.dispose();
    _reportSubjectName.dispose();
    _reportPdfMode.dispose();
    _searchCtrl.dispose();
    Get.delete<OnlineExamEventDetailController>();
    super.dispose();
  }

  void _syncExportLoadingDialog() {
    final isBusy = controller.isExporting.value || controller.isPrinting.value;

    if (isBusy && !_isExportDialogShowing && mounted) {
      _isExportDialogShowing = true;
      showDialog(
        context: context,
        useRootNavigator: true,
        barrierDismissible: false,
        barrierColor: Colors.black.withOpacity(0.38),
        builder: (dialogCtx) {
          _exportDialogContext = dialogCtx;
          final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;
          final cardBg = AppTheme.cardBg(context);
          final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
          final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
          final textSub = isDark ? const Color(0xFF94A3B8) : AppTheme.neutralColor;

          return PopScope(
            canPop: false,
            child: Center(
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: 260,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor, width: 0.8),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: LoadingAnimationWidget(),
                      ),
                      const SizedBox(height: 12),
                      Obx(() {
                        final printing = controller.isPrinting.value;
                        return Text(
                          printing ? AppHelper.translate("preparing_vector_pdf") : AppHelper.translate("preparing_modern_excel"),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: textMain,
                          ),
                        );
                      }),
                      const SizedBox(height: 4),
                      Obx(() {
                        final statusMsg = controller.exportStatusMessage.value;
                        return Text(
                          statusMsg.isNotEmpty ? statusMsg : AppHelper.translate("please_wait_a_moment"),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: textSub,
                            height: 1.3,
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ).then((_) {
        _isExportDialogShowing = false;
        _exportDialogContext = null;
      });
    } else if (!isBusy && _isExportDialogShowing) {
      if (_exportDialogContext != null) {
        try {
          Navigator.of(_exportDialogContext!, rootNavigator: true).pop();
        } catch (_) {}
      } else if (mounted) {
        try {
          Navigator.of(context, rootNavigator: true).pop();
        } catch (_) {}
      }
      _isExportDialogShowing = false;
      _exportDialogContext = null;
    }
  }

  void _openExamDetail(OnlineExamModel exam) {
    context.push(
      '${AppUrl.onlineExamEvent}/${controller.eventId}/exam-details/${exam.id}',
    );
  }

  void _showSubjectFilterBottomSheet(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final cardBg = AppTheme.cardBg(context);
    final borderColor = AppTheme.borderColor(context);
    final textMain = AppTheme.textMain(context);
    final textSub = AppTheme.textSub(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480, maxHeight: 460),
            child: Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                border: Border.all(color: borderColor, width: 0.8),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 32,
                          height: 3,
                          decoration: BoxDecoration(
                            color: borderColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppHelper.translate("filter_subjects"),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: textMain,
                              ),
                            ),
                            InkWell(
                              onTap: () => Navigator.pop(context),
                              borderRadius: BorderRadius.circular(20),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Remix.close_line,
                                  size: 16,
                                  color: textSub,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(color: borderColor, height: 14, thickness: 0.6),
                      Flexible(
                        child: Obx(
                          () => ListView.builder(
                            shrinkWrap: true,
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            itemCount: controller.availableSubjects.length,
                            itemBuilder: (context, index) {
                              final subject = controller.availableSubjects[index];
                              final isSelected = controller.selectedSubjectFilter.value == subject;
                              final displayLabel = subject == OnlineExamEventDetailController.allSubjectsKey ? AppHelper.translate("all_subjects") : subject;

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: ListTile(
                                  dense: true,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  tileColor: isSelected ? _brandBlue.withOpacity(0.08) : Colors.transparent,
                                  title: Text(
                                    displayLabel,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                      color: isSelected ? _brandBlue : textMain,
                                    ),
                                  ),
                                  trailing: isSelected
                                      ? Icon(
                                          Remix.check_line,
                                          size: 15,
                                          color: _brandBlue,
                                        )
                                      : null,
                                  onTap: () {
                                    controller.selectSubjectFilter(subject);
                                    Navigator.pop(context);
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showEventInfoBottomSheet(BuildContext context, ExamEventModel event) {
    final isDark = AppTheme.isDark(context);
    final cardBg = AppTheme.cardBg(context);
    final subtleBg = AppTheme.subtleBg(context);
    final borderColor = AppTheme.borderColor(context);
    final textMain = AppTheme.textMain(context);
    final textSub = AppTheme.textSub(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                border: Border.all(color: borderColor, width: 0.8),
              ),
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 32,
                        height: 3,
                        decoration: BoxDecoration(
                          color: borderColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppHelper.translate("online_exam_details"),
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: textMain,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                event.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: textSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () => Navigator.pop(context),
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Remix.close_line,
                              size: 16,
                              color: textSub,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _buildCleanInfoPill(
                          icon: Remix.calendar_line,
                          text: "${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}",
                          subtleBg: subtleBg,
                          borderColor: borderColor,
                          textSub: textSub,
                        ),
                        _buildCleanInfoPill(
                          icon: Remix.book_read_line,
                          text: AppHelper.translate(
                            "academic_year_sem",
                            args: [event.academicYear, event.semester],
                          ),
                          subtleBg: subtleBg,
                          borderColor: borderColor,
                          textSub: textSub,
                        ),
                        _buildCleanInfoPill(
                          icon: Remix.bookmark_line,
                          text: event.type.toUpperCase(),
                          subtleBg: subtleBg,
                          borderColor: borderColor,
                          textSub: textSub,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppHelper.translate("description"),
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 11.5,
                        color: textMain,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: subtleBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: borderColor, width: 0.6),
                      ),
                      child: Text(
                        (event.description == null || event.description!.trim().isEmpty) ? AppHelper.translate("no_description") : event.description!,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.4,
                          color: textSub,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCleanInfoPill({
    required IconData icon,
    required String text,
    required Color subtleBg,
    required Color borderColor,
    required Color textSub,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
      decoration: BoxDecoration(
        color: subtleBg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: borderColor, width: 0.6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: textSub),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w400,
              color: textSub,
            ),
          ),
        ],
      ),
    );
  }

  void _showInteractiveReportDialog(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    final cardBg = AppTheme.cardBg(context);
    final subtleBg = AppTheme.subtleBg(context);
    final borderColor = AppTheme.borderColor(context);
    final textMain = AppTheme.textMain(context);
    final textSub = AppTheme.textSub(context);

    final sortedClasses = controller.classroomsMap.values.toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

    _reportSubjectName.value = controller.selectedSubjectFilter.value;
    if (_reportClassId.value != 'all' && !controller.classroomsMap.containsKey(_reportClassId.value)) {
      _reportClassId.value = 'all';
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 20,
          ),
          backgroundColor: cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: borderColor, width: 0.8),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppHelper.translate("report_center_title"),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textMain,
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(dialogContext),
                        borderRadius: BorderRadius.circular(20),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Remix.close_line,
                            size: 16,
                            color: textSub,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: ValueListenableBuilder<String>(
                          valueListenable: _reportClassId,
                          builder: (context, selectedClass, _) {
                            return _buildDropdownField(
                              context: context,
                              label: AppHelper.translate("select_class"),
                              value: selectedClass,
                              subtleBg: subtleBg,
                              borderColor: borderColor,
                              textMain: textMain,
                              items: [
                                DropdownMenuItem(
                                  value: 'all',
                                  child: Text(
                                    AppHelper.translate("all_classes"),
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                                ...sortedClasses.map(
                                  (c) => DropdownMenuItem(
                                    value: c.id ?? '',
                                    child: Text(
                                      c.name ?? AppHelper.translate("class_label"),
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) _reportClassId.value = v;
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ValueListenableBuilder<String>(
                          valueListenable: _reportSubjectName,
                          builder: (context, selectedSubj, _) {
                            final validSubj = controller.availableSubjects.contains(selectedSubj) ? selectedSubj : OnlineExamEventDetailController.allSubjectsKey;
                            return _buildDropdownField(
                              context: context,
                              label: AppHelper.translate("filter_subjects"),
                              value: validSubj,
                              subtleBg: subtleBg,
                              borderColor: borderColor,
                              textMain: textMain,
                              items: controller.availableSubjects.map((subj) {
                                final label = subj == OnlineExamEventDetailController.allSubjectsKey ? AppHelper.translate("all_subjects") : subj;
                                return DropdownMenuItem(
                                  value: subj,
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                );
                              }).toList(),
                              onChanged: (v) {
                                if (v != null) _reportSubjectName.value = v;
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ValueListenableBuilder<String>(
                    valueListenable: _reportPdfMode,
                    builder: (context, modeVal, _) {
                      return Row(
                        children: [
                          Expanded(
                            child: _buildSimpleModePill(
                              label: AppHelper.translate("report_mode_full"),
                              isSelected: modeVal == 'full',
                              onTap: () => _reportPdfMode.value = 'full',
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildSimpleModePill(
                              label: AppHelper.translate("report_mode_matrix"),
                              isSelected: modeVal == 'matrix_only',
                              onTap: () => _reportPdfMode.value = 'matrix_only',
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildSimpleModePill(
                              label: AppHelper.translate("report_mode_detail"),
                              isSelected: modeVal == 'detail_only',
                              onTap: () => _reportPdfMode.value = 'detail_only',
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            controller.exportAllResultsToExcel(
                              context,
                              classFilterId: _reportClassId.value,
                              subjectFilterName: _reportSubjectName.value,
                              includeStaffInfo: _reportIncludeStaff,
                              includeRanking: _reportIncludeRanking,
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 10,
                            ),
                            side: BorderSide(color: borderColor, width: 0.8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          icon: Icon(
                            Remix.file_excel_2_line,
                            size: 14,
                            color: _ongoingGreen,
                          ),
                          label: Text(
                            AppHelper.translate("export_excel"),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            controller.printDetailedReportPdf(
                              context,
                              classFilterId: _reportClassId.value,
                              subjectFilterName: _reportSubjectName.value,
                              reportMode: _reportPdfMode.value,
                              includeVectorCharts: _reportIncludeCharts,
                              includeStaffInfo: _reportIncludeStaff,
                              includeRanking: _reportIncludeRanking,
                            );
                          },
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 10,
                            ),
                            backgroundColor: _brandBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          icon: const Icon(Remix.printer_line, size: 14),
                          label: Text(
                            AppHelper.translate("print_pdf"),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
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

  Widget _buildSimpleModePill({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: isSelected ? _brandBlue.withOpacity(0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? _brandBlue : borderColor,
            width: isSelected ? 0.9 : 0.6,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? _brandBlue : textSub,
          ),
        ),
      ),
    );
  }

  Widget _buildDropdownField({
    required BuildContext context,
    required String label,
    required String value,
    required Color subtleBg,
    required Color borderColor,
    required Color textMain,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 10.5,
            color: textMain,
          ),
        ),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          value: value,
          isExpanded: true,
          style: TextStyle(fontSize: 11.5, color: textMain),
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 7,
            ),
            filled: true,
            fillColor: subtleBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: borderColor, width: 0.6),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: borderColor, width: 0.6),
            ),
            isDense: true,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ],
    );
  }

  // ===========================================================================
  // GOOGLE CLASSROOM STREAM HERO BANNER + CLEAN FILTER HEADER
  // ===========================================================================

  Widget _buildCleanEventHeader(
    BuildContext context,
    ExamEventModel event,
    bool isDark,
    bool isMobile,
  ) {
    final textMain = AppTheme.textMain(context);
    final textSub = AppTheme.textSub(context);
    final borderColor = AppTheme.borderColor(context);
    final subtleBg = AppTheme.subtleBg(context);
    final bannerColors = _softColorfulPair(event.id);
    final bannerWatermark = _getEventHeroWatermark(event.id);

    final int totalCount = controller.filteredAllExams.length;
    final int todayCount = controller.activeExams.length;
    final int upcomingCount = controller.upcomingExams.length;
    final int completedCount = controller.completedExams.length;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isMobile ? 14 : 22,
        14,
        isMobile ? 14 : 22,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Modern Minimalist Event Hero Card with Soft Ambient Overlay
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppTheme.cardBg(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: bannerColors.first.withOpacity(isDark ? 0.30 : 0.20), width: 0.8),
              boxShadow: [
                BoxShadow(
                  color: bannerColors.first.withOpacity(isDark ? 0.12 : 0.07),
                  blurRadius: 18,
                  spreadRadius: -4,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13.5),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            bannerColors.first.withOpacity(isDark ? 0.20 : 0.11),
                            bannerColors.last.withOpacity(isDark ? 0.10 : 0.05),
                            Colors.transparent,
                          ],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 16,
                    bottom: -6,
                    child: Icon(
                      bannerWatermark,
                      size: 66,
                      color: bannerColors.first.withOpacity(isDark ? 0.09 : 0.055),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isMobile ? 14 : 18,
                      12,
                      isMobile ? 14 : 18,
                      14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7.5,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: bannerColors.first.withOpacity(isDark ? 0.18 : 0.10),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: bannerColors.first.withOpacity(0.28),
                                  width: 0.7,
                                ),
                              ),
                              child: Text(
                                event.type.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: bannerColors.first,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                            _buildCleanInfoPill(
                              icon: Remix.calendar_line,
                              text: "${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}",
                              subtleBg: subtleBg,
                              borderColor: borderColor,
                              textSub: textSub,
                            ),
                            _buildCleanInfoPill(
                              icon: Remix.book_read_line,
                              text: AppHelper.translate(
                                "academic_year_sem",
                                args: [event.academicYear, event.semester],
                              ),
                              subtleBg: subtleBg,
                              borderColor: borderColor,
                              textSub: textSub,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          event.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: isMobile ? 15 : 17,
                            height: 1.25,
                            color: textMain,
                            letterSpacing: -0.15,
                          ),
                        ),
                        if (event.description != null && event.description!.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            event.description!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: textSub,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // 2. Proportional 4-KPI Status Cards (2x2 on Mobile, 4-Column Row on Tablet/Desktop)
          ValueListenableBuilder<int>(
            valueListenable: _activeTabIndex,
            builder: (context, activeIdx, _) {
              final cards = [
                _buildFlatMetricCard(
                  icon: Remix.file_list_3_line,
                  label: AppHelper.translate("total_exams_short"),
                  count: totalCount,
                  accentBarColor: const Color(0xFF6366F1),
                  isActive: activeIdx == 0,
                  onTap: () => _tabController.animateTo(0),
                  isDark: isDark,
                  subtleBg: subtleBg,
                  borderColor: borderColor,
                  textMain: textMain,
                  textSub: textSub,
                ),
                _buildFlatMetricCard(
                  icon: Remix.pulse_line,
                  label: AppHelper.translate("status_ongoing"),
                  count: todayCount,
                  accentBarColor: const Color(0xFF10B981),
                  hasLiveDot: todayCount > 0,
                  isActive: activeIdx == 1,
                  onTap: () => _tabController.animateTo(1),
                  isDark: isDark,
                  subtleBg: subtleBg,
                  borderColor: borderColor,
                  textMain: textMain,
                  textSub: textSub,
                ),
                _buildFlatMetricCard(
                  icon: Remix.time_line,
                  label: AppHelper.translate("status_upcoming"),
                  count: upcomingCount,
                  accentBarColor: const Color(0xFF0EA5E9),
                  isActive: activeIdx == 2,
                  onTap: () => _tabController.animateTo(2),
                  isDark: isDark,
                  subtleBg: subtleBg,
                  borderColor: borderColor,
                  textMain: textMain,
                  textSub: textSub,
                ),
                _buildFlatMetricCard(
                  icon: Remix.checkbox_circle_line,
                  label: AppHelper.translate("status_finished"),
                  count: completedCount,
                  accentBarColor: const Color(0xFF8B5CF6),
                  isActive: activeIdx == 3,
                  onTap: () => _tabController.animateTo(3),
                  isDark: isDark,
                  subtleBg: subtleBg,
                  borderColor: borderColor,
                  textMain: textMain,
                  textSub: textSub,
                ),
              ];

              if (isMobile) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: cards[0]),
                        const SizedBox(width: 8),
                        Expanded(child: cards[1]),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: cards[2]),
                        const SizedBox(width: 8),
                        Expanded(child: cards[3]),
                      ],
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 8),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 8),
                  Expanded(child: cards[2]),
                  const SizedBox(width: 8),
                  Expanded(child: cards[3]),
                ],
              );
            },
          ),
          const SizedBox(height: 10),

          // 3. Ongoing Exam Quick Spotlight
          if (todayCount > 0) ...[
            _buildOngoingExamSpotlight(
              exam: controller.activeExams.first,
              isDark: isDark,
              subtleBg: subtleBg,
              borderColor: borderColor,
              textMain: textMain,
              textSub: textSub,
            ),
            const SizedBox(height: 10),
          ],

          // 4. Search Input + Subject Filter Button
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _searchCtrl,
                    builder: (context, val, _) {
                      return TextField(
                        controller: _searchCtrl,
                        onChanged: controller.setSearchQuery,
                        style: TextStyle(fontSize: 11.5, color: textMain),
                        decoration: InputDecoration(
                          hintText: AppHelper.translate(
                            "search_exam_or_subject_hint",
                          ),
                          hintStyle: TextStyle(
                            fontSize: 11.5,
                            color: textSub.withOpacity(0.75),
                          ),
                          prefixIcon: Icon(
                            Remix.search_line,
                            size: 14,
                            color: textSub,
                          ),
                          suffixIcon: val.text.isNotEmpty
                              ? IconButton(
                                  padding: EdgeInsets.zero,
                                  icon: Icon(
                                    Remix.close_circle_fill,
                                    size: 14,
                                    color: textSub,
                                  ),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    controller.setSearchQuery('');
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 0,
                          ),
                          filled: true,
                          fillColor: subtleBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: borderColor, width: 0.8),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(color: borderColor, width: 0.8),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide(
                              color: _brandBlue,
                              width: 1.0,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => _showSubjectFilterBottomSheet(context),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? _brandBlue.withOpacity(0.08) : subtleBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? _brandBlue : borderColor,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.filter_3_line,
                        size: 13.5,
                        color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? _brandBlue : textSub,
                      ),
                      if (!isMobile) ...[
                        const SizedBox(width: 5),
                        Text(
                          controller.selectedSubjectFilter.value == OnlineExamEventDetailController.allSubjectsKey ? AppHelper.translate("filter_subjects") : controller.selectedSubjectFilter.value,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? FontWeight.w600 : FontWeight.w400,
                            color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? _brandBlue : textSub,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),

          if (controller.availableSubjects.length > 2) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 24,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: controller.availableSubjects.length,
                separatorBuilder: (_, __) => const SizedBox(width: 5),
                itemBuilder: (context, idx) {
                  final subj = controller.availableSubjects[idx];
                  final isSelected = controller.selectedSubjectFilter.value == subj;
                  final label = subj == OnlineExamEventDetailController.allSubjectsKey ? AppHelper.translate("all_subjects") : subj;

                  return InkWell(
                    onTap: () => controller.selectSubjectFilter(subj),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8.5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? _brandBlue.withOpacity(0.08) : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? _brandBlue : borderColor,
                          width: isSelected ? 0.9 : 0.7,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                          color: isSelected ? _brandBlue : textSub,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOngoingExamSpotlight({
    required OnlineExamModel exam,
    required bool isDark,
    required Color subtleBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final subjectName = controller.getSubjectName(exam.subjectId);
    final relTime = controller.getExamRelativeTimeText(exam);
    final activeStyle = _getExamStatusBadge(context, ExamStatus.active);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openExamDetail(exam),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: subtleBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor, width: 0.8),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: activeStyle.bg,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: activeStyle.border, width: 0.6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 4.5,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: activeStyle.dot,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      AppHelper.translate("happening_now"),
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: activeStyle.text,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$subjectName • ${exam.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: textMain,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                relTime,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w400,
                  color: textSub,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Remix.arrow_right_s_line,
                size: 14,
                color: _brandBlue,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFlatMetricCard({
    required IconData icon,
    required String label,
    required int count,
    required Color accentBarColor,
    required bool isActive,
    required VoidCallback? onTap,
    required bool isDark,
    required Color subtleBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
    bool hasLiveDot = false,
  }) {
    final cardBg = AppTheme.cardBg(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 84),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            colors: [
              accentBarColor.withOpacity(isActive ? (isDark ? 0.20 : 0.11) : (isDark ? 0.12 : 0.055)),
              Colors.transparent,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: isActive ? accentBarColor.withOpacity(0.65) : accentBarColor.withOpacity(isDark ? 0.28 : 0.18),
            width: isActive ? 1.0 : 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: accentBarColor.withOpacity(isDark ? 0.08 : 0.045),
              blurRadius: 12,
              spreadRadius: -3,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                      color: isActive ? accentBarColor : textSub,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: accentBarColor.withOpacity(isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 15, color: accentBarColor),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: textMain,
                letterSpacing: -0.3,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB CONTENT BUILDER (Grouped or Filtered)
  // ==========================================

  Widget _buildSliverTabContent({
    required int tabIdx,
    required List<OnlineExamModel> allList,
    required List<OnlineExamModel> activeList,
    required List<OnlineExamModel> upcomingList,
    required List<OnlineExamModel> completedList,
    required bool isDark,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
  }) {
    final List<OnlineExamModel> targetList = tabIdx == 0
        ? allList
        : tabIdx == 1
        ? activeList
        : tabIdx == 2
        ? upcomingList
        : completedList;

    final String emptyMsg = tabIdx == 1
        ? AppHelper.translate("no_active_exams_today")
        : tabIdx == 2
        ? AppHelper.translate("no_upcoming_exams")
        : AppHelper.translate("no_exam_history");

    if (targetList.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Remix.stack_line,
                  size: 28,
                  color: textSub.withOpacity(0.35),
                ),
                const SizedBox(height: 8),
                Text(
                  emptyMsg,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: textSub,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        ResponsiveBuilder.isDesktop(context) ? 22 : 14,
        12,
        ResponsiveBuilder.isDesktop(context) ? 22 : 14,
        ResponsiveBuilder.isDesktop(context) ? 28 : 68,
      ),
      sliver: SliverToBoxAdapter(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;
            final nonEmptyCats = (activeList.isNotEmpty ? 1 : 0) + (upcomingList.isNotEmpty ? 1 : 0) + (completedList.isNotEmpty ? 1 : 0);

            if (tabIdx == 0 && nonEmptyCats > 1) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (activeList.isNotEmpty) ...[
                    _buildExamSectionHeader(
                      title: AppHelper.translate("ongoing_exams_deck_title"),
                      count: activeList.length,
                      status: ExamStatus.active,
                      isDark: isDark,
                      textMain: textMain,
                    ),
                    const SizedBox(height: 8),
                    _buildResponsiveExamsCollection(
                      exams: activeList,
                      maxWidth: maxWidth,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (upcomingList.isNotEmpty) ...[
                    _buildExamSectionHeader(
                      title: AppHelper.translate("upcoming_exams_deck_title"),
                      count: upcomingList.length,
                      status: ExamStatus.upcoming,
                      isDark: isDark,
                      textMain: textMain,
                    ),
                    const SizedBox(height: 8),
                    _buildResponsiveExamsCollection(
                      exams: upcomingList,
                      maxWidth: maxWidth,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (completedList.isNotEmpty) ...[
                    _buildExamSectionHeader(
                      title: AppHelper.translate("finished_exams_deck_title"),
                      count: completedList.length,
                      status: ExamStatus.completed,
                      isDark: isDark,
                      textMain: textMain,
                    ),
                    const SizedBox(height: 8),
                    _buildResponsiveExamsCollection(
                      exams: completedList,
                      maxWidth: maxWidth,
                      isDark: isDark,
                    ),
                  ],
                ],
              );
            }

            return _buildResponsiveExamsCollection(
              exams: targetList,
              maxWidth: maxWidth,
              isDark: isDark,
            );
          },
        ),
      ),
    );
  }

  Widget _buildExamSectionHeader({
    required String title,
    required int count,
    required ExamStatus status,
    required bool isDark,
    required Color textMain,
  }) {
    final badgeStyle = _getExamStatusBadge(context, status);

    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: badgeStyle.dot,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: textMain,
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1),
          decoration: BoxDecoration(
            color: badgeStyle.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: badgeStyle.border, width: 0.6),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: badgeStyle.text,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResponsiveExamsCollection({
    required List<OnlineExamModel> exams,
    required double maxWidth,
    required bool isDark,
  }) {
    final bool useTwoColumns = maxWidth >= 680;

    if (!useTwoColumns) {
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: exams.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) => _buildClassroomFlatExamCard(
          context,
          exams[index],
          index,
          isDark,
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: exams.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisExtent: 122,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemBuilder: (context, index) => _buildClassroomFlatExamCard(
        context,
        exams[index],
        index,
        isDark,
      ),
    );
  }

  // ===========================================================================
  // GOOGLE CLASSROOM CLASSWORK-STYLE FLAT EXAM CARD
  // - Single cohesive flat left accent bar + date block
  // - Clean neutral white/slate body with soft status badge
  // ===========================================================================

  Widget _buildClassroomFlatExamCard(
    BuildContext context,
    OnlineExamModel exam,
    int index,
    bool isDark,
  ) {
    final relevantClassIds = controller.getRelevantClassIds(exam);
    final subjectName = controller.getSubjectName(exam.subjectId);
    final examStatus = controller.determineExamStatus(exam);
    final statusBadgeText = controller.getExamStatusBadgeText(exam);
    final relativeTime = controller.getExamRelativeTimeText(exam);
    final studentResult = controller.getStudentResultForExam(exam.id);
    final statusStyle = _getExamStatusBadge(context, examStatus);

    final textMain = AppTheme.textMain(context);
    final textSub = AppTheme.textSub(context);
    final borderColor = AppTheme.borderColor(context);
    final cardSurface = isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF);
    final subtleBg = AppTheme.subtleBg(context);

    final subjectPair = _softColorfulPair(exam.subjectId, fallbackIndex: index);
    final Color subjectAccent = subjectPair.first;

    final monthFormat = DateFormat('MMM');
    final dayFormat = DateFormat('dd');
    final timeFormat = DateFormat('HH:mm');

    DateTime earliestStart = controller.getExamEarliestStart(exam) ?? DateTime.now();
    DateTime latestEnd = controller.getExamLatestEnd(exam) ?? earliestStart.add(Duration(minutes: exam.durationMinutes));

    return Container(
      key: ValueKey('event_exam_${exam.id}'),
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: subjectAccent.withOpacity(isDark ? 0.28 : 0.20), width: 0.8),
        boxShadow: [
          BoxShadow(
            color: subjectAccent.withOpacity(isDark ? 0.08 : 0.05),
            blurRadius: 12,
            spreadRadius: -3,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openExamDetail(exam),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 2. Clean Flat Date & Time Block
                  Container(
                    width: 64,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          subjectAccent.withOpacity(isDark ? 0.18 : 0.09),
                          subjectPair.last.withOpacity(isDark ? 0.08 : 0.04),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      border: Border(
                        right: BorderSide(color: borderColor, width: 0.6),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          monthFormat.format(earliestStart).toUpperCase(),
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
                            color: subjectAccent,
                            letterSpacing: 0.4,
                          ),
                        ),
                        Text(
                          dayFormat.format(earliestStart),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: textMain,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          timeFormat.format(earliestStart),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                            color: textSub,
                          ),
                        ),
                        Text(
                          timeFormat.format(latestEnd),
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w400,
                            color: textSub.withOpacity(0.75),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 3. Clean Neutral Exam Body
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(11, 8, 10, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Top Row: Subject Label + Soft Semantic Status Badge + Student Score
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  (exam.code != null && exam.code!.trim().isNotEmpty) ? '$subjectName • ${exam.code}' : subjectName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: subjectAccent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: statusStyle.bg,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: statusStyle.border,
                                    width: 0.5,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 4.5,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: statusStyle.dot,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 3.5),
                                    Text(
                                      statusBadgeText,
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w500,
                                        color: statusStyle.text,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (studentResult != null) ...[
                                const SizedBox(width: 5),
                                _buildStudentAttemptBadge(
                                  studentResult,
                                  isDark: isDark,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),

                          // Exam Title
                          Text(
                            exam.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                              height: 1.2,
                              color: textMain,
                            ),
                          ),
                          const SizedBox(height: 4),

                          // Classes & Countdown Row
                          Row(
                            children: [
                              Icon(
                                Remix.group_line,
                                size: 11,
                                color: textSub,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  controller.getClassNames(relevantClassIds),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: textSub,
                                  ),
                                ),
                              ),
                              if (examStatus != ExamStatus.completed) ...[
                                const SizedBox(width: 6),
                                Text(
                                  relativeTime,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w400,
                                    color: textSub,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),

                          // Bottom Metrics Row: Questions, Duration, KKM + Arrow
                          Row(
                            children: [
                              Icon(
                                Remix.file_text_line,
                                size: 11,
                                color: textSub,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                "${exam.numberOfQuestions ?? exam.questions?.length ?? 0} ${AppHelper.translate("questions_count")}",
                                style: TextStyle(
                                  fontSize: 10,
                                  color: textSub,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 5),
                                child: Text(
                                  "•",
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: textSub.withOpacity(0.4),
                                  ),
                                ),
                              ),
                              Icon(
                                Remix.time_line,
                                size: 11,
                                color: textSub,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                "${exam.durationMinutes} ${AppHelper.translate("minutes_count")}",
                                style: TextStyle(
                                  fontSize: 10,
                                  color: textSub,
                                ),
                              ),
                              if (exam.passingGrade != null) ...[
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 5),
                                  child: Text(
                                    "•",
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: textSub.withOpacity(0.4),
                                    ),
                                  ),
                                ),
                                Text(
                                  "KKM ${exam.passingGrade}",
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                    color: textSub,
                                  ),
                                ),
                              ],
                              const Spacer(),
                              Icon(
                                Remix.arrow_right_s_line,
                                size: 15,
                                color: textSub,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStudentAttemptBadge(
    ExamResultModel result, {
    required bool isDark,
  }) {
    final isDone = result.status == ExamResultStatus.submitted || result.status == ExamResultStatus.auto_submitted || result.status == ExamResultStatus.suspended;

    if (isDone) {
      final isPassed = result.passingStatus == ExamPassingStatus.passed;
      final badge = AppTheme.softBadge(
        context,
        isPassed ? AppStatusTone.success : AppStatusTone.danger,
      );
      final scoreStr = result.markPercentage % 1 == 0 ? result.markPercentage.toInt().toString() : result.markPercentage.toStringAsFixed(1);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
        decoration: BoxDecoration(
          color: badge.bg,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          '$scoreStr%',
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: badge.text,
          ),
        ),
      );
    }

    final warnBadge = AppTheme.softBadge(context, AppStatusTone.warning);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
      decoration: BoxDecoration(
        color: warnBadge.bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        AppHelper.translate("in_progress_caps"),
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w500,
          color: warnBadge.text,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;
    final Color scaffoldBg = AppTheme.scaffoldBg(context);
    final Color cardBg = AppTheme.cardBg(context);
    final Color borderColor = AppTheme.borderColor(context);
    final Color textMain = AppTheme.textMain(context);
    final Color textSub = AppTheme.textSub(context);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Text(
          AppHelper.translate("exam_event_details_title"),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: textSub,
            letterSpacing: 1.0,
          ),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_line, size: 19),
        ),
        actions: [
          Obx(() {
            if (controller.event.value == null) return const SizedBox.shrink();

            final event = controller.event.value!;
            final hasFilter = controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey;
            final canReport = controller.canAccessReports;

            return Padding(
              padding: const EdgeInsets.only(right: 6.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (canReport)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Tooltip(
                        message: AppHelper.translate("report_center_title"),
                        child: InkWell(
                          onTap: () => _showInteractiveReportDialog(context),
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _brandBlue.withOpacity(isDark ? 0.18 : 0.09),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: _brandBlue.withOpacity(0.28),
                                width: 0.8,
                              ),
                            ),
                            child: Icon(
                              Remix.file_chart_2_line,
                              color: _brandBlue,
                              size: 17,
                            ),
                          ),
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: AppHelper.translate("online_exam_details"),
                    onPressed: () => _showEventInfoBottomSheet(context, event),
                    icon: Icon(
                      Remix.information_line,
                      color: textMain,
                      size: 18,
                    ),
                  ),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Theme(
                        data: Theme.of(context).copyWith(
                          popupMenuTheme: PopupMenuThemeData(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(color: borderColor, width: 0.8),
                            ),
                            elevation: 3,
                          ),
                        ),
                        child: PopupMenuButton<String>(
                          icon: Icon(
                            Remix.more_2_fill,
                            color: textMain,
                            size: 18,
                          ),
                          color: cardBg,
                          onSelected: (value) {
                            if (value == 'filter') {
                              _showSubjectFilterBottomSheet(context);
                            } else if (value == 'detail') {
                              _showEventInfoBottomSheet(context, event);
                            } else if (value == 'report_hub') {
                              _showInteractiveReportDialog(context);
                            } else if (value == 'export') {
                              controller.exportAllResultsToExcel(context);
                            } else if (value == 'print_detail_pdf') {
                              controller.printDetailedReportPdf(context);
                            }
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'filter',
                              height: 36,
                              child: Row(
                                children: [
                                  Icon(
                                    Remix.filter_3_line,
                                    size: 14,
                                    color: textSub,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppHelper.translate("filter_subjects"),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w400,
                                      color: textMain,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'detail',
                              height: 36,
                              child: Row(
                                children: [
                                  Icon(
                                    Remix.information_line,
                                    size: 14,
                                    color: textSub,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppHelper.translate("online_exam_details"),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w400,
                                      color: textMain,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (canReport) ...[
                              PopupMenuDivider(height: 1, color: borderColor),
                              PopupMenuItem(
                                value: 'report_hub',
                                height: 36,
                                child: Row(
                                  children: [
                                    Icon(
                                      Remix.file_chart_2_line,
                                      size: 14,
                                      color: _brandBlue,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      AppHelper.translate("report_center_title"),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: _brandBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'export',
                                height: 36,
                                child: Row(
                                  children: [
                                    Icon(
                                      Remix.file_excel_2_line,
                                      size: 14,
                                      color: _ongoingGreen,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      AppHelper.translate("recap_all_scores"),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w400,
                                        color: textMain,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'print_detail_pdf',
                                height: 36,
                                child: Row(
                                  children: [
                                    const Icon(
                                      Remix.ri_file_pdf_2_line,
                                      size: 14,
                                      color: Color(0xFFEF4444),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      AppHelper.translate("detailed_report_pdf"),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w400,
                                        color: textMain,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (hasFilter)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: _brandBlue,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: scaffoldBg,
                                width: 1.2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1020),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isMobile ? 0 : 16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              border: Border.all(color: borderColor, width: 0.8),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              child: Stack(
                children: [
                  Obx(() {
                    if (controller.event.value == null && !controller.isLoading.value) {
                      return Center(
                        child: Text(AppHelper.translate("event_not_found")),
                      );
                    }

                    final event = controller.event.value;
                    if (event == null) return const SizedBox.shrink();

                    final allList = controller.filteredAllExams.toList();
                    final activeList = controller.activeExams.toList();
                    final upcomingList = controller.upcomingExams.toList();
                    final completedList = controller.completedExams.toList();
                    final _ = controller.studentExamResultsMap.length;

                    return ValueListenableBuilder<int>(
                      valueListenable: _activeTabIndex,
                      builder: (context, tabIdx, _) {
                        return CustomScrollView(
                          physics: const BouncingScrollPhysics(),
                          slivers: [
                            SliverToBoxAdapter(
                              child: _buildCleanEventHeader(
                                context,
                                event,
                                isDark,
                                isMobile,
                              ),
                            ),
                            SliverPersistentHeader(
                              pinned: true,
                              delegate: _StickyTabBarDelegate(
                                height: 42.0,
                                child: Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    border: Border(
                                      top: BorderSide(
                                        color: borderColor.withOpacity(0.6),
                                        width: 0.6,
                                      ),
                                      bottom: BorderSide(color: borderColor, width: 0.6),
                                    ),
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: TabBar(
                                      controller: _tabController,
                                      isScrollable: true,
                                      tabAlignment: TabAlignment.start,
                                      indicatorSize: TabBarIndicatorSize.label,
                                      dividerColor: Colors.transparent,
                                      indicatorWeight: 2.0,
                                      indicatorColor: _brandBlue,
                                      labelColor: _brandBlue,
                                      labelStyle: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 11.5,
                                      ),
                                      unselectedLabelColor: textSub,
                                      unselectedLabelStyle: const TextStyle(
                                        fontWeight: FontWeight.w400,
                                        fontSize: 11.5,
                                      ),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isMobile ? 8 : 14,
                                      ),
                                      tabs: [
                                        Tab(
                                          text: '${AppHelper.translate("status_all")} (${allList.length})',
                                        ),
                                        Tab(
                                          text: '${AppHelper.translate("status_ongoing")} (${activeList.length})',
                                        ),
                                        Tab(
                                          text: '${AppHelper.translate("status_upcoming")} (${upcomingList.length})',
                                        ),
                                        Tab(
                                          text: '${AppHelper.translate("status_finished")} (${completedList.length})',
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            _buildSliverTabContent(
                              tabIdx: tabIdx,
                              allList: allList,
                              activeList: activeList,
                              upcomingList: upcomingList,
                              completedList: completedList,
                              isDark: isDark,
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                            ),
                          ],
                        );
                      },
                    );
                  }),
                  Obx(() {
                    if (controller.isLoading.value) {
                      return Container(
                        color: cardBg.withOpacity(0.85),
                        child: const Center(
                          child: CupertinoActivityIndicator(),
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
