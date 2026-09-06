import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/quiz_management_controller.dart';
import 'quiz_result_statistic_screen.dart';
import 'quiz_result_validation_screen.dart';

class QuizManagementScreen extends StatefulWidget {
  final String activityId;
  final String classroomId;
  final String programId;

  const QuizManagementScreen({
    super.key,
    required this.activityId,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<QuizManagementScreen> createState() => _QuizManagementScreenState();
}

class _QuizManagementScreenState extends State<QuizManagementScreen> {
  final dbRefs = Get.find<FirestoreReferences>();
  UserModel? get user => Get.find<UserController>().userData.value;
  late QuizManagementController controller;
  bool isExporting = false;

  // ── Futuristic Soft Palette ───────────────────────────────────────────────
  final Color _primarySoft = const Color(0xFF7BAAF7);
  final Color _emeraldSoft = const Color(0xFF6EE7B7);
  final Color _roseSoft = const Color(0xFFE56A63);
  final Color _orangeSoft = const Color(0xFFFCD34D);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      QuizManagementController(
        activityId: widget.activityId,
        classroomId: widget.classroomId,
        programId: widget.programId,
      ),
      tag: widget.activityId,
    );
  }

  @override
  void dispose() {
    Get.delete<QuizManagementController>(tag: widget.activityId);
    super.dispose();
  }

  // --- Logic: Export Excel (Unchanged) ---
  void exportToExcel() async {
    if (isExporting) return;
    setState(() => isExporting = true);

    final excel = excel_package.Excel.createExcel();
    final String sheetName = 'Quiz Report';
    excel.rename(excel.getDefaultSheet()!, sheetName);
    final excel_package.Sheet sheet = excel[sheetName];

    Activity? quiz;
    ClassroomModel? classroom;
    DocumentSnapshot quizDoc = await dbRefs.activityRef.doc(widget.activityId).get();
    DocumentSnapshot classDoc = await dbRefs.classroomRef.doc(widget.classroomId).get();

    if (quizDoc.exists) quiz = Activity.fromFirebase(quizDoc);
    if (classDoc.exists) classroom = ClassroomModel.fromFirestore(classDoc);

    final borderSideSubtle = excel_package.Border(
      borderStyle: excel_package.BorderStyle.Thin,
      borderColorHex: excel_package.ExcelColor.fromHexString('FFD6D6D6'),
    );

    final baseStyle = excel_package.CellStyle(
      fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
      fontSize: 10,
      verticalAlign: excel_package.VerticalAlign.Center,
      horizontalAlign: excel_package.HorizontalAlign.Center,
      leftBorder: borderSideSubtle,
      rightBorder: borderSideSubtle,
      topBorder: borderSideSubtle,
      bottomBorder: borderSideSubtle,
    );

    final headerStyle = baseStyle.copyWith(
      fontSizeVal: 11,
      boldVal: true,
      fontColorHexVal: excel_package.ExcelColor.white,
      backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FF1565C0'),
    );

    final titleStyle = excel_package.CellStyle(
      fontSize: 13,
      bold: true,
      fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
      horizontalAlign: excel_package.HorizontalAlign.Left,
      verticalAlign: excel_package.VerticalAlign.Center,
    );

    final passStyle = baseStyle.copyWith(
      backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFE8F5E9'),
      fontColorHexVal: excel_package.ExcelColor.fromHexString('FF2E7D32'),
      boldVal: true,
    );

    final failStyle = baseStyle.copyWith(
      backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFFFEBEE'),
      fontColorHexVal: excel_package.ExcelColor.fromHexString('FFC62828'),
      boldVal: true,
    );

    final nameStyle = baseStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left);

    List<String> columns = ['No', 'Student Name', 'Mark (%)', 'Status', 'Start Time', AppHelper.translate("finish_time"), AppHelper.translate("duration_min"), 'Flags', 'Attempts'];
    int colCount = columns.length;

