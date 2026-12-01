import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class OnlineExamEventViewController extends GetxController {
  final BuildContext? context;
  OnlineExamEventViewController({this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  final settingController = Get.find<InstitutionSettingController>();

  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);

  // Data Containers
  final allEvents = <ExamEventModel>[].obs;
  final displayItems = RxList<ExamEventModel>([]);

  // Categorized Exam Events (Ongoing, Upcoming, Finished)
  final ongoingEvents = <ExamEventModel>[].obs;
  final upcomingEvents = <ExamEventModel>[].obs;
  final finishedEvents = <ExamEventModel>[].obs;

  // Search & Status Filters
  final searchQuery = ''.obs;
  // 'all', 'ongoing', 'upcoming', 'finished'
  final selectedStatusFilter = 'all'.obs;
  // 'all', 'UAS', 'UTS', etc.
  final selectedTypeFilter = 'all'.obs;

  // Backward-compatible state fields (defaulted to clean minimalist grid/list, no 3D/swipe)
  final RxBool show3DHeroCanvas = false.obs;
  final RxString viewMode = 'grid'.obs;
  final RxInt currentStatusDeckIndex = 0.obs;
  final RxMap<int, int> activeCardIndexByDeck = <int, int>{
    0: 0,
    1: 0,
    2: 0,
    3: 0,
  }.obs;

  // Metadata Cache per Event
  final examCounts = <String, int>{}.obs;
  final ongoingExamCounts = <String, int>{}.obs;
  final upcomingExamCounts = <String, int>{}.obs;
  final availableTypes = <String>[].obs;

  String _studentClassId = '';

  // KPI Getters
  int get totalCount => allEvents.length;
  int get ongoingCount => allEvents.where((e) => getEventTimeStatus(e) == 'ONGOING').length;
  int get upcomingCount => allEvents.where((e) => getEventTimeStatus(e) == 'UPCOMING').length;
  int get finishedCount => allEvents.where((e) => getEventTimeStatus(e) == 'FINISHED').length;

  int get totalLiveSubjectExamsCount => ongoingExamCounts.values.fold<int>(0, (prev, c) => prev + c);

  double get overallEventCompletionRatio {
    if (allEvents.isEmpty) return 0.0;
    final doneOrActive = ongoingCount + finishedCount;
    return (doneOrActive / allEvents.length).clamp(0.0, 1.0);
  }

  // Priority Recommended Exam Event for Quick Spotlight Banner
  ExamEventModel? get priorityRecommendedEvent {
    if (ongoingEvents.isNotEmpty) {
      // Prioritize ongoing event that has live active subject exams right now
      final withLiveExam = ongoingEvents.firstWhereOrNull(
        (e) => (ongoingExamCounts[e.id] ?? 0) > 0,
      );
      return withLiveExam ?? ongoingEvents.first;
    }
    if (upcomingEvents.isNotEmpty) {
      return upcomingEvents.first;
    }
    if (finishedEvents.isNotEmpty) return finishedEvents.first;
    return null;
  }

  @override
  void onInit() {
    super.onInit();
    fetchStudentEvents();
  }

  Future<void> fetchStudentEvents() async {
    try {
      if (isLoading.value && !firstLoading.value) return;
      isLoading.value = true;

      final user = userController.userData.value;
      final currentRunningYear = settingController.schoolSetting.value?.runningYear ?? "xxx";

      if (user == null) {
        _clearData();
        return;
      }

      Query query = dbRefs.onlineExamEventRef;
      _studentClassId = '';

      // 1. FILTERING LOGIC
      if (user.role == 'student') {
        final admissionSnapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: user.id).where('running_year', isEqualTo: currentRunningYear).where('admission_status', isEqualTo: 'active').limit(1).get();

        if (admissionSnapshot.docs.isEmpty) {
          _clearData();
          return;
        }

        final admission = StudentAdmissionModel.fromFirestore(admissionSnapshot.docs.first);
        final String studentClassId = admission.classroomId ?? '';
        _studentClassId = studentClassId;

        if (studentClassId.isEmpty) {
          _clearData();
          return;
        }

        query = query.where('targetClassIds', arrayContains: studentClassId).where('status', isEqualTo: 'PUBLISHED');
      } else {
        query = query.where('status', isEqualTo: 'PUBLISHED');
      }

      query = query.where(
        'academicYear',
        isEqualTo: settingController.schoolSetting.value?.runningYear ?? "xxx",
      );

      // 2. FETCH DATA
      final snapshot = await query.get();
      final events = snapshot.docs.map((doc) => ExamEventModel.fromSnapshot(doc)).toList();

      // 3. SMART CLIENT-SIDE SORTING:
      // Ongoing events first (nearest endDate), then Upcoming (nearest startDate), then Finished (latest endDate)
      events.sort(_compareEventsByPriority);

      allEvents.assignAll(events);

      // Extract unique types
      final types = events.map((e) => e.type).where((t) => t.trim().isNotEmpty).toSet().toList()..sort();
      availableTypes.assignAll(types);

      updateDisplayItems(autoSelectBestDeck: firstLoading.value);

      // Fetch exams count & live exam status in background
      await _fetchExamCounts(events);
    } catch (e) {
      debugPrint("Error fetching student exam events: $e");
      final ctx = context ?? Get.context;
      if (ctx != null && ctx.mounted) {
        AppSnackbar.error(
          ctx,
          AppHelper.translate("failed_load_exam_schedule"),
        );
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
      update();
    }
  }

  int _compareEventsByPriority(ExamEventModel a, ExamEventModel b) {
    final statusOrder = <String, int>{
      'ONGOING': 0,
      'UPCOMING': 1,
      'FINISHED': 2,
    };
    final stA = getEventTimeStatus(a);
    final stB = getEventTimeStatus(b);
    final ordA = statusOrder[stA] ?? 3;
    final ordB = statusOrder[stB] ?? 3;

    if (ordA != ordB) return ordA.compareTo(ordB);

    if (stA == 'ONGOING') {
      final liveA = ongoingExamCounts[a.id] ?? 0;
      final liveB = ongoingExamCounts[b.id] ?? 0;
      if (liveA != liveB) return liveB.compareTo(liveA);
      return a.endDate.compareTo(b.endDate);
    } else if (stA == 'UPCOMING') {
      return a.startDate.compareTo(b.startDate);
    } else {
      return b.endDate.compareTo(a.endDate);
    }
  }

  // Fetch count of exams & currently ongoing subject exams inside each event
  Future<void> _fetchExamCounts(List<ExamEventModel> events) async {
    try {
      final eventIds = events.map((e) => e.id).toSet();
      if (eventIds.isEmpty) return;

      final examSnap = await dbRefs.onlineExamRef.get();
      final Map<String, int> counts = {};
      final Map<String, int> liveCounts = {};
      final Map<String, int> nextCounts = {};
      final now = DateTime.now();
      final isStudentRole = userController.userData.value?.role == 'student';

      for (final doc in examSnap.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        final evId = data?['examEventId'] as String?;
        if (evId == null || !eventIds.contains(evId)) continue;

        try {
          final exam = OnlineExamModel.fromFirestore(doc);
          if (isStudentRole && _studentClassId.isNotEmpty) {
            if (!exam.assignedClassIds.contains(_studentClassId)) continue;
          }

          counts[evId] = (counts[evId] ?? 0) + 1;

          final relevantClasses = (isStudentRole && _studentClassId.isNotEmpty) ? <String>[_studentClassId] : exam.assignedClassIds;

          bool isLive = false;
          bool isUpcoming = false;
          for (final cId in relevantClasses) {
            final sched = exam.classSchedules[cId];
            if (sched != null) {
              if (now.isAfter(sched.start) && now.isBefore(sched.end)) {
                isLive = true;
              } else if (now.isBefore(sched.start)) {
                isUpcoming = true;
              }
            }
          }

          if (isLive) {
            liveCounts[evId] = (liveCounts[evId] ?? 0) + 1;
          } else if (isUpcoming) {
            nextCounts[evId] = (nextCounts[evId] ?? 0) + 1;
          }
        } catch (_) {
          counts[evId] = (counts[evId] ?? 0) + 1;
        }
      }

      examCounts.assignAll(counts);
      ongoingExamCounts.assignAll(liveCounts);
      upcomingExamCounts.assignAll(nextCounts);

      // Re-sort ongoing events so events with live exams right now bubble to top
      allEvents.sort(_compareEventsByPriority);
      updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching exam counts: $e');
    }
  }

  void updateDisplayItems({bool autoSelectBestDeck = false}) {
    List<ExamEventModel> baseFiltered = List<ExamEventModel>.from(allEvents);

    // 1. Type Filter
    if (selectedTypeFilter.value != 'all') {
      baseFiltered = baseFiltered.where((e) => e.type.toUpperCase() == selectedTypeFilter.value.toUpperCase()).toList();
    }

    // 2. Search Query
    final query = searchQuery.value.trim().toLowerCase();
    if (query.isNotEmpty) {
      baseFiltered = baseFiltered.where((item) {
        final title = item.title.toLowerCase();
        final type = item.type.toLowerCase();
        final academicYear = item.academicYear.toLowerCase();
        final desc = (item.description ?? '').toLowerCase();
        final sem = item.semester.toLowerCase();
        return title.contains(query) || type.contains(query) || academicYear.contains(query) || desc.contains(query) || sem.contains(query);
      }).toList();
    }

    // Populate categorized lists (Ongoing, Upcoming, Finished)
    final nextOngoing = <ExamEventModel>[];
    final nextUpcoming = <ExamEventModel>[];
    final nextFinished = <ExamEventModel>[];

    for (final ev in baseFiltered) {
      final status = getEventTimeStatus(ev);
      if (status == 'ONGOING') {
        nextOngoing.add(ev);
      } else if (status == 'UPCOMING') {
        nextUpcoming.add(ev);
      } else {
        nextFinished.add(ev);
      }
    }

    nextOngoing.sort(_compareEventsByPriority);
    nextUpcoming.sort((a, b) => a.startDate.compareTo(b.startDate));
    nextFinished.sort((a, b) => b.endDate.compareTo(a.endDate));

    ongoingEvents.assignAll(nextOngoing);
    upcomingEvents.assignAll(nextUpcoming);
    finishedEvents.assignAll(nextFinished);

    if (autoSelectBestDeck) {
      if (nextOngoing.isNotEmpty) {
        currentStatusDeckIndex.value = 0;
      } else if (nextUpcoming.isNotEmpty) {
        currentStatusDeckIndex.value = 1;
      } else if (nextFinished.isNotEmpty) {
        currentStatusDeckIndex.value = 2;
      } else {
        currentStatusDeckIndex.value = 0;
      }
    }

    // 3. Status Filter for Grid / List displayItems (Ongoing always first when 'all')
    List<ExamEventModel> finalDisplay;
    final statusFilter = selectedStatusFilter.value.toLowerCase();
    if (statusFilter == 'ongoing') {
      finalDisplay = List<ExamEventModel>.from(nextOngoing);
    } else if (statusFilter == 'upcoming') {
      finalDisplay = List<ExamEventModel>.from(nextUpcoming);
    } else if (statusFilter == 'finished') {
      finalDisplay = List<ExamEventModel>.from(nextFinished);
    } else {
      finalDisplay = <ExamEventModel>[
        ...nextOngoing,
        ...nextUpcoming,
        ...nextFinished,
      ];
    }

    displayItems.assignAll(finalDisplay);

    for (int deckIdx = 0; deckIdx < 3; deckIdx++) {
      final list = getEventsForStatusDeck(deckIdx);
      final cur = activeCardIndexByDeck[deckIdx] ?? 0;
      if (list.isEmpty || cur >= list.length) {
        activeCardIndexByDeck[deckIdx] = 0;
      }
    }
    activeCardIndexByDeck.refresh();
    update();
  }

  List<ExamEventModel> getEventsForStatusDeck(int deckIndex) {
    switch (deckIndex) {
      case 0:
        return ongoingEvents;
      case 1:
        return upcomingEvents;
      case 2:
        return finishedEvents;
      default:
        return displayItems;
    }
  }

  String getStatusDeckKey(int deckIndex) {
    switch (deckIndex) {
      case 0:
        return 'ONGOING';
      case 1:
        return 'UPCOMING';
      case 2:
        return 'FINISHED';
      default:
        return 'ONGOING';
    }
  }

  void setStatusDeckIndex(int index) {
    final wrapped = (index % 3 + 3) % 3;
    currentStatusDeckIndex.value = wrapped;
    if (wrapped == 0) {
      selectedStatusFilter.value = 'ongoing';
    } else if (wrapped == 1) {
      selectedStatusFilter.value = 'upcoming';
    } else {
      selectedStatusFilter.value = 'finished';
    }
    updateDisplayItems();
  }

  void nextStatusDeck() {
    setStatusDeckIndex(currentStatusDeckIndex.value + 1);
  }

  void prevStatusDeck() {
    setStatusDeckIndex(currentStatusDeckIndex.value - 1);
  }

  int getActiveEventIndex(int deckIdx, int maxLen) {
    if (maxLen <= 0) return 0;
    final cur = activeCardIndexByDeck[deckIdx] ?? 0;
    return cur.clamp(0, maxLen - 1);
  }

  void setActiveEventIndex(int deckIdx, int cardIdx, int maxLen) {
    if (maxLen <= 0) return;
    final wrapped = (cardIdx % maxLen + maxLen) % maxLen;
    activeCardIndexByDeck[deckIdx] = wrapped;
    activeCardIndexByDeck.refresh();
  }

  void setStatusFilter(String status) {
    selectedStatusFilter.value = status;
    if (status == 'ongoing') {
      currentStatusDeckIndex.value = 0;
    } else if (status == 'upcoming') {
      currentStatusDeckIndex.value = 1;
    } else if (status == 'finished') {
      currentStatusDeckIndex.value = 2;
    }
    updateDisplayItems();
  }

  void setTypeFilter(String type) {
    if (selectedTypeFilter.value != type) {
      selectedTypeFilter.value = type;
      updateDisplayItems();
    }
  }

  void _clearData() {
    allEvents.clear();
    displayItems.clear();
    ongoingEvents.clear();
    upcomingEvents.clear();
    finishedEvents.clear();
    examCounts.clear();
    ongoingExamCounts.clear();
    upcomingExamCounts.clear();
    isLoading.value = false;
    firstLoading.value = false;
    update();
  }

  // Helper: Status logic for UI Color/Text
  String getEventTimeStatus(ExamEventModel event) {
    final now = DateTime.now();
    if (now.isBefore(event.startDate)) {
      return 'UPCOMING';
    } else if (now.isAfter(event.endDate)) {
      return 'FINISHED';
    } else {
      return 'ONGOING';
    }
  }

  // Helper: Progress fraction of an event based on current date
  double getEventTimelineProgress(ExamEventModel event) {
    final now = DateTime.now();
    if (now.isBefore(event.startDate)) return 0.0;
    if (now.isAfter(event.endDate)) return 1.0;
    final totalSecs = event.endDate.difference(event.startDate).inSeconds;
    if (totalSecs <= 0) return 0.5;
    final elapsedSecs = now.difference(event.startDate).inSeconds;
    return (elapsedSecs / totalSecs).clamp(0.05, 0.98);
  }

  // Helper: Remaining / Countdown text for event
  String getEventRelativeTimeText(ExamEventModel event) {
    final now = DateTime.now();
    final status = getEventTimeStatus(event);
    if (status == 'ONGOING') {
      final diff = event.endDate.difference(now);
      if (diff.inDays > 0) {
        return '${diff.inDays}d ${diff.inHours % 24}h ${AppHelper.translate("remaining")}';
      } else if (diff.inHours > 0) {
        return '${diff.inHours}h ${diff.inMinutes % 60}m ${AppHelper.translate("remaining")}';
      } else {
        return '${diff.inMinutes.clamp(1, 59)}m ${AppHelper.translate("remaining")}';
      }
    } else if (status == 'UPCOMING') {
      final diff = event.startDate.difference(now);
      if (diff.inDays > 0) {
        return '${AppHelper.translate("starts_in")} ${diff.inDays}d ${diff.inHours % 24}h';
      } else if (diff.inHours > 0) {
        return '${AppHelper.translate("starts_in")} ${diff.inHours}h ${diff.inMinutes % 60}m';
      } else {
        return '${AppHelper.translate("starts_in")} ${diff.inMinutes.clamp(1, 59)}m';
      }
    } else {
      return AppHelper.translate("status_finished");
    }
  }
}
