import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

enum ResultSortBy {
  studentName,
  startDate,
  endDate,
  finishDate,
  timeSpent,
  totalMark,
  suspiciousAttempt,
  numberOfAttempts,
  passingStatus,
}

String? resultSortByToString(ResultSortBy value) {
  switch (value) {
    case ResultSortBy.studentName:
      final translated = AppHelper.translate('student_name');
      return (translated.isNotEmpty && translated != 'student_name') ? translated.toTitleCase() : 'Nama Siswa';
    case ResultSortBy.startDate:
      return AppHelper.translate('start_date').toTitleCase();
    case ResultSortBy.endDate:
      return AppHelper.translate('end_date').toTitleCase();
    case ResultSortBy.finishDate:
      return AppHelper.translate('finish_date').toTitleCase();
    case ResultSortBy.timeSpent:
      return AppHelper.translate('time_spent').toTitleCase();
    case ResultSortBy.totalMark:
      return AppHelper.translate('total_mark').toTitleCase();
    case ResultSortBy.suspiciousAttempt:
      return AppHelper.translate('suspicious_attempt').toTitleCase();
    case ResultSortBy.numberOfAttempts:
      return AppHelper.translate('number_of_attempts').toTitleCase();
    case ResultSortBy.passingStatus:
      return AppHelper.translate('passing_status').toTitleCase();
  }
}

/// Aggregated statistics for a single question across all student attempts
/// (Supports randomized question pools where each question may appear in
/// different orders or subsets of attempts).
class QuizQuestionStatItem {
  final int number;
  final QuestionModel question;
  final int totalAttempts;
  final int correctCount;
  final int partialCount;
  final int wrongCount;
  final int skippedCount;
  final double totalEarnedMark;
  final double maxMark;
  final Map<String, int> optionSelectionCounts;

  const QuizQuestionStatItem({
    required this.number,
    required this.question,
    required this.totalAttempts,
    required this.correctCount,
    required this.partialCount,
    required this.wrongCount,
    required this.skippedCount,
    required this.totalEarnedMark,
    required this.maxMark,
    required this.optionSelectionCounts,
  });

  double get correctRate => totalAttempts > 0 ? (correctCount / totalAttempts) * 100.0 : 0.0;
  double get partialRate => totalAttempts > 0 ? (partialCount / totalAttempts) * 100.0 : 0.0;
  double get wrongRate => totalAttempts > 0 ? (wrongCount / totalAttempts) * 100.0 : 0.0;
  double get skippedRate => totalAttempts > 0 ? (skippedCount / totalAttempts) * 100.0 : 0.0;
  double get avgMark => totalAttempts > 0 ? totalEarnedMark / totalAttempts : 0.0;

  String get difficultyLabel {
    if (totalAttempts == 0) return 'Belum Ada Data';
    if (correctRate >= 75) return 'Mudah';
    if (correctRate >= 45) return 'Sedang';
    return 'Sulit';
  }

  /// Short preview snippet for cards, charts, and exports (when questions are randomized)
  String get previewSnippet {
    final text = QuizManagementController.extractQuestionPlainText(
      question,
      number: number,
    );
    return text.length > 65 ? '${text.substring(0, 65)}...' : text;
  }
}

class QuizManagementController extends GetxController {
  final String activityId;
  final String classroomId;
  final String programId;

  QuizManagementController({
    required this.activityId,
    required this.classroomId,
    required this.programId,
  });

  UserModel? get user => Get.find<UserController>().userData.value;
  StreamSubscription<QuerySnapshot>? resultStreamController;
  final dbRefs = Get.find<FirestoreReferences>();

  final listResults = RxList<QuizResultModel>([]);
  final listStudent = RxList<UserModel>([]);
  final listQuestions = RxList<QuestionModel>([]);

  /// O(1) indexed map of studentId -> sorted attempts (newest first)
  final resultsByStudentMap = RxMap<String, List<QuizResultModel>>({});

  /// In-memory cache of loaded QuestionModel items to avoid redundant Firestore reads
  final Map<String, QuestionModel> _questionCacheMap = {};

  final firstLoading = RxBool(true);
  final isLoadingQuestions = RxBool(false);
  final isExporting = RxBool(false);
  final isExportingPdf = RxBool(false);
  final exportStatusMessage = RxString('');

  // Default ordering: by studentName ascending (A -> Z)
  final sortBy = Rx<ResultSortBy>(ResultSortBy.studentName);
  final sortAscending = RxBool(true);

  // Filter & Search state
  final selectedFilter = RxString('All');
  final searchQuery = RxString('');

  @override
  void onInit() {
    super.onInit();
    _initDataAndStream();
  }

  @override
  void onClose() {
    resultStreamController?.cancel();
    super.onClose();
  }

  void setFilter(String filter) {
    selectedFilter.value = filter;
  }

  void setSearchQuery(String query) {
    searchQuery.value = query;
  }

  /// Initializes classroom student fetch and real-time quiz result stream concurrently
  Future<void> _initDataAndStream() async {
    firstLoading.value = true;
    try {
      await _fetchStudentsFromClassroom();
    } catch (e) {
      debugPrint('Error fetching classroom students: $e');
    }
    getResultsStream();
  }

  void getResultsStream() {
    resultStreamController?.cancel();

    final Query query = dbRefs.quizResultRef.where('activityId', isEqualTo: activityId).where('classroomId', isEqualTo: classroomId).where('programId', isEqualTo: programId);

    resultStreamController = query.snapshots().listen(
      (resultSnapshot) {
        if (firstLoading.value) {
          final initialList = resultSnapshot.docs.where((doc) => doc.exists).map((doc) => QuizResultModel.fromFirestore(doc)).toList();
          listResults.assignAll(initialList);
          _rebuildStudentResultsIndexAndSort();
          firstLoading.value = false;

          if (listResults.isNotEmpty) {
            unawaited(ensureQuestionsLoaded());
          }
          return;
        }

        bool hasChanges = false;
        for (final change in resultSnapshot.docChanges) {
          if (!change.doc.exists) continue;
          final result = QuizResultModel.fromFirestore(change.doc);

          switch (change.type) {
            case DocumentChangeType.added:
              final existingIdx = listResults.indexWhere((item) => item.id == result.id);
              if (existingIdx == -1) {
                listResults.insert(0, result);
                hasChanges = true;
              }
              break;
            case DocumentChangeType.modified:
              final idx = listResults.indexWhere((item) => item.id == result.id);
              if (idx != -1) {
                listResults[idx] = result;
              } else {
                listResults.insert(0, result);
              }
              hasChanges = true;
              break;
            case DocumentChangeType.removed:
              final idx = listResults.indexWhere((item) => item.id == result.id);
              if (idx != -1) {
                listResults.removeAt(idx);
                hasChanges = true;
              }
              break;
          }
        }

        if (hasChanges) {
          _rebuildStudentResultsIndexAndSort();
          unawaited(ensureQuestionsLoaded());
        }
      },
      onError: (Object error) {
        debugPrint('Error in quizResultRef stream: $error');
        firstLoading.value = false;
      },
    );
  }

