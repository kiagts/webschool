import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';

enum ResultSortBy { startDate, endDate, finishDate, timeSpent, totalMark, suspiciousAttempt, numberOfAttempts, passingStatus }

String? resultSortByToString(ResultSortBy value) {
  switch (value) {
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
  StreamSubscription? resultStreamController;
  final dbRefs = Get.find<FirestoreReferences>();
  final listResults = RxList<QuizResultModel>([]);
  final listStudent = RxList<UserModel>([]);
  final firstLoading = RxBool(true);
  final sortBy = Rx<ResultSortBy>(ResultSortBy.totalMark); // Default to totalMark
  final sortAscending = RxBool(false); // Add ascending/descending toggle

  @override
  void onReady() {
    super.onReady();
    getResultsStream();
  }

  @override
  void onClose() {
    super.onClose();
    resultStreamController?.cancel();
  }

  void getResultsStream() {
    Query query = dbRefs.quizResultRef.where('activityId', isEqualTo: activityId).where('classroomId', isEqualTo: classroomId).where('programId', isEqualTo: programId);
    resultStreamController = query.snapshots().listen((resultSnapshot) async {
      if (firstLoading.value) {
        var futureLoop = resultSnapshot.docs.map((document) async {
          QuizResultModel data = QuizResultModel.fromFirestore(document);
          if (!listResults.map((element) => element.id).toList().contains(data.id)) {
            listResults.add(data);
          }
          await Future.delayed(const Duration(microseconds: 1));
        }).toList();

        await Future.wait(futureLoop);

        await _fetchStudentsFromClassroom();
        sort(); // Apply initial sorting
        firstLoading.value = false;
        return;
      }

      for (var e in resultSnapshot.docChanges) {
        if (!e.doc.exists) continue;
        QuizResultModel result = QuizResultModel.fromFirestore(e.doc);
        if (e.type == DocumentChangeType.added) {
          if (!listResults.map((element) => element.id).contains(result.id)) {
            listResults.insert(0, result);
          }
        }
        if (e.type == DocumentChangeType.modified) {
          int resultIndex = listResults.indexWhere((item) => item.id == result.id);
          if (resultIndex != -1) {
            listResults[resultIndex] = result;
          }
        }
        if (e.type == DocumentChangeType.removed) {
          int resultIndex = listResults.indexWhere((item) => item.id == result.id);
          if (resultIndex != -1) {
            listResults.removeAt(resultIndex);
          }
        }
      }
      sort();
    });
  }

  Future<void> _fetchStudentsFromClassroom() async {
    final students = await UserService.getStudentByClass(classroomId);
    listStudent.assignAll(students);
    listStudent.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
  }

  void resetResult({required QuizResultModel result}) async {
    await dbRefs.quizResultRef.doc(result.id).delete();
  }

  void sort() {
    final studentData = listStudent.map((student) {
      final studentResults = listResults.where((result) => result.userId == student.id).toList();
      studentResults.sort((a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()));

      final latestResult = studentResults.isNotEmpty ? studentResults.first : null;
      final numberOfAttempts = studentResults.length;
      final totalMark = latestResult?.totalMark ?? 0.0;
      final timeSpent = latestResult?.timeSpent ?? 0;
      final suspiciousAttempt = latestResult?.suspiciousAttempted ?? 0;
      final startDate = latestResult?.startAt ?? Timestamp.now();
      final endDate = latestResult?.endAt ?? Timestamp.now();
      final finishDate = latestResult?.finishAt ?? Timestamp.now();
      final passingStatus = latestResult != null && latestResult.status == QuizResultStatus.finish
          ? (latestResult.passingStatus == QuizResultPassingStatus.passed ? 2 : 1) // 2 for passed, 1 for failed
          : 0; // 0 for N/A

      return {
        'student': student,
        'results': studentResults,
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
      return sortAscending.value ? comparison : -comparison;
    });

    listStudent.assignAll(studentData.map((data) => data['student'] as UserModel).toList());
  }

  void toggleSort(ResultSortBy newSortBy) {
    if (sortBy.value == newSortBy) {
      sortAscending.value = !sortAscending.value;
    } else {
      sortBy.value = newSortBy;
      sortAscending.value = false; // Default to descending for new sort criteria
    }
    sort();
  }
}
