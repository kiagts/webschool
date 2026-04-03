import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

// --- TAMBAHAN IMPORT UNTUK PRINT & PDF ---
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
// -----------------------------------------

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

enum ExamStatus { active, upcoming, completed }

class OnlineExamEventDetailController extends GetxController {
  final BuildContext context;
  final String eventId;

  OnlineExamEventDetailController({required this.context, required this.eventId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final isLoading = RxBool(true);
  final isPrinting = RxBool(false);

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

      // 3. Base Query
      Query query = dbRefs.onlineExamRef.where('examEventId', isEqualTo: eventId);

      // 4. DB Filters
      if (role == 'student') {
        final classrooms = await AcademyService.getStudentClassroom(userId);
        studentClassIds.assignAll(classrooms.map((c) => c.id ?? '').toList());

        if (studentClassIds.isEmpty) {
          _allExams.assignAll([]);
          applyFilters();
          isLoading.value = false;
          return;
        }
        query = query.where('assignedClassIds', arrayContainsAny: studentClassIds);
      } else if (role == 'teacher') {
        query = query.where('proctorIds', arrayContains: userId);
      }

      // 5. Execute Query
      final examsSnapshot = await query.get();

      final fetchedExams = examsSnapshot.docs.map((doc) => OnlineExamModel.fromFirestore(doc)).toList();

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

  /// Mendapatkan rentang jam ujian
  String getExamTimeRangeText(OnlineExamModel exam) {
    final relevantClasses = getRelevantClassIds(exam);
    if (relevantClasses.isEmpty || exam.classSchedules.isEmpty) return "Belum diatur";

    DateTime? earliestStart;
    DateTime? latestEnd;

    for (var classId in relevantClasses) {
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

    if (earliestStart != null && latestEnd != null) {
      return "${DateFormat('HH:mm').format(earliestStart)} - ${DateFormat('HH:mm').format(latestEnd)}";
    }

    return "Waktu tidak valid";
  }

  /// Mendapatkan format tanggal ujian (Menampilkan tgl/bulan saja untuk UI ringkas)
  String getExamDateText(OnlineExamModel exam) {
    final relevantClasses = getRelevantClassIds(exam);
    if (relevantClasses.isEmpty || exam.classSchedules.isEmpty) return "-";

    DateTime? earliestStart;
    DateTime? latestEnd;

    for (var classId in relevantClasses) {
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
              return pw.Wrap(
                spacing: 12,
                runSpacing: 12,
                children: chunk,
              );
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

  // DESAIN LAYOUT PDF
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
                  child: schoolLogoProvider != null ? pw.Image(schoolLogoProvider, fit: pw.BoxFit.contain) : pw.Text("LOGO", style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey)),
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

    // --- URUTKAN BERDASARKAN EXAM CODE/TITLE ---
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
  // EXISTING HELPERS
  // ==========================================

  List<String> getRelevantClassIds(OnlineExamModel exam) {
    final userId = userController.userData.value?.id ?? '';
    final role = userController.userData.value?.role ?? '';

    if (role == 'admin') return exam.assignedClassIds;
    if (role == 'student') return exam.assignedClassIds.where((id) => studentClassIds.contains(id)).toList();

    if (role == 'teacher') {
      List<String> monitoredClasses = [];
      bool isSpecificClassProctor = false;
      exam.classProctors.forEach((classId, proctors) {
        if (proctors.contains(userId) && exam.assignedClassIds.contains(classId)) {
          monitoredClasses.add(classId);
          isSpecificClassProctor = true;
        }
      });
      if (isSpecificClassProctor) return monitoredClasses;
      return exam.assignedClassIds;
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

  // --- MENGGUNAKAN NAMA KELAS DAN DIURUTKAN A-Z ---
  String getClassNames(List<String> classIds) {
    if (classIds.isEmpty) return 'Belum dialokasikan';

    // Mapping ke nama kelas
    List<String> classNames = classIds.map((id) => classroomsMap[id]?.name ?? 'Kelas').toList();

    // Sort alphabet
    classNames.sort((a, b) => a.compareTo(b));

    return classNames.join(', ');
  }
}
