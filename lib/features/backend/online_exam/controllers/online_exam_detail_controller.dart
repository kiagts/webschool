import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:device_info_plus/device_info_plus.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/face_recognition/views/face_verification_view.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_player_screen.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_result_statistic_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
// 🔹 IMPORT MODEL FACE DATA
import 'package:skulhub/models/user/user_face_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class LeaderboardItem {
  final ExamResultModel result;
  int rank;
  LeaderboardItem({required this.result, this.rank = 0});
}

class OnlineExamDetailController extends GetxController {
  final String examId;
  OnlineExamDetailController({required this.examId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  // Reactive States
  final isLoading = true.obs;
  final errorMessage = ''.obs;
  final exam = Rxn<OnlineExamModel>();
  final isPrinting = false.obs;

  // Data UI
  final Rxn<SubjectModel> subject = Rxn<SubjectModel>();
  final classroomsMap = <String, ClassroomModel>{}.obs;

  // History & Scopes
  final myRelevantClassIds = <String>[].obs;
  final examResults = <ExamResultModel>[].obs;
  final isFetchingResults = true.obs;

  // Leaderboard States
  final isLeaderboardLoading = false.obs;
  final leaderboard = <LeaderboardItem>[].obs;
  bool _hasFetchedLeaderboard = false;

  // --- STATE DEVICE INFO ---
  String currentDeviceId = '';
  String currentDeviceInfo = '';

  // --- TIME CALIBRATION (Anti-Lag) ---
  Duration _timeOffset = Duration.zero;
  bool _isTimeCalibrated = false;

  DateTime get trueTimeNow => DateTime.now().add(_timeOffset);

  bool get isStudent => userController.userData.value?.role == 'student';

  ExamResultModel? get activeResult => examResults.firstWhereOrNull((r) => r.status == ExamResultStatus.working || r.status == ExamResultStatus.paused || r.status == ExamResultStatus.pending);

  bool get canStartNew => (exam.value?.maxAttempts ?? 1) > examResults.length && activeResult == null;

  @override
  void onInit() {
    super.onInit();
    _calibrateTime();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await _initDeviceData();
    await _loadExamDetails();
  }

  Future<void> _initDeviceData() async {
    DeviceInfoPlugin deviceInfoPlugin = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        WebBrowserInfo webInfo = await deviceInfoPlugin.webBrowserInfo;
        currentDeviceId = webInfo.vendor ?? webInfo.userAgent ?? 'web_browser';
        currentDeviceInfo = webInfo.browserName.toString();
      } else if (Platform.isAndroid) {
        AndroidDeviceInfo androidInfo = await deviceInfoPlugin.androidInfo;
        currentDeviceId = androidInfo.id;
        currentDeviceInfo = "${androidInfo.brand} ${androidInfo.model}";
      } else if (Platform.isIOS) {
        IosDeviceInfo iosInfo = await deviceInfoPlugin.iosInfo;
        currentDeviceId = iosInfo.identifierForVendor ?? 'ios_device';
        currentDeviceInfo = iosInfo.name;
      }
    } catch (e) {
      debugPrint("Gagal mengambil info perangkat: $e");
    }
  }

  Future<void> _calibrateTime() async {
    if (_isTimeCalibrated) return;
    try {
      final internetTime = await AppService.getInternetTime(returnUtc: false);
      if (internetTime != null) {
        _timeOffset = internetTime.difference(DateTime.now());
        _isTimeCalibrated = true;
      }
    } catch (e) {
      debugPrint("Gagal kalibrasi waktu di Exam Detail: $e");
    }
  }

  Future<void> _loadExamDetails() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final doc = await dbRefs.onlineExamRef.doc(examId).get();
      if (!doc.exists) throw Exception("Ujian tidak ditemukan");

      final examData = OnlineExamModel.fromFirestore(doc);
      exam.value = examData;

      final subjectDoc = await dbRefs.subjectRef.doc(examData.subjectId).get();
      if (subjectDoc.exists) {
        subject.value = SubjectModel.fromFirestore(subjectDoc);
      }

      final currentUser = userController.userData.value;

