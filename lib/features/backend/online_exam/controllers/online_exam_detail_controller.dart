import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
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
import 'package:skulhub/models/user/user_face_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';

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

  // === 3D Hero Canvas & Swipe Deck States for Online Exam Detail ===
  final RxBool show3DHeroCanvas = true.obs;
  // 'stack' (3D Card-Stack Swipe - Default) or 'grid' (Modern Minimalist Grid)
  final RxString overviewViewMode = 'stack'.obs;
  // 0: Rules & Security, 1: Schedule & Classes, 2: Attempt History (Student)
  final RxInt currentOverviewDeckIndex = 0.obs;
  final RxInt activeRuleCardIndex = 0.obs;
  final RxInt activeScheduleCardIndex = 0.obs;
  final RxInt activeAttemptCardIndex = 0.obs;

  // === Smart 3D Leaderboard States ===
  final isLeaderboardLoading = false.obs;
  final leaderboard = <LeaderboardItem>[].obs;
  bool _hasFetchedLeaderboard = false;

  final RxString leaderboardSearchQuery = ''.obs;
  final RxString selectedLeaderboardClassId = 'all'.obs;
  // 'all', 'top10', 'passed', 'clean'
  final RxString selectedLeaderboardTier = 'all'.obs;
  // 'rank', 'speed', 'efficiency'
  final RxString leaderboardSortMode = 'rank'.obs;
  // 'list' or 'grid' for leaderboard rankings below podium
  final RxString leaderboardLayoutMode = 'list'.obs;
  // Active index in the 3D Top-3 Champion Swipe Deck
  final RxInt activeChampionCardIndex = 0.obs;

  // --- STATE DEVICE INFO ---
  String currentDeviceId = '';
  String currentDeviceInfo = '';

  // --- TIME CALIBRATION (Anti-Lag) ---
  Duration _timeOffset = Duration.zero;
  bool _isTimeCalibrated = false;

  DateTime get trueTimeNow => DateTime.now().add(_timeOffset);

  bool get isStudent => userController.userData.value?.role == 'student';

  ExamResultModel? get activeResult => examResults.firstWhereOrNull(
        (r) =>
    r.status == ExamResultStatus.working ||
        r.status == ExamResultStatus.paused ||
        r.status == ExamResultStatus.pending,
  );

  bool get canStartNew =>
      (exam.value?.maxAttempts ?? 1) > examResults.length &&
          activeResult == null;

  /// Helper to check if an active exam result is genuinely locked to another device.
  bool isLockedToAnotherDevice(ExamResultModel result) {
    final String savedDevice = (result.deviceId ?? '').trim();
    final String myDevice = currentDeviceId.trim();
    if (!result.isLogin || savedDevice.isEmpty || myDevice.isEmpty) {
      return false;
    }
    return savedDevice != myDevice;
  }

  // ==========================================
  // EXAM TIME STATUS & OVERVIEW DECK HELPERS
  // ==========================================

  String get currentExamTimeStatus {
    final currentExam = exam.value;
    if (currentExam == null) return 'UPCOMING';
    final now = trueTimeNow;
    final classIds = myRelevantClassIds.isNotEmpty
        ? myRelevantClassIds
        : currentExam.assignedClassIds;

    bool hasOngoing = false;
    bool hasUpcoming = false;

    for (final cId in classIds) {
      final schedule = currentExam.classSchedules[cId];
      if (schedule != null) {
        if (now.isAfter(schedule.start) && now.isBefore(schedule.end)) {
          hasOngoing = true;
        } else if (now.isBefore(schedule.start)) {
          hasUpcoming = true;
        }
      }
    }

    if (hasOngoing) return 'ONGOING';
    if (hasUpcoming) return 'UPCOMING';
    if (classIds.isEmpty || currentExam.classSchedules.isEmpty) {
      return 'UPCOMING';
    }
    return 'FINISHED';
  }

  String get currentExamScheduleWindowText {
    final currentExam = exam.value;
    if (currentExam == null || currentExam.classSchedules.isEmpty) {
      return AppHelper.translate("not_set");
    }
    final classIds = myRelevantClassIds.isNotEmpty
        ? myRelevantClassIds
        : currentExam.assignedClassIds;

    DateTime? earliestStart;
    DateTime? latestEnd;

    for (final cId in classIds) {
      final s = currentExam.classSchedules[cId];
      if (s != null) {
        if (earliestStart == null || s.start.isBefore(earliestStart)) {
          earliestStart = s.start;
        }
        if (latestEnd == null || s.end.isAfter(latestEnd)) {
          latestEnd = s.end;
        }
      }
    }

    if (earliestStart != null && latestEnd != null) {
      final sameDay = earliestStart.year == latestEnd.year &&
          earliestStart.month == latestEnd.month &&
          earliestStart.day == latestEnd.day;
      if (sameDay) {
        return '${DateFormat('dd MMM yyyy').format(earliestStart)} • ${DateFormat('HH:mm').format(earliestStart)} - ${DateFormat('HH:mm').format(latestEnd)}';
      }
      return '${DateFormat('dd MMM HH:mm').format(earliestStart)} - ${DateFormat('dd MMM HH:mm').format(latestEnd)}';
    }
    return AppHelper.translate("not_set");
  }

  double get studentBestScore {
    final completed = examResults.where(
          (r) =>
      r.status == ExamResultStatus.submitted ||
          r.status == ExamResultStatus.auto_submitted ||
          r.status == ExamResultStatus.suspended,
    );
    if (completed.isEmpty) return 0.0;
    return completed.map((r) => r.markPercentage).reduce(math.max);
  }

  double get heroProgressRatio {
    if (isStudent && examResults.isNotEmpty) {
      final best = studentBestScore;
      if (best > 0) return (best / 100.0).clamp(0.0, 1.0);
    }
    if (leaderboard.isNotEmpty) {
      return (leaderboardPassRate / 100.0).clamp(0.0, 1.0);
    }
    final kkm = (exam.value?.passingGrade ?? 75).toDouble();
    return (kkm / 100.0).clamp(0.0, 1.0);
  }

  int get overviewDeckCount => isStudent ? 3 : 2;

  void setOverviewDeckIndex(int index) {
    final maxDecks = overviewDeckCount;
    if (maxDecks <= 0) return;
    currentOverviewDeckIndex.value =
        (index % maxDecks + maxDecks) % maxDecks;
  }

  void nextOverviewDeck() {
    setOverviewDeckIndex(currentOverviewDeckIndex.value + 1);
  }

  void prevOverviewDeck() {
    setOverviewDeckIndex(currentOverviewDeckIndex.value - 1);
  }

  void setRuleCardIndex(int index, int maxLen) {
    if (maxLen <= 0) return;
    activeRuleCardIndex.value = (index % maxLen + maxLen) % maxLen;
  }

  void setScheduleCardIndex(int index, int maxLen) {
    if (maxLen <= 0) return;
    activeScheduleCardIndex.value = (index % maxLen + maxLen) % maxLen;
  }

  void setAttemptCardIndex(int index, int maxLen) {
    if (maxLen <= 0) return;
    activeAttemptCardIndex.value = (index % maxLen + maxLen) % maxLen;
  }

  // ==========================================
  // SMART LEADERBOARD ANALYTICS & FILTERING
  // ==========================================

  double get leaderboardAverageScore {
    if (leaderboard.isEmpty) return 0.0;
    final sum = leaderboard.fold<double>(
      0.0,
          (prev, item) => prev + item.result.markPercentage,
    );
    return sum / leaderboard.length;
  }

  double get leaderboardHighestScore {
    if (leaderboard.isEmpty) return 0.0;
    return leaderboard
        .map((item) => item.result.markPercentage)
        .reduce(math.max);
  }

  double get leaderboardPassRate {
    if (leaderboard.isEmpty) return 0.0;
    final kkm = (exam.value?.passingGrade ?? 75).toDouble();
    final passed =
        leaderboard.where((item) => item.result.markPercentage >= kkm).length;
    return (passed / leaderboard.length) * 100.0;
  }

  int get leaderboardCleanIntegrityCount {
    return leaderboard
        .where((item) =>
    (item.result.suspiciousAttempts +
        (item.result.aiSuspiciousAttempts)) ==
        0)
        .length;
  }

  int get leaderboardAverageDurationSeconds {
    if (leaderboard.isEmpty) return 0;
    final totalSecs = leaderboard.fold<int>(
      0,
          (prev, item) => prev + item.result.timeSpentSeconds,
    );
    return (totalSecs / leaderboard.length).round();
  }

  LeaderboardItem? get myLeaderboardItem {
    final uid = userController.userData.value?.id;
    if (uid == null || uid.isEmpty) return null;
    return leaderboard.firstWhereOrNull((i) => i.result.studentId == uid);
  }

  double get myTopPercentile {
    final myItem = myLeaderboardItem;
    if (myItem == null || leaderboard.isEmpty) return 100.0;
    return ((myItem.rank / leaderboard.length) * 100.0).clamp(1.0, 100.0);
  }

  double getEfficiencyScore(LeaderboardItem item) {
    final mins = math.max(1.0, item.result.timeSpentSeconds / 60.0);
    return item.result.markPercentage / mins;
  }

  String getSmartBadgeKey(LeaderboardItem item) {
    final kkm = (exam.value?.passingGrade ?? 75).toDouble();
    final violations =
        item.result.suspiciousAttempts + item.result.aiSuspiciousAttempts;
    if (item.rank == 1) return 'badge_champion';
    if (item.rank <= 3) return 'badge_podium_elite';
    final avgSecs = leaderboardAverageDurationSeconds;
    if (item.result.markPercentage >= kkm &&
        avgSecs > 0 &&
        item.result.timeSpentSeconds > 0 &&
        item.result.timeSpentSeconds <= (avgSecs * 0.75) &&
        violations == 0) {
      return 'badge_speed_master';
    }
    if (violations == 0 && item.result.markPercentage >= kkm) {
      return 'badge_clean_integrity';
    }
    if (item.result.markPercentage >= kkm) {
      return 'passed';
    }
    return '';
  }

  List<String> get leaderboardAvailableClassIds {
    final ids = leaderboard
        .map((i) => i.result.classroomId)
        .where((id) => id.trim().isNotEmpty)
        .toSet()
        .toList();
    ids.sort((a, b) => getClassName(a).compareTo(getClassName(b)));
    return ids;
  }

  List<LeaderboardItem> get filteredLeaderboard {
    List<LeaderboardItem> list = List<LeaderboardItem>.from(leaderboard);

    // 1. Class Filter
    if (selectedLeaderboardClassId.value != 'all') {
      list = list
          .where(
              (i) => i.result.classroomId == selectedLeaderboardClassId.value)
          .toList();
    }

    // 2. Tier Filter
    final kkm = (exam.value?.passingGrade ?? 75).toDouble();
    switch (selectedLeaderboardTier.value) {
      case 'top10':
        list = list.where((i) => i.rank <= 10).toList();
        break;
      case 'passed':
        list = list.where((i) => i.result.markPercentage >= kkm).toList();
        break;
      case 'clean':
        list = list
            .where((i) =>
        (i.result.suspiciousAttempts +
            i.result.aiSuspiciousAttempts) ==
            0)
            .toList();
        break;
      default:
        break;
    }

    // 3. Search Query
    final q = leaderboardSearchQuery.value.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((i) {
        final name = i.result.studentName.toLowerCase();
        final cName = (i.result.classroomName.isNotEmpty
            ? i.result.classroomName
            : getClassName(i.result.classroomId))
            .toLowerCase();
        return name.contains(q) || cName.contains(q);
      }).toList();
    }

    // 4. Sort Mode
    switch (leaderboardSortMode.value) {
      case 'speed':
        list.sort((a, b) {
          final sa = a.result.timeSpentSeconds > 0
              ? a.result.timeSpentSeconds
              : 999999;
          final sb = b.result.timeSpentSeconds > 0
              ? b.result.timeSpentSeconds
              : 999999;
          final cmp = sa.compareTo(sb);
          if (cmp != 0) return cmp;
          return a.rank.compareTo(b.rank);
        });
        break;
      case 'efficiency':
        list.sort((a, b) =>
            getEfficiencyScore(b).compareTo(getEfficiencyScore(a)));
        break;
      case 'rank':
      default:
        list.sort((a, b) => a.rank.compareTo(b.rank));
        break;
    }

    return list;
  }

  void setChampionCardIndex(int index, int maxLen) {
    if (maxLen <= 0) return;
    activeChampionCardIndex.value = (index % maxLen + maxLen) % maxLen;
  }

  @override
  void onInit() {
    super.onInit();
    _calibrateTime();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await Future.wait([
      _initDeviceData(),
      _loadExamDetails(),
    ]);
  }

  Future<void> _initDeviceData() async {
    DeviceInfoPlugin deviceInfoPlugin = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        WebBrowserInfo webInfo = await deviceInfoPlugin.webBrowserInfo;
        currentDeviceId =
            webInfo.vendor ?? webInfo.userAgent ?? 'web_browser';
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
      debugPrint("Failed to fetch device info: $e");
    }
  }

  Future<void> _calibrateTime() async {
    if (_isTimeCalibrated) return;
    try {
      final internetTime = await AppService.getInternetTime(returnUtc: false)
          .timeout(const Duration(seconds: 3), onTimeout: () => null);
      if (internetTime != null) {
        _timeOffset = internetTime.difference(DateTime.now());
        _isTimeCalibrated = true;
      }
    } catch (e) {
      debugPrint("Time calibration fallback to local clock in Exam Detail: $e");
    }
  }

  Future<void> _loadExamDetails() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final doc = await dbRefs.onlineExamRef.doc(examId).get();
      if (!doc.exists) throw Exception(AppHelper.translate("exam_not_found"));

      final examData = OnlineExamModel.fromFirestore(doc);
      exam.value = examData;

      final currentUser = userController.userData.value;

      if (currentUser != null && isStudent) {
        isFetchingResults.value = true;
        final subjectFuture = dbRefs.subjectRef.doc(examData.subjectId).get();
        final classesFuture =
        AcademyService.getStudentClassroom(currentUser.id ?? '');
        final resultsFuture = dbRefs.examResultsRef
            .where('examId', isEqualTo: examId)
            .where('studentId', isEqualTo: currentUser.id)
            .get();

        final subjectDoc = await subjectFuture;
        if (subjectDoc.exists) {
          subject.value = SubjectModel.fromFirestore(subjectDoc);
        }

        final myClasses = await classesFuture;
        final myClassIds = myClasses.map((c) => c.id ?? '').toList();

        myRelevantClassIds.assignAll(
          examData.assignedClassIds
              .where((id) => myClassIds.contains(id))
              .toList(),
        );

        for (var c in myClasses) {
          if (myRelevantClassIds.contains(c.id)) classroomsMap[c.id!] = c;
        }

        final resultsQuery = await resultsFuture;
        examResults.assignAll(
          resultsQuery.docs
              .map((e) => ExamResultModel.fromFirestore(e))
              .toList(),
        );
        examResults.sort(
              (a, b) => (b.startAt ?? Timestamp.now())
              .compareTo(a.startAt ?? Timestamp.now()),
        );
        isFetchingResults.value = false;
      } else {
        final subjectDoc =
        await dbRefs.subjectRef.doc(examData.subjectId).get();
        if (subjectDoc.exists) {
          subject.value = SubjectModel.fromFirestore(subjectDoc);
        }

        if (currentUser != null) {
          List<String> monitoredClasses = [];
          if (currentUser.role == 'admin') {
            monitoredClasses = examData.assignedClassIds;
          } else {
            bool isSpecificClassProctor = false;
            examData.classProctors.forEach((classId, proctors) {
              if (proctors.contains(currentUser.id) &&
                  examData.assignedClassIds.contains(classId)) {
                monitoredClasses.add(classId);
                isSpecificClassProctor = true;
              }
            });
            if (!isSpecificClassProctor) {
              monitoredClasses = examData.assignedClassIds;
            }
          }

          myRelevantClassIds.assignAll(monitoredClasses);

          if (monitoredClasses.isNotEmpty) {
            final List<Future<QuerySnapshot<Object?>>> classFutures = [];
            for (var i = 0; i < monitoredClasses.length; i += 10) {
              final chunk = monitoredClasses.skip(i).take(10).toList();
              classFutures.add(dbRefs.classroomRef
                  .where(FieldPath.documentId, whereIn: chunk)
                  .get());
            }
            final snapshots = await Future.wait(classFutures);
            for (final snap in snapshots) {
              for (var c in snap.docs) {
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

  Future<void> refreshLeaderboard() async {
    _hasFetchedLeaderboard = true;
    await _loadLeaderboard();
  }

  Future<void> _loadLeaderboard() async {
    final currentExam = exam.value;
    if (currentExam == null) return;

    try {
      isLeaderboardLoading.value = true;

      final resultsSnapshot =
      await dbRefs.examResultsRef.where('examId', isEqualTo: examId).get();
      final results = resultsSnapshot.docs
          .map((e) => ExamResultModel.fromFirestore(e))
          .toList();

      List<LeaderboardItem> items = [];

      for (var result in results) {
        if (result.status == ExamResultStatus.submitted ||
            result.status == ExamResultStatus.auto_submitted ||
            result.status == ExamResultStatus.suspended) {
          items.add(LeaderboardItem(result: result));
        }
      }

      items.sort((a, b) {
        int scoreCompare =
        b.result.markPercentage.compareTo(a.result.markPercentage);
        if (scoreCompare != 0) return scoreCompare;

        int suspCompare =
        a.result.suspiciousAttempts.compareTo(b.result.suspiciousAttempts);
        if (suspCompare != 0) return suspCompare;

        int durationSecs = currentExam.durationMinutes * 60;
        int allowedEarlySecs = (currentExam.submissionAllowedInLastMinutes ??
            currentExam.durationMinutes) *
            60;
        int minTimeRequiredSecs = durationSecs - allowedEarlySecs;
        if (minTimeRequiredSecs < 0) minTimeRequiredSecs = 0;

        bool isAValidTime = a.result.timeSpentSeconds >= minTimeRequiredSecs;
        bool isBValidTime = b.result.timeSpentSeconds >= minTimeRequiredSecs;

        if (isAValidTime && !isBValidTime) return -1;
        if (!isAValidTime && isBValidTime) return 1;

        if (isAValidTime && isBValidTime) {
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

  String getSubjectName() =>
      subject.value?.name ??
          exam.value?.subjectId ??
          AppHelper.translate("subject_label");
  String getClassName(String classId) =>
      classroomsMap[classId]?.name ?? AppHelper.translate("unknown_class");

  bool validateExamAvailability(BuildContext context, String classroomId) {
    final currentExam = exam.value;
    if (currentExam == null) return false;

    if (activeResult != null) {
      if (isLockedToAnotherDevice(activeResult!)) {
        AppSnackbar.error(
          context,
          AppHelper.translate(
            "session_locked_on_other_device",
            args: [
              activeResult!.deviceInfo ?? AppHelper.translate("unknown_label")
            ],
          ),
        );
        return false;
      }
    }

    if (activeResult == null &&
        examResults.length >= currentExam.maxAttempts) {
      AppSnackbar.error(
          context, AppHelper.translate("max_exam_attempts_reached"));
      return false;
    }

    final schedule = currentExam.classSchedules[classroomId];
    if (schedule == null) {
      AppSnackbar.error(
          context, AppHelper.translate("no_exam_schedule_for_your_class"));
      return false;
    }

    final now = trueTimeNow;

    if (now.isBefore(schedule.start)) {
      AppSnackbar.error(
          context, AppHelper.translate("exam_not_available_yet_wait_schedule"));
      return false;
    }

    if (now.isAfter(schedule.end)) {
      AppSnackbar.error(
          context, AppHelper.translate("exam_time_ended_for_your_class"));
      return false;
    }

    return true;
  }

  Future<String?> _uploadFaceProof(Uint8List bytes, String studentId) async {
    try {
      final fileName =
          'face_verif_${studentId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = FirebaseStorage.instance
          .ref()
          .child('exam_proofs/$examId/$fileName');

      final uploadTask = await ref
          .putData(bytes, SettableMetadata(contentType: 'image/jpeg'))
          .timeout(const Duration(seconds: 10));
      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      debugPrint("Failed to upload face proof: $e");
      return null;
    }
  }

  Future<void> startExam(
      BuildContext context,
      String classroomId, {
        String? examResultId,
        String? enteredToken,
      }) async {
    final validToken = exam.value?.startToken;
    final requiresToken = validToken != null && validToken.trim().isNotEmpty;

    final requiresFaceAuth = (exam.value?.needsFaceVerification ?? false) &&
        (UniversalPlatform.isAndroid || UniversalPlatform.isIOS);

    if (requiresToken) {
      if (enteredToken == null || enteredToken.trim() != validToken.trim()) {
        AppSnackbar.error(context, AppHelper.translate("invalid_token_or_qr"));
        return;
      }
    }

    String? uploadedImageUrl;

    if (requiresFaceAuth) {
      final currentUser = userController.userData.value;
      if (currentUser == null || currentUser.id == null) return;

      try {
        final faceDoc = await dbRefs.userFacesRef.doc(currentUser.id).get();

        if (!faceDoc.exists) {
          AppSnackbar.error(
              context, AppHelper.translate("face_data_not_registered_desc"));
          return;
        }

        final faceData = UserFaceModel.fromFirestore(faceDoc);
        final List<double>? userEmbedding = faceData.embedding;

        if (userEmbedding == null || userEmbedding.isEmpty) {
          AppSnackbar.error(
              context, AppHelper.translate("invalid_face_vector_desc"));
          return;
        }

        final verifResult = await AppRoutes.pushScreen<Map<String, dynamic>>(
          context: context,
          child: FaceVerificationView(referenceEmbedding: userEmbedding),
        );

        if (verifResult == null || verifResult['isMatch'] != true) {
          AppSnackbar.error(context,
              AppHelper.translate("face_verification_failed_or_cancelled"));
          return;
        }

        final Uint8List? imageBytes = verifResult['imageBytes'];
        if (imageBytes != null) {
          AppSnackbar.info(context,
              AppHelper.translate("verification_success_uploading_proof"));
          uploadedImageUrl =
          await _uploadFaceProof(imageBytes, currentUser.id!);

          if (uploadedImageUrl == null) {
            AppSnackbar.error(context,
                AppHelper.translate("failed_to_upload_security_proof"));
            return;
          }
        }
      } catch (e) {
        debugPrint("Error fetching face data: $e");
        AppSnackbar.error(context, AppHelper.translate("biometric_load_error"));
        return;
      }
    }

    if (examResultId != null && uploadedImageUrl != null) {
      try {
        await dbRefs.examResultsRef
            .doc(examResultId)
            .update({
          'faceVerificationUrls':
          FieldValue.arrayUnion([uploadedImageUrl]),
        })
            .timeout(const Duration(seconds: 3), onTimeout: () {});
      } catch (e) {
        debugPrint("Failed to update face verification URLs: $e");
      }
    }

    if (context.mounted) {
      AppSnackbar.success(
        context,
        examResultId != null
            ? AppHelper.translate("resuming_exam_status")
            : AppHelper.translate("starting_exam_status"),
      );
    }

    AppRoutes.pushGlobalScreen(
      child: ExamPlayerScreen(
        examId: examId,
        examResultId: examResultId,
        classroomId: classroomId,
        examEventId: exam.value?.examEventId ?? '',
        initialFaceProofUrl: uploadedImageUrl,
        onExamSubmitted: (result) {
          _loadExamDetails();
        },
      ),
    );
  }

  Future<void> routeToStatistic(
      BuildContext context, ExamResultModel result) async {
    final currentExam = exam.value;
    if (currentExam == null) return;

    if (!currentExam.viewStatisticAfterExamFinish) {
      AppSnackbar.error(
          context, AppHelper.translate("statistics_not_enabled_for_exam"));
      return;
    }

    final schedule = currentExam.classSchedules[result.classroomId];
    if (schedule == null) {
      AppSnackbar.error(
          context, AppHelper.translate("class_exam_schedule_not_found"));
      return;
    }

    DateTime validTimeNow = trueTimeNow;
    if (!_isTimeCalibrated) {
      isLoading.value = true;
      try {
        final internetTime = await AppService.getInternetTime(returnUtc: false)
            .timeout(const Duration(seconds: 3), onTimeout: () => null);
        if (internetTime != null) {
          _timeOffset = internetTime.difference(DateTime.now());
          _isTimeCalibrated = true;
          validTimeNow = internetTime;
        }
      } catch (e) {
        debugPrint("Fallback to local calibrated time for statistic check: $e");
      } finally {
        isLoading.value = false;
      }
    }

    if (validTimeNow.isBefore(schedule.end)) {
      AppSnackbar.error(
        context,
        AppHelper.translate(
          "statistics_available_after_schedule_end",
          args: [DateFormat('dd MMM HH:mm').format(schedule.end)],
        ),
      );
      return;
    }

    final student = userController.userData.value;
    if (student == null) return;

    AppRoutes.pushGlobalScreen(
      child: ExamResultStatisticScreen(result: result, student: student),
    );
  }

  Future<void> printLeaderboardPdf(
      BuildContext context,
      String examTitle,
      List<LeaderboardItem> currentLeaderboard,
      ) async {
    if (currentLeaderboard.isEmpty) {
      AppSnackbar.info(
          context, AppHelper.translate("no_leaderboard_data_to_print"));
      return;
    }

    if (isPrinting.value) return;
    isPrinting.value = true;
    AppSnackbar.info(context, AppHelper.translate("preparing_pdf_document"));

    try {
      final currentExam = exam.value;
      final doc = pw.Document();
      final timestamp = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

      final topParticipants = currentLeaderboard.take(3).toList();
      LeaderboardItem? rank1 =
      topParticipants.isNotEmpty ? topParticipants[0] : null;
      LeaderboardItem? rank2 =
      topParticipants.length > 1 ? topParticipants[1] : null;
      LeaderboardItem? rank3 =
      topParticipants.length > 2 ? topParticipants[2] : null;

      String academicYear = currentExam?.academicYear ?? '-';
      String semester = currentExam?.semester ?? '-';
      String category = currentExam?.category ?? '-';
      String duration =
          '${currentExam?.durationMinutes ?? 0} ${AppHelper.translate("minutes_label")}';
      String kkm = '${currentExam?.passingGrade ?? 0}';
      String code =
      (currentExam?.code != null && currentExam!.code!.isNotEmpty)
          ? currentExam.code!
          : '-';

      DateTime? earliestStart;
      if (currentExam != null && currentExam.classSchedules.isNotEmpty) {
        for (var schedule in currentExam.classSchedules.values) {
          if (earliestStart == null || schedule.start.isBefore(earliestStart)) {
            earliestStart = schedule.start;
          }
        }
      }
      String dateStr = earliestStart != null
          ? DateFormat('dd MMMM yyyy, HH:mm').format(earliestStart)
          : '-';

      List<String> assignedClassNames = [];
      if (currentExam != null) {
        for (var classId in currentExam.assignedClassIds) {
          assignedClassNames.add(getClassName(classId));
        }
      }
      assignedClassNames.sort((a, b) => a.compareTo(b));
      String classesStr =
      assignedClassNames.isNotEmpty ? assignedClassNames.join(', ') : '-';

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
                  pw.Text(
                    '${AppHelper.translate("printed_on")}: $timestamp',
                    style: const pw.TextStyle(
                        fontSize: 8, color: PdfColors.grey),
                  ),
                  pw.Text(
                    '${AppHelper.translate("page_label")} ${context.pageNumber} / ${context.pagesCount}',
                    style: const pw.TextStyle(
                        fontSize: 8, color: PdfColors.grey),
                  ),
                ],
              ),
            );
          },
          build: (pw.Context context) {
            return [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    AppHelper.translate("exam_leaderboard_report_title")
                        .toUpperCase(),
                    style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    examTitle.toUpperCase(),
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.black,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Divider(
                      thickness: 1.5, color: PdfColors.black, height: 0),
                  pw.SizedBox(height: 1.5),
                  pw.Divider(
                      thickness: 0.5, color: PdfColors.black, height: 0),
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
                        _buildHeaderDetailRow(
                            AppHelper.translate("exam_code"), code),
                        _buildHeaderDetailRow(
                            AppHelper.translate("category"), category),
                        _buildHeaderDetailRow(
                          AppHelper.translate("academic_year_semester"),
                          '$academicYear / $semester',
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 16),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _buildHeaderDetailRow(
                            AppHelper.translate("start_time"), dateStr),
                        _buildHeaderDetailRow(
                          '${AppHelper.translate("duration_label")} / ${AppHelper.translate("passing_boundary")}',
                          '$duration  |  $kkm',
                        ),
                        _buildHeaderDetailRow(
                            AppHelper.translate("class_list"), classesStr),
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
                      if (rank2 != null)
                        _buildPdfPodiumPillar(
                            rank2, 2, PdfColor.fromHex('#9E9E9E'), 90),
                      if (rank2 != null) pw.SizedBox(width: 8),
                      if (rank1 != null)
                        _buildPdfPodiumPillar(
                            rank1, 1, PdfColor.fromHex('#F4C430'), 130),
                      if (rank3 != null) pw.SizedBox(width: 8),
                      if (rank3 != null)
                        _buildPdfPodiumPillar(
                            rank3, 3, PdfColor.fromHex('#CD7F32'), 60),
                    ],
                  ),
                ),
              pw.Text(
                AppHelper.translate("overall_exam_results_detail")
                    .toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.black,
                ),
              ),
              pw.SizedBox(height: 8),
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 9,
                  color: PdfColors.white,
                ),
                cellPadding:
                const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                headerPadding:
                const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                headerDecoration:
                const pw.BoxDecoration(color: PdfColors.blueGrey900),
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
                headers: [
                  '#',
                  AppHelper.translate("student_name"),
                  AppHelper.translate("class_label"),
                  AppHelper.translate("start_label"),
                  AppHelper.translate("finish_label"),
                  AppHelper.translate("duration_label"),
                  AppHelper.translate("violations_label"),
                  AppHelper.translate("score_percent_label"),
                ],
                data: List<List<dynamic>>.generate(
                    currentLeaderboard.length, (index) {
                  final item = currentLeaderboard[index];
                  final result = item.result;

                  String startTime = result.startAt != null
                      ? DateFormat('HH:mm').format(result.startAt!.toDate())
                      : '-';
                  String finishTime = result.finishAt != null
                      ? DateFormat('HH:mm').format(result.finishAt!.toDate())
                      : '-';
                  String duration =
                      "${(result.timeSpentSeconds / 60).toStringAsFixed(0)}m ${result.timeSpentSeconds % 60}s";
                  int suspicious = result.suspiciousAttempts +
                      (result.aiSuspiciousAttempts);

                  String formattedMark = result.markPercentage % 1 == 0
                      ? result.markPercentage.toInt().toString()
                      : result.markPercentage.toStringAsFixed(1);

                  return [
                    '${item.rank}',
                    result.studentName.isNotEmpty
                        ? result.studentName
                        : AppHelper.translate("unknown_student"),
                    result.classroomName.isNotEmpty
                        ? result.classroomName
                        : getClassName(result.classroomId),
                    startTime,
                    finishTime,
                    duration,
                    suspicious > 0
                        ? pw.Text(
                      '$suspicious x',
                      style: pw.TextStyle(
                        color: PdfColors.red700,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 9,
                      ),
                    )
                        : AppHelper.translate("safe_status"),
                    pw.Text(
                      formattedMark,
                      style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold, fontSize: 9),
                    ),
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
      if (context.mounted) {
        AppSnackbar.error(context,
            "${AppHelper.translate("failed_to_print_leaderboard_pdf")}: $e");
      }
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
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.black,
              ),
            ),
          ),
          pw.Text(' : ',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.black)),
          pw.Expanded(
            child: pw.Text(value,
                style:
                const pw.TextStyle(fontSize: 9, color: PdfColors.black)),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPdfPodiumPillar(
      LeaderboardItem item, int rank, PdfColor color, double height) {
    final double fixedWidth = rank == 1 ? 90.0 : 75.0;
    final String name = item.result.studentName.isNotEmpty
        ? item.result.studentName.split(' ').first
        : AppHelper.translate("student");

    final PdfColor colorSoft =
    PdfColor(color.red, color.green, color.blue, 0.2);
    final PdfColor colorBorder =
    PdfColor(color.red, color.green, color.blue, 0.5);

    String formattedMark = item.result.markPercentage % 1 == 0
        ? item.result.markPercentage.toInt().toString()
        : item.result.markPercentage.toStringAsFixed(1);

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
            style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold, color: color, fontSize: 16),
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Text(
          name,
          style: pw.TextStyle(
              fontSize: rank == 1 ? 12 : 10,
              fontWeight: pw.FontWeight.bold),
          maxLines: 1,
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          formattedMark,
          style: pw.TextStyle(
            fontSize: rank == 1 ? 12 : 10,
            fontWeight: pw.FontWeight.bold,
            color: color,
          ),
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