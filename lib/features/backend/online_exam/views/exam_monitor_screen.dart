import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:screenshot/screenshot.dart';
import 'package:intl/intl.dart';

// --- TAMBAHAN IMPORT UNTUK PRINT & PDF ---
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:skulhub/controller/user_controller.dart';
// -----------------------------------------

import 'package:skulhub/constans/app_constants.dart'; // <-- Ditambahkan untuk kBorderRadius
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/app_service.dart';

import '../../../../shared_components/backend/widget/photo_viewer.dart';
import '../controllers/exam_monitor_controller.dart';
import 'exam_result_statistic_screen.dart';
import 'exam_result_validation_screen.dart';

const Color pastelGreen = Color(0xFF81C784);
const Color pastelGreenText = Color(0xFF4CAF50);

class ExamMonitorScreen extends StatefulWidget {
  final String examId;
  const ExamMonitorScreen({super.key, required this.examId});

  @override
  State<ExamMonitorScreen> createState() => _ExamMonitorScreenState();
}

class _ExamMonitorScreenState extends State<ExamMonitorScreen> {
  late ExamMonitorController controller;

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

  // --- FUNGSI PRINT PDF ---
  Future<void> _printTokens(OnlineExamModel exam) async {
    final doc = pw.Document();
    final classNames = controller.monitoredClasses.map((c) => c.name ?? 'Unknown Class').join(', ');

    final currentDate = AppHelper.dateFormat(timestamp: Timestamp.now(), format: 'dd MMM yyyy, HH:mm');

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text('EXAM TOKEN CREDENTIALS', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, letterSpacing: 2)),
              pw.SizedBox(height: 12),
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('Online Exam Title:', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    pw.Text(exam.title, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 4),
                    pw.Text('Associated Classrooms:', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    pw.Text(classNames, style: pw.TextStyle(fontSize: 12)),
                    pw.SizedBox(height: 4),
                    pw.Text('Printed on: $currentDate', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                  ],
                ),
              ),

              pw.SizedBox(height: 24),

              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  _buildPdfToken('START TOKEN', exam.startToken),

                  pw.SizedBox(height: 24),