  Future<void> _fetchStudentsFromClassroom() async {
    final students = await UserService.getStudentByClass(classroomId);
    students.sort(
      (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
    );
    listStudent.assignAll(students);
  }

  /// Rebuilds the O(1) `resultsByStudentMap` and applies current sorting
  void _rebuildStudentResultsIndexAndSort() {
    final grouped = <String, List<QuizResultModel>>{};
    for (final res in listResults) {
      final uid = res.userId ?? '';
      if (uid.isEmpty) continue;
      grouped.putIfAbsent(uid, () => <QuizResultModel>[]).add(res);
    }

    for (final entry in grouped.entries) {
      entry.value.sort(
        (a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()),
      );
    }

    resultsByStudentMap.assignAll(grouped);
    sort();
  }

  /// Loads `QuestionModel` items incrementally (only fetching uncached question IDs)
  Future<List<QuestionModel>> ensureQuestionsLoaded({
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) {
      _questionCacheMap.clear();
    }

    final uniqueQuestionIds = <String>[];
    for (final res in listResults) {
      for (final qId in (res.questions ?? [])) {
        final idStr = qId.toString().trim();
        if (idStr.isNotEmpty && !uniqueQuestionIds.contains(idStr)) {
          uniqueQuestionIds.add(idStr);
        }
      }
    }

    if (uniqueQuestionIds.isEmpty) {
      listQuestions.clear();
      return listQuestions;
    }

    final missingIds = uniqueQuestionIds.where((id) => !_questionCacheMap.containsKey(id)).toList();

    if (missingIds.isEmpty && listQuestions.length == uniqueQuestionIds.length) {
      return listQuestions;
    }

    if (isLoadingQuestions.value) {
      while (isLoadingQuestions.value) {
        await Future.delayed(const Duration(milliseconds: 60));
      }
      return listQuestions;
    }

    isLoadingQuestions.value = true;
    try {
      if (missingIds.isNotEmpty) {
        final fetched = await FirebaseService.getItemsByListId<QuestionModel>(
          collectionRef: dbRefs.questionRef,
          listIds: missingIds,
          fromFirestore: QuestionModel.fromFirestore,
        );
        for (final q in fetched) {
          _questionCacheMap[q.id] = q;
        }
      }

      final loadedQuestions = <QuestionModel>[];
      for (final qId in uniqueQuestionIds) {
        final q = _questionCacheMap[qId];
        if (q != null) loadedQuestions.add(q);
      }

      listQuestions.assignAll(loadedQuestions);
      return listQuestions;
    } catch (e) {
      debugPrint('Error loading quiz questions: $e');
      return listQuestions;
    } finally {
      isLoadingQuestions.value = false;
    }
  }

  /// Extracts readable plain text from `QuestionModel` (`prompt` & `questionContent`)
  static String extractQuestionPlainText(QuestionModel q, {int? number}) {
    final buffer = StringBuffer();

    if (q.prompt != null && q.prompt!.trim().isNotEmpty) {
      buffer.write(q.prompt!.trim());
    }

    if (q.questionContent != null && q.questionContent!.isNotEmpty) {
      for (final block in q.questionContent!) {
        if (block is String && block.trim().isNotEmpty) {
          if (buffer.isNotEmpty) buffer.write(' ');
          buffer.write(block.trim());
        } else if (block is Map) {
          final candidates = [
            block['text'],
            block['insert'],
            block['content'],
            block['value'],
            block['data'],
          ];
          for (final c in candidates) {
            if (c is String && c.trim().isNotEmpty) {
              if (buffer.isNotEmpty) buffer.write(' ');
              buffer.write(c.trim());
              break;
            }
          }
        }
      }
    }

    final cleaned = buffer.toString().replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\$\$?[^$]+\$\$?'), '[Rumus]').replaceAll(RegExp(r'[#*_`~>\[\]]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();

    if (cleaned.isNotEmpty) return cleaned;
    final typeStr = QuestionModel.questionTypeText(q.questionType) ?? 'Soal';
    return number != null ? 'Butir #$number ($typeStr)' : 'Butir Soal ($typeStr)';
  }

  /// Helper to determine if a specific question answer is skipped/unanswered
  static bool isAnswerSkipped(
    QuestionModel question,
    QuizResultAnswerModel? answer,
  ) {
    if (answer == null) return true;
    switch (question.questionType) {
      case QuestionType.mcqSingleAnswer:
      case QuestionType.mcqMultipleAnswer:
        return (answer.mcqAnswer ?? []).isEmpty;
      case QuestionType.crossWord:
        final list = (answer.crosswordAnswer ?? []).map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
        return list.isEmpty;
      case QuestionType.subjective:
        final text = (answer.subjectiveAnswer ?? '').trim();
        final file = (answer.answerFile ?? '').trim();
        return text.isEmpty && file.isEmpty;
      default:
        return (answer.mcqAnswer ?? []).isEmpty && (answer.subjectiveAnswer ?? '').trim().isEmpty && (answer.crosswordAnswer ?? []).isEmpty;
    }
  }

  /// Helper to classify a question answer into: 'correct', 'partial', 'wrong', or 'skipped'
  static String classifyAnswerStatus(
    QuestionModel question,
    QuizResultAnswerModel? answer,
  ) {
    if (isAnswerSkipped(question, answer)) return 'skipped';
    final earned = answer?.mark ?? 0.0;
    final max = (answer?.maxMark != null && (answer?.maxMark ?? 0) > 0) ? answer!.maxMark! : (question.mark ?? 1.0);

    if (earned >= max && max > 0) return 'correct';
    if (earned > 0 && earned < max) return 'partial';

    if (question.questionType == QuestionType.mcqSingleAnswer) {
      final correctIds = (question.mcqAnswers ?? []).map((e) => e.toString()).toList();
      final userIds = (answer?.mcqAnswer ?? []).map((e) => e.toString()).toList();
      if (correctIds.length == 1 && userIds.length == 1 && correctIds.first == userIds.first) {
        return 'correct';
      }
    }
    return 'wrong';
  }

  /// Computes per-question statistics across all finished/active quiz attempts.
  /// Matches by `question.id` so randomized question order or random question pools
  /// are aggregated accurately regardless of which position a student saw the question.
  List<QuizQuestionStatItem> computeQuestionStatistics({
    bool latestAttemptPerStudentOnly = false,
  }) {
    if (listQuestions.isEmpty) return [];

    List<QuizResultModel> targetResults;
    if (latestAttemptPerStudentOnly) {
      targetResults = resultsByStudentMap.values.where((list) => list.isNotEmpty).map((list) => list.first).toList();
    } else {
      targetResults = listResults.toList();
    }

    final stats = <QuizQuestionStatItem>[];

    for (int i = 0; i < listQuestions.length; i++) {
      final q = listQuestions[i];
      int attempts = 0;
      int correct = 0;
      int partial = 0;
      int wrong = 0;
      int skipped = 0;
      double totalEarned = 0.0;
      double maxMark = q.mark ?? 0.0;
      final optionCounts = <String, int>{};

      for (final opt in (q.mcqOptions ?? [])) {
        if (opt.id != null) {
          optionCounts[opt.id!] = 0;
        }
      }

      for (final res in targetResults) {
        final qIds = (res.questions ?? []).map((e) => e.toString()).toList();
        if (qIds.isNotEmpty && !qIds.contains(q.id)) continue;

        attempts++;

        Map<String, dynamic>? rawAns;
        for (final item in (res.answers ?? [])) {
          if (item is Map<String, dynamic> && item['questionId'] == q.id) {
            rawAns = item;
            break;
          } else if (item is Map && item['questionId'] == q.id) {
            rawAns = Map<String, dynamic>.from(item);
            break;
          }
        }

        final parsedAns = rawAns != null ? QuizResultAnswerModel.fromMap(rawAns) : null;
        if (parsedAns?.maxMark != null && parsedAns!.maxMark! > 0) {
          maxMark = parsedAns.maxMark!;
        }

        if (parsedAns != null && (parsedAns.mcqAnswer ?? []).isNotEmpty) {
          for (final selectedId in parsedAns.mcqAnswer!) {
            final key = selectedId.toString();
            optionCounts[key] = (optionCounts[key] ?? 0) + 1;
          }
        }

        final status = classifyAnswerStatus(q, parsedAns);
        if (status == 'skipped') {
          skipped++;
        } else if (status == 'correct') {
          correct++;
          totalEarned += (parsedAns?.mark ?? maxMark);
        } else if (status == 'partial') {
          partial++;
          totalEarned += (parsedAns?.mark ?? 0.0);
        } else {
          wrong++;
        }
      }

      stats.add(
        QuizQuestionStatItem(
          number: i + 1,
          question: q,
          totalAttempts: attempts,
          correctCount: correct,
          partialCount: partial,
          wrongCount: wrong,
          skippedCount: skipped,
          totalEarnedMark: totalEarned,
          maxMark: maxMark,
          optionSelectionCounts: optionCounts,
        ),
      );
    }

    return stats;
  }

  /// O(1) lookup for sorted results of a specific student (newest first)
  List<QuizResultModel> getStudentResults(String? studentId) {
    if (studentId == null) return const [];
    return resultsByStudentMap[studentId] ?? const [];
  }

  /// Gets the latest result for a student
  QuizResultModel? getPrimaryResultForStudent(String? studentId) {
    final results = getStudentResults(studentId);
    if (results.isEmpty) return null;
    return results.first;
  }

  /// Filtered students based on `selectedFilter` and `searchQuery`
  List<UserModel> get filteredStudents {
    final q = searchQuery.value.trim().toLowerCase();
    final filter = selectedFilter.value;

    return listStudent.where((student) {
      if (q.isNotEmpty) {
        final nameMatch = (student.name ?? '').toLowerCase().contains(q);
        final emailMatch = (student.email ?? '').toLowerCase().contains(q);
        if (!nameMatch && !emailMatch) return false;
      }

      if (filter == 'All') return true;

      final studentResults = getStudentResults(student.id);
      final latest = studentResults.isNotEmpty ? studentResults.first : null;

      switch (filter) {
        case 'Submitted':
          return latest != null && latest.status == QuizResultStatus.finish;
        case 'Passed':
          return latest != null && latest.status == QuizResultStatus.finish && (latest.isValidated ?? false) && latest.passingStatus == QuizResultPassingStatus.passed;
        case 'Failed':
          return latest != null && latest.status == QuizResultStatus.finish && (latest.isValidated ?? false) && latest.passingStatus == QuizResultPassingStatus.failed;
        case 'Validate':
          return latest != null && latest.status == QuizResultStatus.finish && !(latest.isValidated ?? false);
        case 'Working':
          return latest != null && latest.status != QuizResultStatus.finish;
        case 'Unattempted':
          return latest == null;
        default:
          return true;
      }
    }).toList();
  }

  void resetResult({required QuizResultModel result}) async {
    await dbRefs.quizResultRef.doc(result.id).delete();
  }

  void sort() {
    final epochZero = Timestamp.fromMillisecondsSinceEpoch(0);
    final studentData = listStudent.map((student) {
      final studentResults = getStudentResults(student.id);
      final latestResult = studentResults.isNotEmpty ? studentResults.first : null;
      final numberOfAttempts = studentResults.length;
      final totalMark = latestResult?.markPercentage ?? latestResult?.totalMark ?? 0.0;
      final timeSpent = latestResult?.timeSpent ?? 0;
      final suspiciousAttempt = latestResult?.suspiciousAttempted ?? 0;
      final startDate = latestResult?.startAt ?? epochZero;
      final endDate = latestResult?.endAt ?? epochZero;
      final finishDate = latestResult?.finishAt ?? epochZero;
      final passingStatus = latestResult != null && latestResult.status == QuizResultStatus.finish ? (latestResult.passingStatus == QuizResultPassingStatus.passed ? 2 : 1) : 0;

      return {
        'student': student,
        'studentName': (student.name ?? '').trim().toLowerCase(),
        'numberOfAttempts': numberOfAttempts,
        'totalMark': totalMark,
        'timeSpent': timeSpent,
        'suspiciousAttempt': suspiciousAttempt,
        'startDate': startDate,
        'endDate': endDate,
        'finishDate': finishDate,
        'passingStatus': passingStatus,
      };
    }).toList();

    studentData.sort((a, b) {
      int comparison;
      switch (sortBy.value) {
        case ResultSortBy.studentName:
          comparison = (a['studentName'] as String).compareTo(b['studentName'] as String);
          return sortAscending.value ? comparison : -comparison;
        case ResultSortBy.startDate:
          comparison = (a['startDate'] as Timestamp).compareTo(b['startDate'] as Timestamp);
          break;
        case ResultSortBy.endDate:
          comparison = (a['endDate'] as Timestamp).compareTo(b['endDate'] as Timestamp);
          break;
        case ResultSortBy.finishDate:
          comparison = (a['finishDate'] as Timestamp).compareTo(b['finishDate'] as Timestamp);
          break;
        case ResultSortBy.timeSpent:
          comparison = (a['timeSpent'] as int).compareTo(b['timeSpent'] as int);
          break;
        case ResultSortBy.totalMark:
          comparison = (a['totalMark'] as double).compareTo(b['totalMark'] as double);
          break;
        case ResultSortBy.suspiciousAttempt:
          comparison = (a['suspiciousAttempt'] as int).compareTo(b['suspiciousAttempt'] as int);
          break;
        case ResultSortBy.numberOfAttempts:
          comparison = (a['numberOfAttempts'] as int).compareTo(b['numberOfAttempts'] as int);
          break;
        case ResultSortBy.passingStatus:
          comparison = (a['passingStatus'] as int).compareTo(b['passingStatus'] as int);
          break;
      }

      if (comparison != 0) {
        return sortAscending.value ? comparison : -comparison;
      }
      return (a['studentName'] as String).compareTo(b['studentName'] as String);
    });

    listStudent.assignAll(
      studentData.map((data) => data['student'] as UserModel).toList(),
    );
  }

  void toggleSort(ResultSortBy newSortBy) {
    if (sortBy.value == newSortBy) {
      sortAscending.value = !sortAscending.value;
    } else {
      sortBy.value = newSortBy;
      sortAscending.value = (newSortBy == ResultSortBy.studentName);
    }
    sort();
  }

  // ===========================================================================
  // EXCEL EXPORT (Multi-Sheet: Rekap Siswa & Grafik + Analisis Butir Soal)
  // ===========================================================================

  String _buildUnicodeBar(double percentage, {int width = 16}) {
    final clamped = percentage.clamp(0.0, 100.0);
    final filled = ((clamped / 100.0) * width).round().clamp(0, width);
    final empty = width - filled;
    return '${'█' * filled}${'░' * empty} ${clamped.toStringAsFixed(0)}%';
  }

  void _setExcelCell(
    excel_package.Sheet sheet,
    int col,
    int row,
    dynamic value,
    excel_package.CellStyle style,
  ) {
    final cell = sheet.cell(
      excel_package.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
    );
    if (value is int) {
      cell.value = excel_package.IntCellValue(value);
    } else if (value is double) {
      cell.value = excel_package.DoubleCellValue(
        double.parse(value.toStringAsFixed(2)),
      );
    } else {
      cell.value = excel_package.TextCellValue(value?.toString() ?? '-');
    }
    cell.cellStyle = style;
  }

  Future<void> exportToExcel({BuildContext? context}) async {
    if (isExporting.value) return;
    isExporting.value = true;
    exportStatusMessage.value = 'Memuat data soal & hasil kuis...';

    try {
      await Future.delayed(const Duration(milliseconds: 60));
      await ensureQuestionsLoaded();

      exportStatusMessage.value = 'Menyusun lembar kerja & grafik Excel...';
      await Future.delayed(const Duration(milliseconds: 40));

      final excel = excel_package.Excel.createExcel();
      final defaultSheet = excel.getDefaultSheet();

      final borderThin = excel_package.Border(
        borderStyle: excel_package.BorderStyle.Thin,
        borderColorHex: excel_package.ExcelColor.fromHexString('FFE2E8F0'),
      );

      final titleStyle = excel_package.CellStyle(
        bold: true,
        fontSize: 14,
        fontColorHex: excel_package.ExcelColor.white,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('FF1E293B'),
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
      );

      final subHeaderStyle = excel_package.CellStyle(
        bold: true,
        fontSize: 10,
        fontColorHex: excel_package.ExcelColor.fromHexString('FF475569'),
        backgroundColorHex: excel_package.ExcelColor.fromHexString('FFF8FAFC'),
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
      );

      final sectionHeaderStyle = excel_package.CellStyle(
        bold: true,
        fontSize: 11,
        fontColorHex: excel_package.ExcelColor.fromHexString('FF1E293B'),
        backgroundColorHex: excel_package.ExcelColor.fromHexString('FFE0E7FF'),
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
      );

      final tableHeaderStyle = excel_package.CellStyle(
        bold: true,
        fontSize: 10,
        fontColorHex: excel_package.ExcelColor.white,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('FF4F46E5'),
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        leftBorder: borderThin,
        rightBorder: borderThin,
        topBorder: borderThin,
        bottomBorder: borderThin,
      );

      final baseCellStyle = excel_package.CellStyle(
        fontSize: 10,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        leftBorder: borderThin,
        rightBorder: borderThin,
        topBorder: borderThin,
        bottomBorder: borderThin,
      );

      final leftCellStyle = baseCellStyle.copyWith(
        horizontalAlignVal: excel_package.HorizontalAlign.Left,
      );

      final passStyle = baseCellStyle.copyWith(
        boldVal: true,
        fontColorHexVal: excel_package.ExcelColor.fromHexString('FF047857'),
        backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFECFDF5'),
      );

      final failStyle = baseCellStyle.copyWith(
        boldVal: true,
        fontColorHexVal: excel_package.ExcelColor.fromHexString('FFBE123C'),
        backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFFFF1F2'),
      );

      final warnStyle = baseCellStyle.copyWith(
        boldVal: true,
        fontColorHexVal: excel_package.ExcelColor.fromHexString('FFB45309'),
        backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFFFFBEB'),
      );

      final graphStyle = baseCellStyle.copyWith(
        horizontalAlignVal: excel_package.HorizontalAlign.Left,
        fontColorHexVal: excel_package.ExcelColor.fromHexString('FF4F46E5'),
      );

      // ────────────────────────────────────────────────────────────────────────
      // SHEET 1: REKAP NILAI & GRAFIK
      // ────────────────────────────────────────────────────────────────────────
      final sheetRekap = excel['Rekap & Grafik Nilai'];

      int totalStudents = listStudent.length;
      int submittedCount = 0;
      int passedCount = 0;
      int failedCount = 0;
      int needValidationCount = 0;
      int workingCount = 0;
      int unattemptedCount = 0;
      final scores = <double>[];

      for (final s in listStudent) {
        final sResults = getStudentResults(s.id);
        if (sResults.isEmpty) {
          unattemptedCount++;
        } else {
          final latest = sResults.first;
          if (latest.status == QuizResultStatus.finish) {
            submittedCount++;
            final sc = latest.markPercentage ?? 0.0;
            scores.add(sc);
            if (latest.isValidated ?? false) {
              if (latest.passingStatus == QuizResultPassingStatus.passed) {
                passedCount++;
              } else {
                failedCount++;
              }
            } else {
              needValidationCount++;
            }
          } else {
            workingCount++;
          }
        }
      }

      final avgScore = scores.isNotEmpty ? scores.reduce((a, b) => a + b) / scores.length : 0.0;
      final maxScore = scores.isNotEmpty ? scores.reduce(math.max) : 0.0;
      final minScore = scores.isNotEmpty ? scores.reduce(math.min) : 0.0;

      sheetRekap.merge(
        excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
        excel_package.CellIndex.indexByColumnRow(columnIndex: 15, rowIndex: 0),
      );
      _setExcelCell(
        sheetRekap,
        0,
        0,
        'LAPORAN MANAJEMEN KUIS & ANALISIS CAPAIAN SISWA',
        titleStyle,
      );
      sheetRekap.setRowHeight(0, 32);

      final nowStr = AppHelper.dateFormat(
        timestamp: Timestamp.now(),
        format: 'dd MMM yyyy, HH:mm',
      );
      sheetRekap.merge(
        excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1),
        excel_package.CellIndex.indexByColumnRow(columnIndex: 15, rowIndex: 1),
      );
      _setExcelCell(
        sheetRekap,
        0,
        1,
        'Dicetak: $nowStr  |  Total Siswa: $totalStudents  |  Selesai: $submittedCount  |  Lulus: $passedCount  |  Gagal: $failedCount  |  Rata-rata Skor: ${avgScore.toStringAsFixed(1)}%',
        subHeaderStyle,
      );
      sheetRekap.setRowHeight(1, 22);

      int r = 3;
      sheetRekap.merge(
        excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: r),
        excel_package.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: r),
      );
      _setExcelCell(
        sheetRekap,
        0,
        r,
        'DISTRIBUSI RENTANG NILAI & GRAFIK VISUAL',
        sectionHeaderStyle,
      );
      r++;

      final distHeaders = [
        'Rentang Nilai',
        'Kategori',
        'Jumlah Siswa',
        'Persentase',
        'Grafik Proporsi',
      ];
      for (int c = 0; c < distHeaders.length; c++) {
        _setExcelCell(sheetRekap, c, r, distHeaders[c], tableHeaderStyle);
      }
      r++;

      final buckets = [
        {
          'range': '86 - 100',
          'label': 'Sangat Baik (A)',
          'count': scores.where((s) => s >= 86).length,
        },
        {
          'range': '71 - 85',
          'label': 'Baik (B)',
          'count': scores.where((s) => s >= 71 && s < 86).length,
        },
        {
          'range': '56 - 70',
          'label': 'Cukup (C)',
          'count': scores.where((s) => s >= 56 && s < 71).length,
        },
        {
          'range': '41 - 55',
          'label': 'Kurang (D)',
          'count': scores.where((s) => s >= 41 && s < 56).length,
        },
        {
          'range': '0 - 40',
          'label': 'Perlu Bimbingan (E)',
          'count': scores.where((s) => s < 41).length,
        },
      ];

      for (final b in buckets) {
        final cnt = b['count'] as int;
        final pct = scores.isNotEmpty ? (cnt / scores.length) * 100.0 : 0.0;
        _setExcelCell(sheetRekap, 0, r, b['range'], baseCellStyle);
        _setExcelCell(sheetRekap, 1, r, b['label'], leftCellStyle);
        _setExcelCell(sheetRekap, 2, r, cnt, baseCellStyle);
        _setExcelCell(sheetRekap, 3, r, '${pct.toStringAsFixed(1)}%', baseCellStyle);
        _setExcelCell(sheetRekap, 4, r, _buildUnicodeBar(pct), graphStyle);
        r++;
      }

      _setExcelCell(sheetRekap, 8, 3, 'INDIKATOR STATISTIK KUIS', sectionHeaderStyle);
      _setExcelCell(sheetRekap, 9, 3, 'NILAI', sectionHeaderStyle);
      final kpiRows = [
        ['Total Peserta Kelas', '$totalStudents Siswa'],
        ['Sudah Mengumpulkan', '$submittedCount Siswa'],
        ['Lulus / Gagal / Validasi', '$passedCount / $failedCount / $needValidationCount'],
        ['Sedang Mengerjakan / Belum', '$workingCount / $unattemptedCount'],
        ['Rata-rata Nilai Kelas', '${avgScore.toStringAsFixed(1)}%'],
        ['Nilai Tertinggi / Terendah', '${maxScore.toStringAsFixed(1)}% / ${minScore.toStringAsFixed(1)}%'],
      ];
      for (int i = 0; i < kpiRows.length; i++) {
        _setExcelCell(sheetRekap, 8, 4 + i, kpiRows[i][0], leftCellStyle);
        _setExcelCell(sheetRekap, 9, 4 + i, kpiRows[i][1], baseCellStyle);
      }

      r += 2;
      sheetRekap.merge(
        excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: r),
        excel_package.CellIndex.indexByColumnRow(columnIndex: 15, rowIndex: r),
      );
      _setExcelCell(
        sheetRekap,
        0,
        r,
        'DAFTAR RINCIAN HASIL KUIS PER SISWA (SEMUA PERCOBAAN)',
        sectionHeaderStyle,
      );
      r++;