    sheet.merge(excel_package.CellIndex.indexByString("A1"), excel_package.CellIndex.indexByColumnRow(columnIndex: colCount - 1, rowIndex: 0));
    var titleCell = sheet.cell(excel_package.CellIndex.indexByString("A1"));
    titleCell.value = excel_package.TextCellValue((quiz?.title ?? 'Quiz Report').toUpperCase());
    titleCell.cellStyle = titleStyle;
    sheet.setRowHeight(0, 30.0);

    sheet.merge(excel_package.CellIndex.indexByString("A2"), excel_package.CellIndex.indexByColumnRow(columnIndex: colCount - 1, rowIndex: 1));
    var classCell = sheet.cell(excel_package.CellIndex.indexByString("A2"));
    classCell.value = excel_package.TextCellValue("Classroom: ${classroom?.name ?? '-'} | Generated: ${AppHelper.dateFormat(timestamp: Timestamp.now(), format: 'dd MMM yyyy, HH:mm')}");
    classCell.cellStyle = titleStyle.copyWith(fontSizeVal: 11, boldVal: false);
    sheet.setRowHeight(1, 20.0);

    sheet.setRowHeight(2, 10.0);

    int headerRowIndex = 3;
    sheet.setRowHeight(headerRowIndex, 25.0);

    for (var i = 0; i < columns.length; i++) {
      _setCell(sheet, i, headerRowIndex, columns[i], headerStyle);
    }

    int studentCount = 1;
    int currentRowIndex = headerRowIndex + 1;

    for (UserModel student in controller.listStudent) {
      List<QuizResultModel> quizResults = controller.listResults.where((element) => element.userId == student.id).toList();
      quizResults.sort((a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()));

      sheet.setRowHeight(currentRowIndex, 22.0);

      if (quizResults.isEmpty) {
        _setCell(sheet, 0, currentRowIndex, studentCount, baseStyle);
        _setCell(sheet, 1, currentRowIndex, student.name ?? '', nameStyle);
        for (int c = 2; c < columns.length; c++) {
          _setCell(sheet, c, currentRowIndex, '-', baseStyle);
        }
        currentRowIndex++;
      } else {
        for (var i = 0; i < quizResults.length; i++) {
          sheet.setRowHeight(currentRowIndex, 22.0);
          QuizResultModel result = quizResults[i];

          excel_package.CellStyle statusStyle = baseStyle;
          String statusText = '-';

          if (result.status == QuizResultStatus.finish) {
            if (result.passingStatus == QuizResultPassingStatus.passed) {
              statusStyle = passStyle;
              statusText = "PASSED";
            } else {
              statusStyle = failStyle;
              statusText = "FAILED";
            }
          }

          _setCell(sheet, 0, currentRowIndex, i == 0 ? studentCount : '', baseStyle);
          _setCell(sheet, 1, currentRowIndex, i == 0 ? (student.name ?? '') : '', nameStyle);
          _setCell(sheet, 2, currentRowIndex, (result.markPercentage ?? 0).toStringAsFixed(1), baseStyle);
          _setCell(sheet, 3, currentRowIndex, statusText, statusStyle);
          _setCell(sheet, 4, currentRowIndex, AppHelper.dateFormat(timestamp: result.startAt, format: 'dd/MM/yy HH:mm'), baseStyle);
          _setCell(sheet, 5, currentRowIndex, AppHelper.dateFormat(timestamp: result.finishAt, format: 'dd/MM/yy HH:mm'), baseStyle);
          _setCell(sheet, 6, currentRowIndex, (result.timeSpent! / 60).toStringAsFixed(0), baseStyle);
          _setCell(sheet, 7, currentRowIndex, (result.suspiciousAttempted ?? 0).toString(), baseStyle);
          _setCell(sheet, 8, currentRowIndex, quizResults.length.toString(), baseStyle);

          currentRowIndex++;
        }
      }
      studentCount++;
    }

    sheet.setColumnWidth(0, 8.0);
    sheet.setColumnWidth(1, 35.0);
    for (var i = 2; i < columns.length; i++) {
      sheet.setColumnAutoFit(i);
    }
    sheet.setColumnWidth(4, 18.0);
    sheet.setColumnWidth(5, 18.0);

