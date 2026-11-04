import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/online_exam_event_detail_controller.dart';

// --- DELEGATE UNTUK STICKY TABBAR ---
class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyTabBarDelegate({required this.child, this.height = 46.0});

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

  // Interactive Grade Report Settings
  String _reportClassId = 'all';
  String _reportSubjectName = OnlineExamEventDetailController.allSubjectsKey;
  String _reportPdfMode = 'full';
  bool _reportIncludeCharts = true;
  bool _reportIncludeRanking = true;
  bool _reportIncludeStaff = true;

  final TextEditingController _searchCtrl = TextEditingController();

  // Root Navigator Export / Print Loading Dialog State
  Worker? _exportWorker;
  Worker? _printWorker;
  BuildContext? _exportDialogContext;
  bool _isExportDialogShowing = false;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      OnlineExamEventDetailController(context: context, eventId: widget.eventId),
    );

    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (_activeTabIndex.value != _tabController.index) {
        _activeTabIndex.value = _tabController.index;
      }
    });

    // Listener modal dialog loading ekspor (menutupi seluruh layar termasuk AppBar dengan useRootNavigator: true)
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
          final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
          final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
          final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
          final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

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
                    border: Border.all(color: borderColor, width: 0.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.12),
                        blurRadius: 18,
                        offset: const Offset(0, 4),
                      ),
                    ],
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

  // ==========================================
  // BOTTOM SHEETS & INTERACTIVE DIALOGS
  // ==========================================

  void _showSubjectFilterBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const primaryColor = Color(0xFF4F46E5);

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
                border: Border.all(color: borderColor, width: 0.5),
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
                                fontSize: 13.5,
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
                                  size: 17,
                                  color: textSub,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(color: borderColor, height: 14, thickness: 0.5),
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
                                  tileColor: isSelected ? primaryColor.withOpacity(0.06) : Colors.transparent,
                                  title: Text(
                                    displayLabel,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                      color: isSelected ? primaryColor : textMain,
                                    ),
                                  ),
                                  trailing: isSelected
                                      ? const Icon(
                                          Remix.check_line,
                                          size: 16,
                                          color: primaryColor,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final subtleBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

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
                border: Border.all(color: borderColor, width: 0.5),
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
                                  fontSize: 14,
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
                              size: 17,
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
                          text: 'T.A ${event.academicYear} | ${AppHelper.translate("semester_short")} ${event.semester}',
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
                        border: Border.all(color: borderColor, width: 0.5),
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
        border: Border.all(color: borderColor, width: 0.5),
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

  // ==========================================
  // GRADE REPORT MODAL (CLEAN & MINIMALIST)
  // ==========================================

  void _showInteractiveReportDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final subtleBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final sortedClasses = controller.classroomsMap.values.toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

    _reportSubjectName = controller.selectedSubjectFilter.value;
    if (_reportClassId != 'all' && !controller.classroomsMap.containsKey(_reportClassId)) {
      _reportClassId = 'all';
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Dialog(
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 20,
              ),
              backgroundColor: cardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: borderColor, width: 0.5),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppHelper.translate("report_center_title"),
                            style: TextStyle(
                              fontSize: 14.5,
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
                                size: 17,
                                color: textSub,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Scope Row: Class & Subject
                      Row(
                        children: [
                          Expanded(
                            child: _buildDropdownField(
                              context: context,
                              label: AppHelper.translate("select_class"),
                              value: _reportClassId,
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
                                      c.name ?? 'Kelas',
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => _reportClassId = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildDropdownField(
                              context: context,
                              label: AppHelper.translate("filter_subjects"),
                              value: controller.availableSubjects.contains(_reportSubjectName) ? _reportSubjectName : OnlineExamEventDetailController.allSubjectsKey,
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
                                if (v != null) {
                                  setModalState(() => _reportSubjectName = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Simple Layout Mode Pill Selector
                      Row(
                        children: [
                          Expanded(
                            child: _buildSimpleModePill(
                              label: AppHelper.translate("report_mode_full"),
                              isSelected: _reportPdfMode == 'full',
                              onTap: () => setModalState(() => _reportPdfMode = 'full'),
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildSimpleModePill(
                              label: AppHelper.translate("report_mode_matrix"),
                              isSelected: _reportPdfMode == 'matrix_only',
                              onTap: () => setModalState(
                                () => _reportPdfMode = 'matrix_only',
                              ),
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildSimpleModePill(
                              label: AppHelper.translate("report_mode_detail"),
                              isSelected: _reportPdfMode == 'detail_only',
                              onTap: () => setModalState(
                                () => _reportPdfMode = 'detail_only',
                              ),
                              borderColor: borderColor,
                              textMain: textMain,
                              textSub: textSub,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Action Buttons (Clean & Direct: Excel & PDF)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                controller.exportAllResultsToExcel(
                                  context,
                                  classFilterId: _reportClassId,
                                  subjectFilterName: _reportSubjectName,
                                  includeStaffInfo: _reportIncludeStaff,
                                  includeRanking: _reportIncludeRanking,
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 10,
                                ),
                                side: BorderSide(
                                  color: const Color(0xFF10B981).withOpacity(0.4),
                                  width: 0.8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              icon: const Icon(
                                Remix.file_excel_2_line,
                                size: 14,
                                color: Color(0xFF10B981),
                              ),
                              label: const Text(
                                "Excel",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF10B981),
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
                                  classFilterId: _reportClassId,
                                  subjectFilterName: _reportSubjectName,
                                  reportMode: _reportPdfMode,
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
                                backgroundColor: const Color(0xFF4F46E5),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              icon: const Icon(
                                Remix.printer_line,
                                size: 14,
                              ),
                              label: const Text(
                                "Print PDF",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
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
    const primaryColor = Color(0xFF4F46E5);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor.withOpacity(0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? primaryColor : borderColor,
            width: 0.7,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected ? primaryColor : textSub,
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
              borderSide: BorderSide(color: borderColor, width: 0.5),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: borderColor, width: 0.5),
            ),
            isDense: true,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ],
    );
  }

  // ==========================================
  // MODERN MINIMALIST HERO HEADER & KPI METRICS
  // ==========================================

  Widget _buildCleanEventHeader(
    BuildContext context,
    ExamEventModel event,
    bool isDark,
    bool isMobile,
  ) {
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final subtleBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    const primaryColor = Color(0xFF4F46E5);

    final int totalCount = controller.allExams.length;
    final int todayCount = controller.activeExams.length;
    final int upcomingCount = controller.upcomingExams.length;
    final int completedCount = controller.completedExams.length;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isMobile ? 16 : 24,
        14,
        isMobile ? 16 : 24,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Single Accent Badge + Metadata Text
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  event.type.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: primaryColor,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              Text(
                "${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}",
                style: TextStyle(
                  fontSize: 11,
                  color: textSub,
                ),
              ),
              Text(
                "|",
                style: TextStyle(fontSize: 10, color: textSub.withOpacity(0.4)),
              ),
              Text(
                'T.A ${event.academicYear} (Sem ${event.semester})',
                style: TextStyle(
                  fontSize: 11,
                  color: textSub,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),

          // Row 2: Event Title (Refined, Not Too Bold/Huge)
          Text(
            event.title,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: isMobile ? 16 : 18,
              height: 1.25,
              color: textMain,
              letterSpacing: -0.1,
            ),
          ),

          // Row 3: Subtitle / Description if any
          if (event.description != null && event.description!.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              event.description!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: textSub,
              ),
            ),
          ],
          const SizedBox(height: 10),

          // Row 4: Modern Minimalist Metric Pills (Clean Thin Border)
          ValueListenableBuilder<int>(
            valueListenable: _activeTabIndex,
            builder: (context, activeIdx, _) {
              return Row(
                children: [
                  Expanded(
                    child: _buildModernMetricCard(
                      label: AppHelper.translate("total_exams_short"),
                      count: totalCount,
                      color: const Color(0xFF6366F1), // Indigo
                      isActive: false,
                      onTap: null,
                      isDark: isDark,
                      textSub: textSub,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _buildModernMetricCard(
                      label: AppHelper.translate("today"),
                      count: todayCount,
                      color: const Color(0xFF10B981), // Emerald
                      isActive: activeIdx == 0,
                      onTap: () => _tabController.animateTo(0),
                      isDark: isDark,
                      textSub: textSub,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _buildModernMetricCard(
                      label: AppHelper.translate("upcoming"),
                      count: upcomingCount,
                      color: const Color(0xFF0EA5E9), // Sky Blue
                      isActive: activeIdx == 1,
                      onTap: () => _tabController.animateTo(1),
                      isDark: isDark,
                      textSub: textSub,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _buildModernMetricCard(
                      label: AppHelper.translate("completed"),
                      count: completedCount,
                      color: const Color(0xFF8B5CF6), // Purple
                      isActive: activeIdx == 2,
                      onTap: () => _tabController.animateTo(2),
                      isDark: isDark,
                      textSub: textSub,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),

          // Row 5: Search Input + Subject Filter Trigger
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
                        style: TextStyle(fontSize: 12, color: textMain),
                        decoration: InputDecoration(
                          hintText: AppHelper.translate(
                            "search_exam_or_subject_hint",
                          ),
                          hintStyle: TextStyle(
                            fontSize: 11.5,
                            color: textSub.withOpacity(0.65),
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
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide(color: borderColor, width: 0.5),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide(color: borderColor, width: 0.5),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: const BorderSide(
                              color: primaryColor,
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
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? primaryColor.withOpacity(0.08) : subtleBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? primaryColor : borderColor,
                      width: 0.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.filter_3_line,
                        size: 14,
                        color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? primaryColor : textSub,
                      ),
                      if (!isMobile) ...[
                        const SizedBox(width: 6),
                        Text(
                          controller.selectedSubjectFilter.value == OnlineExamEventDetailController.allSubjectsKey ? AppHelper.translate("filter_subjects") : controller.selectedSubjectFilter.value,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: controller.selectedSubjectFilter.value != OnlineExamEventDetailController.allSubjectsKey ? primaryColor : textMain,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Horizontal Subject Filter Chips (Only when filtered or multiple)
          if (controller.availableSubjects.length > 2) ...[
            const SizedBox(height: 6),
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
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? primaryColor.withOpacity(0.08) : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? primaryColor.withOpacity(0.4) : borderColor,
                          width: 0.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                          color: isSelected ? primaryColor : textSub,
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

  Widget _buildModernMetricCard({
    required String label,
    required int count,
    required Color color,
    required bool isActive,
    required VoidCallback? onTap,
    required bool isDark,
    required Color textSub,
  }) {
    final bg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isActive ? color : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0));

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: borderColor,
            width: isActive ? 1.0 : 0.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w400,
                      color: textSub,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB CONTENT BUILDER (Sliver)
  // ==========================================

  Widget _buildSliverTabContent(
    List<OnlineExamModel> exams,
    String emptyMsg,
    bool isDark,
  ) {
    if (exams.isEmpty) {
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
                  size: 32,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2),
                ),
                const SizedBox(height: 8),
                Text(
                  emptyMsg,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ).animate().fade(duration: 200.ms),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        ResponsiveBuilder.isDesktop(context) ? 20 : 70,
      ),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: _buildColorfulMinimalTimelineCard(
                    context,
                    exams[index],
                    index,
                    isDark,
                  ),
                ),
              ),
            );
          },
          childCount: exams.length,
        ),
      ),
    );
  }

  // -- COLORFUL MINIMALIST TIMELINE CARD (THIN BORDER & REFINED) --
  Widget _buildColorfulMinimalTimelineCard(
    BuildContext context,
    OnlineExamModel exam,
    int index,
    bool isDark,
  ) {
    final relevantClassIds = controller.getRelevantClassIds(exam);
    final subjectName = controller.getSubjectName(exam.subjectId);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final cardSurface = isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF);
    final leftStripBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    final monthFormat = DateFormat('MMM');
    final dayFormat = DateFormat('dd');
    final timeFormat = DateFormat('HH:mm');

    DateTime? earliestStart;
    DateTime? latestEnd;
    for (var classId in relevantClassIds) {
      final schedule = exam.classSchedules[classId];
      if (schedule != null) {
        if (earliestStart == null || schedule.start.isBefore(earliestStart)) {
          earliestStart = schedule.start;
        }
        if (latestEnd == null || schedule.end.isAfter(latestEnd)) {
          latestEnd = schedule.end;
        }
      }
    }

    earliestStart ??= DateTime.now();
    latestEnd ??= earliestStart.add(Duration(minutes: exam.durationMinutes));

    final isDesktop = ResponsiveBuilder.isDesktop(context);

    final List<Color> subjectAccents = [
      const Color(0xFF4F46E5), // Indigo
      const Color(0xFF0284C7), // Sky Blue
      const Color(0xFF059669), // Emerald
      const Color(0xFFD97706), // Amber
      const Color(0xFF7C3AED), // Violet
      const Color(0xFFDC2626), // Rose
    ];
    final Color accentColor = subjectAccents[index % subjectAccents.length];

    return Container(
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor, width: 0.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              context.push(
                '${AppUrl.onlineExamEvent}/${controller.eventId}/exam-details/${exam.id}',
              );
            },
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Left Colorful Accent Strip (2.5px thin)
                  Container(
                    width: 2.5,
                    color: accentColor,
                  ),

                  // Left Date Column
                  Container(
                    width: 68,
                    decoration: BoxDecoration(
                      color: leftStripBg,
                      border: Border(right: BorderSide(color: borderColor, width: 0.5)),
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
                            color: accentColor,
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
                        const SizedBox(height: 1),
                        Text(
                          timeFormat.format(earliestStart),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w400,
                            color: textSub,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1.5),
                          child: Icon(
                            Remix.arrow_down_line,
                            size: 10,
                            color: textSub.withOpacity(0.35),
                          ),
                        ),
                        Text(
                          timeFormat.format(latestEnd),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w400,
                            color: textSub.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Center Exam Info
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accentColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              (exam.code != null && exam.code!.trim().isNotEmpty) ? '$subjectName | ${exam.code}' : subjectName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: accentColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),

                          // Exam Title
                          Text(
                            exam.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                              height: 1.25,
                              color: textMain,
                            ),
                          ),
                          const SizedBox(height: 4),

                          // Metadata Row 1: Classes
                          Row(
                            children: [
                              Icon(
                                Remix.group_line,
                                size: 11.5,
                                color: textSub,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  controller.getClassNames(relevantClassIds),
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
                          const SizedBox(height: 2),

                          // Metadata Row 2: Questions, Duration, KKM
                          Row(
                            children: [
                              Icon(
                                Remix.file_text_line,
                                size: 11.5,
                                color: textSub,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "${exam.numberOfQuestions ?? exam.questions?.length ?? 0} ${AppHelper.translate("questions_count")}",
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: textSub,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 5),
                                child: Text(
                                  "|",
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: textSub.withOpacity(0.35),
                                  ),
                                ),
                              ),
                              Icon(
                                Remix.time_line,
                                size: 11.5,
                                color: textSub,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "${exam.durationMinutes} ${AppHelper.translate("minutes_count")}",
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: textSub,
                                ),
                              ),
                              if (exam.passingGrade != null) ...[
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                  ),
                                  child: Text(
                                    "|",
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: textSub.withOpacity(0.35),
                                    ),
                                  ),
                                ),
                                Text(
                                  "KKM ${exam.passingGrade}",
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                    color: textSub,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Trailing Arrow (Desktop only)
                  if (isDesktop)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Center(
                        child: Icon(
                          Remix.arrow_right_s_line,
                          color: textSub.withOpacity(0.35),
                          size: 16,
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

  // ==========================================
  // UI BUILDER UTAMA
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;
    final Color scaffoldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final Color cardBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF);
    final Color borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final Color textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final Color textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const primaryColor = Color(0xFF4F46E5);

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
                              side: BorderSide(color: borderColor, width: 0.5),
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
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w400,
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
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w400,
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
                                    const Icon(
                                      Remix.bar_chart_grouped_line,
                                      size: 14,
                                      color: primaryColor,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      AppHelper.translate("report_center_title"),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: primaryColor,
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
                                    const Icon(
                                      Remix.file_excel_2_line,
                                      size: 14,
                                      color: Color(0xFF10B981),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      AppHelper.translate("recap_all_scores"),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w400,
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
                                      AppHelper.translate(
                                        "detailed_report_pdf",
                                      ),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w400,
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
                              color: primaryColor,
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
          constraints: const BoxConstraints(maxWidth: 960),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isMobile ? 0 : 16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              border: Border.all(color: borderColor, width: 0.5),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              child: Stack(
                children: [
                  // Main Content
                  Obx(() {
                    if (controller.event.value == null && !controller.isLoading.value) {
                      return Center(
                        child: Text(AppHelper.translate("event_not_found")),
                      );
                    }

                    final event = controller.event.value;
                    if (event == null) return const SizedBox.shrink();

                    final activeList = controller.activeExams.toList();
                    final upcomingList = controller.upcomingExams.toList();
                    final completedList = controller.completedExams.toList();

                    return ValueListenableBuilder<int>(
                      valueListenable: _activeTabIndex,
                      builder: (context, tabIdx, _) {
                        return CustomScrollView(
                          physics: const BouncingScrollPhysics(),
                          slivers: [
                            // Clean Hero Summary & Minimalist Search Header
                            SliverToBoxAdapter(
                              child: _buildCleanEventHeader(
                                context,
                                event,
                                isDark,
                                isMobile,
                              ),
                            ),

                            // Sticky TabBar
                            SliverPersistentHeader(
                              pinned: true,
                              delegate: _StickyTabBarDelegate(
                                height: 44.0,
                                child: Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    border: Border(
                                      top: BorderSide(
                                        color: borderColor.withOpacity(0.5),
                                        width: 0.5,
                                      ),
                                      bottom: BorderSide(color: borderColor, width: 0.5),
                                    ),
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: TabBar(
                                      controller: _tabController,
                                      isScrollable: !isMobile,
                                      tabAlignment: isMobile ? null : TabAlignment.start,
                                      indicatorSize: isMobile ? TabBarIndicatorSize.tab : TabBarIndicatorSize.label,
                                      dividerColor: Colors.transparent,
                                      indicatorWeight: 2.0,
                                      indicatorColor: primaryColor,
                                      labelColor: primaryColor,
                                      labelStyle: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 11.5,
                                      ),
                                      unselectedLabelColor: textSub,
                                      unselectedLabelStyle: const TextStyle(
                                        fontWeight: FontWeight.w400,
                                        fontSize: 11.5,
                                      ),
                                      padding: isMobile
                                          ? EdgeInsets.zero
                                          : const EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                      tabs: [
                                        Tab(
                                          text: '${AppHelper.translate("today")} (${activeList.length})',
                                        ),
                                        Tab(
                                          text: '${AppHelper.translate("upcoming")} (${upcomingList.length})',
                                        ),
                                        Tab(
                                          text: '${AppHelper.translate("completed")} (${completedList.length})',
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Tab Content
                            _buildSliverTabContent(
                              tabIdx == 0
                                  ? activeList
                                  : tabIdx == 1
                                  ? upcomingList
                                  : completedList,
                              tabIdx == 0
                                  ? AppHelper.translate("no_active_exams_today")
                                  : tabIdx == 1
                                  ? AppHelper.translate("no_upcoming_exams")
                                  : AppHelper.translate("no_exam_history"),
                              isDark,
                            ),
                          ],
                        );
                      },
                    );
                  }),

                  // Initial Loading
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