      final studentCols = [
        'No',
        'Nama Siswa',
        'Percobaan',
        'Status Kuis',
        'Status Lulus',
        'Skor (%)',
        'Poin Diperoleh',
        'Poin Maks',
        'Benar',
        'Salah',
        'Skip / Kosong',
        'Durasi',
        'Flags',
        'Waktu Mulai',
        'Waktu Selesai',
        'Grafik Capaian Skor',
      ];
      for (int c = 0; c < studentCols.length; c++) {
        _setExcelCell(sheetRekap, c, r, studentCols[c], tableHeaderStyle);
      }
      sheetRekap.setRowHeight(r, 26);
      r++;

      int studentNo = 1;
      for (final student in listStudent) {
        final sResults = getStudentResults(student.id);
        if (sResults.isEmpty) {
          _setExcelCell(sheetRekap, 0, r, studentNo, baseCellStyle);
          _setExcelCell(sheetRekap, 1, r, student.name ?? '-', leftCellStyle);
          _setExcelCell(sheetRekap, 2, r, '0x', baseCellStyle);
          _setExcelCell(sheetRekap, 3, r, 'BELUM MULAI', warnStyle);
          for (int c = 4; c < studentCols.length; c++) {
            _setExcelCell(sheetRekap, c, r, '-', baseCellStyle);
          }
          r++;
          studentNo++;
          continue;
        }

        for (int idx = 0; idx < sResults.length; idx++) {
          final res = sResults[idx];
          final attemptNo = sResults.length - idx;
          final pct = res.markPercentage ?? 0.0;

          int cCount = 0;
          int wCount = 0;
          int sCount = 0;
          final resQuestionIds = (res.questions ?? []).map((e) => e.toString()).toSet();

          if (listQuestions.isNotEmpty) {
            for (final q in listQuestions) {
              if (resQuestionIds.isNotEmpty && !resQuestionIds.contains(q.id)) {
                continue;
              }
              Map<String, dynamic>? rawAns;
              for (final a in (res.answers ?? [])) {
                if (a is Map && a['questionId'] == q.id) {
                  rawAns = Map<String, dynamic>.from(a);
                  break;
                }
              }
              final parsed = rawAns != null ? QuizResultAnswerModel.fromMap(rawAns) : null;
              final st = classifyAnswerStatus(q, parsed);
              if (st == 'skipped') {
                sCount++;
              } else if (st == 'correct') {
                cCount++;
              } else {
                wCount++;
              }
            }
          } else {
            final totalQ = res.questions?.length ?? 0;
            final ansCount = res.answers?.length ?? 0;
            sCount = math.max(0, totalQ - ansCount);
            cCount = ansCount;
          }

          String statusText = 'MENGERJAKAN';
          String passText = '-';
          excel_package.CellStyle statusCell = warnStyle;

          if (res.status == QuizResultStatus.finish) {
            statusText = (res.isValidated ?? false) ? 'SELESAI (VALID)' : 'PERLU VALIDASI';
            if (res.isValidated ?? false) {
              if (res.passingStatus == QuizResultPassingStatus.passed) {
                passText = 'LULUS';
                statusCell = passStyle;
              } else {
                passText = 'GAGAL';
                statusCell = failStyle;
              }
            } else {
              passText = 'MENUNGGU';
              statusCell = warnStyle;
            }
          }

          _setExcelCell(sheetRekap, 0, r, idx == 0 ? studentNo : '', baseCellStyle);
          _setExcelCell(sheetRekap, 1, r, student.name ?? '-', leftCellStyle);
          _setExcelCell(
            sheetRekap,
            2,
            r,
            '#$attemptNo dari ${sResults.length}',
            baseCellStyle,
          );
          _setExcelCell(sheetRekap, 3, r, statusText, statusCell);
          _setExcelCell(sheetRekap, 4, r, passText, statusCell);
          _setExcelCell(
            sheetRekap,
            5,
            r,
            double.parse(pct.toStringAsFixed(1)),
            baseCellStyle,
          );
          _setExcelCell(sheetRekap, 6, r, res.totalMark ?? 0.0, baseCellStyle);
          _setExcelCell(sheetRekap, 7, r, res.maxMark ?? 0.0, baseCellStyle);
          _setExcelCell(sheetRekap, 8, r, cCount, passStyle);
          _setExcelCell(sheetRekap, 9, r, wCount, failStyle);
          _setExcelCell(sheetRekap, 10, r, sCount, baseCellStyle);
          _setExcelCell(
            sheetRekap,
            11,
            r,
            res.timeSpent != null ? '${(res.timeSpent! / 60).toStringAsFixed(0)} mnt' : '-',
            baseCellStyle,
          );
          _setExcelCell(
            sheetRekap,
            12,
            r,
            res.suspiciousAttempted ?? 0,
            baseCellStyle,
          );
          _setExcelCell(
            sheetRekap,
            13,
            r,
            res.startAt != null
                ? AppHelper.dateFormat(
                    timestamp: res.startAt,
                    format: 'dd/MM/yy HH:mm',
                  )
                : '-',
            baseCellStyle,
          );
          _setExcelCell(
            sheetRekap,
            14,
            r,
            res.finishAt != null
                ? AppHelper.dateFormat(
                    timestamp: res.finishAt,
                    format: 'dd/MM/yy HH:mm',
                  )
                : '-',
            baseCellStyle,
          );
          _setExcelCell(sheetRekap, 15, r, _buildUnicodeBar(pct), graphStyle);
          r++;
        }
        studentNo++;
      }

