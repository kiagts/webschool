import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

// --- IMPORT UNTUK PRINT & PDF ---
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// --- IMPORT UNTUK EXCEL ---
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
// -----------------------------------------

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../models/online_exam/exam_result_model.dart';

enum ExamStatus { active, upcoming, completed }

class OnlineExamEventDetailController extends GetxController {
  final BuildContext context;
  final String eventId;

  OnlineExamEventDetailController({required this.context, required this.eventId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final isLoading = RxBool(true);
  final isPrinting = RxBool(false);
  final isExporting = RxBool(false);

  // Data State
  final Rxn<ExamEventModel> event = Rxn<ExamEventModel>();
  final _allExams = <OnlineExamModel>[];

  // Tab Lists
  final activeExams = RxList<OnlineExamModel>([]);
  final upcomingExams = RxList<OnlineExamModel>([]);
  final completedExams = RxList<OnlineExamModel>([]);

  // Maps for efficient UI lookups
  final RxMap<String, SubjectModel> subjectsMap = <String, SubjectModel>{}.obs;
  final RxMap<String, ClassroomModel> classroomsMap = <String, ClassroomModel>{}.obs;

  // Filters
  final availableSubjects = RxList<String>(['Semua Mata Pelajaran']);
  final selectedSubjectFilter = RxString('Semua Mata Pelajaran');

  // Student specific
  final RxList<String> studentClassIds = <String>[].obs;

  @override
  void onInit() {
    super.onInit();
    loadData();
  }

  Future<void> loadData() async {
    try {
      isLoading.value = true;

      // 1. Fetch Event
      final eventDoc = await dbRefs.onlineExamEventRef.doc(eventId).get();
      if (!eventDoc.exists) throw Exception("Event not found");
      event.value = ExamEventModel.fromSnapshot(eventDoc);

      // 2. Get User
      final currentUser = userController.userData.value;
      if (currentUser == null) throw Exception("User not logged in");

      final userId = currentUser.id ?? '';
      final role = currentUser.role ?? '';

      // 3. Base Query (Ambil semua ujian dalam event ini)
      // Karena keterbatasan logika "OR" multi-array pada Firestore (teacherIds ATAU proctorIds ATAU pengawasIds),
      // kita fetch berdasarkan eventId saja, lalu filter secara manual di client-side untuk role Teacher.
      final examsSnapshot = await dbRefs.onlineExamRef.where('examEventId', isEqualTo: eventId).get();
      List<OnlineExamModel> fetchedExams = examsSnapshot.docs.map((doc) => OnlineExamModel.fromFirestore(doc)).toList();

      // 4. Client-Side Filters
      if (role == 'student') {
        final classrooms = await AcademyService.getStudentClassroom(userId);
        studentClassIds.assignAll(classrooms.map((c) => c.id ?? '').toList());

        if (studentClassIds.isEmpty) {
          _allExams.assignAll([]);
          applyFilters();
          isLoading.value = false;
          return;
        }

        // Filter ujian yang di-assign ke kelas si murid
        fetchedExams = fetchedExams.where((exam) {
          return exam.assignedClassIds.any((id) => studentClassIds.contains(id));
        }).toList();
      } else if (role == 'teacher') {
        // Teacher bisa melihat ujian jika ID-nya ada di teacherIds, proctorIds, ATAU pengawasIds
        fetchedExams = fetchedExams.where((exam) {
          bool isGlobalRole = exam.teacherIds.contains(userId) || exam.proctorIds.contains(userId) || exam.pengawasIds.contains(userId);

          if (isGlobalRole) return true;

          // Cek spesifik role per kelas
          bool isClassRole = false;
          for (var classId in exam.assignedClassIds) {
            bool inTeacher = exam.classTeachers[classId]?.contains(userId) ?? false;
            bool inProctor = exam.classProctors[classId]?.contains(userId) ?? false;
            bool inPengawas = exam.classPengawas[classId]?.contains(userId) ?? false;

            if (inTeacher || inProctor || inPengawas) {
              isClassRole = true;
              break;
            }
          }
          return isClassRole;
        }).toList();
      }

      _allExams.assignAll(fetchedExams);

      // Fetch UI Models
      await _fetchModels(fetchedExams);

      // Setup Subject Filter
      final uniqueSubjects = fetchedExams.map((e) => getSubjectName(e.subjectId)).toSet().toList();
      availableSubjects.assignAll(['Semua Mata Pelajaran', ...uniqueSubjects]);

      applyFilters();
    } catch (e) {
      debugPrint("Error loading exams: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // ==========================================
  // UI HELPERS (Jadwal & Teks)
  // ==========================================

  String getExamTimeRangeText(OnlineExamModel exam) {
    final relevantClasses = getRelevantClassIds(exam);
    if (relevantClasses.isEmpty || exam.classSchedules.isEmpty) return AppHelper.translate("not_set");

    DateTime? earliestStart;
    DateTime? latestEnd;

    for (var classId in relevantClasses) {
      final schedule = exam.classSchedules[classId];
      if (schedule != null) {
        if (earliestStart == null || schedule.start.isBefore(earliestStart)) earliestStart = schedule.start;
        if (latestEnd == null || schedule.end.isAfter(latestEnd)) latestEnd = schedule.end;
      }
    }

    if (earliestStart != null && latestEnd != null) {
      return "${DateFormat('HH:mm').format(earliestStart)} - ${DateFormat('HH:mm').format(latestEnd)}";
    }

    return "Waktu tidak valid";
  }

  String getExamDateText(OnlineExamModel exam) {
    final relevantClasses = getRelevantClassIds(exam);
    if (relevantClasses.isEmpty || exam.classSchedules.isEmpty) return "-";

    DateTime? earliestStart;
    DateTime? latestEnd;

    for (var classId in relevantClasses) {
      final schedule = exam.classSchedules[classId];
      if (schedule != null) {
        if (earliestStart == null || schedule.start.isBefore(earliestStart)) earliestStart = schedule.start;
        if (latestEnd == null || schedule.end.isAfter(latestEnd)) latestEnd = schedule.end;
      }
    }

    if (earliestStart != null) {
      if (latestEnd != null && earliestStart.day != latestEnd.day) {
        return "${DateFormat('dd MMM').format(earliestStart)} - ${DateFormat('dd MMM').format(latestEnd)}";
      }
      return DateFormat('dd MMM yyyy').format(earliestStart);
    }
    return "-";
  }

  // ==========================================
  // PRINT EXAM CARDS LOGIC (DYNAMIC TEMPLATE)
  // ==========================================

  Future<List<UserModel>> getStudentsForClass(String classId) async {
    try {
      List<UserModel> students = await UserService.getStudentByClass(classId);
      students.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      return students;
    } catch (e) {
      debugPrint("Error fetching students for class $classId: $e");
      return [];
    }
  }

  Future<void> saveTemplateAndPrint(
    BuildContext context, {
    String? classId,
    required PdfPageFormat pageFormat,
    required Map<String, dynamic> templateData,
  }) async {
    if (isPrinting.value) return;
    isPrinting.value = true;

    try {
      await dbRefs.onlineExamEventRef.doc(eventId).update({
        'cardTemplate': templateData,
      });
      event.value = event.value?.copyWith(cardTemplate: templateData);
      await _generatePdf(context, classId, pageFormat, templateData);
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal menyimpan template atau mencetak: $e');
      isPrinting.value = false;
    }
  }

  Future<void> _generatePdf(
    BuildContext context,
    String? classId,
    PdfPageFormat pageFormat,
    Map<String, dynamic> templateData,
  ) async {
    try {
      String schoolName = "NAMA INSTITUSI / SEKOLAH";
      pw.ImageProvider? schoolLogoProvider;

      try {
        final settingDoc = await dbRefs.settingRef.get();
        if (settingDoc.exists) {
          final settings = InstitutionSettingModel.fromFirestore(settingDoc);
          schoolName = settings.name ?? schoolName;

          if (settings.logo != null && settings.logo!.isNotEmpty) {
            schoolLogoProvider = await networkImage(settings.logo!);
          }
        }
      } catch (e) {
        debugPrint("Failed to fetch school setting: $e");
      }

      final doc = pw.Document();
      final eventName = event.value?.title ?? 'Online Exam';

      List<ClassroomModel> targetClasses = [];
      if (classId == null || classId == 'all') {
        targetClasses = classroomsMap.values.toList();
      } else {
        if (classroomsMap.containsKey(classId)) {
          targetClasses.add(classroomsMap[classId]!);
        }
      }

      targetClasses.sort((a, b) => (a.code ?? '').toString().compareTo((b.code ?? '').toString()));

      List<pw.Widget> allCards = [];

      for (var classroom in targetClasses) {
        final students = await getStudentsForClass(classroom.id ?? '');
        for (var student in students) {
          pw.ImageProvider? avatarImage;
          if (student.image != null && student.image!.isNotEmpty) {
            try {
              avatarImage = await networkImage(student.image!);
            } catch (e) {
              debugPrint("Gagal load foto: $e");
            }
          }

          allCards.add(
            _buildExamCardPdf(
              student: student,
              className: classroom.name ?? 'Unknown Class',
              schoolName: schoolName,
              schoolLogoProvider: schoolLogoProvider,
              avatarImage: avatarImage,
              templateData: templateData,
            ),
          );
        }
      }

      if (allCards.isEmpty) {
        if (context.mounted) AppSnackbar.error(context, 'Tidak ada siswa yang ditemukan untuk dicetak.');
        isPrinting.value = false;
        return;
      }

      const int cardsPerPage = 8;
      for (var i = 0; i < allCards.length; i += cardsPerPage) {
        final chunk = allCards.skip(i).take(cardsPerPage).toList();
        doc.addPage(
          pw.Page(
            pageFormat: pageFormat,
            margin: const pw.EdgeInsets.all(16),
            build: (pw.Context context) {
              return pw.Wrap(spacing: 12, runSpacing: 12, children: chunk);
            },
          ),
        );
      }

      await Printing.layoutPdf(
        format: pageFormat,
        onLayout: (PdfPageFormat format) async => doc.save(),
        name: 'Kartu_Ujian_${eventName.replaceAll(' ', '_')}',
      );
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal membuat PDF: $e');
    } finally {
      isPrinting.value = false;
    }
  }

  pw.Widget _buildExamCardPdf({
    required UserModel student,
    required String className,
    required String schoolName,
    required pw.ImageProvider? schoolLogoProvider,
    required pw.ImageProvider? avatarImage,
    required Map<String, dynamic> templateData,
  }) {
    String ttl = "-";

    if (student.birthdate != null) {
      String date = DateFormat('dd MMMM yyyy').format(student.birthdate!.toDate());
      ttl = date;
    }

    return pw.Container(
      width: 260,
      height: 190,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 1.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: const pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(color: PdfColors.black, width: 1.5)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.start,
              children: [
                pw.Container(
                  width: 35,
                  height: 35,
                  alignment: pw.Alignment.center,
                  child: schoolLogoProvider != null ? pw.Image(schoolLogoProvider, fit: pw.BoxFit.contain) : pw.Text(AppHelper.translate("logo_label"), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey)),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        (templateData['title'] ?? '').toUpperCase(),
                        style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, letterSpacing: 0.5),
                        textAlign: pw.TextAlign.center,
                      ),
                      pw.Text(
                        (templateData['subtitle'] ?? '').toUpperCase(),
                        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                        textAlign: pw.TextAlign.center,
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        schoolName.toUpperCase(),
                        style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                        textAlign: pw.TextAlign.center,
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.all(8),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _buildDataRow("No. Peserta", student.regId ?? student.regId ?? '-'),
                  pw.SizedBox(height: 3),
                  _buildDataRow("Nama", student.name ?? '-'),
                  pw.SizedBox(height: 3),
                  _buildDataRow("TTL", ttl),
                  pw.SizedBox(height: 3),
                  _buildDataRow("Ruang", className),
                  pw.Spacer(),
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Container(
                        width: 45,
                        height: 60,
                        margin: const pw.EdgeInsets.only(left: 4, bottom: 2),
                        decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.black, width: 1)),
                        alignment: pw.Alignment.center,
                        child: avatarImage != null
                            ? pw.Image(avatarImage, fit: pw.BoxFit.cover)
                            : pw.Text(
                                '3 x 4\nFOTO',
                                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
                                textAlign: pw.TextAlign.center,
                              ),
                      ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          pw.Text(templateData['issuePlaceDate'] ?? '', style: const pw.TextStyle(fontSize: 8)),
                          pw.Text(templateData['signerRole'] ?? '', style: const pw.TextStyle(fontSize: 8)),
                          pw.SizedBox(height: 25),
                          pw.Text(
                            templateData['signerName'] ?? '',
                            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline),
                          ),
                          pw.Text(templateData['signerNip'] ?? '', style: const pw.TextStyle(fontSize: 8)),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildDataRow(String label, String value) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          width: 50,
          child: pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
        ),
        pw.Text(' : ', style: const pw.TextStyle(fontSize: 8)),
        pw.Expanded(
          child: pw.Text(
            value,
            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
            maxLines: 1,
            overflow: pw.TextOverflow.clip,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // EXPORT SEMUA NILAI EVENT KE EXCEL
  // ==========================================

  void _setCell(excel_package.Sheet sheet, int colIndex, int rowIndex, dynamic value, excel_package.CellStyle style) {
    var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex));
    if (value is String) {
      cell.value = excel_package.TextCellValue(value);
    } else if (value is int) {
      cell.value = excel_package.IntCellValue(value);
    } else if (value is double) {
      cell.value = excel_package.DoubleCellValue(value);
    }
    cell.cellStyle = style;
  }

  Future<void> exportAllResultsToExcel(BuildContext context) async {
    if (isExporting.value) return;
    isExporting.value = true;

    try {
      final currentEvent = event.value;
      if (currentEvent == null) throw Exception("Event tidak ditemukan");

      if (_allExams.isEmpty) throw Exception("Tidak ada data ujian untuk direkap pada event ini.");

      final excel = excel_package.Excel.createExcel();
      String? defaultSheet = excel.getDefaultSheet();

      final Set<String> allInvolvedClassIds = {};
      for (var exam in _allExams) {
        allInvolvedClassIds.addAll(exam.assignedClassIds);
      }

      if (allInvolvedClassIds.isEmpty) throw Exception("Tidak ada kelas yang terhubung dengan event ini.");

      List<ClassroomModel> sortedClasses = [];
      for (var classId in allInvolvedClassIds) {
        final classroom = classroomsMap[classId];
        if (classroom != null) {
          sortedClasses.add(classroom);
        }
      }

      sortedClasses.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

      for (var classroom in sortedClasses) {
        String classId = classroom.id ?? '';

        String sheetName = classroom.name?.replaceAll(RegExp(r'[\\/?*\[\]:]'), '') ?? 'Kelas';
        if (sheetName.length > 30) sheetName = sheetName.substring(0, 30);

        excel_package.Sheet sheet = excel[sheetName];

        final borderSide = excel_package.Border(
          borderStyle: excel_package.BorderStyle.Thin,
          borderColorHex: excel_package.ExcelColor.fromHexString('FFD6D6D6'),
        );
        final baseStyle = excel_package.CellStyle(
          fontSize: 10,
          fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
          verticalAlign: excel_package.VerticalAlign.Center,
          horizontalAlign: excel_package.HorizontalAlign.Center,
          leftBorder: borderSide,
          rightBorder: borderSide,
          topBorder: borderSide,
          bottomBorder: borderSide,
        );
        final headerStyle = baseStyle.copyWith(
          fontSizeVal: 11,
          boldVal: true,
          fontColorHexVal: excel_package.ExcelColor.white,
          backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FF1A237E'),
        );
        final titleStyle = excel_package.CellStyle(
          fontSize: 14,
          bold: true,
          horizontalAlign: excel_package.HorizontalAlign.Left,
        );

        final missingStyle = baseStyle.copyWith(
          fontColorHexVal: excel_package.ExcelColor.white,
          backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFD32F2F'),
          boldVal: true,
        );

        final students = await getStudentsForClass(classId);
        final classExams = _allExams.where((e) => e.assignedClassIds.contains(classId)).toList();

        classExams.sort((a, b) => a.title.compareTo(b.title));

        final resultsSnap = await dbRefs.examResultsRef.where('classroomId', isEqualTo: classId).get();

        final studentResultsMap = <String, Map<String, dynamic>>{};
        for (var doc in resultsSnap.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final sId = data['studentId'] as String?;
          final eId = data['examId'] as String?;
          if (sId != null && eId != null) {
            studentResultsMap.putIfAbsent(sId, () => {});
            studentResultsMap[sId]![eId] = data;
          }
        }

        sheet.merge(excel_package.CellIndex.indexByString("A1"), excel_package.CellIndex.indexByColumnRow(columnIndex: classExams.length + 2, rowIndex: 0));
        sheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue("REKAP NILAI EVENT: ${(currentEvent.title).toUpperCase()}");
        sheet.cell(excel_package.CellIndex.indexByString("A1")).cellStyle = titleStyle;

        sheet.merge(excel_package.CellIndex.indexByString("A2"), excel_package.CellIndex.indexByColumnRow(columnIndex: classExams.length + 2, rowIndex: 1));
        sheet.cell(excel_package.CellIndex.indexByString("A2")).value = excel_package.TextCellValue("Kelas: ${classroom.name}");
        sheet.cell(excel_package.CellIndex.indexByString("A2")).cellStyle = titleStyle.copyWith(fontSizeVal: 11, boldVal: false);

        sheet.setRowHeight(0, 30);
        sheet.setRowHeight(1, 20);
        sheet.setRowHeight(2, 10);

        List<String> columns = ['No', 'Nama Siswa'];
        for (var exam in classExams) {
          columns.add(exam.title);
        }
        columns.add('RATA-RATA');

        int headerRow = 3;
        sheet.setRowHeight(headerRow, 25);
        for (var i = 0; i < columns.length; i++) {
          _setCell(sheet, i, headerRow, columns[i], headerStyle);
        }

        int currentRow = headerRow + 1;
        int no = 1;
        for (var student in students) {
          _setCell(sheet, 0, currentRow, no, baseStyle);
          _setCell(sheet, 1, currentRow, student.name ?? '-', baseStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left));

          double totalScore = 0;
          int examTaken = 0;

          for (int cIndex = 0; cIndex < classExams.length; cIndex++) {
            final exam = classExams[cIndex];
            final resultData = studentResultsMap[student.id]?.cast<String, dynamic>()[exam.id];

            int colPos = 2 + cIndex;

            if (resultData != null) {
              double score = double.tryParse('${resultData['markPercentage']}') ?? 0.0;
              totalScore += score;
              examTaken++;
              _setCell(sheet, colPos, currentRow, double.parse(score.toStringAsFixed(1)), baseStyle);
            } else {
              _setCell(sheet, colPos, currentRow, "-", missingStyle);
            }
          }

          double avg = examTaken > 0 ? (totalScore / classExams.length) : 0.0;
          _setCell(sheet, classExams.length + 2, currentRow, double.parse(avg.toStringAsFixed(1)), baseStyle.copyWith(boldVal: true));

          currentRow++;
          no++;
        }

        sheet.setColumnWidth(0, 5.0);
        sheet.setColumnWidth(1, 35.0);
        for (var i = 2; i < columns.length; i++) {
          sheet.setColumnWidth(i, 20.0);
        }
      }

      if (defaultSheet != null && excel.sheets.length > 1) {
        excel.delete(defaultSheet);
      }

      String fileName = 'Rekap_Nilai_${currentEvent.title.replaceAll(' ', '_')}';
      var fileBytes = excel.save();
      if (fileBytes != null) {
        if (kIsWeb) {
          await FileSaver.instance.saveFile(name: fileName, bytes: Uint8List.fromList(fileBytes), fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        } else {
          await FileSaver.instance.saveAs(name: fileName, bytes: Uint8List.fromList(fileBytes), fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        }
      }

      AppSnackbar.success(context, "Rekap nilai Event berhasil di-export!");
    } catch (e) {
      AppSnackbar.error(context, "Export Gagal: $e");
    } finally {
      isExporting.value = false;
    }
  }

  // ==========================================
  // PRINT LAPORAN DETAIL KE PDF (SESUAI FORMAT EXCEL)
  // ==========================================
  Future<void> printDetailedReportPdf(BuildContext context) async {
    if (isPrinting.value) return;
    isPrinting.value = true;

    try {
      if (_allExams.isEmpty) throw Exception("Tidak ada data ujian untuk dicetak pada event ini.");

      final currentEvent = event.value;
      if (currentEvent == null) throw Exception("Event tidak ditemukan");

      String schoolName = "NAMA INSTITUSI / SEKOLAH";
      try {
        final settingDoc = await dbRefs.settingRef.get();
        if (settingDoc.exists) {
          final settings = InstitutionSettingModel.fromFirestore(settingDoc);
          schoolName = settings.name ?? schoolName;
        }
      } catch (e) {
        debugPrint("Failed to fetch school setting: $e");
      }

      final doc = pw.Document();
      final timestamp = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());
      bool hasData = false;

      Set<String> uniqueClassIds = {};
      for (var examModel in _allExams) {
        uniqueClassIds.addAll(examModel.assignedClassIds);
      }

      List<ClassroomModel> sortedClasses = [];
      for (var classId in uniqueClassIds) {
        if (classroomsMap.containsKey(classId)) {
          sortedClasses.add(classroomsMap[classId]!);
        }
      }
      sortedClasses.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

      for (var classroom in sortedClasses) {
        final classId = classroom.id ?? '';
        final students = await getStudentsForClass(classId);

        if (students.isEmpty) continue;

        List<OnlineExamModel> classExams = _allExams.where((e) => e.assignedClassIds.contains(classId)).toList();
        classExams.sort((a, b) => (a.title).compareTo(b.title));

        for (var examModel in classExams) {
          final resultsSnap = await dbRefs.examResultsRef.where('examId', isEqualTo: examModel.id).where('classroomId', isEqualTo: classId).get();

          final studentResultsMap = <String, ExamResultModel>{};
          for (var docSnap in resultsSnap.docs) {
            final resultModel = ExamResultModel.fromFirestore(docSnap);
            studentResultsMap[resultModel.studentId] = resultModel;
          }

          hasData = true;

          doc.addPage(
            pw.MultiPage(
              pageFormat: PdfPageFormat.a4,
              margin: const pw.EdgeInsets.fromLTRB(24, 24, 24, 40),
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
                        AppHelper.translate("event_school_name", args: [currentEvent.title.toString(), schoolName.toUpperCase().toString()]),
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
                              AppHelper.translate("class_name_format", args: [classroom.name.toString()]),
                              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                            ),
                            pw.Text(
                              AppHelper.translate("subject_name", args: [examModel.title.toString()]),
                              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                            ),
                          ],
                        ),
                        pw.Text(
                          AppHelper.translate("printed_on", args: [timestamp.toString()]),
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
                  margin: const pw.EdgeInsets.only(top: 16),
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
                    cellPadding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                    headerPadding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                    headerDecoration: const pw.BoxDecoration(color: PdfColors.indigo900),
                    cellStyle: const pw.TextStyle(fontSize: 8),
                    cellAlignment: pw.Alignment.center,
                    headerAlignment: pw.Alignment.center,
                    columnWidths: {
                      0: const pw.FixedColumnWidth(25),
                      1: const pw.FlexColumnWidth(3.0),
                      2: const pw.FlexColumnWidth(1.2),
                      3: const pw.FlexColumnWidth(1.2),
                      4: const pw.FlexColumnWidth(1.2),
                      5: const pw.FlexColumnWidth(1.0),
                      6: const pw.FlexColumnWidth(1.0),
                      7: const pw.FlexColumnWidth(1.0),
                      8: const pw.FlexColumnWidth(1.0),
                    },
                    headers: ['No', 'Nama Siswa', 'Status', 'Pelanggaran', 'Terjawab', 'Nilai', 'Mulai', 'Selesai', 'Durasi'],
                    data: List<List<dynamic>>.generate(students.length, (index) {
                      final student = students[index];
                      final resultData = studentResultsMap[student.id];

                      if (resultData == null) {
                        return [
                          '${index + 1}',
                          student.name ?? '-',
                          pw.Text(AppHelper.translate("not_started_yet"), style: const pw.TextStyle(fontSize: 5), textAlign: pw.TextAlign.center),
                          '-',
                          '-',
                          '-',
                          '-',
                          '-',
                          '-',
                        ];
                      }

                      String statusText = resultData.status.name.replaceAll('_', ' ').toUpperCase();
                      int suspicious = resultData.suspiciousAttempts + resultData.aiSuspiciousAttempts;
                      String answered = '${resultData.answeredCount}/${resultData.totalQuestionsCount}';

                      String mark = resultData.markPercentage.toStringAsFixed(1);

                      String startTime = '-';
                      if (resultData.startAt != null) {
                        startTime = DateFormat('HH:mm').format(resultData.startAt!.toDate());
                      }

                      String finishTime = '-';
                      if (resultData.finishAt != null) {
                        finishTime = DateFormat('HH:mm').format(resultData.finishAt!.toDate());
                      }

                      String duration = "${(resultData.timeSpentSeconds / 60).toStringAsFixed(0)} m";

                      return [
                        '${index + 1}',
                        student.name ?? '-',
                        pw.Text(statusText, style: const pw.TextStyle(fontSize: 5), textAlign: pw.TextAlign.center),
                        '$suspicious Kali',
                        answered,
                        mark,
                        startTime,
                        finishTime,
                        duration,
                      ];
                    }),
                  ),
                ];
              },
            ),
          );
        }
      }

      if (!hasData) throw Exception("Tidak ada data nilai yang bisa dicetak.");

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => doc.save(),
        name: 'Laporan_Detail_${currentEvent.title.replaceAll(' ', '_')}',
      );
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, "Gagal mencetak Laporan PDF: $e");
    } finally {
      isPrinting.value = false;
    }
  }

  // ==========================================
  // FILTERING & STATUS LOGIC
  // ==========================================

  void selectSubjectFilter(String subjectNameFilter) {
    selectedSubjectFilter.value = subjectNameFilter;
    applyFilters();
  }

  void applyFilters() {
    List<OnlineExamModel> filtered = _allExams;
    if (selectedSubjectFilter.value != 'Semua Mata Pelajaran') {
      filtered = _allExams.where((e) => getSubjectName(e.subjectId) == selectedSubjectFilter.value).toList();
    }

    filtered.sort((a, b) => (a.title).compareTo(b.title));

    activeExams.clear();
    upcomingExams.clear();
    completedExams.clear();

    for (var exam in filtered) {
      final status = _determineExamStatus(exam);
      if (status == ExamStatus.active) {
        activeExams.add(exam);
      } else if (status == ExamStatus.upcoming) {
        upcomingExams.add(exam);
      } else {
        completedExams.add(exam);
      }
    }
  }

  ExamStatus _determineExamStatus(OnlineExamModel exam) {
    final relevantClasses = getRelevantClassIds(exam);
    final now = DateTime.now();
    bool hasActive = false;
    bool hasUpcoming = false;

    for (var classId in relevantClasses) {
      final schedule = exam.classSchedules[classId];
      if (schedule != null) {
        if (now.isAfter(schedule.start) && now.isBefore(schedule.end)) {
          hasActive = true;
        } else if (now.isBefore(schedule.start)) {
          hasUpcoming = true;
        }
      }
    }

    if (hasActive) return ExamStatus.active;
    if (hasUpcoming) return ExamStatus.upcoming;

    if (relevantClasses.isEmpty || exam.classSchedules.isEmpty) {
      final eventStart = event.value?.startDate ?? now;
      final eventEnd = event.value?.endDate ?? now;
      if (now.isAfter(eventStart) && now.isBefore(eventEnd)) return ExamStatus.active;
      if (now.isBefore(eventStart)) return ExamStatus.upcoming;
    }

    return ExamStatus.completed;
  }

  // ==========================================
  // EXISTING HELPERS (UPDATED UNTUK 3 ROLE)
  // ==========================================

  List<String> getRelevantClassIds(OnlineExamModel exam) {
    final userId = userController.userData.value?.id ?? '';
    final role = userController.userData.value?.role ?? '';

    if (role == 'admin') return exam.assignedClassIds;

    if (role == 'student') {
      return exam.assignedClassIds.where((id) => studentClassIds.contains(id)).toList();
    }

    if (role == 'teacher') {
      List<String> monitoredClasses = [];
      bool isSpecificClassRole = false;

      for (var classId in exam.assignedClassIds) {
        bool inTeacher = exam.classTeachers[classId]?.contains(userId) ?? false;
        bool inProctor = exam.classProctors[classId]?.contains(userId) ?? false;
        bool inPengawas = exam.classPengawas[classId]?.contains(userId) ?? false;

        if (inTeacher || inProctor || inPengawas) {
          monitoredClasses.add(classId);
          isSpecificClassRole = true;
        }
      }

      // Jika guru ini tidak di-assign secara spesifik ke kelas manapun,
      // tetapi statusnya adalah guru/proktor/pengawas GLOBAL, maka beri akses ke semua kelas ujian tsb.
      if (!isSpecificClassRole && (exam.teacherIds.contains(userId) || exam.proctorIds.contains(userId) || exam.pengawasIds.contains(userId))) {
        return exam.assignedClassIds;
      }

      return monitoredClasses;
    }
    return [];
  }

  Future<void> _fetchModels(List<OnlineExamModel> exams) async {
    final subjectIds = exams.map((e) => e.subjectId).toSet().toList();
    final allClassIds = exams.expand((e) => e.assignedClassIds).toSet().toList();

    for (var i = 0; i < subjectIds.length; i += 10) {
      final chunk = subjectIds.skip(i).take(10).toList();
      if (chunk.isEmpty) continue;
      final snap = await dbRefs.subjectRef.where(FieldPath.documentId, whereIn: chunk).get();
      for (var doc in snap.docs) subjectsMap[doc.id] = SubjectModel.fromFirestore(doc);
    }
    for (var i = 0; i < allClassIds.length; i += 10) {
      final chunk = allClassIds.skip(i).take(10).toList();
      if (chunk.isEmpty) continue;
      final snap = await dbRefs.classroomRef.where(FieldPath.documentId, whereIn: chunk).get();
      for (var doc in snap.docs) classroomsMap[doc.id] = ClassroomModel.fromFirestore(doc);
    }
  }

  String getSubjectName(String subjectId) => subjectsMap[subjectId]?.name ?? subjectId;

  String getClassNames(List<String> classIds) {
    if (classIds.isEmpty) return AppHelper.translate("not_allocated");
    List<String> classNames = classIds.map((id) => classroomsMap[id]?.name ?? 'Kelas').toList();
    classNames.sort((a, b) => a.compareTo(b));
    return classNames.join(', ');
  }
}
