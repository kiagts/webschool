import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:skulhub/utils/helpers/app_helper.dart';

// ==========================================
// CLASS PAYLOAD UNTUK ISOLATE
// ==========================================
class ReportIsolatePayload {
  final String schoolName;
  final String eventTitle;
  final String timestamp;
  final List<ExamReportPayload> exams;

  ReportIsolatePayload({
    required this.schoolName,
    required this.eventTitle,
    required this.timestamp,
    required this.exams,
  });
}

class ExamReportPayload {
  final String title;
  final List<ClassReportPayload> classes;

  ExamReportPayload({required this.title, required this.classes});
}

class ClassReportPayload {
  final String className;
  final List<List<String>> rows;

  ClassReportPayload({required this.className, required this.rows});
}

// ==========================================
// FUNGSI TOP-LEVEL ISOLATE
// ==========================================
Future<Uint8List> buildPdfInIsolate(ReportIsolatePayload data) async {
  final doc = pw.Document();

  for (var exam in data.exams) {
    for (var classroom in exam.classes) {
      if (classroom.rows.isEmpty) continue;

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4, // Kertas A4 Portrait
          margin: const pw.EdgeInsets.all(24),
          header: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Text(AppHelper.translate("online_exam_report"), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                ),
                pw.SizedBox(height: 4),
                pw.Center(
                  child: pw.Text(
                    AppHelper.translate("event_school_name", args: [data.eventTitle.toString(), data.schoolName.toUpperCase().toString()]),
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.SizedBox(height: 16),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          AppHelper.translate("subject_name", args: [exam.title.toString()]),
                          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                        ),
                        pw.Text(
                          AppHelper.translate("class_name_format", args: [classroom.className.toString()]),
                          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                        ),
                      ],
                    ),
                    pw.Text(
                      AppHelper.translate("printed_on", args: [data.timestamp.toString()]),
                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                    ),
                  ],
                ),
                pw.SizedBox(height: 12),
              ],
            );
          },
          footer: (pw.Context context) {
            return pw.Container(
              alignment: pw.Alignment.centerRight,
              margin: const pw.EdgeInsets.only(top: 10),
              child: pw.Text(
                AppHelper.translate("page_of_page", args: [context.pageNumber.toString(), context.pagesCount.toString()]),
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey),
              ),
            );
          },
          build: (pw.Context context) {
            return [
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.white),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.indigo900),
                cellStyle: const pw.TextStyle(fontSize: 8),
                cellAlignment: pw.Alignment.center,
                headerAlignment: pw.Alignment.center,
                // Penyesuaian FlexColumn agar fit di kertas Portrait
                columnWidths: {
                  0: const pw.FixedColumnWidth(20), // No
                  1: const pw.FlexColumnWidth(3.0), // Nama
                  2: const pw.FlexColumnWidth(1.3), // Status
                  3: const pw.FlexColumnWidth(1.2), // Pelanggaran
                  4: const pw.FlexColumnWidth(1.2), // Terjawab
                  5: const pw.FlexColumnWidth(1.0), // Nilai
                  6: const pw.FlexColumnWidth(1.0), // Mulai
                  7: const pw.FlexColumnWidth(1.0), // Selesai
                  8: const pw.FlexColumnWidth(1.0), // Durasi
                },
                headers: ['No', 'Nama Siswa', 'Status', 'Pelanggaran', 'Terjawab', 'Nilai', 'Mulai', 'Selesai', 'Durasi'],
                data: classroom.rows,
              ),
            ];
          },
        ),
      );
    }
  }

  return doc.save();
}
