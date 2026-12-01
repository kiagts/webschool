import 'dart:convert';
import 'dart:typed_data';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:screenshot/screenshot.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/exam_monitor_controller.dart';

class TokenDialog {
  static void show(
    BuildContext context,
    OnlineExamModel exam,
    ExamMonitorController controller,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final scaffoldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMain = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final textSub = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    bool showTokenText = false;
    bool isPrintingPdf = false;
    final bool canPrint = controller.canPrintToken();

    final ScreenshotController startScreenshotController = ScreenshotController();
    final ScreenshotController endScreenshotController = ScreenshotController();

    String selectedClassId = controller.monitoredClasses.isNotEmpty ? (controller.monitoredClasses.first.id ?? '') : '';

    // Kumpulkan semua ID Guru Mapel, Proktor, & Pengawas untuk di-fetch sekaligus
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

    final Future<List<UserModel>> staffFuture = allStaffIds.isEmpty ? Future.value(const <UserModel>[]) : UserService.getUserByListId(allStaffIds.toList());

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: borderColor),
          ),
          backgroundColor: cardBg,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: FutureBuilder<List<UserModel>>(
              future: staffFuture,
              builder: (context, staffSnap) {
                final staffList = staffSnap.data ?? const <UserModel>[];
                final Map<String, UserModel> staffMap = {
                  for (final s in staffList)
                    if (s.id != null) s.id!: s,
                };

                String resolveStaffNames(List<String> ids) {
                  if (ids.isEmpty) return '-';
                  final names = ids.map((id) => staffMap[id]?.name ?? id).where((s) => s.trim().isNotEmpty).toList();
                  return names.isEmpty ? '-' : names.join(', ');
                }

                String teachersForClass(String cid) {
                  final list = (exam.classTeachers[cid]?.isNotEmpty ?? false) ? exam.classTeachers[cid]! : exam.teacherIds;
                  return resolveStaffNames(list);
                }

                String proctorsForClass(String cid) {
                  final list = (exam.classProctors[cid]?.isNotEmpty ?? false) ? exam.classProctors[cid]! : exam.proctorIds;
                  return resolveStaffNames(list);
                }

                String pengawasForClass(String cid) {
                  final list = (exam.classPengawas[cid]?.isNotEmpty ?? false) ? exam.classPengawas[cid]! : exam.pengawasIds;
                  return resolveStaffNames(list);
                }

                return StatefulBuilder(
                  builder: (context, setState) {
                    return DefaultTabController(
                      length: 2,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Header
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 14, 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme.primary.withOpacity(0.10),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          Icons.key,
                                          color: theme.colorScheme.primary,
                                          size: 18,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              AppHelper.translate("exam_token"),
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 15,
                                                color: textMain,
                                              ),
                                            ),
                                            Text(
                                              exam.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: textSub,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (canPrint)
                                      Tooltip(
                                        message: AppHelper.translate(
                                          "print_tokens_a4",
                                        ),
                                        child: IconButton(
                                          icon: isPrintingPdf
                                              ? const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child: LoadingAnimationWidget(),
                                                )
                                              : Icon(
                                                  EvaIcons.printerOutline,
                                                  color: theme.colorScheme.primary,
                                                  size: 20,
                                                ),
                                          onPressed: isPrintingPdf
                                              ? null
                                              : () async {
                                                  setState(
                                                    () => isPrintingPdf = true,
                                                  );
                                                  try {
                                                    await _printTokensA4WithStaffPdf(
                                                      context: context,
                                                      exam: exam,
                                                      controller: controller,
                                                      teachersForClass: teachersForClass,
                                                      proctorsForClass: proctorsForClass,
                                                      pengawasForClass: pengawasForClass,
                                                    );
                                                  } finally {
                                                    if (context.mounted) {
                                                      setState(
                                                        () => isPrintingPdf = false,
                                                      );
                                                    }
                                                  }
                                                },
                                        ),
                                      ),
                                    IconButton(
                                      icon: Icon(
                                        EvaIcons.close,
                                        color: textSub,
                                        size: 20,
                                      ),
                                      onPressed: () => Navigator.of(dialogContext).pop(),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          TabBar(
                            dividerColor: borderColor,
                            labelColor: theme.colorScheme.primary,
                            unselectedLabelColor: textSub,
                            indicatorColor: theme.colorScheme.primary,
                            indicatorWeight: 2.5,
                            labelStyle: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                            tabs: [
                              Tab(text: AppHelper.translate("start_token")),
                              Tab(text: AppHelper.translate("end_token")),
                            ],
                          ),
                          SizedBox(
                            height: 435,
                            child: TabBarView(
                              physics: const NeverScrollableScrollPhysics(),
                              children: [
                                _buildTokenTabContent(
                                  token: exam.startToken,
                                  showText: showTokenText,
                                  onToggleText: (val) => setState(() => showTokenText = val),
                                  screenshotController: startScreenshotController,
                                  theme: theme,
                                  scaffoldBg: scaffoldBg,
                                  cardBg: cardBg,
                                  borderColor: borderColor,
                                  textMain: textMain,
                                  textSub: textSub,
                                  classes: controller.monitoredClasses,
                                  selectedClassId: selectedClassId,
                                  onSelectClass: (cid) => setState(() => selectedClassId = cid),
                                  teacherNames: teachersForClass(selectedClassId),
                                  proctorNames: proctorsForClass(selectedClassId),
                                  pengawasNames: pengawasForClass(selectedClassId),
                                  isLoadingStaff: staffSnap.connectionState == ConnectionState.waiting,
                                ),
                                _buildTokenTabContent(
                                  token: exam.endToken,
                                  showText: showTokenText,
                                  onToggleText: (val) => setState(() => showTokenText = val),
                                  screenshotController: endScreenshotController,
                                  theme: theme,
                                  scaffoldBg: scaffoldBg,
                                  cardBg: cardBg,
                                  borderColor: borderColor,
                                  textMain: textMain,
                                  textSub: textSub,
                                  classes: controller.monitoredClasses,
                                  selectedClassId: selectedClassId,
                                  onSelectClass: (cid) => setState(() => selectedClassId = cid),
                                  teacherNames: teachersForClass(selectedClassId),
                                  proctorNames: proctorsForClass(selectedClassId),
                                  pengawasNames: pengawasForClass(selectedClassId),
                                  isLoadingStaff: staffSnap.connectionState == ConnectionState.waiting,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }

  static Widget _buildTokenTabContent({
    required String? token,
    required bool showText,
    required ValueChanged<bool> onToggleText,
    required ScreenshotController screenshotController,
    required ThemeData theme,
    required Color scaffoldBg,
    required Color cardBg,
    required Color borderColor,
    required Color textMain,
    required Color textSub,
    required List<dynamic> classes,
    required String selectedClassId,
    required ValueChanged<String> onSelectClass,
    required String teacherNames,
    required String proctorNames,
    required String pengawasNames,
    required bool isLoadingStaff,
  }) {
    if (token == null || token.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.disabledColor.withOpacity(0.06),
                shape: BoxShape.circle,
              ),
              child: Icon(
                EvaIcons.slashOutline,
                size: 36,
                color: theme.disabledColor.withOpacity(0.5),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate("token_not_set"),
              style: TextStyle(
                color: textSub,
                fontWeight: FontWeight.w500,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      physics: const BouncingScrollPhysics(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Toggle Teks Terlihat / Tersembunyi
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: BoxDecoration(
              color: scaffoldBg,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        showText ? AppHelper.translate("visible_text") : AppHelper.translate("hidden_text"),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 1.5),
                      Text(
                        showText
                            ? AppHelper.translate(
                                "students_can_see_token_chars",
                              )
                            : AppHelper.translate("only_via_qr_code_scan"),
                        style: TextStyle(fontSize: 10.5, color: textSub),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: showText,
                  onChanged: onToggleText,
                  activeColor: Colors.white,
                  activeTrackColor: const Color(0xFF10B981),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // QR Code + Token + Info Kecil Petugas di dalam Screenshot
          Screenshot(
            controller: screenshotController,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  QrImageView(
                    data: token,
                    version: QrVersions.auto,
                    size: 156,
                    backgroundColor: Colors.white,
                  ),
                  const SizedBox(height: 8),
                  if (showText)
                    Text(
                      token,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 3.0,
                        color: Color(0xFF0F172A),
                      ),
                    )
                  else
                    const Text(
                      "••••••",
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 6.0,
                        color: Colors.grey,
                      ),
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Blok Info Kecil Guru Mapel, Proktor, & Pengawas
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: scaffoldBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: isLoadingStaff
                ? const SizedBox(
                    height: 36,
                    child: Center(child: LoadingAnimationWidget(height: 18)),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (classes.length > 1) ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: classes.map((c) {
                              final String cid = c.id ?? '';
                              final bool active = selectedClassId == cid;
                              return Padding(
                                padding: const EdgeInsets.only(right: 5),
                                child: InkWell(
                                  onTap: () => onSelectClass(cid),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: active ? theme.colorScheme.primary : cardBg,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: active ? theme.colorScheme.primary : borderColor,
                                      ),
                                    ),
                                    child: Text(
                                      c.name ?? AppHelper.translate('classroom'),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: active ? Colors.white : textSub,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      _buildSmallStaffLine(
                        label: AppHelper.translate("subject_teacher"),
                        value: teacherNames,
                        color: const Color(0xFF3B82F6),
                        textMain: textMain,
                        textSub: textSub,
                      ),
                      const SizedBox(height: 3),
                      _buildSmallStaffLine(
                        label: AppHelper.translate("technical_proctor"),
                        value: proctorNames,
                        color: const Color(0xFFF59E0B),
                        textMain: textMain,
                        textSub: textSub,
                      ),
                      const SizedBox(height: 3),
                      _buildSmallStaffLine(
                        label: AppHelper.translate("room_supervisor"),
                        value: pengawasNames,
                        color: const Color(0xFF8B5CF6),
                        textMain: textMain,
                        textSub: textSub,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  static Widget _buildSmallStaffLine({
    required String label,
    required String value,
    required Color color,
    required Color textMain,
    required Color textSub,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 5,
          height: 5,
          margin: const EdgeInsets.only(top: 4.5),
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: textSub,
          ),
        ),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: textMain,
            ),
          ),
        ),
      ],
    );
  }

  /// Mencetak Lembar Token A4 (PDF Vektor) yang dilengkapi:
  /// - QR Vektor & Karakter Token Mulai (`startToken`) serta Token Selesai (`endToken`)
  /// - Tabel Jadwal & Info Kecil Nama Guru Mapel, Proktor Teknis, dan Pengawas Ruangan
  static Future<void> _printTokensA4WithStaffPdf({
    required BuildContext context,
    required OnlineExamModel exam,
    required ExamMonitorController controller,
    required String Function(String classId) teachersForClass,
    required String Function(String classId) proctorsForClass,
    required String Function(String classId) pengawasForClass,
  }) async {
    try {
      final classRows =
          <
            ({
              String className,
              String scheduleText,
              String teachers,
              String proctors,
              String pengawas,
            })
          >[];

      for (final cls in controller.monitoredClasses) {
        final String cid = cls.id ?? '';
        final String cname = cls.name ?? AppHelper.translate('classroom');
        final sched = exam.classSchedules[cid];
        final String schedText = sched != null ? '${DateFormat('dd MMM yyyy, HH:mm').format(sched.start)} - ${DateFormat('HH:mm').format(sched.end)}' : '-';

        classRows.add((
          className: cname,
          scheduleText: schedText,
          teachers: teachersForClass(cid),
          proctors: proctorsForClass(cid),
          pengawas: pengawasForClass(cid),
        ));
      }

      final Uint8List pdfBytes = _PureDartExamTokenPdfBuilder.buildTokenSheetPdf(
        exam: exam,
        classRows: classRows,
      );

      final String safeTitle = exam.title.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_').toLowerCase();
      final String fileName = 'Token_Ujian_${safeTitle}_${DateFormat('ddMMyyyy').format(DateTime.now())}';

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
          AppHelper.translate('token_sheet_pdf_downloaded'),
        );
      }
    } catch (e) {
      debugPrint('Error printing token sheet PDF: $e');
      // Fallback ke fungsi bawaan controller jika diperlukan
      try {
        controller.printTokensPdf(context);
      } catch (_) {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            '${AppHelper.translate('failed_to_print_token_pdf')}: $e',
          );
        }
      }
    }
  }
}

// =============================================================================
// PURE DART VECTOR PDF BUILDER UNTUK LEMBAR TOKEN A4 + INFO KECIL PETUGAS
// Termasuk Vector QR Matrix dari qr_flutter (QrPainter -> QrCode), Token Mulai,
// Token Selesai, serta Tabel Kecil Guru Mapel, Proktor Teknis, & Pengawas.
// =============================================================================
class _PureDartExamTokenPdfBuilder {
  static const double pageW = 595.28; // A4 Portrait width
  static const double pageH = 841.89; // A4 Portrait height
  static const double margin = 28.0;

  static double _py(double topY, [double h = 0]) => pageH - topY - h;

  static String _esc(String text) {
    final sanitized = text.replaceAll('•', '-').replaceAll('–', '-').replaceAll('—', '-').replaceAll(RegExp(r'[^\x20-\x7E\xA0-\xFF]'), '');
    return sanitized.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
  }

  static String _trunc(String s, int maxChars) {
    final clean = s.trim();
    if (clean.length <= maxChars) return clean;
    if (maxChars <= 3) return clean.substring(0, maxChars);
    return '${clean.substring(0, maxChars - 2)}..';
  }

  static void _fillAndStrokeRect(
    StringBuffer b,
    double x,
    double topY,
    double w,
    double h,
    String fillRgb,
    String strokeRgb, [
    double lineW = 0.6,
  ]) {
    b.writeln(
      '${lineW.toStringAsFixed(2)} w $fillRgb rg $strokeRgb RG ${x.toStringAsFixed(2)} ${_py(topY, h).toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re B',
    );
  }

  static void _fillRect(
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

  static void _drawText(
    StringBuffer b,
    String text,
    double x,
    double topY, {
    double size = 8.5,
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
    final double estW = display.length * size * 0.50;
    if (align == 'center') drawX = x - (estW / 2.0);
    if (align == 'right') drawX = x - estW;

    final String fontRef = bold ? '/F2' : '/F1';
    final double baselineY = _py(topY) - (size * 0.78);
    b.writeln(
      'BT $fontRef ${size.toStringAsFixed(2)} Tf $rgb rg ${drawX.toStringAsFixed(2)} ${baselineY.toStringAsFixed(2)} Td (${_esc(display)}) Tj ET',
    );
  }

  /// Menggambar QR Code sebagai Vektor Murni di PDF menggunakan QrValidationResult dari qr_flutter
  static void _drawVectorQrCode(
    StringBuffer b,
    String data,
    double x,
    double topY,
    double size,
  ) {
    _fillAndStrokeRect(b, x, topY, size, size, '1 1 1', '0.86 0.89 0.94', 0.5);
    if (data.isEmpty || data == '-') return;

    try {
      final qrResult = QrValidator.validate(
        data: data,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
      );
      final qrCode = qrResult.qrCode;
      if (qrCode == null) return;

      final qrImage = QrImage(qrCode);
      final int moduleCount = qrCode.moduleCount;
      final double quietZone = 6.0;
      final double drawSize = size - (quietZone * 2);
      final double cellSize = drawSize / moduleCount;

      b.writeln('0.06 0.09 0.16 rg');
      for (int r = 0; r < moduleCount; r++) {
        for (int c = 0; c < moduleCount; c++) {
          if (qrImage.isDark(r, c)) {
            final double mx = x + quietZone + (c * cellSize);
            final double my = topY + quietZone + (r * cellSize);
            b.writeln(
              '${mx.toStringAsFixed(2)} ${_py(my, cellSize).toStringAsFixed(2)} ${(cellSize + 0.08).toStringAsFixed(2)} ${(cellSize + 0.08).toStringAsFixed(2)} re f',
            );
          }
        }
      }
    } catch (_) {}
  }

  static Uint8List buildTokenSheetPdf({
    required OnlineExamModel exam,
    required List<
      ({
        String className,
        String scheduleText,
        String teachers,
        String proctors,
        String pengawas,
      })
    >
    classRows,
  }) {
    final b = StringBuffer();
    const double contentW = pageW - (margin * 2);

    // 1. Top Banner
    _fillRect(b, margin, margin, contentW, 52.0, '0.12 0.16 0.36');
    _fillRect(b, margin, margin + 49.0, contentW, 3.0, '0.39 0.40 0.95');
    _drawText(
      b,
      AppHelper.translate('exam_token_and_room_staff_sheet'),
      margin + 14,
      margin + 9,
      size: 11.5,
      bold: true,
      rgb: '1 1 1',
    );
    _drawText(
      b,
      '${exam.title}  |  ${AppHelper.translate('category_label')}: ${exam.category}  |  ${AppHelper.translate('duration_label')}: ${exam.durationMinutes} ${AppHelper.translate('minutes_label')}  |  ${AppHelper.translate('passing_grade_kkm')}: ${exam.passingGrade}',
      margin + 14,
      margin + 25,
      size: 8.0,
      bold: true,
      rgb: '0.80 0.84 0.98',
      maxW: contentW - 28,
    );
    _drawText(
      b,
      '${AppHelper.translate('academic_year_label')}: ${exam.academicYear} (${exam.semester})  •  ${AppHelper.translate('exam_code_label')}: ${exam.code ?? "-"}  •  ${AppHelper.translate('printed_at_label')}: ${DateFormat('dd MMM yyyy HH:mm').format(DateTime.now())}',
      margin + 14,
      margin + 38,
      size: 6.8,
      rgb: '0.78 0.82 0.92',
    );

    // 2. Side-by-Side Vector QR & Token Cards (Start Token & End Token)
    const double tokenY = margin + 62.0;
    final double cardW = (contentW - 14.0) / 2.0;
    const double cardH = 195.0;

    final String startToken = (exam.startToken?.trim().isNotEmpty ?? false) ? exam.startToken! : '-';
    final String endToken = (exam.endToken?.trim().isNotEmpty ?? false) ? exam.endToken! : '-';

    // Start Token Card with Vector QR
    _fillAndStrokeRect(
      b,
      margin,
      tokenY,
      cardW,
      cardH,
      '0.97 0.99 0.98',
      '0.06 0.73 0.51',
      1.0,
    );
    _drawText(
      b,
      AppHelper.translate('exam_start_token_title'),
      margin + cardW / 2,
      tokenY + 10,
      size: 8.5,
      bold: true,
      rgb: '0.04 0.52 0.36',
      align: 'center',
    );
    _drawVectorQrCode(
      b,
      startToken,
      margin + (cardW - 116) / 2,
      tokenY + 26,
      116,
    );
    _drawText(
      b,
      startToken,
      margin + cardW / 2,
      tokenY + 150,
      size: 19.0,
      bold: true,
      rgb: '0.06 0.09 0.16',
      align: 'center',
    );
    _drawText(
      b,
      AppHelper.translate('enter_this_token_to_start_exam'),
      margin + cardW / 2,
      tokenY + 176,
      size: 6.3,
      rgb: '0.35 0.42 0.52',
      align: 'center',
    );

    // End Token Card with Vector QR
    final double rightCardX = margin + cardW + 14.0;
    _fillAndStrokeRect(
      b,
      rightCardX,
      tokenY,
      cardW,
      cardH,
      '0.99 0.98 0.94',
      '0.96 0.62 0.04',
      1.0,
    );
    _drawText(
      b,
      AppHelper.translate('exam_end_token_title'),
      rightCardX + cardW / 2,
      tokenY + 10,
      size: 8.5,
      bold: true,
      rgb: '0.78 0.45 0.02',
      align: 'center',
    );
    _drawVectorQrCode(
      b,
      endToken,
      rightCardX + (cardW - 116) / 2,
      tokenY + 26,
      116,
    );
    _drawText(
      b,
      endToken,
      rightCardX + cardW / 2,
      tokenY + 150,
      size: 19.0,
      bold: true,
      rgb: '0.06 0.09 0.16',
      align: 'center',
    );
    _drawText(
      b,
      AppHelper.translate('used_for_submission_confirmation'),
      rightCardX + cardW / 2,
      tokenY + 176,
      size: 6.3,
      rgb: '0.35 0.42 0.52',
      align: 'center',
    );

    // 3. Compact Staff & Schedule Table (Guru Mapel, Proktor Teknis, Pengawas Ruangan)
    double curY = tokenY + cardH + 14.0;
    _fillRect(b, margin, curY, contentW, 17.0, '0.19 0.23 0.48');
    _drawText(
      b,
      AppHelper.translate('class_schedule_and_staff_table_title'),
      margin + 8,
      curY + 4.5,
      size: 7.2,
      bold: true,
      rgb: '1 1 1',
    );
    curY += 17.0;

    const double hh = 15.0;
    _fillAndStrokeRect(
      b,
      margin,
      curY,
      contentW,
      hh,
      '0.91 0.93 0.98',
      '0.78 0.82 0.90',
      0.5,
    );

    final cols = <({String label, double w})>[
      (label: 'No', w: 22),
      (label: AppHelper.translate('classroom'), w: 62),
      (label: AppHelper.translate('implementation_schedule'), w: 118),
      (label: AppHelper.translate('subject_teacher'), w: 112),
      (label: AppHelper.translate('technical_proctor'), w: 112),
      (label: AppHelper.translate('room_supervisor'), w: contentW - 426),
    ];

    double cx = margin;
    for (final c in cols) {
      _drawText(
        b,
        c.label,
        cx + 4,
        curY + 4.2,
        size: 6.3,
        bold: true,
        rgb: '0.12 0.16 0.36',
      );
      cx += c.w;
    }
    curY += hh;

    // Small neat font for Guru Mapel, Proktor, Pengawas
    const double rowH = 16.5;
    for (int i = 0; i < classRows.length; i++) {
      if (curY + rowH > pageH - 36) break;
      final r = classRows[i];
      _fillAndStrokeRect(
        b,
        margin,
        curY,
        contentW,
        rowH,
        i.isEven ? '1 1 1' : '0.97 0.98 1.00',
        '0.86 0.89 0.94',
        0.4,
      );

      double rx = margin;
      _drawText(b, '${i + 1}', rx + 6, curY + 4.8, size: 6.0, rgb: '0.35 0.41 0.52');
      rx += 22;
      _drawText(
        b,
        r.className,
        rx + 4,
        curY + 4.8,
        size: 6.5,
        bold: true,
        rgb: '0.06 0.09 0.16',
        maxW: 56,
      );
      rx += 62;
      _drawText(
        b,
        r.scheduleText,
        rx + 4,
        curY + 4.8,
        size: 5.9,
        rgb: '0.25 0.31 0.42',
        maxW: 112,
      );
      rx += 118;
      _drawText(
        b,
        r.teachers,
        rx + 4,
        curY + 4.8,
        size: 5.9,
        rgb: '0.12 0.32 0.68',
        maxW: 106,
      );
      rx += 112;
      _drawText(
        b,
        r.proctors,
        rx + 4,
        curY + 4.8,
        size: 5.9,
        rgb: '0.68 0.40 0.02',
        maxW: 106,
      );
      rx += 112;
      _drawText(
        b,
        r.pengawas,
        rx + 4,
        curY + 4.8,
        size: 5.9,
        rgb: '0.38 0.20 0.68',
        maxW: contentW - 432,
      );

      curY += rowH;
    }

    _drawText(
      b,
      AppHelper.translate('confidential_exam_room_document_footer'),
      margin,
      pageH - 22,
      size: 6.3,
      rgb: '0.45 0.50 0.60',
    );

    final out = StringBuffer();
    final offsets = <int>[0];
    void writeObj(int id, String body) {
      offsets.add(out.toString().length);
      out.write('$id 0 obj\n$body\nendobj\n');
    }

    final streamStr = b.toString();
    out.write('%PDF-1.4\n');
    writeObj(1, '<< /Type /Catalog /Pages 2 0 R >>');
    writeObj(2, '<< /Type /Pages /Kids [5 0 R] /Count 1 >>');
    writeObj(
      3,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    );
    writeObj(
      4,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    );
    writeObj(
      5,
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pageW.toStringAsFixed(2)} ${pageH.toStringAsFixed(2)}] '
      '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents 6 0 R >>',
    );
    writeObj(
      6,
      '<< /Length ${streamStr.length} >>\nstream\n$streamStr\nendstream',
    );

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