      sheetRekap.setColumnWidth(0, 6);
      sheetRekap.setColumnWidth(1, 28);
      sheetRekap.setColumnWidth(2, 14);
      sheetRekap.setColumnWidth(3, 18);
      sheetRekap.setColumnWidth(4, 14);
      sheetRekap.setColumnWidth(5, 11);
      sheetRekap.setColumnWidth(6, 14);
      sheetRekap.setColumnWidth(7, 12);
      sheetRekap.setColumnWidth(8, 10);
      sheetRekap.setColumnWidth(9, 10);
      sheetRekap.setColumnWidth(10, 12);
      sheetRekap.setColumnWidth(11, 12);
      sheetRekap.setColumnWidth(12, 10);
      sheetRekap.setColumnWidth(13, 16);
      sheetRekap.setColumnWidth(14, 16);
      sheetRekap.setColumnWidth(15, 26);

      // ────────────────────────────────────────────────────────────────────────
      // SHEET 2: ANALISIS BUTIR SOAL (MENDUKUNG SOAL ACAK / BANK SOAL)
      // ────────────────────────────────────────────────────────────────────────
      final sheetSoal = excel['Analisis Butir Soal'];
      final qStats = computeQuestionStatistics();

      sheetSoal.merge(
        excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
        excel_package.CellIndex.indexByColumnRow(columnIndex: 11, rowIndex: 0),
      );
      _setExcelCell(
        sheetSoal,
        0,
        0,
        'LAPORAN ANALISIS BUTIR SOAL (MENDUKUNG URUTAN / BANK SOAL ACAK)',
        titleStyle,
      );
      sheetSoal.setRowHeight(0, 32);

