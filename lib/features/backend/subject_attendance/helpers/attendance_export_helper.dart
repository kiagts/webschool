import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/subject_attendance_admin_view_controller.dart';

class AttendanceExportHelper {
  static Future<void> exportToExcel({
    required BuildContext context,
    required SubjectAttendanceAdminViewController controller,
    required String classroomName,
    required Function(bool) onExportingStateChanged,
  }) async {
    if (controller.listData.isEmpty) {
      AppSnackbar.error(context, "No data to export");
      return;
    }

    onExportingStateChanged(true);

    try {
      final excel = excel_package.Excel.createExcel();
      final String defaultSheet = excel.getDefaultSheet()!;
      excel.rename(defaultSheet, 'Attendance');
      final excel_package.Sheet sheet = excel['Attendance'];

      // --- Styles ---
      final softBorder = excel_package.Border(
        borderStyle: excel_package.BorderStyle.Thin,
        borderColorHex: excel_package.ExcelColor.fromHexString("#D3D3D3"),
      );

      final headerBorder = excel_package.Border(
        borderStyle: excel_package.BorderStyle.Thin,
        borderColorHex: excel_package.ExcelColor.fromHexString("#A9A9A9"),
      );

      final metaStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        fontSize: 12,
        verticalAlign: excel_package.VerticalAlign.Center,
      );

      final titleStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        fontSize: 18,
        bold: true,
        verticalAlign: excel_package.VerticalAlign.Center,
      );

      final tableHeaderStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.fromHexString("#E0E0E0"),
        topBorder: headerBorder,
        bottomBorder: headerBorder,
        leftBorder: headerBorder,
        rightBorder: headerBorder,
      );

      final dataStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        topBorder: softBorder,
        bottomBorder: softBorder,
        leftBorder: softBorder,
        rightBorder: softBorder,
      );

      // --- Metadata ---
      String subjectName = controller.selectedSubject.value?.name ?? 'Unknown Subject';
      String generatedTime = DateTime.now().toString().split('.')[0];

      var titleCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0));
      titleCell.value = excel_package.TextCellValue("Attendance Record");
      titleCell.cellStyle = titleStyle;
      sheet.setRowHeight(0, 30.0);

      var classCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1));
      classCell.value = excel_package.TextCellValue("Class: $classroomName");
      classCell.cellStyle = metaStyle;

      var subjectCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2));
      subjectCell.value = excel_package.TextCellValue("Subject: $subjectName");
      subjectCell.cellStyle = metaStyle;

      var timeCell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 3));
      timeCell.value = excel_package.TextCellValue("Generated at: $generatedTime");
      timeCell.cellStyle = metaStyle;

      // --- Headers ---
      int headerRowIndex = 5;
      List<String> headers = [AppHelper.translate('no').toTitleCase(), AppHelper.translate('name').toTitleCase()];

      for (var attendance in controller.listData) {
        String dateStr = AppHelper.dateFormat(timestamp: attendance.dateTime ?? Timestamp.now(), format: 'd MMM');
        headers.add('$dateStr\n(${controller.formatSlots(attendance, context)})');
      }

      headers.addAll(['Total P', 'Total A', 'Total Pe', 'Total S']);

      sheet.setRowHeight(headerRowIndex, 35.0);
      for (var i = 0; i < headers.length; i++) {
        var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: headerRowIndex));
        cell.value = excel_package.TextCellValue(headers[i]);
        cell.cellStyle = tableHeaderStyle;
      }

      // --- Data Rows ---
      int rowIndex = headerRowIndex + 1;

      for (int i = 0; i < controller.listStudent.length; i++) {
        UserModel student = controller.listStudent[i];
        sheet.setRowHeight(rowIndex, 25.0);

        int countP = 0, countA = 0, countPe = 0, countS = 0;

        // No
        var cellNo = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex));
        cellNo.value = excel_package.TextCellValue((i + 1).toString());
        cellNo.cellStyle = dataStyle;

        // Name
        var cellName = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex));
        cellName.value = excel_package.TextCellValue(student.name ?? '');
        cellName.cellStyle = dataStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left);

        // Sessions
        int colIndex = 2;
        for (var att in controller.listData) {
          String rawStatus = att.attendanceData?[student.id]?['status'] ?? '';
          String shortStatus = '-';

          switch (rawStatus) {
            case 'present':
              shortStatus = 'P';
              countP++;
              break;
            case 'absent':
              shortStatus = 'A';
              countA++;
              break;
            case 'permission':
              shortStatus = 'Pe';
              countPe++;
              break;
            case 'sick':
              shortStatus = 'S';
              countS++;
              break;
            default:
              shortStatus = '-';
          }

          var cellStatus = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex));
          cellStatus.value = excel_package.TextCellValue(shortStatus);
          cellStatus.cellStyle = dataStyle;
          colIndex++;
        }

        // Totals
        var totals = [countP, countA, countPe, countS];
        for (int t = 0; t < totals.length; t++) {
          var cellTot = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex + t, rowIndex: rowIndex));
          cellTot.value = excel_package.IntCellValue(totals[t]);
          cellTot.cellStyle = dataStyle;
        }

        rowIndex++;
      }

      // --- Save ---
      final fileBytes = excel.save();
      if (fileBytes != null) {
        String fileName = 'Attendance_${controller.selectedSubject.value?.name ?? "Export"}_${DateTime.now().millisecondsSinceEpoch}';
        Uint8List uint8list = Uint8List.fromList(fileBytes);

        if (kIsWeb) {
          await FileSaver.instance.saveFile(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        } else {
          await FileSaver.instance.saveAs(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        }
        AppSnackbar.success(context, AppHelper.translate('file_exported_successfully'));
      }
    } catch (e) {
      debugPrint("Export Error: $e");
      AppSnackbar.error(context, AppHelper.translate('failed_to_export_excel'));
    } finally {
      onExportingStateChanged(false);
    }
  }
}
