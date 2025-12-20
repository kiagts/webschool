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

  // Layout Constants
  static const double desktopPadding = 60.0;
  static const double mobilePadding = 16.0;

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

    // 1. Create Excel & Sheet
    final excel = excel_package.Excel.createExcel();
    final String sheetName = 'Quiz Report';
    excel.rename(excel.getDefaultSheet()!, sheetName);
    final excel_package.Sheet sheet = excel[sheetName];

    // 2. Fetch Data
    Activity? quiz;
    ClassroomModel? classroom;
    DocumentSnapshot quizDoc = await dbRefs.activityRef.doc(widget.activityId).get();
    DocumentSnapshot classDoc = await dbRefs.classroomRef.doc(widget.classroomId).get();

    if (quizDoc.exists) quiz = Activity.fromFirebase(quizDoc);
    if (classDoc.exists) classroom = ClassroomModel.fromFirestore(classDoc);

    // --- 3. DEFINE STYLES ---

    // A. Subtle Border (Used everywhere now)
    final borderSideSubtle = excel_package.Border(
      borderStyle: excel_package.BorderStyle.Thin,
      borderColorHex: excel_package.ExcelColor.fromHexString('FFD6D6D6'), // Very light grey
    );

    // B. Base Style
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

    // C. Header Style (Clean Blue, No Thick Borders)
    final headerStyle = baseStyle.copyWith(
      fontSizeVal: 11,
      boldVal: true,
      fontColorHexVal: excel_package.ExcelColor.white,
      backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FF1565C0'), // Deep Blue
      // Borders are now the same subtle thin line as the rest
    );

    // D. Title Styles
    final titleStyle = excel_package.CellStyle(
      fontSize: 14,
      bold: true,
      fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
      horizontalAlign: excel_package.HorizontalAlign.Left,
      verticalAlign: excel_package.VerticalAlign.Center,
    );

    // E. Status Styles
    final passStyle = baseStyle.copyWith(
      backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFE8F5E9'), // Pale Green
      fontColorHexVal: excel_package.ExcelColor.fromHexString('FF2E7D32'), // Dark Green
      boldVal: true,
    );

    final failStyle = baseStyle.copyWith(
      backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFFFEBEE'), // Pale Red
      fontColorHexVal: excel_package.ExcelColor.fromHexString('FFC62828'), // Dark Red
      boldVal: true,
    );

    final nameStyle = baseStyle.copyWith(
      horizontalAlignVal: excel_package.HorizontalAlign.Left,
    );

    // --- 4. BUILD REPORT CONTENT ---

    List<String> columns = ['No', 'Student Name', 'Mark (%)', 'Status', 'Start Time', 'Finish Time', 'Duration (Min)', 'Flags', 'Attempts'];
    int colCount = columns.length;

    // -- Merged Title Header --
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

    sheet.setRowHeight(2, 10.0); // Spacer

    // -- Table Headers --
    int headerRowIndex = 3;
    sheet.setRowHeight(headerRowIndex, 25.0);

    for (var i = 0; i < columns.length; i++) {
      _setCell(sheet, i, headerRowIndex, columns[i], headerStyle);
    }

    // -- Data Rows --
    int studentCount = 1;
    int currentRowIndex = headerRowIndex + 1;

    for (UserModel student in controller.listStudent) {
      List<QuizResultModel> quizResults = controller.listResults.where((element) => element.userId == student.id).toList();
      quizResults.sort((a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()));

      // Default row height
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
          sheet.setRowHeight(currentRowIndex, 22.0); // Ensure height is set for every row loop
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

    // --- 5. COLUMN WIDTHS ---
    // Specific small width for 'No' column (Index 0)
    sheet.setColumnWidth(0, 8.0);

    // Wider width for 'Student Name' (Index 1)
    sheet.setColumnWidth(1, 35.0);

    // Auto-fit the rest roughly, then override specific ones for consistency
    for (var i = 2; i < columns.length; i++) {
      sheet.setColumnAutoFit(i);
    }

    // Consistent widths for time/date columns for cleaner look
    sheet.setColumnWidth(4, 18.0); // Start Time
    sheet.setColumnWidth(5, 18.0); // Finish Time

    // --- 6. SAVE ---
    String fileName = '${DateTime.now().millisecondsSinceEpoch}_${classroom?.name}_${quiz?.title}';
    var fileBytes = excel.save();

    if (fileBytes == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('excel_encoding_failed').toSentenceCase());
      }
      setState(() => isExporting = false);
      return;
    }

    Uint8List uint8list = Uint8List.fromList(fileBytes);

    if (kIsWeb) {
      await FileSaver.instance.saveFile(
        name: fileName,
        bytes: uint8list,
        fileExtension: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );
    } else {
      await FileSaver.instance.saveAs(
        name: fileName,
        bytes: uint8list,
        fileExtension: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );
    }

    setState(() => isExporting = false);
  }

  // Helper (Unchanged)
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
    return Obx(() {
      final isDesktop = ResponsiveBuilder.isDesktop(context);
      final padding = EdgeInsets.symmetric(
        horizontal: isDesktop ? desktopPadding : mobilePadding,
        vertical: 24,
      );

      return Scaffold(
        backgroundColor: Theme.of(context).canvasColor,
        appBar: AppBar(
          title: Text(
            AppHelper.translate('quiz_result').toTitleCase(),
            style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).textTheme.bodyLarge?.color),
          ),
          backgroundColor: Theme.of(context).cardColor,
          elevation: 0.5,
          centerTitle: false,
          iconTheme: IconThemeData(color: Theme.of(context).textTheme.bodyLarge?.color),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: isExporting
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : OutlinedButton.icon(
                      onPressed: exportToExcel,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.green.shade600),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                      icon: Icon(Remix.file_excel_2_fill, color: Colors.green.shade600, size: 18),
                      label: Text(
                        AppHelper.translate('export_to_excel'),
                        style: TextStyle(color: Colors.green.shade600, fontWeight: FontWeight.bold),
                      ),
                    ),
            ),
          ],
        ),
        body: controller.firstLoading.value
            ? const Center(child: LoadingAnimationWidget())
            : SingleChildScrollView(
                child: Padding(
                  padding: padding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Summary Section
                      if (controller.listStudent.isNotEmpty) ...[
                        _buildSummaryCard(context),
                        const SizedBox(height: 24),
                      ],

                      // Main Table Card
                      Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(20.0),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                                        child: Icon(Remix.group_line, color: Theme.of(context).primaryColor, size: 20),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        "Student Progress",
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    "Total: ${controller.listStudent.length} students",
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                                  ),
                                ],
                              ),
                            ),
                            Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor),
                            _buildModernTable(context),
                          ],
                        ),
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
      );
    });
  }

  Widget _buildSummaryCard(BuildContext context) {
    // --- STATISTICS LOGIC: UNIQUE STUDENTS & BEST ATTEMPT ---
    final totalStudents = controller.listStudent.length;

    int submittedCount = 0;
    int unattemptedCount = 0;
    int passedCount = 0;
    double totalBestMarks = 0;

    for (var student in controller.listStudent) {
      // Find results for this student
      List<QuizResultModel> studentResults = controller.listResults.where((r) => r.userId == student.id).toList();

      if (studentResults.isEmpty) {
        unattemptedCount++;
      } else {
        submittedCount++;
        // Find best attempt (Max Score)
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

    // Responsive layout for stats
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Theme.of(context).primaryColor, Theme.of(context).primaryColor.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Adjust layout based on width
          if (constraints.maxWidth < 600) {
            // Mobile: Stacked or Scrollable Row
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildStatItem("Submitted", "$submittedCount / $totalStudents", Remix.file_list_3_line),
                  const SizedBox(width: 30),
                  _buildStatItem("Unattempted", unattemptedCount.toString(), Remix.prohibited_line),
                  const SizedBox(width: 30),
                  _buildStatItem("Passed", passedCount.toString(), Remix.check_double_line),
                  const SizedBox(width: 30),
                  _buildStatItem("Avg Mark (Best)", avgMark, Remix.percent_line),
                ],
              ),
            );
          } else {
            // Desktop: Spaced Evenly
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem("Submitted", "$submittedCount / $totalStudents", Remix.file_list_3_line),
                Container(width: 1, height: 40, color: Colors.white24),
                _buildStatItem("Unattempted", unattemptedCount.toString(), Remix.prohibited_line),
                Container(width: 1, height: 40, color: Colors.white24),
                _buildStatItem("Passed", passedCount.toString(), Remix.check_double_line),
                Container(width: 1, height: 40, color: Colors.white24),
                _buildStatItem("Avg Mark (Best)", avgMark, Remix.percent_line),
              ],
            );
          }
        },
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white70, size: 16),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  // --- Table Construction ---

  Widget _buildModernTable(BuildContext context) {
    if (controller.listStudent.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(40.0),
        child: Center(
          child: Column(
            children: [
              Icon(Remix.inbox_line, size: 48, color: Colors.grey.shade300),
              const SizedBox(height: 16),
              Text(
                AppHelper.translate('no_student_available').toTitleCase(),
                style: TextStyle(color: Colors.grey.shade500),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxWidth = constraints.maxWidth;
        // Check if we have enough space to expand (Desktop mode)
        final bool isWide = maxWidth > 1000;

        // Define column widths based on available space
        final Map<int, TableColumnWidth> columnWidths = {
          0: const FixedColumnWidth(60), // No
          1: isWide ? const FlexColumnWidth(1) : const FixedColumnWidth(220), // Student Name (Flex on Desktop)
          2: const FixedColumnWidth(100), // Mark
          3: const FixedColumnWidth(140), // Status
          4: const FixedColumnWidth(150), // Start
          5: const FixedColumnWidth(150), // Finish
          6: const FixedColumnWidth(120), // Time Spent
          7: const FixedColumnWidth(100), // Suspicious
          8: const FixedColumnWidth(100), // Attempts
          9: const FixedColumnWidth(80), // Actions
        };

        // If wide, we build the table directly so it stretches.
        // If narrow, we wrap in ScrollView.
        Widget tableContent = Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: columnWidths,
          children: [
            // Header Row
            TableRow(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
                color: Theme.of(context).cardColor,
              ),
              children: [
                _th("No", alignCenter: true),
                _thSortable("Student", ResultSortBy.numberOfAttempts),
                _thSortable("Mark (%)", ResultSortBy.totalMark),
                _thSortable("Status", ResultSortBy.passingStatus),
                _thSortable("Start Time", ResultSortBy.startDate),
                _thSortable("Finish Time", ResultSortBy.finishDate),
                _thSortable("Time Spent", ResultSortBy.timeSpent),
                _thSortable("Suspicious", ResultSortBy.suspiciousAttempt),
                _thSortable("Attempts", ResultSortBy.numberOfAttempts),
                _th("Actions", alignCenter: true),
              ],
            ),

            // Data Rows
            ..._generateTableRows(context),
          ],
        );

        if (isWide) {
          return tableContent; // Returns purely the table, which will stretch in the Column
        } else {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 1000), // Minimum width for mobile
              child: tableContent,
            ),
          );
        }
      },
    );
  }

  List<TableRow> _generateTableRows(BuildContext context) {
    List<TableRow> rows = [];
    int studentIndex = 1;

    for (var student in controller.listStudent) {
      // Get results for this student
      List<QuizResultModel> studentResults = controller.listResults.where((r) => r.userId == student.id).toList();

      // Sort: Newest first
      studentResults.sort((a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()));

      if (studentResults.isEmpty) {
        // Unattempted Student Row
        rows.add(
          TableRow(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
            ),
            children: [
              _tdText(studentIndex.toString(), isMuted: true, alignCenter: true),
              _tdStudent(student),
              _tdText("-", alignCenter: true, isMuted: true),
              _tdUnattemptedStatus(),
              _tdText("-", isMuted: true),
              _tdText("-", isMuted: true),
              _tdText("-", isMuted: true),
              _tdText("-", alignCenter: true, isMuted: true),
              _tdText("0", alignCenter: true, isMuted: true),
              const SizedBox(),
            ],
          ),
        );
      } else {
        // Multiple Attempts Rows
        for (int i = 0; i < studentResults.length; i++) {
          final result = studentResults[i];
          final isFirst = i == 0;

          rows.add(
            TableRow(
              decoration: BoxDecoration(
                color: isFirst ? Colors.transparent : Theme.of(context).dividerColor.withOpacity(0.05), // Subtle tint for history
                border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
              ),
              children: [
                // No (Only show on first row)
                isFirst ? _tdText(studentIndex.toString(), isMuted: true, alignCenter: true) : const SizedBox(),

                // Student (Only show on first row)
                isFirst ? _tdStudent(student) : const SizedBox(),

                // Mark
                _tdMark(result.markPercentage),

                // Status
                _tdStatus(result),

                // Start Time
                _tdText(AppHelper.dateFormat(timestamp: result.startAt, format: 'dd/MM/yy HH:mm')),

                // Finish Time
                _tdText(result.finishAt != null ? AppHelper.dateFormat(timestamp: result.finishAt, format: 'dd/MM/yy HH:mm') : '-'),

                // Time Spent
                _tdText(result.timeSpent != null ? '${(result.timeSpent! / 60).toStringAsFixed(0)}m' : '-'),

                // Suspicious
                _tdText((result.suspiciousAttempted ?? 0).toString(), alignCenter: true),

                // Attempts Count (Only on first row for total count)
                isFirst ? _tdText(studentResults.length.toString(), alignCenter: true, isBold: true) : const SizedBox(),

                // Actions
                _tdActions(result, student),
              ],
            ),
          );
        }
      }
      studentIndex++;
    }
    return rows;
  }

  // --- Helper Widgets for Table Cells ---

  Widget _th(String text, {bool alignCenter = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
      child: Text(
        text.toUpperCase(),
        textAlign: alignCenter ? TextAlign.center : TextAlign.left,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.grey.shade500,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _thSortable(String text, ResultSortBy sortKey) {
    return InkWell(
      onTap: () => controller.toggleSort(sortKey),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: controller.sortBy.value == sortKey ? Theme.of(context).primaryColor : Colors.grey.shade500,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(width: 4),
            if (controller.sortBy.value == sortKey)
              Icon(
                controller.sortAscending.value ? Remix.arrow_up_s_fill : Remix.arrow_down_s_fill,
                size: 14,
                color: Theme.of(context).primaryColor,
              )
            else
              Icon(Remix.arrow_up_down_fill, size: 12, color: Colors.grey.shade300),
          ],
        ),
      ),
    );
  }

  Widget _tdText(String text, {bool alignCenter = false, bool isBold = false, bool isMuted = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Text(
        text,
        textAlign: alignCenter ? TextAlign.center : TextAlign.left,
        style: TextStyle(
          fontSize: 13,
          fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          color: isMuted ? Colors.grey.shade400 : Theme.of(context).textTheme.bodyMedium?.color,
        ),
      ),
    );
  }

  Widget _tdStudent(UserModel student) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Row(
        children: [
          ImageWidget(
            imageUrl: student.image,
            width: 32,
            height: 32,
            borderRadius: 32,
            initialFontSize: 12,
            initial: AppHelper.getInitials(student.name),
            bgColor: AppHelper.getBgImageColor(student.id),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              student.name ?? 'Unknown',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tdMark(double? mark) {
    final m = mark ?? 0;
    Color color = Colors.grey;
    if (m >= 80)
      color = Colors.green;
    else if (m >= 60)
      color = Colors.blue;
    else if (m >= 40)
      color = Colors.orange;
    else
      color = Colors.red;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Text(
        m.toStringAsFixed(1),
        style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 13),
      ),
    );
  }

  Widget _tdUnattemptedStatus() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.grey.withOpacity(0.1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.grey.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Remix.prohibited_line, size: 12, color: Colors.grey),
            const SizedBox(width: 4),
            Text(
              "Unattempted",
              style: TextStyle(color: Colors.grey.shade600, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tdStatus(QuizResultModel result) {
    String text = "Pending";
    Color color = Colors.grey;
    IconData icon = Remix.time_line;

    if (result.status == QuizResultStatus.progress) {
      text = "In Progress";
      color = Colors.blue;
      icon = Remix.loader_4_line;
    } else if (result.status == QuizResultStatus.finish) {
      if (!(result.isValidated ?? false)) {
        text = "Validate";
        color = Colors.orange;
        icon = Remix.shield_check_line;
      } else if (result.passingStatus == QuizResultPassingStatus.passed) {
        text = "Passed";
        color = Colors.green;
        icon = Remix.check_line;
      } else {
        text = "Failed";
        color = Colors.red;
        icon = Remix.close_line;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              text,
              style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tdActions(QuizResultModel result, UserModel student) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Center(
        child: PopupMenuButton<String>(
          icon: Icon(Remix.more_2_fill, size: 18, color: Colors.grey.shade500),
          color: Theme.of(context).cardColor,
          elevation: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          onSelected: (value) => _handleAction(value, result, student),
          itemBuilder: (context) => [
            if (result.status == QuizResultStatus.finish && !(result.isValidated ?? false)) _buildPopupItem('validate', 'Validate', Remix.check_double_line, Colors.orange),
            _buildPopupItem('details', 'Details', Remix.file_list_2_line, null),
            _buildPopupItem('statistic', 'Statistic', Remix.bar_chart_line, null),
            PopupMenuDivider(color: Theme.of(context).dividerColor),
            _buildPopupItem('reset', 'Reset Attempt', Remix.refresh_line, Colors.red),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _buildPopupItem(String value, String label, IconData icon, Color? color) {
    final c = color ?? Theme.of(context).textTheme.bodyMedium?.color;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: c),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(color: c, fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  // --- Handlers ---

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

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 400),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header Score
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (isPassed ? Colors.green : Colors.red).withOpacity(0.1),
            ),
            child: Text(
              score.toStringAsFixed(0),
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: isPassed ? Colors.green : Colors.red,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isPassed ? "Passed" : "Failed",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isPassed ? Colors.green : Colors.red),
          ),
          const SizedBox(height: 24),
          Divider(color: Theme.of(context).dividerColor),
          const SizedBox(height: 16),

          _buildInfoRow("Total Mark", "${(result.totalMark ?? 0).toStringAsFixed(1)} / ${(result.maxMark ?? 0).toStringAsFixed(1)}"),
          _buildInfoRow("Time Spent", AppHelper.formatCountDown(result.timeSpent ?? 0)),
          _buildInfoRow("Start Time", AppHelper.dateFormat(timestamp: result.startAt, format: 'dd MMM yyyy, HH:mm')),
          if (result.finishAt != null) _buildInfoRow("Finish Time", AppHelper.dateFormat(timestamp: result.finishAt, format: 'dd MMM yyyy, HH:mm')),
          _buildInfoRow("Questions", "${result.answers?.length ?? 0} answered"),
          _buildInfoRow("Suspicious", "${result.suspiciousAttempted ?? 0} flags"),

          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                backgroundColor: Theme.of(context).primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text("Close", style: TextStyle(color: Colors.white)),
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
          Text(label, style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }
}