                  pw.Container(
                    width: 300,
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Expanded(
                          child: pw.Divider(color: PdfColors.grey400, borderStyle: pw.BorderStyle.dashed),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 12),
                          child: pw.Text('FOLD HERE', style: pw.TextStyle(fontSize: 10, color: PdfColors.grey500, letterSpacing: 2)),
                        ),
                        pw.Expanded(
                          child: pw.Divider(color: PdfColors.grey400, borderStyle: pw.BorderStyle.dashed),
                        ),
                      ],
                    ),
                  ),

                  pw.SizedBox(height: 24),

                  _buildPdfToken('END TOKEN', exam.endToken),
                ],
              ),

              pw.Spacer(),

              pw.Divider(color: PdfColors.grey300),
              pw.SizedBox(height: 8),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Start Token: ${exam.startToken?.isNotEmpty == true ? exam.startToken : "NOT SET"}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
                  pw.Text('Strictly confidential. Do not share.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
                  pw.Text('End Token: ${exam.endToken?.isNotEmpty == true ? exam.endToken : "NOT SET"}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
                ],
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'Exam_Tokens_${exam.title.replaceAll(' ', '_')}',
    );
  }

  pw.Widget _buildPdfToken(String label, String? token) {
    final bool hasToken = token != null && token.isNotEmpty;

    return pw.Container(
      padding: const pw.EdgeInsets.all(24),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400, width: 1.5),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(16)),
      ),
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, letterSpacing: 2.0)),
          pw.SizedBox(height: 20),
          if (hasToken)
            pw.Container(
              height: 140,
              width: 140,
              child: pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                data: token,
                color: PdfColors.black,
              ),
            )
          else
            pw.Container(
              height: 180,
              width: 180,
              alignment: pw.Alignment.center,
              child: pw.Text(
                'NOT SET',
                style: pw.TextStyle(fontSize: 18, color: PdfColors.red, fontWeight: pw.FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }
  // ------------------------------------

  void _showTokenDialog(BuildContext context, OnlineExamModel exam) {
    final theme = Theme.of(context);
    bool showTokenText = false;
    final userRole = Get.find<UserController>().userData.value?.role;

    final ScreenshotController startScreenshotController = ScreenshotController();
    final ScreenshotController endScreenshotController = ScreenshotController();

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: StatefulBuilder(
              builder: (context, setState) {
                return DefaultTabController(
                  length: 2,
                  child: Container(
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.primary.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(Remix.key_2_fill, color: theme.colorScheme.primary, size: 20),
                                  ),
                                  const SizedBox(width: 16),
                                  Text(
                                    AppHelper.translate('exam_tokens'),
                                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  if (userRole == 'admin')
                                    Tooltip(
                                      message: "Print Tokens (A4)",
                                      child: IconButton(
                                        icon: Icon(EvaIcons.printerOutline, color: theme.colorScheme.primary),
                                        onPressed: () => _printTokens(exam),
                                      ),
                                    ),
                                  IconButton(
                                    icon: const Icon(EvaIcons.close, color: Colors.grey),
                                    onPressed: () => Navigator.of(dialogContext).pop(),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        TabBar(
                          dividerColor: theme.dividerColor.withOpacity(0.1),
                          labelColor: theme.colorScheme.primary,
                          unselectedLabelColor: theme.disabledColor,
                          indicatorColor: theme.colorScheme.primary,
                          indicatorWeight: 3,
                          tabs: [
                            Tab(text: AppHelper.translate('start_token')),
                            Tab(text: AppHelper.translate('end_token')),
                          ],
                        ),
                        SizedBox(
                          height: 420,
                          child: TabBarView(
                            children: [
                              _buildTokenTabContent(
                                exam.startToken,
                                showTokenText,
                                (val) => setState(() => showTokenText = val),
                                startScreenshotController,
                                theme,
                              ),
                              _buildTokenTabContent(
                                exam.endToken,
                                showTokenText,
                                (val) => setState(() => showTokenText = val),
                                endScreenshotController,
                                theme,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildTokenTabContent(
    String? token,
    bool showText,
    ValueChanged<bool> onToggleText,
    ScreenshotController screenshotController,
    ThemeData theme,
  ) {
    if (token == null || token.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.disabledColor.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(EvaIcons.slashOutline, size: 48, color: theme.disabledColor.withOpacity(0.5)),
            ),
            const SizedBox(height: 16),
            Text(
              AppHelper.translate('token_not_set'),
              style: TextStyle(color: theme.disabledColor, fontWeight: FontWeight.w500, fontSize: 16),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      physics: const BouncingScrollPhysics(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: showText ? pastelGreen.withOpacity(0.05) : theme.dividerColor.withOpacity(0.02),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: showText ? pastelGreen.withOpacity(0.3) : theme.dividerColor.withOpacity(0.08),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        showText ? AppHelper.translate('text_visible') : AppHelper.translate('text_hidden'),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        showText ? AppHelper.translate('students_can_see_token') : AppHelper.translate('scan_qr_only'),
                        style: TextStyle(fontSize: 12, color: theme.disabledColor),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: showText,
                  onChanged: onToggleText,
                  activeColor: Colors.white,
                  activeTrackColor: pastelGreen,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Screenshot(
            controller: screenshotController,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.grey.withOpacity(0.1)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 24, offset: const Offset(0, 8)),
                ],
              ),
              child: QrImageView(
                data: token,
                version: QrVersions.auto,
                size: 200,
                backgroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (showText)
            Text(
              token,
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 4.0, color: Colors.black87),
            )
          else
            const Text(
              "••••••",
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 8.0, color: Colors.grey),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildAppBarActions(BuildContext context, OnlineExamModel exam) {
    return [
      IconButton(
        icon: const Icon(Remix.key_2_line),
        tooltip: AppHelper.translate('show_tokens'),
        onPressed: () => _showTokenDialog(context, exam),
      ),

      // Tombol Bulk Resync Data Nilai Kelas
      Builder(
        builder: (builderContext) {
          return Obx(() {
            return IconButton(
              icon: controller.isResyncing.value ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(EvaIcons.syncOutline),
              tooltip: "Resync All Scores",
              onPressed: controller.isResyncing.value
                  ? null
                  : () {
                      String targetClassId;
                      if (controller.monitoredClasses.length > 1) {
                        final tabController = DefaultTabController.maybeOf(builderContext);
                        int index = tabController?.index ?? 0;
                        targetClassId = controller.monitoredClasses[index].id ?? '';
                      } else {
                        targetClassId = controller.monitoredClasses.first.id ?? '';
                      }

                      showDialog(
                        context: context,
                        builder: (dialogContext) => Dialog(
                          insetPadding: const EdgeInsets.all(16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 600),
                            child: Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
                                        child: const Icon(EvaIcons.syncOutline, color: Colors.blue),
                                      ),
                                      const SizedBox(width: 12),
                                      const Expanded(
                                        child: Text('Resynchronize Class', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  const Text('Are you sure you want to recalculate scores for all students in this class based on the latest answer key?'),
                                  const SizedBox(height: 28),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(AppHelper.translate('cancel'))),
                                      const SizedBox(width: 8),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.blue,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                        ),
                                        onPressed: () {
                                          Navigator.pop(dialogContext);
                                          controller.bulkResyncClassScores(context, targetClassId);
                                        },
                                        child: const Text(
                                          'Resync Scores',
                                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
                    },
            );
          });
        },
      ),

      Builder(
        builder: (builderContext) {
          return Obx(() {
            return IconButton(
              icon: controller.isExporting.value ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(EvaIcons.downloadOutline),
              tooltip: AppHelper.translate('export_to_excel'),
              onPressed: controller.isExporting.value
                  ? null
                  : () {
                      String activeClassId;
                      if (controller.monitoredClasses.length > 1) {
                        final tabController = DefaultTabController.maybeOf(context);
                        int index = tabController?.index ?? 0;
                        activeClassId = controller.monitoredClasses[index].id ?? '';
                      } else {
                        activeClassId = controller.monitoredClasses.first.id ?? '';
                      }

                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          title: const Text("Export ke Excel", style: TextStyle(fontWeight: FontWeight.bold)),
                          content: const Text("Pilih cakupan data yang ingin di-export:"),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text("Batal"),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                Navigator.pop(context);
                                controller.exportToExcel(context, specificClassId: activeClassId);
                              },
                              child: const Text("Kelas Aktif"),
                            ),
                            if (controller.monitoredClasses.length > 1)
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade700),
                                onPressed: () {
                                  Navigator.pop(context);
                                  controller.exportToExcel(context, exportAll: true);
                                },
                                child: const Text("Semua Kelas", style: TextStyle(color: Colors.white)),
                              ),
                          ],
                        ),
                      );
                    },
            );
          });
        },
      ),
      const SizedBox(width: 8),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Scaffold(body: Center(child: LoadingAnimationWidget()));
      }

      if (controller.errorMessage.value.isNotEmpty) {
        return Scaffold(
          appBar: AppBar(elevation: 0, backgroundColor: Colors.transparent),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(EvaIcons.alertCircleOutline, size: 48, color: Colors.red.shade300),
                  const SizedBox(height: 16),
                  Text(
                    controller.errorMessage.value,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.red.shade400, fontSize: 16, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      final exam = controller.exam.value;
      if (exam == null) return Scaffold(body: Center(child: Text(AppHelper.translate('exam_not_found'))));

      if (controller.monitoredClasses.length > 1) {
        return DefaultTabController(
          length: controller.monitoredClasses.length,
          child: Scaffold(
            appBar: AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(AppHelper.translate('live_monitor'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                      const SizedBox(width: 12),
                      _buildLiveIndicator(),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    exam.title,
                    style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
              elevation: 0,
              scrolledUnderElevation: 0,
              actions: _buildAppBarActions(context, exam),
              bottom: TabBar(
                isScrollable: true,
                dividerColor: Theme.of(context).dividerColor.withOpacity(0.05),
                tabAlignment: TabAlignment.start,
                indicatorSize: TabBarIndicatorSize.label,
                indicatorWeight: 3,
                indicatorColor: Theme.of(context).primaryColor,
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                unselectedLabelColor: Theme.of(context).disabledColor,
                tabs: controller.monitoredClasses.map((c) => Tab(text: c.name ?? AppHelper.translate('unknown'))).toList(),
              ),
            ),
            body: TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              children: controller.monitoredClasses.map((c) {
                return _ClassMonitorTab(classId: c.id ?? '', controller: controller);
              }).toList(),
            ),
          ),
        );
      }

      final singleClass = controller.monitoredClasses.first;
      return Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text("${singleClass.name} ${AppHelper.translate('monitor')}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  const SizedBox(width: 12),
                  _buildLiveIndicator(),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                exam.title,
                style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          elevation: 0,
          scrolledUnderElevation: 0,
          actions: _buildAppBarActions(context, exam),
        ),
        body: _ClassMonitorTab(classId: singleClass.id ?? '', controller: controller),
      );
    });
  }

  Widget _buildLiveIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
          ).animate(onPlay: (controller) => controller.repeat(reverse: true)).fade(duration: 800.ms, curve: Curves.easeInOut),
          const SizedBox(width: 6),
          Text(
            AppHelper.translate('live'),
            style: const TextStyle(color: Colors.red, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }
}

class _ClassMonitorTab extends StatelessWidget {
  final String classId;
  final ExamMonitorController controller;

  const _ClassMonitorTab({required this.classId, required this.controller});

  // --- FUNGSI BARU UNTUK BOTTOM SHEET BUKTI PELANGGARAN ---
  void _showViolationLogsBottomSheet(BuildContext parentContext, UserModel student, ExamResultModel liveData) {
    showModalBottomSheet(
      context: parentContext,
      backgroundColor: Theme.of(parentContext).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.8,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), shape: BoxShape.circle),
                        child: Icon(EvaIcons.videoOutline, color: Colors.red.shade700),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Log Pelanggaran",
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              student.name ?? 'Student',
                              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Divider(color: Theme.of(context).dividerColor),
                Expanded(
                  child: liveData.violationLogs.isEmpty
                      ? Center(
                          child: Text("Tidak ada catatan pelanggaran.", style: TextStyle(color: Theme.of(context).disabledColor)),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.all(24),
                          itemCount: liveData.violationLogs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 16),
                          itemBuilder: (context, index) {
                            final log = liveData.violationLogs[index];
                            return Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.red.withOpacity(0.1)),
                                boxShadow: [
                                  BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.red.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          log.type,
                                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.red.shade700),
                                        ),
                                      ),
                                      Text(
                                        DateFormat('dd MMM, HH:mm:ss').format(log.timestamp.toDate()),
                                        style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    log.message,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                                  ),
                                  if (log.photoUrl != null && log.photoUrl!.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(kBorderRadius),
                                      child: PhotoViewerImage(
                                        placeholder: (p0, p1) => const LoadingAnimationWidget(),
                                        imageUrl: log.photoUrl!,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<UserModel>>(
      future: controller.getStudentsForClass(classId),
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (userSnapshot.hasError) {
          return Center(
            child: Text(AppHelper.translate('error_loading_students'), style: TextStyle(color: Theme.of(context).disabledColor)),
          );
        }

        final students = userSnapshot.data ?? [];

        if (students.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Theme.of(context).disabledColor.withOpacity(0.05), shape: BoxShape.circle),
                  child: Icon(EvaIcons.peopleOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                ),
                const SizedBox(height: 16),
                Text(
                  AppHelper.translate('no_students_enrolled'),
                  style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          );
        }

        return StreamBuilder<List<ExamResultModel>>(
          stream: controller.streamClassExamResults(classId),
          builder: (context, resultSnapshot) {
            final liveResults = resultSnapshot.data ?? [];
            final resultByStudentMap = {for (var result in liveResults) result.studentId: result};

            int total = students.length;
            int submitted = 0;
            int working = 0;
            int pending = 0;
            int issues = 0;

            for (var student in students) {
              final liveData = resultByStudentMap[student.id];
              if (liveData == null) {
                pending++;
              } else if (liveData.isPaused || liveData.status == ExamResultStatus.paused || liveData.status == ExamResultStatus.disconnected || liveData.status == ExamResultStatus.suspended) {
                issues++; // <-- suspended masuk hitungan issues
              } else if (liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted) {
                submitted++;
              } else if (liveData.status == ExamResultStatus.working) {
                working++;
              } else {
                pending++;
              }
            }

            return Obx(() {
              final activeFilter = controller.selectedFilter.value;

              final filteredStudents = students.where((student) {
                final liveData = resultByStudentMap[student.id];

                if (activeFilter == AppHelper.translate('total')) return true;

                if (activeFilter == AppHelper.translate('working')) {
                  return liveData != null && liveData.status == ExamResultStatus.working && !liveData.isPaused;
                }
                if (activeFilter == AppHelper.translate('submitted')) {
                  return liveData != null && (liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted);
                }
                if (activeFilter == AppHelper.translate('pending')) {
                  return liveData == null || liveData.status == ExamResultStatus.pending;
                }
                if (activeFilter == AppHelper.translate('issues')) {
                  return liveData != null && (liveData.isPaused || liveData.status == ExamResultStatus.paused || liveData.status == ExamResultStatus.disconnected || liveData.status == ExamResultStatus.suspended);
                }
                return true;
              }).toList();

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 16, bottom: 24),
                          child: _buildStatsSection(context, activeFilter, total, submitted, working, pending, issues),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                        sliver: filteredStudents.isEmpty
                            ? SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.all(40.0),
                                  child: Center(
                                    child: Text(
                                      AppHelper.translate('no_students_found_status', args: [activeFilter]),
                                      style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                ),
                              )
                            : SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    final student = filteredStudents[index];
                                    final liveData = resultByStudentMap[student.id];

                                    final examValue = controller.exam.value;
                                    final int numQ = examValue?.numberOfQuestions ?? 0;
                                    final int lenQ = examValue?.questions?.length ?? 0;

                                    int baseTotalQuestions = (numQ > 0 && lenQ > 0) ? (numQ < lenQ ? numQ : lenQ) : (numQ > 0 ? numQ : lenQ);

                                    ExamResultStatus displayStatus = ExamResultStatus.pending;
                                    int answeredCount = 0;
                                    int totalCount = baseTotalQuestions;
                                    bool isPaused = false;
                                    String proctorMsg = '';

                                    if (liveData != null) {
                                      displayStatus = liveData.status;
                                      answeredCount = liveData.answeredCount;
                                      totalCount = liveData.totalQuestionsCount > 0 ? liveData.totalQuestionsCount : baseTotalQuestions;
                                      isPaused = liveData.isPaused;
                                      proctorMsg = liveData.proctorMessage ?? '';
                                    }

                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: _buildStudentMonitorCard(
                                        context,
                                        student: student,
                                        liveData: liveData,
                                        exam: examValue,
                                        status: displayStatus,
                                        answeredCount: answeredCount,
                                        totalCount: totalCount,
                                        isPaused: isPaused,
                                        proctorMessage: proctorMsg,
                                      ),
                                    );
                                  },
                                  childCount: filteredStudents.length,
                                ),
                              ),
                      ),
                      const SliverPadding(padding: EdgeInsets.only(bottom: 40)),
                    ],
                  ),
                ),
              );
            });
          },
        );
      },
    );
  }

  Widget _buildStatsSection(BuildContext context, String activeFilter, int total, int submitted, int working, int pending, int issues) {
    final isMobile = ResponsiveBuilder.isMobile(context);

    final cards = [
      _buildStatCard(context, AppHelper.translate('total'), total.toString(), EvaIcons.peopleOutline, Theme.of(context).primaryColor, isMobile, activeFilter == AppHelper.translate('total')),
      _buildStatCard(context, AppHelper.translate('working'), working.toString(), EvaIcons.edit2Outline, Colors.blue.shade400, isMobile, activeFilter == AppHelper.translate('working')),
      _buildStatCard(context, AppHelper.translate('submitted'), submitted.toString(), EvaIcons.checkmarkCircle2Outline, pastelGreen, isMobile, activeFilter == AppHelper.translate('submitted')),
      _buildStatCard(context, AppHelper.translate('pending'), pending.toString(), EvaIcons.clockOutline, Colors.grey.shade500, isMobile, activeFilter == AppHelper.translate('pending')),
      _buildStatCard(context, AppHelper.translate('issues'), issues.toString(), EvaIcons.alertTriangleOutline, issues > 0 ? Colors.orange.shade400 : Colors.grey.shade400, isMobile, activeFilter == AppHelper.translate('issues')),
    ];

    if (isMobile) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: cards.asMap().entries.map((entry) {
            return Padding(
              padding: EdgeInsets.only(right: entry.key == cards.length - 1 ? 0 : 12),
              child: SizedBox(width: 140, child: entry.value),
            );
          }).toList(),
        ),
      ).animate().fade(duration: 400.ms).slideX(begin: 0.05);
    } else {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 5,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 1.4,
          children: cards,
        ).animate().fade(duration: 400.ms).slideY(begin: 0.1),
      );
    }
  }

  Widget _buildStatCard(BuildContext context, String label, String value, IconData icon, Color color, bool isMobile, bool isSelected) {
    return GestureDetector(
      onTap: () => controller.setFilter(label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 20, vertical: isMobile ? 16 : 20),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.15) : color.withOpacity(0.06),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? color.withOpacity(0.8) : color.withOpacity(0.15),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected ? [BoxShadow(color: color.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 4))] : [],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(fontSize: 13, color: color.withOpacity(0.8), fontWeight: FontWeight.w600),
                ),
              ],
            ),
            SizedBox(height: isMobile ? 12 : 16),
            Text(
              value,
              style: TextStyle(fontSize: isMobile ? 24 : 28, fontWeight: FontWeight.w800, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentMonitorCard(
    BuildContext context, {
    required UserModel student,
    required ExamResultModel? liveData,
    required OnlineExamModel? exam,
    required ExamResultStatus status,
    required int answeredCount,
    required int totalCount,
    required bool isPaused,
    required String proctorMessage,
  }) {
    Color statusColor;
    IconData statusIcon;
    String statusText;
    final bool isFinished = (status == ExamResultStatus.submitted || status == ExamResultStatus.auto_submitted || status == ExamResultStatus.suspended);

    double progressPercentage = totalCount > 0 ? (answeredCount / totalCount) : 0.0;

    if (progressPercentage > 1.0) progressPercentage = 1.0;

    if (isPaused) {
      statusColor = Colors.orange.shade400;
      statusIcon = EvaIcons.pauseCircleOutline;
      statusText = AppHelper.translate('status_paused');
    } else {
      switch (status) {
        case ExamResultStatus.working:
          statusColor = Colors.blue.shade400;
          statusIcon = EvaIcons.edit2Outline;
          statusText = AppHelper.translate('status_working');
          break;
        case ExamResultStatus.submitted:
          statusColor = pastelGreen;
          statusIcon = EvaIcons.checkmarkCircle2Outline;
          statusText = AppHelper.translate('status_submitted');
          break;
        case ExamResultStatus.auto_submitted:
          statusColor = Colors.teal.shade400;
          statusIcon = EvaIcons.doneAllOutline;
          statusText = AppHelper.translate('status_auto_submitted');
          break;
        case ExamResultStatus.disconnected:
          statusColor = Colors.red.shade400;
          statusIcon = EvaIcons.wifiOffOutline;
          statusText = AppHelper.translate('status_disconnected');
          break;
        case ExamResultStatus.paused:
          statusColor = Colors.orange.shade400;
          statusIcon = EvaIcons.pauseCircleOutline;
          statusText = AppHelper.translate('status_paused');
          break;
        case ExamResultStatus.suspended: // <-- TAMBAHAN BARU
          statusColor = Colors.red.shade600;
          statusIcon = EvaIcons.stopCircleOutline;
          statusText = "Suspended"; // Atau AppHelper.translate('status_suspended')
          break;
        case ExamResultStatus.pending:
        default:
          statusColor = Colors.grey.shade500;
          statusIcon = EvaIcons.clockOutline;
          statusText = AppHelper.translate('status_pending');
          break;
      }
    }

    Widget buildProgressBar() {
      List<Color> gradientColors;
      if (isFinished || progressPercentage >= 1.0) {
        gradientColors = [pastelGreen.withOpacity(0.6), pastelGreen];
      } else if (progressPercentage > 0.0) {
        gradientColors = [Colors.blue.shade300, Colors.blue.shade500];
      } else {
        gradientColors = [Theme.of(context).dividerColor.withOpacity(0.08), Theme.of(context).dividerColor.withOpacity(0.12)];
      }

      return Container(
        height: 4,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Theme.of(context).dividerColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(2),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Align(
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutQuint,
                width: constraints.maxWidth * progressPercentage,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  gradient: LinearGradient(
                    colors: gradientColors,
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  boxShadow: progressPercentage > 0
                      ? [
                          BoxShadow(
                            color: gradientColors.last.withOpacity(0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : [],
                ),
              ),
            );
          },
        ),
      );
    }

    bool isSuspiciousEnabled = exam?.enableSuspiciousProtection ?? false;
    // --- TOTAL PERHITUNGAN PELANGGARAN ---
    int suspiciousAttempts = liveData?.suspiciousAttempts ?? 0;
    int aiSuspiciousAttempts = liveData?.aiSuspiciousAttempts ?? 0;
    int totalSuspicious = suspiciousAttempts + aiSuspiciousAttempts;
    bool showCheatingWarning = isSuspiciousEnabled && totalSuspicious > 0;

    bool needsGradingOrValidation = isFinished && liveData != null && (!liveData.isGraded || !liveData.isValidated);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: isPaused ? Colors.orange.withOpacity(0.4) : Theme.of(context).dividerColor.withOpacity(0.06), width: isPaused ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: statusColor.withOpacity(0.12),
                      child: Icon(statusIcon, color: statusColor, size: 22),
                    ),
                    if (isFinished && liveData != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: liveData.passingStatus == ExamPassingStatus.passed ? pastelGreen.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: liveData.passingStatus == ExamPassingStatus.passed ? pastelGreen.withOpacity(0.3) : Colors.red.withOpacity(0.3),
                          ),
                        ),
                        child: Text(
                          liveData.markPercentage.toStringAsFixed(1),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: liveData.passingStatus == ExamPassingStatus.passed ? pastelGreenText : Colors.red.shade600,
                          ),
                        ),
                      ),
                      if (liveData.passingStatus != ExamPassingStatus.pending) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: liveData.passingStatus == ExamPassingStatus.passed ? pastelGreen.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            AppHelper.translate(examPassingStatusRequest(liveData.passingStatus)?.toTitleCase() ?? ''),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                              color: liveData.passingStatus == ExamPassingStatus.passed ? pastelGreenText : Colors.red.shade600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              student.name ?? AppHelper.translate('unknown_student'),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Colors.black87),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            icon: Icon(EvaIcons.moreVerticalOutline, color: Theme.of(context).disabledColor, size: 20),
                            onPressed: () {
                              if (liveData == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(AppHelper.translate('student_not_started'), style: const TextStyle(fontWeight: FontWeight.w500)),
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                );
                                return;
                              }
                              _showStudentActionsBottomSheet(context, student, liveData);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: statusColor),
                            ),
                          ),
                          if (needsGradingOrValidation) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.orange.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: Colors.orange.withOpacity(0.3)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(EvaIcons.alertCircleOutline, size: 12, color: Colors.orange.shade700),
                                  const SizedBox(width: 4),
                                  Text(
                                    "Menunggu Validasi",
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.orange.shade700),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (liveData != null && status != ExamResultStatus.pending && liveData.startAt != null) ...[
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Icon(EvaIcons.clockOutline, size: 14, color: Theme.of(context).disabledColor),
                              const SizedBox(width: 4),
                              Text(
                                "${AppHelper.translate('start').toSentenceCase()} ${DateFormat('HH:mm').format(liveData.startAt!.toDate())}",
                                style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
                              ),
                              if (status == ExamResultStatus.submitted || status == ExamResultStatus.auto_submitted) ...[
                                if (liveData.finishAt != null) ...[
                                  const SizedBox(width: 8),
                                  Icon(EvaIcons.arrowForwardOutline, size: 14, color: Theme.of(context).disabledColor),
                                  const SizedBox(width: 8),
                                  Text(
                                    "${AppHelper.translate('finish').toSentenceCase()} ${DateFormat('HH:mm').format(liveData.finishAt!.toDate())}",
                                    style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
                                  ),
                                ],
                                const SizedBox(width: 12),
                                Icon(Remix.timer_line, size: 14, color: Theme.of(context).disabledColor),
                                const SizedBox(width: 4),
                                Text(
                                  "${(liveData.timeSpentSeconds / 60).floor()}m",
                                  style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            "Progress",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                          ),
                          RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: '$answeredCount',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: statusColor),
                                ),
                                TextSpan(
                                  text: '/$totalCount',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      buildProgressBar(),
                      if (showCheatingWarning)
                        Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            border: Border.all(color: Colors.red.shade100),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(EvaIcons.alertTriangleOutline, size: 14, color: Colors.red.shade700),
                              const SizedBox(width: 6),
                              Text(
                                "Indikasi Kecurangan: $totalSuspicious Kali",
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.red.shade700),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (proctorMessage.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.05),
                borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(20), bottomRight: Radius.circular(20)),
                border: Border(top: BorderSide(color: Colors.orange.withOpacity(0.1))),
              ),
              child: Row(
                children: [
                  Icon(EvaIcons.messageCircleOutline, size: 16, color: Colors.orange.shade700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      proctorMessage,
                      style: TextStyle(fontSize: 12, color: Colors.orange.shade700, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _showStudentActionsBottomSheet(BuildContext parentContext, UserModel student, ExamResultModel liveData) {
    final timeFuture = AppService.getInternetTime();
    final int totalSuspicious = (liveData.suspiciousAttempts) + (liveData.aiSuspiciousAttempts);

    showModalBottomSheet(
      context: parentContext,
      backgroundColor: Theme.of(parentContext).scaffoldBackgroundColor,
      isScrollControlled: true, // Membuatnya bisa melebih setengah layar
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (bottomSheetContext) {
        return FutureBuilder<DateTime?>(
          future: timeFuture,
          builder: (fbContext, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return SafeArea(
                child: Container(
                  height: 250,
                  alignment: Alignment.center,
                  child: const CircularProgressIndicator(),
                ),
              );
            }

            final now = snapshot.data ?? DateTime.now();
            final isFinished = liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted || liveData.status == ExamResultStatus.suspended;
            final theme = Theme.of(fbContext);

            final currentUserRole = Get.find<UserController>().userData.value?.role;
            final isAdmin = currentUserRole == 'admin' || currentUserRole == 'adminDepartment';

            final schedule = controller.exam.value?.classSchedules[liveData.classroomId];
            final bool isScheduleEnded = schedule != null && now.isAfter(schedule.end);

            final bool blockDestructiveActions = isScheduleEnded && !isAdmin;

            return SafeArea(
              child: ConstrainedBox(
                // --- MEMBATASI TINGGI MAKSIMAL 90% DARI LAYAR ---
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(parentContext).size.height * 0.9,
                ),
                child: SingleChildScrollView(
                  // --- MEMBUAT KONTEN BISA DI-SCROLL ---
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 24),
                          decoration: BoxDecoration(
                            color: theme.dividerColor.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      Text(
                        AppHelper.translate('manage_exam'),
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.disabledColor,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        student.name ?? AppHelper.translate('unknown_student'),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      if (blockDestructiveActions) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(EvaIcons.lockOutline, size: 14, color: Colors.red.shade700),
                              const SizedBox(width: 6),
                              Text(
                                "Waktu ujian kelas ini telah berakhir",
                                style: TextStyle(fontSize: 11, color: Colors.red.shade700, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // --- TOMBOL LOG PELANGGARAN ---
                      if (totalSuspicious > 0 || liveData.violationLogs.isNotEmpty) ...[
                        _buildBottomSheetActionCard(
                          context: fbContext,
                          icon: EvaIcons.videoOutline,
                          color: Colors.red.shade600,
                          title: "Log Pelanggaran ($totalSuspicious)",
                          subtitle: "Lihat foto bukti dan detail kecurangan",
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            _showViolationLogsBottomSheet(parentContext, student, liveData);
                          },
                        ),
                        const SizedBox(height: 12),
                      ],

                      _buildBottomSheetActionCard(
                        context: fbContext,
                        icon: EvaIcons.messageCircleOutline,
                        color: Colors.blue.shade500,
                        title: AppHelper.translate('send_message'),
                        subtitle: AppHelper.translate('send_message_desc'),
                        onTap: () {
                          Navigator.pop(bottomSheetContext);
                          _showDirectMessageDialog(parentContext, liveData);
                        },
                      ),

                      if (!isFinished) ...[
                        const SizedBox(height: 12),
                        _buildBottomSheetActionCard(
                          context: fbContext,
                          icon: liveData.isPaused ? EvaIcons.playCircleOutline : EvaIcons.pauseCircleOutline,
                          color: Colors.orange.shade500,
                          title: liveData.isPaused ? AppHelper.translate('resume_exam') : AppHelper.translate('pause_exam'),
                          subtitle: liveData.isPaused ? AppHelper.translate('resume_exam_desc') : AppHelper.translate('pause_exam_desc'),
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            if (liveData.isPaused) {
                              controller.toggleStudentPause(parentContext, liveData);
                            } else {
                              _showPauseDialog(parentContext, liveData);
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildBottomSheetActionCard(
                          context: fbContext,
                          icon: EvaIcons.checkmarkCircle2Outline,
                          color: pastelGreen,
                          title: AppHelper.translate('mark_as_done'),
                          subtitle: AppHelper.translate('mark_as_done_desc'),
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            _showMarkAsDoneConfirmation(parentContext, liveData);
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildBottomSheetActionCard(
                          context: fbContext,
                          icon: EvaIcons.stopCircleOutline,
                          color: Colors.red.shade500,
                          title: AppHelper.translate('suspend_exam'),
                          subtitle: AppHelper.translate('suspend_exam_desc'),
                          isDestructive: true,
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            _showSuspendConfirmation(parentContext, liveData);
                          },
                        ),
                      ],

                      if (!blockDestructiveActions) ...[
                        const SizedBox(height: 12),
                        _buildBottomSheetActionCard(
                          context: fbContext,
                          icon: EvaIcons.refreshOutline,
                          color: Colors.purple.shade400,
                          title: AppHelper.translate('reset_exam'),
                          subtitle: AppHelper.translate('reset_exam_desc'),
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            _showResetConfirmation(parentContext, liveData);
                          },
                        ),
                      ],

                      if (isFinished) ...[
                        const SizedBox(height: 12),
                        _buildBottomSheetActionCard(
                          context: fbContext,
                          icon: EvaIcons.pieChartOutline,
                          color: Colors.blueAccent.shade400,
                          title: AppHelper.translate('view_statistics'),
                          subtitle: AppHelper.translate('view_statistics_desc'),
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            AppRoutes.pushGlobalScreen(
                              child: ExamResultStatisticScreen(result: liveData, student: student),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildBottomSheetActionCard(
                          context: fbContext,
                          icon: EvaIcons.edit2Outline,
                          color: Colors.teal.shade500,
                          title: AppHelper.translate('validate_result'),
                          subtitle: AppHelper.translate('validate_result_desc'),
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            AppRoutes.pushGlobalScreen(
                              child: ExamResultValidationScreen(result: liveData, student: student),
                            );
                          },
                        ),

                        const SizedBox(height: 12),
                        _buildBottomSheetActionCard(
                          context: fbContext,
                          icon: EvaIcons.syncOutline,
                          color: Colors.orangeAccent.shade400,
                          title: "Resynchronize Score",
                          subtitle: "Recalculate score using latest answer key",
                          onTap: () {
                            Navigator.pop(bottomSheetContext);
                            controller.resyncStudentScore(parentContext, liveData.id);
                          },
                        ),

                        if (!blockDestructiveActions) ...[
                          const SizedBox(height: 12),
                          _buildBottomSheetActionCard(
                            context: fbContext,
                            icon: EvaIcons.trash2Outline,
                            color: Colors.redAccent.shade400,
                            title: AppHelper.translate('delete_exam'),
                            subtitle: AppHelper.translate('delete_exam_desc'),
                            isDestructive: true,
                            onTap: () {
                              Navigator.pop(bottomSheetContext);
                              _showDeleteConfirmation(parentContext, liveData);
                            },
                          ),
                        ],
                      ],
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

  Widget _buildBottomSheetActionCard({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 10, offset: const Offset(0, 2)),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isDestructive ? Colors.red.shade600 : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              Icon(EvaIcons.arrowIosForwardOutline, color: Theme.of(context).disabledColor.withOpacity(0.5), size: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _showCustomActionDialog({
    required BuildContext context,
    required String title,
    required Widget icon,
    required Widget content,
    required List<Widget> actions,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    icon,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                content,
                const SizedBox(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: actions,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPauseDialog(BuildContext context, ExamResultModel liveData) {
    final txtController = TextEditingController();
    _showCustomActionDialog(
      context: context,
      title: AppHelper.translate('pause_exam'),
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), shape: BoxShape.circle),
        child: const Icon(EvaIcons.pauseCircleOutline, color: Colors.orange),
      ),
      content: TextField(
        controller: txtController,
        decoration: InputDecoration(
          hintText: AppHelper.translate('pause_reason_hint'),
          hintStyle: TextStyle(color: Theme.of(context).disabledColor),
          filled: true,
          fillColor: Theme.of(context).dividerColor.withOpacity(0.05),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          contentPadding: const EdgeInsets.all(16),
        ),
        maxLines: 2,
      ),
      actions: [
        TextButton(onPressed: () => context.pop(), child: Text(AppHelper.translate('cancel'))),
        const SizedBox(width: 8),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          onPressed: () {
            controller.toggleStudentPause(context, liveData, pauseMessage: txtController.text.trim());
            context.pop();
          },
          child: Text(
            AppHelper.translate('pause_exam').replaceAll(' Exam', '').replaceAll(' Ujian', ''),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  void _showDirectMessageDialog(BuildContext context, ExamResultModel liveData) {
    final txtController = TextEditingController(text: liveData.proctorMessage);
    _showCustomActionDialog(
      context: context,
      title: AppHelper.translate('direct_message'),
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
        child: const Icon(EvaIcons.messageCircleOutline, color: Colors.blue),
      ),
      content: TextField(
        controller: txtController,
        decoration: InputDecoration(
          hintText: AppHelper.translate('message_hint'),
          hintStyle: TextStyle(color: Theme.of(context).disabledColor),
          filled: true,
          fillColor: Theme.of(context).dividerColor.withOpacity(0.05),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          contentPadding: const EdgeInsets.all(16),
        ),
        maxLines: 3,
      ),
      actions: [
        TextButton(
          onPressed: () {
            controller.sendStudentMessage(context, liveData.id, '');
            context.pop();
          },
          child: Text(AppHelper.translate('delete_message'), style: const TextStyle(color: Colors.red)),
        ),
        const SizedBox(width: 8),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          onPressed: () {
            if (txtController.text.trim().isNotEmpty) {
              controller.sendStudentMessage(context, liveData.id, txtController.text.trim());
            }
            context.pop();
          },
          child: Text(
            AppHelper.translate('send'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  void _showSuspendConfirmation(BuildContext context, ExamResultModel liveData) {
    _showCustomActionDialog(
      context: context,
      title: AppHelper.translate('suspend_exam_title'),
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), shape: BoxShape.circle),
        child: const Icon(EvaIcons.alertTriangleOutline, color: Colors.red),
      ),
      content: Text(
        AppHelper.translate('suspend_exam_confirmation'),
        style: const TextStyle(height: 1.5),
      ),
      actions: [
        TextButton(onPressed: () => context.pop(), child: Text(AppHelper.translate('cancel'))),
        const SizedBox(width: 8),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          onPressed: () {
            controller.suspendStudentExam(context, liveData.id);
            context.pop();
          },
          child: Text(
            AppHelper.translate('suspend_exam'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  void _showMarkAsDoneConfirmation(BuildContext context, ExamResultModel liveData) {
    _showCustomActionDialog(
      context: context,
      title: AppHelper.translate('mark_as_done_title'),
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: pastelGreen.withOpacity(0.1), shape: BoxShape.circle),
        child: const Icon(EvaIcons.checkmarkCircle2Outline, color: pastelGreen),
      ),
      content: Text(
        AppHelper.translate('mark_as_done_confirmation'),
        style: const TextStyle(height: 1.5),
      ),
      actions: [
        TextButton(onPressed: () => context.pop(), child: Text(AppHelper.translate('cancel'))),
        const SizedBox(width: 8),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: pastelGreen,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          onPressed: () {
            controller.markExamAsDone(context, liveData.id);
            context.pop();
          },
          child: Text(
            AppHelper.translate('finish'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  void _showResetConfirmation(BuildContext context, ExamResultModel liveData) {
    _showCustomActionDialog(
      context: context,
      title: AppHelper.translate('reset_exam_title'),
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.purple.withOpacity(0.1), shape: BoxShape.circle),
        child: const Icon(EvaIcons.refreshOutline, color: Colors.purple),
      ),
      content: Text(
        AppHelper.translate('reset_exam_confirmation'),
        style: const TextStyle(height: 1.5),
      ),
      actions: [
        TextButton(onPressed: () => context.pop(), child: Text(AppHelper.translate('cancel'))),
        const SizedBox(width: 8),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.purple,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          onPressed: () {
            controller.resetStudentExam(context, liveData.id);
            context.pop();
          },
          child: Text(
            AppHelper.translate('reset_exam'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  void _showDeleteConfirmation(BuildContext context, ExamResultModel liveData) {
    _showCustomActionDialog(
      context: context,
      title: AppHelper.translate('delete_exam_title'),
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.1), shape: BoxShape.circle),
        child: const Icon(EvaIcons.trash2Outline, color: Colors.redAccent),
      ),
      content: Text(
        AppHelper.translate('delete_exam_confirmation'),
        style: const TextStyle(height: 1.5),
      ),
      actions: [
        TextButton(onPressed: () => context.pop(), child: Text(AppHelper.translate('cancel'))),
        const SizedBox(width: 8),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          onPressed: () {
            controller.deleteStudentExam(context, liveData.id);
            context.pop();
          },
          child: Text(
            AppHelper.translate('delete_permanently'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