      sheetSoal.merge(
        excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1),
        excel_package.CellIndex.indexByColumnRow(columnIndex: 11, rowIndex: 1),
      );
      _setExcelCell(
        sheetSoal,
        0,
        1,
        'Total Bank Soal: ${qStats.length} Butir  |  Total Percobaan Dianalisis: ${listResults.length} Attempt',
        subHeaderStyle,
      );
      sheetSoal.setRowHeight(1, 22);

      int rq = 3;
      if (qStats.isNotEmpty) {
        final topCorrect = [...qStats]..sort((a, b) => b.correctCount.compareTo(a.correctCount));
        final topWrong = [...qStats]..sort((a, b) => (b.wrongCount + b.partialCount).compareTo(a.wrongCount + a.partialCount));
        final topSkipped = [...qStats]..sort((a, b) => b.skippedCount.compareTo(a.skippedCount));

        sheetSoal.merge(
          excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rq),
          excel_package.CellIndex.indexByColumnRow(columnIndex: 11, rowIndex: rq),
        );
        _setExcelCell(
          sheetSoal,
          0,
          rq,
          'RINGKASAN SOROTAN SOAL (TOP 3 BENAR, SALAH & DI-SKIP)',
          sectionHeaderStyle,
        );
        rq++;

        final highlightHeaders = [
          'Kategori Sorotan',
          'Urutan #1',
          'Urutan #2',
          'Urutan #3',
        ];
        for (int c = 0; c < highlightHeaders.length; c++) {
          _setExcelCell(sheetSoal, c, rq, highlightHeaders[c], tableHeaderStyle);
        }
        rq++;

        String fmtTop(
          List<QuizQuestionStatItem> list,
          int idx,
          String Function(QuizQuestionStatItem) metric,
        ) {
          if (idx >= list.length) return '-';
          final item = list[idx];
          return '${item.previewSnippet} [${metric(item)}]';
        }

        _setExcelCell(sheetSoal, 0, rq, 'Paling Banyak Dijawab Benar', passStyle);
        for (int i = 0; i < 3; i++) {
          _setExcelCell(
            sheetSoal,
            1 + i,
            rq,
            fmtTop(
              topCorrect,
              i,
              (x) => '${x.correctCount}/${x.totalAttempts} Benar (${x.correctRate.toStringAsFixed(0)}%)',
            ),
            leftCellStyle,
          );
        }
        rq++;

        _setExcelCell(sheetSoal, 0, rq, 'Paling Banyak Dijawab Salah', failStyle);
        for (int i = 0; i < 3; i++) {
          _setExcelCell(
            sheetSoal,
            1 + i,
            rq,
            fmtTop(
              topWrong,
              i,
              (x) => '${x.wrongCount + x.partialCount}/${x.totalAttempts} Salah (${x.wrongRate.toStringAsFixed(0)}%)',
            ),
            leftCellStyle,
          );
        }
        rq++;

        _setExcelCell(
          sheetSoal,
          0,
          rq,
          'Paling Banyak Di-skip / Kosong',
          warnStyle,
        );
        for (int i = 0; i < 3; i++) {
          _setExcelCell(
            sheetSoal,
            1 + i,
            rq,
            fmtTop(
              topSkipped,
              i,
              (x) => '${x.skippedCount}/${x.totalAttempts} Skip (${x.skippedRate.toStringAsFixed(0)}%)',
            ),
            leftCellStyle,
          );
        }
        rq += 2;
      }

      final qHeaders = [
        'No',
        'Tipe Soal',
        'Cuplikan Isi Pertanyaan',
        'Bobot Maks',
        'Jml Muncul',
        'Jml Benar',
        'Jml Salah',
        'Jml Skip / Kosong',
        '% Benar',
        '% Salah',
        '% Skip',
        'Tingkat Kesulitan & Grafik Akurasi',
      ];
      for (int c = 0; c < qHeaders.length; c++) {
        _setExcelCell(sheetSoal, c, rq, qHeaders[c], tableHeaderStyle);
      }
      sheetSoal.setRowHeight(rq, 26);
      rq++;

      for (final item in qStats) {
        final rawText = extractQuestionPlainText(item.question, number: item.number);
        final preview = rawText.length > 75 ? '${rawText.substring(0, 75)}...' : rawText;
        final qType = QuestionModel.questionTypeText(item.question.questionType) ?? 'SOAL';

        _setExcelCell(sheetSoal, 0, rq, '#${item.number}', baseCellStyle);
        _setExcelCell(sheetSoal, 1, rq, qType, baseCellStyle);
        _setExcelCell(sheetSoal, 2, rq, preview, leftCellStyle);
        _setExcelCell(sheetSoal, 3, rq, item.maxMark, baseCellStyle);
        _setExcelCell(sheetSoal, 4, rq, item.totalAttempts, baseCellStyle);
        _setExcelCell(sheetSoal, 5, rq, item.correctCount, passStyle);
        _setExcelCell(
          sheetSoal,
          6,
          rq,
          item.wrongCount + item.partialCount,
          failStyle,
        );
        _setExcelCell(sheetSoal, 7, rq, item.skippedCount, warnStyle);
        _setExcelCell(
          sheetSoal,
          8,
          rq,
          '${item.correctRate.toStringAsFixed(1)}%',
          baseCellStyle,
        );
        _setExcelCell(
          sheetSoal,
          9,
          rq,
          '${item.wrongRate.toStringAsFixed(1)}%',
          baseCellStyle,
        );
        _setExcelCell(
          sheetSoal,
          10,
          rq,
          '${item.skippedRate.toStringAsFixed(1)}%',
          baseCellStyle,
        );
        _setExcelCell(
          sheetSoal,
          11,
          rq,
          '[${item.difficultyLabel.toUpperCase()}] ${_buildUnicodeBar(item.correctRate, width: 12)}',
          graphStyle,
        );
        rq++;
      }

      sheetSoal.setColumnWidth(0, 10);
      sheetSoal.setColumnWidth(1, 22);
      sheetSoal.setColumnWidth(2, 46);
      sheetSoal.setColumnWidth(3, 12);
      sheetSoal.setColumnWidth(4, 14);
      sheetSoal.setColumnWidth(5, 12);
      sheetSoal.setColumnWidth(6, 12);
      sheetSoal.setColumnWidth(7, 16);
      sheetSoal.setColumnWidth(8, 12);
      sheetSoal.setColumnWidth(9, 12);
      sheetSoal.setColumnWidth(10, 12);
      sheetSoal.setColumnWidth(11, 30);

      if (defaultSheet != null && defaultSheet != 'Rekap & Grafik Nilai' && excel.tables.containsKey(defaultSheet)) {
        excel.delete(defaultSheet);
      }

      exportStatusMessage.value = 'Menyimpan file Excel...';
      await Future.delayed(const Duration(milliseconds: 30));

      final fileBytes = excel.save();
      if (fileBytes != null) {
        final ts = DateTime.now().millisecondsSinceEpoch;
        await FileSaver.instance.saveFile(
          name: 'Laporan_Kuis_${activityId}_$ts',
          bytes: Uint8List.fromList(fileBytes),
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      }
    } catch (e) {
      debugPrint('Error exporting quiz Excel: $e');
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengekspor Excel: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      isExporting.value = false;
      exportStatusMessage.value = '';
    }
  }

  // ===========================================================================
  // PURE-DART INFINITE-RESOLUTION VECTOR PDF 1.4 EXPORT
  // ===========================================================================

  Future<void> exportToPdf({BuildContext? context}) async {
    if (isExportingPdf.value) return;
    isExportingPdf.value = true;
    exportStatusMessage.value = 'Memuat statistik soal & merender grafik vektor PDF...';

    try {
      await Future.delayed(const Duration(milliseconds: 60));
      await ensureQuestionsLoaded();

      final qStats = computeQuestionStatistics();
      final pdfBytes = _generateQuizVectorPdfBytes(qStats);

      exportStatusMessage.value = 'Menyimpan dokumen PDF...';
      await Future.delayed(const Duration(milliseconds: 30));

      final ts = DateTime.now().millisecondsSinceEpoch;
      await FileSaver.instance.saveFile(
        name: 'Laporan_Kuis_Vektor_${activityId}_$ts',
        bytes: pdfBytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
    } catch (e) {
      debugPrint('Error exporting quiz PDF: $e');
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengekspor PDF: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      isExportingPdf.value = false;
      exportStatusMessage.value = '';
    }
  }

  Uint8List _generateQuizVectorPdfBytes(List<QuizQuestionStatItem> qStats) {
    const double pageW = 841.89; // A4 Landscape
    const double pageH = 595.28;
    const double margin = 28.0;
    final contentW = pageW - (margin * 2);

    final pages = <StringBuffer>[];
    late StringBuffer currentBuf;
    double curY = margin;

    void startNewPage({bool isFirstPage = false}) {
      currentBuf = StringBuffer();
      pages.add(currentBuf);
      curY = margin;

      _pdfRect(
        currentBuf,
        margin,
        curY,
        contentW,
        isFirstPage ? 48 : 34,
        fillRgb: [0.118, 0.161, 0.231],
        radius: 6,
      );
      _pdfText(
        currentBuf,
        margin + 14,
        curY + (isFirstPage ? 19 : 21),
        'LAPORAN MANAJEMEN KUIS & STATISTIK BUTIR SOAL',
        fontSize: isFirstPage ? 13 : 10,
        bold: true,
        rgb: [1, 1, 1],
      );
      final printedAt = AppHelper.dateFormat(
        timestamp: Timestamp.now(),
        format: 'dd MMM yyyy, HH:mm',
      );
      if (isFirstPage) {
        _pdfText(
          currentBuf,
          margin + 14,
          curY + 35,
          'Dicetak: $printedAt   |   Total Siswa: ${listStudent.length}   |   Total Bank Soal: ${qStats.length} Butir',
          fontSize: 8.5,
          rgb: [0.796, 0.835, 0.882],
        );
      }
      _pdfText(
        currentBuf,
        pageW - margin - 95,
        curY + (isFirstPage ? 27 : 21),
        'Halaman ${pages.length}',
        fontSize: 8.5,
        bold: true,
        rgb: [0.796, 0.835, 0.882],
      );
      curY += (isFirstPage ? 58 : 44);
    }

    void ensureSpace(double neededHeight) {
      if (curY + neededHeight > pageH - margin) {
        startNewPage();
      }
    }

    int totalStudents = listStudent.length;
    int passedCount = 0;
    int failedCount = 0;
    int validateCount = 0;
    int workingCount = 0;
    int unattemptedCount = 0;
    final scores = <double>[];

    for (final s in listStudent) {
      final resList = getStudentResults(s.id);
      if (resList.isEmpty) {
        unattemptedCount++;
      } else {
        final latest = resList.first;
        if (latest.status == QuizResultStatus.finish) {
          scores.add(latest.markPercentage ?? 0.0);
          if (latest.isValidated ?? false) {
            if (latest.passingStatus == QuizResultPassingStatus.passed) {
              passedCount++;
            } else {
              failedCount++;
            }
          } else {
            validateCount++;
          }
        } else {
          workingCount++;
        }
      }
    }

    final avgScore = scores.isNotEmpty ? scores.reduce((a, b) => a + b) / scores.length : 0.0;
    final maxScore = scores.isNotEmpty ? scores.reduce(math.max) : 0.0;

    startNewPage(isFirstPage: true);

    // ────────────────────────────────────────────────────────────────────────
    // SECTION 1: VECTOR ANALYTICS DASHBOARD (DONUT CHART + SCORE HISTOGRAM)
    // ────────────────────────────────────────────────────────────────────────
    const double dashH = 148.0;
    final leftCardW = contentW * 0.46;
    final rightCardW = contentW * 0.52;
    final rightCardX = margin + contentW - rightCardW;

    _pdfRect(
      currentBuf,
      margin,
      curY,
      leftCardW,
      dashH,
      fillRgb: [0.973, 0.980, 0.988],
      strokeRgb: [0.886, 0.910, 0.941],
      radius: 6,
    );
    _pdfText(
      currentBuf,
      margin + 12,
      curY + 16,
      'PROPORSI STATUS CAPAIAN SISWA (VEKTOR)',
      fontSize: 8.5,
      bold: true,
      rgb: [0.278, 0.333, 0.412],
    );

    final donutCx = margin + 68.0;
    final donutCy = curY + 84.0;
    final safeTotal = math.max(1, totalStudents).toDouble();

    _pdfDrawDonutChart(
      currentBuf,
      cx: donutCx,
      cy: donutCy,
      outerR: 44.0,
      innerR: 27.0,
      segments: [
        _PdfDonutSegment(passedCount / safeTotal, [0.063, 0.725, 0.506]),
        _PdfDonutSegment(failedCount / safeTotal, [0.957, 0.247, 0.369]),
        _PdfDonutSegment(validateCount / safeTotal, [0.961, 0.620, 0.043]),
        _PdfDonutSegment(workingCount / safeTotal, [0.231, 0.510, 0.965]),
        _PdfDonutSegment(unattemptedCount / safeTotal, [0.796, 0.835, 0.882]),
      ],
    );

    _pdfText(
      currentBuf,
      donutCx - 16,
      donutCy + 2,
      '${avgScore.toStringAsFixed(0)}%',
      fontSize: 11,
      bold: true,
      rgb: [0.118, 0.161, 0.231],
    );
    _pdfText(
      currentBuf,
      donutCx - 15,
      donutCy + 11,
      'RATA2',
      fontSize: 6.5,
      rgb: [0.392, 0.455, 0.545],
    );

    final legendItems = [
      {
        'label': 'Lulus ($passedCount)',
        'color': [0.063, 0.725, 0.506],
      },
      {
        'label': 'Gagal ($failedCount)',
        'color': [0.957, 0.247, 0.369],
      },
      {
        'label': 'Perlu Validasi ($validateCount)',
        'color': [0.961, 0.620, 0.043],
      },
      {
        'label': 'Mengerjakan ($workingCount)',
        'color': [0.231, 0.510, 0.965],
      },
      {
        'label': 'Belum Mulai ($unattemptedCount)',
        'color': [0.580, 0.639, 0.722],
      },
    ];
    double legY = curY + 38.0;
    for (final item in legendItems) {
      final c = item['color'] as List<double>;
      _pdfRect(currentBuf, margin + 132, legY - 6, 8, 8, fillRgb: c, radius: 2);
      _pdfText(
        currentBuf,
        margin + 145,
        legY,
        item['label'] as String,
        fontSize: 8,
        rgb: [0.200, 0.255, 0.333],
      );
      legY += 17.0;
    }

    _pdfText(
      currentBuf,
      margin + 132,
      legY + 4,
      'Skor Tertinggi: ${maxScore.toStringAsFixed(1)}%',
      fontSize: 8,
      bold: true,
      rgb: [0.310, 0.275, 0.898],
    );

    _pdfRect(
      currentBuf,
      rightCardX,
      curY,
      rightCardW,
      dashH,
      fillRgb: [0.973, 0.980, 0.988],
      strokeRgb: [0.886, 0.910, 0.941],
      radius: 6,
    );
    _pdfText(
      currentBuf,
      rightCardX + 12,
      curY + 16,
      'DISTRIBUSI NILAI & TINGKAT KESULITAN SOAL',
      fontSize: 8.5,
      bold: true,
      rgb: [0.278, 0.333, 0.412],
    );

    final distBuckets = [
      {
        'label': '86-100 (A)',
        'cnt': scores.where((s) => s >= 86).length,
        'rgb': [0.063, 0.725, 0.506],
      },
      {
        'label': '71-85 (B)',
        'cnt': scores.where((s) => s >= 71 && s < 86).length,
        'rgb': [0.231, 0.510, 0.965],
      },
      {
        'label': '56-70 (C)',
        'cnt': scores.where((s) => s >= 56 && s < 71).length,
        'rgb': [0.961, 0.620, 0.043],
      },
      {
        'label': '0-55 (D/E)',
        'cnt': scores.where((s) => s < 56).length,
        'rgb': [0.957, 0.247, 0.369],
      },
    ];

    double barY = curY + 34.0;
    final maxBucketCnt = math.max(
      1,
      distBuckets.map((e) => e['cnt'] as int).fold<int>(0, math.max),
    );
    for (final b in distBuckets) {
      final cnt = b['cnt'] as int;
      final rgb = b['rgb'] as List<double>;
      final ratio = (cnt / maxBucketCnt).clamp(0.0, 1.0);
      _pdfText(
        currentBuf,
        rightCardX + 12,
        barY + 8,
        b['label'] as String,
        fontSize: 7.5,
        rgb: [0.278, 0.333, 0.412],
      );
      const double trackW = 175.0;
      _pdfRect(
        currentBuf,
        rightCardX + 70,
        barY,
        trackW,
        10,
        fillRgb: [0.886, 0.910, 0.941],
        radius: 3,
      );
      if (ratio > 0) {
        _pdfRect(
          currentBuf,
          rightCardX + 70,
          barY,
          math.max(4.0, trackW * ratio),
          10,
          fillRgb: rgb,
          radius: 3,
        );
      }
      _pdfText(
        currentBuf,
        rightCardX + 70 + trackW + 8,
        barY + 8,
        '$cnt Siswa',
        fontSize: 7.5,
        bold: true,
        rgb: [0.118, 0.161, 0.231],
      );
      barY += 18.0;
    }

    if (qStats.isNotEmpty) {
      final easyCnt = qStats.where((q) => q.difficultyLabel == 'Mudah').length;
      final medCnt = qStats.where((q) => q.difficultyLabel == 'Sedang').length;
      final hardCnt = qStats.where((q) => q.difficultyLabel == 'Sulit').length;

      _pdfRect(
        currentBuf,
        rightCardX + 12,
        curY + 110,
        rightCardW - 24,
        28,
        fillRgb: [0.933, 0.949, 1.0],
        radius: 4,
      );
      _pdfText(
        currentBuf,
        rightCardX + 18,
        curY + 122,
        'Komposisi Bank Soal (${qStats.length} Butir):   Mudah: $easyCnt Soal   |   Sedang: $medCnt Soal   |   Sulit: $hardCnt Soal',
        fontSize: 7.5,
        bold: true,
        rgb: [0.247, 0.216, 0.788],
      );
      _pdfText(
        currentBuf,
        rightCardX + 18,
        curY + 132,
        'Mendukung pengacakan soal (setiap butir dianalisis berdasarkan ID soal dan jumlah siswa yang menerima soal tersebut).',
        fontSize: 6.8,
        rgb: [0.392, 0.455, 0.545],
      );
    }

    curY += dashH + 14.0;

    // ────────────────────────────────────────────────────────────────────────
    // SECTION 2: QUESTION ITEM STATISTICS TABLE (WITH VECTOR STACKED BARS)
    // ────────────────────────────────────────────────────────────────────────
    if (qStats.isNotEmpty) {
      ensureSpace(55);
      _pdfText(
        currentBuf,
        margin,
        curY + 10,
        'ANALISIS STATISTIK BUTIR SOAL (${qStats.length} BUTIR SOAL)',
        fontSize: 9.5,
        bold: true,
        rgb: [0.118, 0.161, 0.231],
      );
      curY += 16;

      final qColWidths = <double>[
        32.0,
        66.0,
        215.0,
        42.0,
        44.0,
        44.0,
        44.0,
        44.0,
        52.0,
        54.0,
        contentW - (32 + 66 + 215 + 42 + 44 + 44 + 44 + 44 + 52 + 54),
      ];
      final qHeaders = [
        'NO',
        'TIPE',
        'CUPLIKAN ISI PERTANYAAN',
        'POIN',
        'MUNCUL',
        'BENAR',
        'SALAH',
        'SKIP',
        'AKURASI',
        'LEVEL',
        'GRAFIK (BENAR / SALAH / SKIP)',
      ];

      void drawQuestionHeader() {
        _pdfRect(
          currentBuf,
          margin,
          curY,
          contentW,
          20,
          fillRgb: [0.310, 0.275, 0.898],
          radius: 3,
        );
        double cx = margin;
        for (int i = 0; i < qHeaders.length; i++) {
          _pdfText(
            currentBuf,
            cx + 4,
            curY + 13,
            qHeaders[i],
            fontSize: 7.0,
            bold: true,
            rgb: [1, 1, 1],
          );
          cx += qColWidths[i];
        }
        curY += 20;
      }

      drawQuestionHeader();

      for (int i = 0; i < qStats.length; i++) {
        if (curY + 18 > pageH - margin) {
          startNewPage();
          drawQuestionHeader();
        }
        final item = qStats[i];
        final isEven = i % 2 == 0;
        _pdfRect(
          currentBuf,
          margin,
          curY,
          contentW,
          17,
          fillRgb: isEven ? [0.984, 0.988, 0.996] : [1, 1, 1],
          strokeRgb: [0.910, 0.929, 0.953],
        );

        final rawQ = extractQuestionPlainText(item.question, number: item.number);
        final snippet = rawQ.length > 44 ? '${rawQ.substring(0, 44)}...' : rawQ;
        final qTypeShort = (QuestionModel.questionTypeText(item.question.questionType) ?? 'Soal').replaceAll('MC (Single Answer)', 'PG Tunggal').replaceAll('MC (Multi Answers)', 'PG Kompleks').replaceAll('Subjective', 'Esai / Uraian').replaceAll('CrossWord', 'Teka-Teki');

        double cx = margin;
        final rowCells = [
          '#${item.number}',
          qTypeShort,
          snippet,
          item.maxMark.toStringAsFixed(1),
          '${item.totalAttempts}',
          '${item.correctCount}',
          '${item.wrongCount + item.partialCount}',
          '${item.skippedCount}',
          '${item.correctRate.toStringAsFixed(0)}%',
          item.difficultyLabel.toUpperCase(),
        ];

        for (int c = 0; c < rowCells.length; c++) {
          List<double> txtRgb = [0.118, 0.161, 0.231];
          bool isBold = c == 0 || c == 8 || c == 9;
          if (c == 5) txtRgb = [0.047, 0.522, 0.369];
          if (c == 6) txtRgb = [0.745, 0.071, 0.235];
          if (c == 7) txtRgb = [0.706, 0.325, 0.035];
          _pdfText(
            currentBuf,
            cx + 4,
            curY + 11.5,
            rowCells[c],
            fontSize: 7.0,
            bold: isBold,
            rgb: txtRgb,
          );
          cx += qColWidths[c];
        }

        final barW = qColWidths.last - 12.0;
        final barX = cx + 6.0;
        final barY = curY + 4.5;
        _pdfRect(
          currentBuf,
          barX,
          barY,
          barW,
          8,
          fillRgb: [0.886, 0.910, 0.941],
          radius: 2,
        );

        if (item.totalAttempts > 0) {
          final wCorrect = (item.correctCount / item.totalAttempts) * barW;
          final wWrong = ((item.wrongCount + item.partialCount) / item.totalAttempts) * barW;
          final wSkip = (item.skippedCount / item.totalAttempts) * barW;
          double segX = barX;
          if (wCorrect > 0.5) {
            _pdfRect(
              currentBuf,
              segX,
              barY,
              wCorrect,
              8,
              fillRgb: [0.063, 0.725, 0.506],
            );
            segX += wCorrect;
          }
          if (wWrong > 0.5) {
            _pdfRect(
              currentBuf,
              segX,
              barY,
              wWrong,
              8,
              fillRgb: [0.957, 0.247, 0.369],
            );
            segX += wWrong;
          }
          if (wSkip > 0.5) {
            _pdfRect(
              currentBuf,
              segX,
              barY,
              wSkip,
              8,
              fillRgb: [0.643, 0.702, 0.780],
            );
          }
        }

        curY += 17;
      }
      curY += 16;
    }

    // ────────────────────────────────────────────────────────────────────────
    // SECTION 3: STUDENT RESULTS TABLE (WITH VECTOR SCORE BARS)
    // ────────────────────────────────────────────────────────────────────────
    ensureSpace(55);
    _pdfText(
      currentBuf,
      margin,
      curY + 10,
      'DAFTAR CAPAIAN KUIS PER SISWA (${listStudent.length} SISWA)',
      fontSize: 9.5,
      bold: true,
      rgb: [0.118, 0.161, 0.231],
    );
    curY += 16;

    final sColWidths = <double>[
      28.0,
      175.0,
      52.0,
      78.0,
      48.0,
      48.0,
      48.0,
      54.0,
      46.0,
      56.0,
      contentW - (28 + 175 + 52 + 78 + 48 + 48 + 48 + 54 + 46 + 56),
    ];
    final sHeaders = [
      'NO',
      'NAMA SISWA',
      'ATTEMPT',
      'STATUS',
      'BENAR',
      'SALAH',
      'SKIP',
      'DURASI',
      'FLAGS',
      'SKOR (%)',
      'GRAFIK CAPAIAN SKOR',
    ];

    void drawStudentHeader() {
      _pdfRect(
        currentBuf,
        margin,
        curY,
        contentW,
        20,
        fillRgb: [0.118, 0.161, 0.231],
        radius: 3,
      );
      double cx = margin;
      for (int i = 0; i < sHeaders.length; i++) {
        _pdfText(
          currentBuf,
          cx + 5,
          curY + 13,
          sHeaders[i],
          fontSize: 7.2,
          bold: true,
          rgb: [1, 1, 1],
        );
        cx += sColWidths[i];
      }
      curY += 20;
    }

    drawStudentHeader();

    for (int i = 0; i < listStudent.length; i++) {
      if (curY + 18 > pageH - margin) {
        startNewPage();
        drawStudentHeader();
      }

      final student = listStudent[i];
      final sResults = getStudentResults(student.id);
      final latest = sResults.isNotEmpty ? sResults.first : null;
      final isEven = i % 2 == 0;

      _pdfRect(
        currentBuf,
        margin,
        curY,
        contentW,
        17,
        fillRgb: isEven ? [0.984, 0.988, 0.996] : [1, 1, 1],
        strokeRgb: [0.910, 0.929, 0.953],
      );

      int cCount = 0;
      int wCount = 0;
      int sCount = 0;
      if (latest != null && listQuestions.isNotEmpty) {
        final resQIds = (latest.questions ?? []).map((e) => e.toString()).toSet();
        for (final q in listQuestions) {
          if (resQIds.isNotEmpty && !resQIds.contains(q.id)) continue;
          Map<String, dynamic>? rawAns;
          for (final a in (latest.answers ?? [])) {
            if (a is Map && a['questionId'] == q.id) {
              rawAns = Map<String, dynamic>.from(a);
              break;
            }
          }
          final parsed = rawAns != null ? QuizResultAnswerModel.fromMap(rawAns) : null;
          final st = classifyAnswerStatus(q, parsed);
          if (st == 'skipped') {
            sCount++;
          } else if (st == 'correct') {
            cCount++;
          } else {
            wCount++;
          }
        }
      }

      String statusLabel = 'BELUM MULAI';
      List<double> statusRgb = [0.580, 0.639, 0.722];
      if (latest != null) {
        if (latest.status == QuizResultStatus.finish) {
          if (latest.isValidated ?? false) {
            if (latest.passingStatus == QuizResultPassingStatus.passed) {
              statusLabel = 'LULUS';
              statusRgb = [0.047, 0.522, 0.369];
            } else {
              statusLabel = 'GAGAL';
              statusRgb = [0.745, 0.071, 0.235];
            }
          } else {
            statusLabel = 'VALIDASI';
            statusRgb = [0.706, 0.325, 0.035];
          }
        } else {
          statusLabel = 'PROGRES';
          statusRgb = [0.145, 0.388, 0.922];
        }
      }

      final scoreVal = latest?.markPercentage ?? 0.0;
      final nameStr = (student.name ?? 'Siswa').length > 30 ? '${(student.name ?? 'Siswa').substring(0, 30)}...' : (student.name ?? 'Siswa');

      final rowVals = [
        '${i + 1}',
        nameStr,
        sResults.isEmpty ? '0x' : '${sResults.length}x',
        statusLabel,
        latest == null ? '-' : '$cCount',
        latest == null ? '-' : '$wCount',
        latest == null ? '-' : '$sCount',
        latest?.timeSpent != null ? '${(latest!.timeSpent! / 60).toStringAsFixed(0)} mnt' : '-',
        latest == null ? '-' : '${latest.suspiciousAttempted ?? 0}',
        latest == null ? '-' : '${scoreVal.toStringAsFixed(1)}%',
      ];

      double cx = margin;
      for (int c = 0; c < rowVals.length; c++) {
        List<double> rgb = [0.118, 0.161, 0.231];
        if (c == 3) rgb = statusRgb;
        if (c == 4 && latest != null) rgb = [0.047, 0.522, 0.369];
        if (c == 5 && latest != null) rgb = [0.745, 0.071, 0.235];
        _pdfText(
          currentBuf,
          cx + 5,
          curY + 11.5,
          rowVals[c],
          fontSize: 7.2,
          bold: c == 1 || c == 3 || c == 9,
          rgb: rgb,
        );
        cx += sColWidths[c];
      }

      final barW = sColWidths.last - 12.0;
      final barX = cx + 6.0;
      final barY = curY + 4.5;
      _pdfRect(
        currentBuf,
        barX,
        barY,
        barW,
        8,
        fillRgb: [0.886, 0.910, 0.941],
        radius: 2,
      );
      if (latest != null && scoreVal > 0) {
        final fillW = ((scoreVal.clamp(0.0, 100.0) / 100.0) * barW).clamp(2.0, barW);
        _pdfRect(currentBuf, barX, barY, fillW, 8, fillRgb: statusRgb, radius: 2);
      }

      curY += 17;
    }

    return _compilePdfDocument(pages, pageW: pageW, pageH: pageH);
  }

  // ── Pure-Dart PDF 1.4 Primitives ──────────────────────────────────────────

  String _pdfEscape(String input) {
    final sanitized = input.replaceAll('—', '-').replaceAll('–', '-').replaceAll('•', '*').replaceAll(RegExp(r'[^\x20-\x7E]'), '');
    return sanitized.replaceAll(r'\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)');
  }

  void _pdfRect(
    StringBuffer buf,
    double x,
    double yTop,
    double w,
    double h, {
    List<double>? fillRgb,
    List<double>? strokeRgb,
    double radius = 0,
  }) {
    const double pageH = 595.28;
    final y = pageH - yTop - h;
    buf.writeln('q');
    if (fillRgb != null) {
      buf.writeln(
        '${fillRgb[0].toStringAsFixed(3)} ${fillRgb[1].toStringAsFixed(3)} ${fillRgb[2].toStringAsFixed(3)} rg',
      );
    }
    if (strokeRgb != null) {
      buf.writeln(
        '${strokeRgb[0].toStringAsFixed(3)} ${strokeRgb[1].toStringAsFixed(3)} ${strokeRgb[2].toStringAsFixed(3)} RG',
      );
      buf.writeln('0.6 w');
    }
    buf.writeln(
      '${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re',
    );
    if (fillRgb != null && strokeRgb != null) {
      buf.writeln('B');
    } else if (fillRgb != null) {
      buf.writeln('f');
    } else if (strokeRgb != null) {
      buf.writeln('S');
    }
    buf.writeln('Q');
  }

  void _pdfText(
    StringBuffer buf,
    double x,
    double yTop,
    String text, {
    double fontSize = 9,
    bool bold = false,
    List<double> rgb = const [0, 0, 0],
  }) {
    const double pageH = 595.28;
    final y = pageH - yTop;
    final fontRef = bold ? '/F2' : '/F1';
    buf.writeln('BT');
    buf.writeln('$fontRef ${fontSize.toStringAsFixed(1)} Tf');
    buf.writeln(
      '${rgb[0].toStringAsFixed(3)} ${rgb[1].toStringAsFixed(3)} ${rgb[2].toStringAsFixed(3)} rg',
    );
    buf.writeln('${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} Td');
    buf.writeln('(${_pdfEscape(text)}) Tj');
    buf.writeln('ET');
  }

  void _pdfDrawDonutChart(
    StringBuffer buf, {
    required double cx,
    required double cy,
    required double outerR,
    required double innerR,
    required List<_PdfDonutSegment> segments,
  }) {
    const double pageH = 595.28;
    final pdfCy = pageH - cy;
    double startAngle = -math.pi / 2;

    final nonZero = segments.where((s) => s.fraction > 0.001).toList();
    if (nonZero.isEmpty) {
      _pdfDrawRingSector(
        buf,
        cx: cx,
        pdfCy: pdfCy,
        outerR: outerR,
        innerR: innerR,
        startAngle: 0,
        sweepAngle: 2 * math.pi,
        rgb: [0.886, 0.910, 0.941],
      );
      return;
    }

    for (final seg in nonZero) {
      final sweep = (seg.fraction.clamp(0.0, 1.0)) * 2 * math.pi;
      _pdfDrawRingSector(
        buf,
        cx: cx,
        pdfCy: pdfCy,
        outerR: outerR,
        innerR: innerR,
        startAngle: startAngle,
        sweepAngle: sweep,
        rgb: seg.rgb,
      );
      startAngle += sweep;
    }
  }

  void _pdfDrawRingSector(
    StringBuffer buf, {
    required double cx,
    required double pdfCy,
    required double outerR,
    required double innerR,
    required double startAngle,
    required double sweepAngle,
    required List<double> rgb,
  }) {
    const int steps = 28;
    buf.writeln('q');
    buf.writeln(
      '${rgb[0].toStringAsFixed(3)} ${rgb[1].toStringAsFixed(3)} ${rgb[2].toStringAsFixed(3)} rg',
    );

    for (int i = 0; i <= steps; i++) {
      final a = startAngle + (sweepAngle * (i / steps));
      final x = cx + outerR * math.cos(a);
      final y = pdfCy + outerR * math.sin(a);
      if (i == 0) {
        buf.writeln('${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} m');
      } else {
        buf.writeln('${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} l');
      }
    }
    for (int i = steps; i >= 0; i--) {
      final a = startAngle + (sweepAngle * (i / steps));
      final x = cx + innerR * math.cos(a);
      final y = pdfCy + innerR * math.sin(a);
      buf.writeln('${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} l');
    }
    buf.writeln('h f Q');
  }

  Uint8List _compilePdfDocument(
    List<StringBuffer> pageStreams, {
    required double pageW,
    required double pageH,
  }) {
    final objects = <String>[];
    objects.add('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj');

    final kidsRefs = <String>[];
    for (int i = 0; i < pageStreams.length; i++) {
      kidsRefs.add('${5 + (i * 2)} 0 R');
    }
    objects.add(
      '2 0 obj\n<< /Type /Pages /Kids [${kidsRefs.join(' ')}] /Count ${pageStreams.length} >>\nendobj',
    );
    objects.add(
      '3 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj',
    );
    objects.add(
      '4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>\nendobj',
    );

    for (int i = 0; i < pageStreams.length; i++) {
      final pageObjNum = 5 + (i * 2);
      final streamObjNum = pageObjNum + 1;
      final content = pageStreams[i].toString();
      final contentBytes = latin1.encode(content);

      objects.add(
        '$pageObjNum 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${pageW.toStringAsFixed(2)} ${pageH.toStringAsFixed(2)}] /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents $streamObjNum 0 R >>\nendobj',
      );
      objects.add(
        '$streamObjNum 0 obj\n<< /Length ${contentBytes.length} >>\nstream\n$content\nendstream\nendobj',
      );
    }

    final pdf = StringBuffer();
    pdf.writeln('%PDF-1.4');
    final offsets = <int>[0];
    for (final obj in objects) {
      offsets.add(latin1.encode(pdf.toString()).length);
      pdf.writeln(obj);
    }

    final xrefOffset = latin1.encode(pdf.toString()).length;
    pdf.writeln('xref');
    pdf.writeln('0 ${objects.length + 1}');
    pdf.writeln('0000000000 65535 f ');
    for (int i = 1; i < offsets.length; i++) {
      pdf.writeln('${offsets[i].toString().padLeft(10, '0')} 00000 n ');
    }
    pdf.writeln('trailer');
    pdf.writeln('<< /Size ${objects.length + 1} /Root 1 0 R >>');
    pdf.writeln('startxref');
    pdf.writeln('$xrefOffset');
    pdf.writeln('%%EOF');

    return Uint8List.fromList(latin1.encode(pdf.toString()));
  }
}

class _PdfDonutSegment {
  final double fraction;
  final List<double> rgb;
  const _PdfDonutSegment(this.fraction, this.rgb);
}
