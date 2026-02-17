import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:skulhub/controller/institution_setting_controller.dart';

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class SubjectAttendanceTeacherReportController extends GetxController {
  final firestoreRefs = FirestoreReferences.instance;
  final UserController userController = Get.find<UserController>();
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();

  Rxn<UserModel> get user => userController.userData;
  bool get isAdmin => user.value?.role == 'admin';

  String? runningYear;

  // Loading
  final isLoading = false.obs;

  // Raw list & Derived Data
  final listAttendance = <SubjectAttendanceModel>[].obs;
  final groupedAttendance = <String, List<SubjectAttendanceModel>>{}.obs;
  final groupedDateKeys = <String>[].obs;

  // Stats
  final globalStats = <String, int>{
    'sessions': 0,
    'present': 0,
    'absent': 0,
    'sick': 0,
    'permission': 0,
  }.obs;

  // Filters
  final selectedDateRange = Rxn<drp.DateRange>();
  final selectedTeacherFilter = RxnString();
  final selectedClassroomFilter = RxnString();

  // Search Logic
  final teacherList = <UserModel>[].obs;
  final teacherSearchQuery = ''.obs;

  final classroomList = <ClassroomModel>[].obs;
  final classroomSearchQuery = ''.obs;

  List<UserModel> get filteredTeacherList {
    if (teacherSearchQuery.value.isEmpty) return teacherList;
    return teacherList.where((t) => (t.name ?? '').toLowerCase().contains(teacherSearchQuery.value.toLowerCase())).toList();
  }

  List<ClassroomModel> get filteredClassroomList {
    if (classroomSearchQuery.value.isEmpty) return classroomList;
    return classroomList.where((c) => (c.name ?? '').toLowerCase().contains(classroomSearchQuery.value.toLowerCase())).toList();
  }

  // Metadata caches
  final subjectMap = <String, SubjectModel>{}.obs;
  final classroomMap = <String, ClassroomModel>{}.obs;
  final teacherMap = <String, UserModel>{}.obs;

  // Internal
  final Map<String, Map<String, int>> _itemStatsCache = {};
  final Set<String> _pendingSubjectIds = {};
  final Set<String> _pendingClassroomIds = {};
  final Set<String> _pendingTeacherIds = {};
  Timer? _subjectDebounce;
  Timer? _classroomDebounce;
  Timer? _teacherDebounce;
  bool _didInitialFetch = false;

  @override
  void onInit() {
    super.onInit();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '';
    selectedDateRange.value = drp.DateRange(
      DateTime.now().subtract(const Duration(days: 30)),
      DateTime.now(),
    );

    ever<UserModel?>(userController.userData, (u) {
      if (u == null || _didInitialFetch) return;
      _initData();
    });

    if (user.value != null && !_didInitialFetch) {
      _initData();
    }
  }

  void _initData() {
    _didInitialFetch = true;
    fetchClassrooms();
    if (isAdmin) fetchTeachers();
    fetchAttendanceHistory();
  }

  // ---- Actions ----

  void setDateRange(drp.DateRange range) {
    selectedDateRange.value = range;
    fetchAttendanceHistory();
  }

  void setTeacherFilter(String? teacherId) {
    selectedTeacherFilter.value = teacherId;
    fetchAttendanceHistory();
  }

  void setClassroomFilter(String? classroomId) {
    selectedClassroomFilter.value = classroomId;
    fetchAttendanceHistory();
  }

  void updateTeacherSearch(String query) {
    teacherSearchQuery.value = query;
  }

  void updateClassroomSearch(String query) {
    classroomSearchQuery.value = query;
  }

  // ---- Fetching Logic ----

  Future<void> fetchTeachers() async {
    try {
      final list = await UserService.getUserByType('teacher');
      list.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      teacherList.assignAll(list);
    } catch (e) {
      debugPrint('Error fetching teachers: $e');
    }
  }

  Future<void> fetchClassrooms() async {
    try {
      List<ClassroomModel> list = [];
      if (isAdmin) {
        list = await AcademyService.getClassroom();
      } else {
        final uid = user.value?.id;
        if (uid != null) {
          list = await AcademyService.getTeacherClassroom(uid);
        }
      }
      list.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classroomList.assignAll(list);
    } catch (e) {
      debugPrint('Error fetching classrooms: $e');
    }
  }

  Future<void> fetchAttendanceHistory() async {
    final range = selectedDateRange.value;
    if (range == null) return;

    if (!isAdmin) {
      final uid = user.value?.id;
      if (uid == null || uid.isEmpty) return;
    }

    isLoading.value = true;
    try {
      Query query = firestoreRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(range.start)).where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(range.end.add(const Duration(days: 1))));

      if (!isAdmin) {
        query = query.where('teacher_id', isEqualTo: user.value?.id);
      } else {
        final teacherId = selectedTeacherFilter.value;
        if (teacherId != null && teacherId.isNotEmpty) {
          query = query.where('teacher_id', isEqualTo: teacherId);
        }
      }

      final classId = selectedClassroomFilter.value;
      if (classId != null && classId.isNotEmpty) {
        query = query.where('classroom_id', isEqualTo: classId);
      }

      final snapshot = await query.get();
      List<SubjectAttendanceModel> data = snapshot.docs.map((doc) => SubjectAttendanceModel.fromFirestore(doc)).toList();

      data.sort((a, b) => (b.dateTime ?? Timestamp.now()).compareTo(a.dateTime ?? Timestamp.now()));

      listAttendance.assignAll(data);
      _rebuildDerivedData(data);
      _prefetchMetadataForRecords(data);
    } catch (e) {
      debugPrint('Error fetching history: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // ---- Derived Data Construction ----

  void _rebuildDerivedData(List<SubjectAttendanceModel> data) {
    _itemStatsCache.clear();
    final Map<String, List<SubjectAttendanceModel>> grouped = {};

    int sessions = data.length;
    int present = 0, absent = 0, sick = 0, permission = 0;

    for (final item in data) {
      final dt = item.dateTime?.toDate();
      if (dt != null) {
        final key = dt.toIso8601String().split('T').first;
        (grouped[key] ??= []).add(item);
      }

      final stats = _computeStats(item);
      final k = _itemKey(item);
      _itemStatsCache[k] = stats;

      present += stats['present']!;
      absent += stats['absent']!;
      sick += stats['sick']!;
      permission += stats['permission']!;
    }

    // --- SORTING LOGIC ---
    for (var key in grouped.keys) {
      grouped[key]!.sort((a, b) {
        // 1. Classroom Name Comparison
        final nameA = _getSyncClassroomName(a.classroomId);
        final nameB = _getSyncClassroomName(b.classroomId);
        final nameCompare = nameA.compareTo(nameB);
        if (nameCompare != 0) return nameCompare;

        // 2. Slot Comparison (Improved)
        // Find the minimum slot number in the list to sort correctly.
        // e.g., [3, 2] -> 2. This handles disordered lists from backend.
        int getMinSlot(List<dynamic>? slots) {
          if (slots == null || slots.isEmpty) return 9999;
          return slots.map((e) => int.tryParse(e.toString()) ?? 9999).reduce((curr, next) => curr < next ? curr : next);
        }

        final slotA = getMinSlot(a.slotNumbers);
        final slotB = getMinSlot(b.slotNumbers);
        return slotA.compareTo(slotB);
      });
    }

    final keys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    groupedAttendance.assignAll(grouped);
    groupedDateKeys.assignAll(keys);

    globalStats.assignAll({
      'sessions': sessions,
      'present': present,
      'absent': absent,
      'sick': sick,
      'permission': permission,
    });
  }

  String _getSyncClassroomName(String? id) {
    if (id == null) return 'z';
    final fromList = classroomList.firstWhereOrNull((c) => c.id == id);
    if (fromList != null) return fromList.name ?? '';
    final fromCache = classroomMap[id];
    if (fromCache != null) return fromCache.name ?? '';
    return '';
  }

  Map<String, int> getItemStats(SubjectAttendanceModel item) {
    final key = _itemKey(item);
    return _itemStatsCache[key] ?? _computeStats(item);
  }

  Map<String, int> _computeStats(SubjectAttendanceModel item) {
    int p = 0, a = 0, s = 0, per = 0;
    final data = item.attendanceData;
    if (data != null) {
      data.forEach((_, value) {
        final status = _extractStatus(value);
        if (status == 'present')
          p++;
        else if (status == 'absent')
          a++;
        else if (status == 'sick')
          s++;
        else if (status == 'permission')
          per++;
      });
    }
    return {'present': p, 'absent': a, 'sick': s, 'permission': per};
  }

  String _extractStatus(dynamic value) {
    if (value == null) return '';
    if (value is String) return value.toLowerCase();
    if (value is Map) return (value['status']?.toString() ?? '').toLowerCase();
    return value.toString().toLowerCase();
  }

  String _itemKey(SubjectAttendanceModel item) {
    final ts = item.dateTime?.toDate().millisecondsSinceEpoch ?? 0;
    return '${item.id}|$ts';
  }

  // --- UPDATED METHOD HERE ---
  String getSlotText(SubjectAttendanceModel item) {
    final slots = item.slotNumbers;
    if (slots == null || slots.isEmpty) return '';

    // 1. Create a safe copy
    // 2. Parse elements to int to ensure numeric sort (11 > 2), not string sort ("11" < "2")
    final sortedSlots = List.from(slots);
    sortedSlots.sort((a, b) {
      final valA = int.tryParse(a.toString()) ?? 9999;
      final valB = int.tryParse(b.toString()) ?? 9999;
      return valA.compareTo(valB);
    });

    return 'Slot ${sortedSlots.join(', ')}';
  }

  // ---- Metadata Lazy Loading ----

  Future<void> _prefetchMetadataForRecords(List<SubjectAttendanceModel> data) async {
    final sIds = data.map((e) => e.subjectId).whereType<String>().where((e) => e.isNotEmpty).toSet();
    final cIds = data.map((e) => e.classroomId).whereType<String>().where((e) => e.isNotEmpty).toSet();
    final tIds = data.map((e) => e.teacherId).whereType<String>().where((e) => e.isNotEmpty).toSet();

    await Future.wait([
      _fetchBatch(sIds, subjectMap, firestoreRefs.subjectRef, (d) => SubjectModel.fromFirestore(d)),
      _fetchBatch(cIds, classroomMap, firestoreRefs.classroomRef, (d) => ClassroomModel.fromFirestore(d)),
      if (isAdmin) _fetchBatch(tIds, teacherMap, firestoreRefs.userRef, (d) => UserModel.fromFirestore(d)),
    ]);
  }

  Future<void> _fetchBatch<T>(Set<String> ids, RxMap<String, T> cache, CollectionReference ref, T Function(DocumentSnapshot) fromDoc) async {
    final toFetch = ids.where((id) => !cache.containsKey(id)).toList();
    if (toFetch.isEmpty) return;

    for (var i = 0; i < toFetch.length; i += 10) {
      final chunk = toFetch.sublist(i, (i + 10 > toFetch.length) ? toFetch.length : i + 10);
      final snap = await ref.where(FieldPath.documentId, whereIn: chunk).get();
      for (var doc in snap.docs) {
        final item = fromDoc(doc);
        final dynItem = item as dynamic;
        if (dynItem.id != null) cache[dynItem.id] = item;
      }
    }
  }

  String getSubjectName(String? id) => _getName(id, subjectMap, _pendingSubjectIds, _subjectDebounce, (ids) => _fetchBatch(ids, subjectMap, firestoreRefs.subjectRef, (d) => SubjectModel.fromFirestore(d)));

  String getClassroomName(String? id) {
    final fromList = classroomList.firstWhereOrNull((c) => c.id == id);
    if (fromList != null) return fromList.name ?? '-';
    return _getName(id, classroomMap, _pendingClassroomIds, _classroomDebounce, (ids) => _fetchBatch(ids, classroomMap, firestoreRefs.classroomRef, (d) => ClassroomModel.fromFirestore(d)));
  }

  String getTeacherName(String? id) {
    if (id == null) return '-';
    final pre = teacherList.firstWhereOrNull((t) => t.id == id);
    if (pre != null) return pre.name ?? '...';
    return _getName(id, teacherMap, _pendingTeacherIds, _teacherDebounce, (ids) => _fetchBatch(ids, teacherMap, firestoreRefs.userRef, (d) => UserModel.fromFirestore(d)));
  }

  String _getName<T>(String? id, RxMap<String, T> cache, Set<String> queue, Timer? timer, Function(Set<String>) doFetch) {
    if (id == null || id.isEmpty) return '-';
    final item = cache[id] as dynamic;
    if (item != null) return item.name ?? '-';

    queue.add(id);
    timer?.cancel();
    Future.delayed(const Duration(milliseconds: 100), () {
      if (queue.isEmpty) return;
      final ids = Set<String>.from(queue);
      queue.clear();
      doFetch(ids);
    });
    return '...';
  }

  String getSelectedClassroomNameForFilter() {
    final id = selectedClassroomFilter.value;
    if (id == null) return '-';
    final found = classroomList.firstWhereOrNull((c) => c.id == id);
    return found?.name ?? getClassroomName(id);
  }
}