    String fileName = '${DateTime.now().millisecondsSinceEpoch}_${classroom?.name}_${quiz?.title}';
    var fileBytes = excel.save();

    if (fileBytes == null) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('excel_encoding_failed').toSentenceCase());
      setState(() => isExporting = false);
      return;
    }

    Uint8List uint8list = Uint8List.fromList(fileBytes);

    if (kIsWeb) {
      await FileSaver.instance.saveFile(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
    } else {
      await FileSaver.instance.saveAs(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
    }

    setState(() => isExporting = false);
  }

  void _setCell(excel_package.Sheet sheet, int col, int row, dynamic value, excel_package.CellStyle style) {
    var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row));
    if (value is int) {
      cell.value = excel_package.IntCellValue(value);
    } else if (value is double) {
      cell.value = excel_package.DoubleCellValue(value);
    } else {
      cell.value = excel_package.TextCellValue(value.toString());
    }
    cell.cellStyle = style;
  }

  // --- UI Build ---

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: _textMain),
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Text(
          AppHelper.translate('quiz_result').toUpperCase(),
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 1.5),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: isExporting
                ? const Padding(
                    padding: EdgeInsets.all(12.0),
                    child: SizedBox(width: 18, height: 18, child: LoadingAnimationWidget()),
                  )
                : IconButton(
                    onPressed: exportToExcel,
                    icon: Icon(Remix.file_excel_2_line, color: _emeraldSoft, size: 20),
                    tooltip: AppHelper.translate('export_to_excel'),
                  ),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.firstLoading.value) return const Center(child: LoadingAnimationWidget());

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: _borderColor),
                boxShadow: [
                  if (isDesktop && !_isDark)
                    BoxShadow(
                      color: _primarySoft.withOpacity(0.04),
                      blurRadius: 40,
                      spreadRadius: -5,
                      offset: const Offset(0, 10),
                    ),
                ],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // Summary Section
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(isDesktop ? 32 : 16, 24, isDesktop ? 32 : 16, 24),
                        child: _buildSummaryCard(context, isDesktop),
                      ),
                    ),

                    // Desktop Sticky Header
                    if (isDesktop && controller.listStudent.isNotEmpty)
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _StickyTableHeaderDelegate(
                          height: 48.0,
                          child: _buildDesktopTableHeader(),
                        ),
                      ),

                    // Empty State
                    if (controller.listStudent.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(40.0),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(Remix.inbox_line, size: 48, color: _textSub.withOpacity(0.3)),
                                const SizedBox(height: 16),
                                Text(AppHelper.translate('no_student_available'), style: TextStyle(color: _textSub)),
                              ],
                            ),
                          ),
                        ),
                      )
                    // Desktop Table Body
                    else if (isDesktop)
                      SliverList(
                        delegate: SliverChildListDelegate(_generateDesktopTableRows(context)),
                      )
                    // Mobile Cards Body
                    else
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _buildMobileStudentCard(controller.listStudent[index], index + 1),
                            childCount: controller.listStudent.length,
                          ),
                        ),
                      ),

                    // Spacer Bottom
                    const SliverToBoxAdapter(child: SizedBox(height: 50)),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildSummaryCard(BuildContext context, bool isDesktop) {
    final totalStudents = controller.listStudent.length;
    int submittedCount = 0;
    int unattemptedCount = 0;
    int passedCount = 0;
    double totalBestMarks = 0;

    for (var student in controller.listStudent) {
      List<QuizResultModel> studentResults = controller.listResults.where((r) => r.userId == student.id).toList();

      if (studentResults.isEmpty) {
        unattemptedCount++;
      } else {
        submittedCount++;
        double bestMark = 0;
        bool isPassed = false;

        for (var result in studentResults) {
          final mark = result.markPercentage ?? 0;
          if (mark > bestMark) bestMark = mark;
          if (result.passingStatus == QuizResultPassingStatus.passed) isPassed = true;
        }
        if (isPassed) passedCount++;
        totalBestMarks += bestMark;
      }
    }

    final avgMark = submittedCount > 0 ? (totalBestMarks / submittedCount).toStringAsFixed(1) : "0";

    if (isDesktop) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            Expanded(child: _buildStatItem("Submitted", "$submittedCount / $totalStudents", Remix.file_list_3_line, _primarySoft)),
            Container(width: 1, height: 40, color: _borderColor, margin: const EdgeInsets.symmetric(horizontal: 16)),
            Expanded(child: _buildStatItem("Unattempted", unattemptedCount.toString(), Remix.prohibited_line, _textSub)),
            Container(width: 1, height: 40, color: _borderColor, margin: const EdgeInsets.symmetric(horizontal: 16)),
            Expanded(child: _buildStatItem("Passed", passedCount.toString(), Remix.check_double_line, _emeraldSoft)),
            Container(width: 1, height: 40, color: _borderColor, margin: const EdgeInsets.symmetric(horizontal: 16)),
            Expanded(child: _buildStatItem(AppHelper.translate("avg_mark"), avgMark, Remix.percent_line, _orangeSoft)),
          ],
        ),
      );
    } else {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildStatItem("Submitted", "$submittedCount / $totalStudents", Remix.file_list_3_line, _primarySoft, isCard: true)),
              const SizedBox(width: 12),
              Expanded(child: _buildStatItem("Unattempted", unattemptedCount.toString(), Remix.prohibited_line, _textSub, isCard: true)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildStatItem("Passed", passedCount.toString(), Remix.check_double_line, _emeraldSoft, isCard: true)),
              const SizedBox(width: 12),
              Expanded(child: _buildStatItem(AppHelper.translate("avg_mark"), avgMark, Remix.percent_line, _orangeSoft, isCard: true)),
            ],
          ),
        ],
      );
    }
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color, {bool isCard = false}) {
    Widget content = Column(
      crossAxisAlignment: isCard ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 14),
            const SizedBox(width: 6),
            Text(
              label.toUpperCase(),
              style: TextStyle(color: _textSub, fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.5),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(color: _textMain, fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: -0.5),
        ),
      ],
    );

    if (isCard) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderColor),
        ),
        child: content,
      );
    }
    return content;
  }

  // ── CORE WIDGETS ─────────────────────────────────────────────────────────
  Widget _buildMarkBadge(double? mark) {
    if (mark == null)
      return Text(
        '-',
        style: TextStyle(color: _textSub, fontWeight: FontWeight.bold, fontSize: 13),
      );
    Color color = mark >= 80 ? _emeraldSoft : (mark >= 60 ? _primarySoft : (mark >= 40 ? _orangeSoft : _roseSoft));
    return Text(
      "${mark.toStringAsFixed(1)}%",
      style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 13),
    );
  }

  Widget _buildStatusBadge(QuizResultModel? result) {
    if (result == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: _textSub.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
        child: Text(
          AppHelper.translate("unattempted_caps"),
          style: TextStyle(color: _textSub, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 0.5),
        ),
      );
    }

    String text = "PENDING";
    Color color = _textSub;

    if (result.status == QuizResultStatus.progress) {
      text = "IN PROGRESS";
      color = _primarySoft;
    } else if (result.status == QuizResultStatus.finish) {
      if (!(result.isValidated ?? false)) {
        text = "VALIDATE";
        color = _orangeSoft;
      } else if (result.passingStatus == QuizResultPassingStatus.passed) {
        text = "PASSED";
        color = _emeraldSoft;
      } else {
        text = "FAILED";
        color = _roseSoft;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 0.5),
      ),
    );
  }

  Widget _buildActionMenu(QuizResultModel? result, UserModel student) {
    if (result == null) return const SizedBox.shrink();

    return Center(
      child: PopupMenuButton<String>(
        icon: Icon(Remix.more_2_fill, size: 18, color: _textSub),
        color: _cardBg,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onSelected: (value) => _handleAction(value, result, student),
        itemBuilder: (context) => [
          if (result.status == QuizResultStatus.finish && !(result.isValidated ?? false)) _buildPopupItem('validate', 'Validate', Remix.check_double_line, _orangeSoft),
          _buildPopupItem('details', 'Details', Remix.file_list_2_line, null),
          _buildPopupItem('statistic', 'Statistic', Remix.bar_chart_line, null),
          PopupMenuDivider(color: _borderColor),
          _buildPopupItem('reset', 'Reset Attempt', Remix.refresh_line, _roseSoft),
        ],
      ),
    );
  }

  PopupMenuItem<String> _buildPopupItem(String value, String label, IconData icon, Color? color) {
    final c = color ?? _textMain;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 16, color: c),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  // ── DESKTOP TABLE ────────────────────────────────────────────────────────
  Widget _buildDesktopTableHeader() {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: _cardBg.withOpacity(0.9),
            border: Border(
              top: BorderSide(color: _borderColor),
              bottom: BorderSide(color: _borderColor),
            ),
          ),
          // Penggunaan SizedBox/Expanded yang identik dengan Body agar 100% align
          child: Row(
            children: [
              SizedBox(width: 40, child: _th("#", alignCenter: true)),
              _thSortable("Student", ResultSortBy.numberOfAttempts, isExpanded: true),
              _thSortable("Mark", ResultSortBy.totalMark, width: 90),
              _thSortable("Status", ResultSortBy.passingStatus, width: 110),
              _thSortable("Start Time", ResultSortBy.startDate, width: 130),
              _thSortable("Time", ResultSortBy.timeSpent, width: 80, alignCenter: true),
              _thSortable("Flags", ResultSortBy.suspiciousAttempt, width: 70, alignCenter: true),
              SizedBox(width: 60, child: _th("Act", alignCenter: true)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _th(String text, {bool alignCenter = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 14.0),
      child: Text(
        text.toUpperCase(),
        textAlign: alignCenter ? TextAlign.center : TextAlign.left,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 0.5),
      ),
    );
  }

  Widget _thSortable(String text, ResultSortBy sortKey, {double? width, bool isExpanded = false, bool alignCenter = false}) {
    Widget content = InkWell(
      onTap: () => controller.toggleSort(sortKey),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 14.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: alignCenter ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
            Text(
              text.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: controller.sortBy.value == sortKey ? _primarySoft : _textSub,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(width: 4),
            if (controller.sortBy.value == sortKey)
              Icon(
                controller.sortAscending.value ? Remix.arrow_up_s_fill : Remix.arrow_down_s_fill,
                size: 12,
                color: _primarySoft,
              )
            else
              Icon(Remix.arrow_up_down_fill, size: 12, color: _textSub.withOpacity(0.3)),
          ],
        ),
      ),
    );

    if (isExpanded) return Expanded(child: content);
    return SizedBox(width: width, child: content);
  }

  List<Widget> _generateDesktopTableRows(BuildContext context) {
    List<Widget> rows = [];
    int studentIndex = 1;

    for (var student in controller.listStudent) {
      List<QuizResultModel> studentResults = controller.listResults.where((r) => r.userId == student.id).toList();
      studentResults.sort((a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()));

      if (studentResults.isEmpty) {
        rows.add(_buildDesktopSingleRow(student, studentIndex, 0, []));
      } else {
        for (int i = 0; i < studentResults.length; i++) {
          rows.add(_buildDesktopSingleRow(student, studentIndex, i, studentResults));
        }
      }
      studentIndex++;
    }
    return rows;
  }

  Widget _buildDesktopSingleRow(UserModel student, int index, int resultIndex, List<QuizResultModel> results) {
    final isFirst = resultIndex == 0;
    final result = results.isEmpty ? null : results[resultIndex];
    final attemptCount = results.length;
    final attemptNumber = attemptCount - resultIndex;

    // Horizontal padding menyamakan dengan header
    return Container(
      decoration: BoxDecoration(
        color: isFirst ? Colors.transparent : _textSub.withOpacity(0.02),
        border: Border(bottom: BorderSide(color: _borderColor)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          // No
          SizedBox(
            width: 40,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12), child: isFirst ? _tdText(index.toString(), alignCenter: true, isMuted: true) : const SizedBox.shrink()),
          ),
          // Student
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: isFirst
                  ? _tdStudent(student, attemptCount)
                  : Row(
                      children: [
                        const SizedBox(width: 40),
                        Icon(Remix.corner_down_right_line, size: 14, color: _textSub.withOpacity(0.5)),
                        const SizedBox(width: 8),
                        Text(
                          'Attempt $attemptNumber',
                          style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
            ),
          ),
          // Mark
          SizedBox(
            width: 90,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12), child: _buildMarkBadge(result?.markPercentage)),
          ),
          // Status
          SizedBox(
            width: 110,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Align(alignment: Alignment.centerLeft, child: _buildStatusBadge(result)),
            ),
          ),
          // Start Time
          SizedBox(
            width: 130,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: _tdText(result?.startAt != null ? AppHelper.dateFormat(timestamp: result!.startAt, format: 'dd MMM, HH:mm') : '-'),
            ),
          ),
          // Time Spent
          SizedBox(
            width: 80,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12), child: _tdText(result?.timeSpent != null ? '${(result!.timeSpent! / 60).toStringAsFixed(0)}m' : '-', alignCenter: true)),
          ),
          // Flags
          SizedBox(
            width: 70,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: _tdText(result?.suspiciousAttempted?.toString() ?? '-', alignCenter: true, isMuted: result?.suspiciousAttempted == null || result!.suspiciousAttempted == 0),
            ),
          ),
          // Actions
          SizedBox(
            width: 60,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12), child: _buildActionMenu(result, student)),
          ),
        ],
      ),
    );
  }

  Widget _tdText(String text, {bool alignCenter = false, bool isMuted = false}) {
    return Text(
      text,
      textAlign: alignCenter ? TextAlign.center : TextAlign.left,
      style: TextStyle(
        fontSize: 13,
        color: isMuted ? _textSub : _textMain,
        fontWeight: isMuted ? FontWeight.w500 : FontWeight.w600,
      ),
    );
  }

  Widget _tdStudent(UserModel student, int attempts) {
    return Row(
      children: [
        ImageWidget(
          imageUrl: student.image,
          width: 28,
          height: 28,
          borderRadius: 14,
          initialFontSize: 10,
          initial: AppHelper.getInitials(student.name),
          bgColor: AppHelper.getBgImageColor(student.id),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                student.name ?? 'Unknown',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
              ),
              if (attempts > 1)
                Text(
                  "$attempts Attempts",
                  style: TextStyle(fontSize: 10, color: _primarySoft, fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ── MOBILE CARD LIST TILE ────────────────────────────────────────────────
  Widget _buildMobileStudentCard(UserModel student, int index) {
    List<QuizResultModel> studentResults = controller.listResults.where((r) => r.userId == student.id).toList();
    studentResults.sort((a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()));

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _scaffoldBg.withOpacity(0.2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Student
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: _primarySoft.withOpacity(0.1),
                  child: Text(
                    '$index',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 10, color: _primarySoft),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: _tdStudent(student, studentResults.length)),
              ],
            ),
          ),
          Divider(height: 1, color: _borderColor),

          // Attempts List / Unattempted state
          if (studentResults.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Align(alignment: Alignment.centerLeft, child: _buildStatusBadge(null)),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero, // Hapus inner padding dari listview
              physics: const NeverScrollableScrollPhysics(),
              itemCount: studentResults.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor.withOpacity(0.5)),
              itemBuilder: (context, i) {
                final res = studentResults[i];
                final attemptNumber = studentResults.length - i;

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      // Score, Status, Details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (studentResults.length > 1) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: _textSub.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                                    child: Text(
                                      'ATTEMPT $attemptNumber',
                                      style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: _textSub),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                _buildStatusBadge(res),
                                const SizedBox(width: 8),
                                _buildMarkBadge(res.markPercentage),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Icon(Remix.time_line, size: 12, color: _textSub),
                                const SizedBox(width: 4),
                                Text(
                                  res.startAt != null ? AppHelper.dateFormat(timestamp: res.startAt, format: 'dd MMM, HH:mm') : '-',
                                  style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(width: 12),
                                Icon(Remix.timer_line, size: 12, color: _textSub),
                                const SizedBox(width: 4),
                                Text(
                                  res.timeSpent != null ? '${(res.timeSpent! / 60).toStringAsFixed(0)}m' : '-',
                                  style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w500),
                                ),
                                if (res.suspiciousAttempted != null && res.suspiciousAttempted! > 0) ...[
                                  const SizedBox(width: 12),
                                  Icon(Remix.error_warning_line, size: 12, color: _orangeSoft),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${res.suspiciousAttempted} Flags',
                                    style: TextStyle(fontSize: 11, color: _orangeSoft, fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Actions
                      _buildActionMenu(res, student),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // ── HANDLERS ─────────────────────────────────────────────────────────────
  void _handleAction(String value, QuizResultModel result, UserModel student) async {
    switch (value) {
      case 'details':
        AppModal.show(
          context: context,
          builder: (context) => _buildDetailModal(result),
        );
        break;
      case 'statistic':
        await AppRoutes.pushScreen(
          context: context,
          child: QuizResultStatisticScreen(result: result, student: student),
        );
        break;
      case 'validate':
        await AppRoutes.pushScreen(
          context: context,
          child: QuizResultValidationScreen(result: result, student: student),
        );
        break;
      case 'reset':
        AppDialog.show(
          context: context,
          title: AppHelper.translate('reset').toTitleCase(),
          content: AppHelper.translate('are_you_sure_want_to_reset').toSentenceCase(),
          onConfirm: () => controller.resetResult(result: result),
        );
        break;
    }
  }

  Widget _buildDetailModal(QuizResultModel result) {
    final score = result.markPercentage ?? 0;
    final isPassed = result.passingStatus == QuizResultPassingStatus.passed;
    final color = isPassed ? _emeraldSoft : _roseSoft;

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 400),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: _cardBg, borderRadius: BorderRadius.circular(24)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(shape: BoxShape.circle, color: color.withOpacity(0.1)),
            child: Text(
              score.toStringAsFixed(0),
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: color),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isPassed ? "PASSED" : "FAILED",
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: color),
          ),
          const SizedBox(height: 24),
          Divider(color: _borderColor),
          const SizedBox(height: 16),

          _buildInfoRow("Total Mark", "${(result.totalMark ?? 0).toStringAsFixed(1)} / ${(result.maxMark ?? 0).toStringAsFixed(1)}"),
          _buildInfoRow("Time Spent", AppHelper.formatCountDown(result.timeSpent ?? 0)),
          _buildInfoRow("Start Time", AppHelper.dateFormat(timestamp: result.startAt, format: 'dd MMM yyyy, HH:mm')),
          if (result.finishAt != null) _buildInfoRow(AppHelper.translate("finish_time"), AppHelper.dateFormat(timestamp: result.finishAt, format: 'dd MMM yyyy, HH:mm')),
          _buildInfoRow("Questions", "${result.answers?.length ?? 0} answered"),
          _buildInfoRow("Suspicious", "${result.suspiciousAttempted ?? 0} flags"),

          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                backgroundColor: _primarySoft,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                AppHelper.translate("close_en"),
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: _textSub, fontSize: 12)),
          Text(
            value,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textMain),
          ),
        ],
      ),
    );
  }
}

class _StickyTableHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  _StickyTableHeaderDelegate({required this.child, this.height = 48.0});
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => SizedBox.expand(child: child);
  @override
  double get maxExtent => height;
  @override
  double get minExtent => height;
  @override
  bool shouldRebuild(covariant _StickyTableHeaderDelegate oldDelegate) => oldDelegate.child != child || oldDelegate.height != height;
}