      if (currentUser != null) {
        if (isStudent) {
          final myClasses = await AcademyService.getStudentClassroom(currentUser.id ?? '');
          final myClassIds = myClasses.map((c) => c.id ?? '').toList();

          myRelevantClassIds.assignAll(examData.assignedClassIds.where((id) => myClassIds.contains(id)).toList());

          for (var c in myClasses) {
            if (myRelevantClassIds.contains(c.id)) classroomsMap[c.id!] = c;
          }

          isFetchingResults.value = true;
          final resultsQuery = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('studentId', isEqualTo: currentUser.id).get();

          examResults.assignAll(resultsQuery.docs.map((e) => ExamResultModel.fromFirestore(e)).toList());
          examResults.sort((a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()));
          isFetchingResults.value = false;
        } else {
          // Teacher/Admin Logic
          List<String> monitoredClasses = [];
          if (currentUser.role == 'admin') {
            monitoredClasses = examData.assignedClassIds;
          } else {
            bool isSpecificClassProctor = false;
            examData.classProctors.forEach((classId, proctors) {
              if (proctors.contains(currentUser.id) && examData.assignedClassIds.contains(classId)) {
                monitoredClasses.add(classId);
                isSpecificClassProctor = true;
              }
            });
            if (!isSpecificClassProctor) monitoredClasses = examData.assignedClassIds;
          }

          myRelevantClassIds.assignAll(monitoredClasses);

          if (monitoredClasses.isNotEmpty) {
            for (var i = 0; i < monitoredClasses.length; i += 10) {
              final chunk = monitoredClasses.skip(i).take(10).toList();
              final classDocs = await dbRefs.classroomRef.where(FieldPath.documentId, whereIn: chunk).get();
              for (var c in classDocs.docs) {
                classroomsMap[c.id] = ClassroomModel.fromFirestore(c);
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint("Error loading exam details: $e");
      errorMessage.value = AppHelper.translate("failed_to_load_exam_details");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchLeaderboardIfNeeded() async {
    if (_hasFetchedLeaderboard) return;
    _hasFetchedLeaderboard = true;
    await _loadLeaderboard();
  }

  Future<void> _loadLeaderboard() async {
    final currentExam = exam.value;
    if (currentExam == null) return;

    try {
      isLeaderboardLoading.value = true;

      final resultsSnapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).get();
      final results = resultsSnapshot.docs.map((e) => ExamResultModel.fromFirestore(e)).toList();

      List<LeaderboardItem> items = [];

      for (var result in results) {
        if (result.status == ExamResultStatus.submitted || result.status == ExamResultStatus.auto_submitted || result.status == ExamResultStatus.suspended) {
          items.add(LeaderboardItem(result: result));
        }
      }

      items.sort((a, b) {
        int scoreCompare = b.result.markPercentage.compareTo(a.result.markPercentage);
        if (scoreCompare != 0) return scoreCompare;

        int suspCompare = a.result.suspiciousAttempts.compareTo(b.result.suspiciousAttempts);
        if (suspCompare != 0) return suspCompare;

        int durationSecs = currentExam.durationMinutes * 60;
        int allowedEarlySecs = (currentExam.submissionAllowedInLastMinutes ?? currentExam.durationMinutes) * 60;
        int minTimeRequiredSecs = durationSecs - allowedEarlySecs;
        if (minTimeRequiredSecs < 0) minTimeRequiredSecs = 0;

        bool isA_ValidTime = a.result.timeSpentSeconds >= minTimeRequiredSecs;
        bool isB_ValidTime = b.result.timeSpentSeconds >= minTimeRequiredSecs;

        if (isA_ValidTime && !isB_ValidTime) return -1;
        if (!isA_ValidTime && isB_ValidTime) return 1;

        if (isA_ValidTime && isB_ValidTime) {
          return a.result.timeSpentSeconds.compareTo(b.result.timeSpentSeconds);
        }

        return b.result.timeSpentSeconds.compareTo(a.result.timeSpentSeconds);
      });

      for (int i = 0; i < items.length; i++) {
        items[i].rank = i + 1;
      }

      leaderboard.assignAll(items);
    } catch (e) {
      debugPrint("Error loading leaderboard: $e");
    } finally {
      isLeaderboardLoading.value = false;
    }
  }

  String getSubjectName() => subject.value?.name ?? exam.value?.subjectId ?? 'Mata Pelajaran';
  String getClassName(String classId) => classroomsMap[classId]?.name ?? 'Kelas Tidak Dikenal';

  bool validateExamAvailability(BuildContext context, String classroomId) {
    final currentExam = exam.value;
    if (currentExam == null) return false;

    // --- CEK MULTI-DEVICE & STATUS LOGIN ---
    if (activeResult != null) {
      if (activeResult!.isLogin && activeResult!.deviceId != null && activeResult!.deviceId != currentDeviceId) {
        AppSnackbar.error(context, 'Sesi Anda terkunci di perangkat lain (${activeResult!.deviceInfo ?? "Unknown"}). Silakan minta Proktor untuk mereset perangkat.');
        return false;
      }
    }

    if (activeResult == null && examResults.length >= currentExam.maxAttempts) {
      AppSnackbar.error(context, AppHelper.translate("max_exam_attempts_reached"));
      return false;
    }

    final schedule = currentExam.classSchedules[classroomId];
    if (schedule == null) {
      AppSnackbar.error(context, 'Tidak ada jadwal ujian untuk kelas Anda.');
      return false;
    }

    final now = trueTimeNow;

    if (now.isBefore(schedule.start)) {
      AppSnackbar.error(context, 'Ujian belum tersedia. Silakan tunggu waktu yang dijadwalkan.');
      return false;
    }

    if (now.isAfter(schedule.end)) {
      AppSnackbar.error(context, 'Waktu ujian telah berakhir untuk kelas Anda.');
      return false;
    }

    return true;
  }

  // 🔹 FUNGSI UNTUK MENGUNGGAH BUKTI FOTO KE FIREBASE STORAGE
  Future<String?> _uploadFaceProof(Uint8List bytes, String studentId) async {
    try {
      final fileName = 'face_verif_${studentId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance.ref().child('exam_proofs/$examId/$fileName');

      final uploadTask = await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      debugPrint("Gagal mengunggah bukti wajah: $e");
      return null;
    }
  }

  // 🔹 MODIFIKASI FUNGSI START EXAM DENGAN FETCH KE userFacesRef
  Future<void> startExam(BuildContext context, String classroomId, {String? examResultId, String? enteredToken}) async {
    final validToken = exam.value?.startToken;
    final requiresToken = validToken != null && validToken.isNotEmpty;
    final requiresFaceAuth = exam.value?.needsFaceVerification ?? false;

    // 1. Validasi Token Manual
    if (requiresToken) {
      if (enteredToken == null || enteredToken != validToken) {
        AppSnackbar.error(context, 'Token atau QR Code tidak valid.');
        return;
      }
    }

    String? uploadedImageUrl;

    // 2. Proses Verifikasi Wajah (Jika Diaktifkan)
    if (requiresFaceAuth) {
      final currentUser = userController.userData.value;
      if (currentUser == null || currentUser.id == null) return;

      try {
        // 🔹 AMBIL DATA WAJAH DARI KOLEKSI userFacesRef SEPERTI DI USER_ACCOUNT_CONTROLLER
        final faceDoc = await dbRefs.userFacesRef.doc(currentUser.id).get();

        if (!faceDoc.exists) {
          AppSnackbar.error(context, "Data wajah Anda belum terdaftar. Silakan rekam wajah di menu Profil terlebih dahulu.");
          return;
        }

        final faceData = UserFaceModel.fromFirestore(faceDoc);
        final List<double>? userEmbedding = faceData.embedding;

        if (userEmbedding == null || userEmbedding.isEmpty) {
          AppSnackbar.error(context, "Data vektor wajah tidak valid. Silakan rekam ulang wajah di menu Profil.");
          return;
        }

        // Navigasi ke FaceVerificationView dan tunggu hasilnya
        final verifResult = await AppRoutes.pushScreen<Map<String, dynamic>>(
          context: context,
          child: FaceVerificationView(referenceEmbedding: userEmbedding),
        );

        // Cek apakah hasil pop valid dan isMatch bernilai true
        if (verifResult == null || verifResult['isMatch'] != true) {
          AppSnackbar.error(context, "Verifikasi wajah gagal atau dibatalkan.");
          return;
        }

        // Jika berhasil, ambil byte image dan unggah
        final Uint8List? imageBytes = verifResult['imageBytes'];
        if (imageBytes != null) {
          AppSnackbar.info(context, "Verifikasi sukses. Mengunggah bukti...");
          uploadedImageUrl = await _uploadFaceProof(imageBytes, currentUser.id!);

          if (uploadedImageUrl == null) {
            AppSnackbar.error(context, "Gagal mengunggah bukti keamanan, silakan coba lagi.");
            return;
          }
        }
      } catch (e) {
        debugPrint("Error fetching face data: $e");
        AppSnackbar.error(context, "Terjadi kesalahan saat memuat data biometrik.");
        return;
      }
    }

    // 3. Simpan URL Wajah jika Melanjutkan Ujian (examResultId sudah ada)
    if (examResultId != null && uploadedImageUrl != null) {
      try {
        await dbRefs.examResultsRef.doc(examResultId).update({
          'faceVerificationUrls': FieldValue.arrayUnion([uploadedImageUrl]),
        });
      } catch (e) {
        debugPrint("Gagal mengupdate array foto wajah: $e");
      }
    }

    // 4. Lanjutkan ke Exam Player
    AppSnackbar.success(context, '${examResultId != null ? "Melanjutkan" : "Memulai"} ujian...');
    AppRoutes.pushGlobalScreen(
      child: ExamPlayerScreen(
        examId: examId,
        examResultId: examResultId,
        classroomId: classroomId,
        examEventId: exam.value?.examEventId ?? '',
        // 🔹 JIKA INI UJIAN BARU (examResultId == null), Anda perlu mengirim 'uploadedImageUrl' ke ExamPlayerScreen
        // dengan menambahkan parameter 'initialFaceProofUrl' di constructor-nya agar disimpan saat dokumen ExamResult dibuat.
        // initialFaceProofUrl: uploadedImageUrl,
        onExamSubmitted: (result) {
          _loadExamDetails();
        },
      ),
    );
  }

  Future<void> routeToStatistic(BuildContext context, ExamResultModel result) async {
    final currentExam = exam.value;
    if (currentExam == null) return;

    if (!currentExam.viewStatisticAfterExamFinish) {
      AppSnackbar.error(context, "Fitur statistik dan kunci jawaban tidak diaktifkan untuk ujian ini.");
      return;
    }

    final schedule = currentExam.classSchedules[result.classroomId];
    if (schedule == null) {
      AppSnackbar.error(context, "Jadwal ujian kelas tidak ditemukan.");
      return;
    }

    isLoading.value = true;
    DateTime validTimeNow = DateTime.now();
    try {
      final internetTime = await AppService.getInternetTime(returnUtc: false);
      if (internetTime != null) {
        validTimeNow = internetTime;
      }
    } catch (e) {
      debugPrint("Gagal mengambil waktu internet untuk validasi statistik: $e");
    } finally {
      isLoading.value = false;
    }

    if (validTimeNow.isBefore(schedule.end)) {
      AppSnackbar.error(context, "Statistik baru dapat dilihat setelah jadwal ujian kelas ini berakhir pada ${DateFormat('dd MMM HH:mm').format(schedule.end)}.");
      return;
    }

    final student = userController.userData.value;
    if (student == null) return;

    AppRoutes.pushGlobalScreen(
      child: ExamResultStatisticScreen(result: result, student: student),
    );
  }

  // ==========================================
  // PRINT LEADERBOARD KE PDF (OFFICIAL REPORT)
  // ==========================================

  Future<void> printLeaderboardPdf(BuildContext context, String examTitle, List<LeaderboardItem> currentLeaderboard) async {
    if (currentLeaderboard.isEmpty) {
      AppSnackbar.info(context, 'Tidak ada data leaderboard untuk dicetak.');
      return;
    }

    if (isPrinting.value) return;
    isPrinting.value = true;
    AppSnackbar.info(context, 'Menyiapkan dokumen PDF...');

    try {
      final currentExam = exam.value;
      final doc = pw.Document();
      final timestamp = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

      final topParticipants = currentLeaderboard.take(3).toList();
      LeaderboardItem? rank1 = topParticipants.isNotEmpty ? topParticipants[0] : null;
      LeaderboardItem? rank2 = topParticipants.length > 1 ? topParticipants[1] : null;
      LeaderboardItem? rank3 = topParticipants.length > 2 ? topParticipants[2] : null;

      String academicYear = currentExam?.academicYear ?? '-';
      String semester = currentExam?.semester ?? '-';
      String category = currentExam?.category ?? '-';
      String duration = '${currentExam?.durationMinutes ?? 0} Menit';
      String kkm = '${currentExam?.passingGrade ?? 0}';
      String code = (currentExam?.code != null && currentExam!.code!.isNotEmpty) ? currentExam.code! : '-';

      DateTime? earliestStart;
      if (currentExam != null && currentExam.classSchedules.isNotEmpty) {
        for (var schedule in currentExam.classSchedules.values) {
          if (earliestStart == null || schedule.start.isBefore(earliestStart)) {
            earliestStart = schedule.start;
          }
        }
      }
      String dateStr = earliestStart != null ? DateFormat('dd MMMM yyyy, HH:mm').format(earliestStart) : '-';

      List<String> assignedClassNames = [];
      if (currentExam != null) {
        for (var classId in currentExam.assignedClassIds) {
          assignedClassNames.add(getClassName(classId));
        }
      }
      assignedClassNames.sort((a, b) => a.compareTo(b));
      String classesStr = assignedClassNames.isNotEmpty ? assignedClassNames.join(', ') : '-';

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          footer: (pw.Context context) {
            return pw.Container(
              alignment: pw.Alignment.centerRight,
              margin: const pw.EdgeInsets.only(top: 16),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Dicetak pada: $timestamp', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey)),
                  pw.Text('Halaman ${context.pageNumber} dari ${context.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey)),
                ],
              ),
            );
          },
          build: (pw.Context context) {
            return [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text('LAPORAN PERINGKAT HASIL UJIAN', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, letterSpacing: 1.0)),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    examTitle.toUpperCase(),
                    style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                  ),
                  pw.SizedBox(height: 8),

                  pw.Divider(thickness: 1.5, color: PdfColors.black, height: 0),
                  pw.SizedBox(height: 1.5),
                  pw.Divider(thickness: 0.5, color: PdfColors.black, height: 0),

                  pw.SizedBox(height: 12),
                ],
              ),

              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _buildHeaderDetailRow('Kode Ujian', code),
                        _buildHeaderDetailRow('Kategori', category),
                        _buildHeaderDetailRow('T.A / Semester', '$academicYear / $semester'),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 16),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _buildHeaderDetailRow('Waktu Mulai', dateStr),
                        _buildHeaderDetailRow('Durasi / KKM', '$duration  |  KKM: $kkm'),
                        _buildHeaderDetailRow('Daftar Kelas', classesStr),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 24),

              if (topParticipants.isNotEmpty)
                pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 32),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    mainAxisAlignment: pw.MainAxisAlignment.center,
                    children: [
                      if (rank2 != null) _buildPdfPodiumPillar(rank2, 2, PdfColor.fromHex('#9E9E9E'), 90),
                      if (rank2 != null) pw.SizedBox(width: 8),
                      if (rank1 != null) _buildPdfPodiumPillar(rank1, 1, PdfColor.fromHex('#F4C430'), 130),
                      if (rank3 != null) pw.SizedBox(width: 8),
                      if (rank3 != null) _buildPdfPodiumPillar(rank3, 3, PdfColor.fromHex('#CD7F32'), 60),
                    ],
                  ),
                ),

              pw.Text(
                'DETAIL HASIL UJIAN KESELURUHAN',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
              ),
              pw.SizedBox(height: 8),

              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white),
                cellPadding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                headerPadding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey900),
                cellStyle: const pw.TextStyle(fontSize: 9),
                cellAlignment: pw.Alignment.center,
                headerAlignment: pw.Alignment.center,
                columnWidths: {
                  0: const pw.FixedColumnWidth(25),
                  1: const pw.FlexColumnWidth(2.5),
                  2: const pw.FlexColumnWidth(1.2),
                  3: const pw.FlexColumnWidth(1.2),
                  4: const pw.FlexColumnWidth(1.2),
                  5: const pw.FlexColumnWidth(1.0),
                  6: const pw.FlexColumnWidth(1.2),
                  7: const pw.FlexColumnWidth(1.0),
                },
                headers: ['#', 'Nama Siswa', 'Kelas', 'Mulai', 'Selesai', 'Durasi', 'Pelanggaran', 'Nilai (%)'],
                data: List<List<dynamic>>.generate(currentLeaderboard.length, (index) {
                  final item = currentLeaderboard[index];
                  final result = item.result;

                  String startTime = result.startAt != null ? DateFormat('HH:mm').format(result.startAt!.toDate()) : '-';
                  String finishTime = result.finishAt != null ? DateFormat('HH:mm').format(result.finishAt!.toDate()) : '-';
                  String duration = "${(result.timeSpentSeconds / 60).toStringAsFixed(0)}m ${result.timeSpentSeconds % 60}s";
                  int suspicious = result.suspiciousAttempts + (result.aiSuspiciousAttempts ?? 0);

                  String formattedMark = result.markPercentage % 1 == 0 ? result.markPercentage.toInt().toString() : result.markPercentage.toStringAsFixed(1);

                  return [
                    '${item.rank}',
                    result.studentName.isNotEmpty ? result.studentName : 'Unknown',
                    result.classroomName.isNotEmpty ? result.classroomName : getClassName(result.classroomId),
                    startTime,
                    finishTime,
                    duration,
                    suspicious > 0
                        ? pw.Text(
                            '$suspicious Kali',
                            style: pw.TextStyle(color: PdfColors.red700, fontWeight: pw.FontWeight.bold, fontSize: 9),
                          )
                        : 'Aman',
                    pw.Text(formattedMark, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
                  ];
                }),
              ),
            ];
          },
        ),
      );

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => doc.save(),
        name: 'Leaderboard_${examTitle.replaceAll(' ', '_')}',
      );
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, "Gagal mencetak Leaderboard PDF: $e");
    } finally {
      isPrinting.value = false;
    }
  }

  pw.Widget _buildHeaderDetailRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 80,
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
            ),
          ),
          pw.Text(' : ', style: const pw.TextStyle(fontSize: 9, color: PdfColors.black)),
          pw.Expanded(
            child: pw.Text(value, style: const pw.TextStyle(fontSize: 9, color: PdfColors.black)),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPdfPodiumPillar(LeaderboardItem item, int rank, PdfColor color, double height) {
    final double fixedWidth = rank == 1 ? 90.0 : 75.0;
    final String name = item.result.studentName.isNotEmpty ? item.result.studentName.split(' ').first : 'User';

    final PdfColor colorSoft = PdfColor(color.red, color.green, color.blue, 0.2);
    final PdfColor colorBorder = PdfColor(color.red, color.green, color.blue, 0.5);

    String formattedMark = item.result.markPercentage % 1 == 0 ? item.result.markPercentage.toInt().toString() : item.result.markPercentage.toStringAsFixed(1);

    return pw.Column(
      mainAxisAlignment: pw.MainAxisAlignment.end,
      children: [
        pw.Container(
          width: 40,
          height: 40,
          decoration: pw.BoxDecoration(
            shape: pw.BoxShape.circle,
            color: PdfColors.white,
            border: pw.Border.all(color: color, width: 2),
          ),
          alignment: pw.Alignment.center,
          child: pw.Text(
            AppHelper.getInitials(name),
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: color, fontSize: 16),
          ),
        ),
        pw.SizedBox(height: 8),

        pw.Text(
          name,
          style: pw.TextStyle(fontSize: rank == 1 ? 12 : 10, fontWeight: pw.FontWeight.bold),
          maxLines: 1,
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          formattedMark,
          style: pw.TextStyle(fontSize: rank == 1 ? 12 : 10, fontWeight: pw.FontWeight.bold, color: color),
        ),
        pw.SizedBox(height: 8),

        pw.Container(
          width: fixedWidth,
          height: height,
          decoration: pw.BoxDecoration(
            color: colorSoft,
            border: pw.Border(
              top: pw.BorderSide(color: color, width: 3),
              left: pw.BorderSide(color: colorBorder, width: 1),
              right: pw.BorderSide(color: colorBorder, width: 1),
            ),
          ),
          alignment: pw.Alignment.center,
          child: pw.Text(
            '$rank',
            style: pw.TextStyle(
              fontSize: rank == 1 ? 36 : 24,
              fontWeight: pw.FontWeight.bold,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
