import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../../../../models/schedule/academic_schedule_model.dart';

class ScheduleManagementController extends GetxController {
  final firestoreRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();

  final List<String> days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  final RxList<DayConfig> dayConfigs = <DayConfig>[].obs;
  final RxList<String> classes = <String>[].obs;
  final RxMap<String, ClassroomModel> classrooms = <String, ClassroomModel>{}.obs;
  final RxMap<String, UserModel> teachers = <String, UserModel>{}.obs;
  final RxMap<String, SubjectModel> subjects = <String, SubjectModel>{}.obs;
  final RxMap<String, Color> teacherSubjectColors = <String, Color>{}.obs;

  late RxList<RxList<Rx<ScheduleSlot>>> schedule;

  // Loading States
  final RxBool isLoading = true.obs;
  final RxBool isLoadingOperation = false.obs;
  final RxString operationStatus = ''.obs; // Interactive status message

  final RxMap<String, int> teacherAssignmentCounts = <String, int>{}.obs;
  final RxList<TeachingAssignmentModel> availableAssignments = <TeachingAssignmentModel>[].obs;
  final List<TeachingAssignmentModel> allAssignments = [];

  String? runningYear;
  final RxMap<String, String> slotDocIds = <String, String>{}.obs;
  late List<List<ScheduleSlot>> originalSchedule;
  final RxBool isGeneratingAi = false.obs;

  final RxBool isConflictCheckEnabled = true.obs;

  void toggleConflictCheck() {
    isConflictCheckEnabled.value = !isConflictCheckEnabled.value;
  }

  @override
  void onReady() {
    super.onReady();
    dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '';
    schedule = RxList<RxList<Rx<ScheduleSlot>>>([]);
    fetchDataFromFirestore();
  }

  int getSlotsForDay(String day) {
    return dayConfigs.firstWhere((config) => config.day == day).slots;
  }

  List<String> get activeDays => dayConfigs.where((config) => config.isActive).map((config) => config.day).toList();

  int getTotalRows() {
    return dayConfigs.where((config) => config.isActive).fold(0, (sum, config) => sum + config.slots);
  }

  TimeRange getTimeRangeForSlot(int rowIndex) {
    int currentRow = 0;
    for (var config in dayConfigs) {
      if (!config.isActive) continue;
      if (rowIndex < currentRow + config.slots) {
        config.ensureTimeRanges();
        return config.timeRanges[rowIndex - currentRow];
      }
      currentRow += config.slots;
    }
    return TimeRange(startTime: const TimeOfDay(hour: 7, minute: 0), endTime: const TimeOfDay(hour: 7, minute: 40));
  }

  Color _generateColor(String teacherId, String subjectId) {
    final key = '$teacherId:$subjectId';
    if (teacherSubjectColors.containsKey(key)) return teacherSubjectColors[key]!;

    final hash = key.hashCode;
    int r = (hash & 0xFF0000) >> 16;
    int g = (hash & 0x00FF00) >> 8;
    int b = hash & 0x0000FF;

    // Pastel mixer (add white)
    r = (r + 255) ~/ 2;
    g = (g + 255) ~/ 2;
    b = (b + 255) ~/ 2;

    final color = Color.fromRGBO(r, g, b, 1.0);
    teacherSubjectColors[key] = color;
    return color;
  }

  Future<void> fetchDataFromFirestore() async {
    try {
      isLoading.value = true;
      operationStatus.value = "Loading Schedule Data...";

      if (!firestoreRefs.isAuthenticated) {
        isLoading.value = false;
        return;
      }
      if (runningYear == null || runningYear!.isEmpty) {
        runningYear = 'default';
      }

      // 1. Fetch Day Configs
      DocumentSnapshot settingsDoc = await firestoreRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          List<dynamic> configs = data['dayConfigs'];
          dayConfigs.value = configs.map((json) => DayConfig.fromJson(json)).toList();
        } else {
          dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
        }
      } else {
        dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
      }
      for (var config in dayConfigs) config.ensureTimeRanges();

      // 2. PARALLEL FETCH (Optimized Speed)
      final results = await Future.wait([
        firestoreRefs.classroomRef.where('running_year', isEqualTo: runningYear).get(),
        firestoreRefs.userRef.where('schoolId', isEqualTo: firestoreRefs.schoolId.value).where('role', isEqualTo: 'teacher').get(),
        firestoreRefs.subjectRef.where('running_year', isEqualTo: runningYear).get(),
        firestoreRefs.teachingAssignmentRef.where('running_year', isEqualTo: runningYear).get(),
      ]);

      QuerySnapshot classroomSnapshot = results[0];
      QuerySnapshot teacherSnapshot = results[1];
      QuerySnapshot subjectSnapshot = results[2];
      QuerySnapshot assignmentSnapshot = results[3];

      // Process Classrooms
      classrooms.value = {for (var doc in classroomSnapshot.docs) doc.id: ClassroomModel.fromFirestore(doc)};
      classes.value = classrooms.values.map((classroom) => classroom.name ?? 'Unknown').toList();
      classes.sort((a, b) => a.compareTo(b));

      // O(1) Lookup Map for Columns
      final Map<String, int> classColIndexMap = {for (int i = 0; i < classes.length; i++) classes[i]: i};

      if (classes.isEmpty) {
        classes.value = [AppHelper.translate("default_class")];
        classrooms.value = {'default': ClassroomModel(id: 'default', name: AppHelper.translate("default_class"), runningYear: runningYear)};
        classColIndexMap['Default Class'] = 0;
      }

      // Process Teachers & Subjects
      teachers.value = {for (var doc in teacherSnapshot.docs) doc.id: UserModel.fromFirestore(doc)};
      subjects.value = {for (var doc in subjectSnapshot.docs) doc.id: SubjectModel.fromFirestore(doc)};

      // Initialize Grid
      schedule.value = List.generate(
        getTotalRows(),
        (_) => List.generate(classes.length, (_) => Rx<ScheduleSlot>(ScheduleSlot())).obs,
      ).obs;
      originalSchedule = List.generate(
        getTotalRows(),
        (_) => List.generate(classes.length, (_) => ScheduleSlot()),
      );

      // Process Assignments
      allAssignments.clear();
      for (var doc in assignmentSnapshot.docs) {
        TeachingAssignmentModel assignment = TeachingAssignmentModel.fromFirestore(doc);
        allAssignments.add(assignment);
        String key = '${assignment.teacherId}:${assignment.subjectId}:${assignment.classroomId}';
        teacherAssignmentCounts[key] = 0;
        _generateColor(assignment.teacherId!, assignment.subjectId!);
      }

      // 3. FETCH SLOTS (Optimized with O(1) Lookups)
      // Pre-calculate Row Offsets
      Map<String, int> dayRowOffsets = {};
      Map<String, DayConfig> activeConfigMap = {};
      int currentOffset = 0;

      for (var config in dayConfigs) {
        if (config.isActive) {
          activeConfigMap[config.day] = config;
          dayRowOffsets[config.day] = currentOffset;
          currentOffset += config.slots;
        }
      }

      QuerySnapshot scheduleSnapshot = await firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot').get();

      WriteBatch deleteBatch = FirebaseFirestore.instance.batch();
      bool hasDeletions = false;

      for (var doc in scheduleSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final day = data['day'] as String;
        final slotNum = data['slotNumber'] as int;
        final classroomId = data['classroomId'] as String;

        final className = classrooms[classroomId]?.name ?? 'Unknown';

        // Fast Lookup
        final colIndex = classColIndexMap[className] ?? -1;
        final dayConfig = activeConfigMap[day];

        // Cleanup invalid slots
        if (dayConfig == null || colIndex == -1 || slotNum < 1 || slotNum > dayConfig.slots) {
          deleteBatch.delete(doc.reference);
          hasDeletions = true;
          continue;
        }

        final rowStart = dayRowOffsets[day]!;
        final rowIndex = rowStart + slotNum - 1;

        if (rowIndex < getTotalRows() && colIndex < classes.length) {
          ScheduleSlot slot = ScheduleSlot.fromJson(data);
          schedule[rowIndex][colIndex].value = slot;
          originalSchedule[rowIndex][colIndex] = ScheduleSlot(
            teacherId: slot.teacherId,
            subjectId: slot.subjectId,
            classroomId: slot.classroomId,
          );
          slotDocIds['${rowIndex}_$colIndex'] = doc.id;
          if (!slot.isEmpty) {
            String key = '${slot.teacherId}:${slot.subjectId}:${slot.classroomId}';
            teacherAssignmentCounts[key] = (teacherAssignmentCounts[key] ?? 0) + 1;
          }
        }
      }

      if (hasDeletions) {
        await deleteBatch.commit();
      }

      refreshTeacherPool();
    } catch (e) {
      debugPrint('Error fetching data: $e');
    } finally {
      isLoading.value = false;
      operationStatus.value = '';
    }
  }

  Future<void> saveAllSlotsToFirestore(BuildContext context) async {
    if (isLoadingOperation.value) return;
    if (!firestoreRefs.isAuthenticated || runningYear == null) return;

    isLoadingOperation.value = true;
    operationStatus.value = "Saving schedule...";

    try {
      final collectionRef = firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot');
      WriteBatch batch = FirebaseFirestore.instance.batch();
      int batchOperationCount = 0;
      const int maxBatchSize = 450;

      teacherAssignmentCounts.clear();
      for (var assignment in allAssignments) {
        String key = '${assignment.teacherId}:${assignment.subjectId}:${assignment.classroomId}';
        teacherAssignmentCounts[key] = 0;
      }

      int currentRow = 0;
      for (int dayIndex = 0; dayIndex < dayConfigs.length; dayIndex++) {
        if (!dayConfigs[dayIndex].isActive) continue;
        final day = dayConfigs[dayIndex].day;
        final slotsPerDay = dayConfigs[dayIndex].slots;

        for (int slotNum = 1; slotNum <= slotsPerDay; slotNum++) {
          final rowIndex = currentRow + slotNum - 1;
          for (int colIndex = 0; colIndex < classes.length; colIndex++) {
            final slot = schedule[rowIndex][colIndex].value;
            final originalSlot = originalSchedule[rowIndex][colIndex];

            final classroomId = classrooms.keys.firstWhere(
              (id) => classrooms[id]?.name == classes[colIndex],
              orElse: () => 'default',
            );
            final slotKey = '${rowIndex}_$colIndex';

            bool isChanged = slot.teacherId != originalSlot.teacherId || slot.subjectId != originalSlot.subjectId || slot.classroomId != originalSlot.classroomId;

            if (isChanged) {
              if (slot.isEmpty && !originalSlot.isEmpty) {
                // Delete
                final docId = slotDocIds[slotKey];
                if (docId != null) {
                  batch.delete(collectionRef.doc(docId));
                  batchOperationCount++;
                }
              } else if (!slot.isEmpty) {
                // Set/Update
                final docRef = slotDocIds[slotKey] != null ? collectionRef.doc(slotDocIds[slotKey]) : collectionRef.doc();

                ScheduleSlot slotData = ScheduleSlot(
                  classroomId: classroomId,
                  day: day,
                  slotNumber: slotNum,
                  subjectId: slot.subjectId,
                  teacherId: slot.teacherId,
                );
                batch.set(docRef, slotData.toJson());
                batchOperationCount++;
                if (slotDocIds[slotKey] == null) {
                  slotDocIds[slotKey] = docRef.id;
                }
              }

              if (batchOperationCount >= maxBatchSize) {
                await batch.commit();
                batch = FirebaseFirestore.instance.batch();
                batchOperationCount = 0;
              }
            }

            if (!slot.isEmpty) {
              String key = '${slot.teacherId}:${slot.subjectId}:${slot.classroomId}';
              teacherAssignmentCounts[key] = (teacherAssignmentCounts[key] ?? 0) + 1;
            }
          }
        }
        currentRow += slotsPerDay;
      }

      if (batchOperationCount > 0) {
        await batch.commit();
      }

      // Sync Original Schedule
      currentRow = 0;
      for (int dayIndex = 0; dayIndex < dayConfigs.length; dayIndex++) {
        if (!dayConfigs[dayIndex].isActive) continue;
        final slotsPerDay = dayConfigs[dayIndex].slots;
        for (int slotNum = 1; slotNum <= slotsPerDay; slotNum++) {
          final rowIndex = currentRow + slotNum - 1;
          for (int colIndex = 0; colIndex < classes.length; colIndex++) {
            final slot = schedule[rowIndex][colIndex].value;
            final slotKey = '${rowIndex}_$colIndex';

            if (slot.isEmpty && slotDocIds[slotKey] != null) {
              slotDocIds.remove(slotKey);
            }

            originalSchedule[rowIndex][colIndex] = ScheduleSlot(
              teacherId: slot.teacherId,
              subjectId: slot.subjectId,
              classroomId: slot.classroomId,
            );
          }
        }
        currentRow += slotsPerDay;
      }

      refreshTeacherPool();
      update();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppHelper.translate("schedule_saved_successfully")),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      debugPrint('Error saving slots: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppHelper.translate("failed_to_save", args: [e.toString()])),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      isLoadingOperation.value = false;
      operationStatus.value = '';
    }
  }

  void resetSchedule(BuildContext context) {
    if (isLoadingOperation.value) return;
    isLoadingOperation.value = true;
    operationStatus.value = "Resetting schedule...";

    Future.delayed(const Duration(milliseconds: 100), () {
      int totalRows = getTotalRows();
      for (int i = 0; i < totalRows; i++) {
        for (int j = 0; j < classes.length; j++) {
          schedule[i][j].value = ScheduleSlot();
        }
      }

      teacherAssignmentCounts.clear();
      for (var assignment in allAssignments) {
        String key = '${assignment.teacherId}:${assignment.subjectId}:${assignment.classroomId}';
        teacherAssignmentCounts[key] = 0;
      }

      refreshTeacherPool();
      update();

      isLoadingOperation.value = false;
      operationStatus.value = '';
    });
  }

  void refreshTeacherPool() {
    availableAssignments.clear();
    availableAssignments.addAll(allAssignments);
  }

  int getRemainingHours(String teacherId, String subjectId, String classroomId) {
    final assignment = allAssignments.firstWhereOrNull(
      (a) => a.teacherId == teacherId && a.subjectId == subjectId && a.classroomId == classroomId,
    );
    int maxMeetings = assignment?.weeklyMeetings ?? 0;
    int currentCount = teacherAssignmentCounts['$teacherId:$subjectId:$classroomId'] ?? 0;
    return maxMeetings - currentCount;
  }

  bool hasTeacherConflict(String teacherId, int rowIndex, int colIndex) {
    // Jika fitur security dimatikan, bypass pengecekan bentrok
    if (!isConflictCheckEnabled.value) return false;

    // Determine which day this rowIndex belongs to[cite: 1]
    int currentOffset = 0;
    int dayStartRow = 0;
    int dayEndRow = 0;

    for (var config in dayConfigs) {
      if (!config.isActive) continue;
      if (rowIndex < currentOffset + config.slots) {
        dayStartRow = currentOffset;
        dayEndRow = currentOffset + config.slots;
        break;
      }
      currentOffset += config.slots;
    }

    // Check conflict in the same time slot across all classes[cite: 1]
    for (int c = 0; c < classes.length; c++) {
      if (c == colIndex) continue; // Don't check self[cite: 1]
      final slot = schedule[rowIndex][c].value;
      if (!slot.isEmpty && slot.teacherId == teacherId) {
        return true;
      }
    }
    return false;
  }

  void handleReorder(BuildContext context, int oldIndex, int newIndex) {
    final oldRow = oldIndex ~/ classes.length;
    final oldCol = oldIndex % classes.length;
    final newRow = newIndex ~/ classes.length;
    final newCol = newIndex % classes.length;

    if (oldRow >= getTotalRows() || newRow >= getTotalRows()) return;

    final oldSlot = schedule[oldRow][oldCol].value;
    final newSlot = schedule[newRow][newCol].value;

    final oldClassName = classes[oldCol];
    final newClassName = classes[newCol];

    if (oldClassName != newClassName) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppHelper.translate("cannot_swap_classes", args: [oldClassName.toString(), newClassName.toString()])),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Temporary Swap
    schedule[oldRow][oldCol].value = newSlot;
    schedule[newRow][newCol].value = oldSlot;

    // Validate Conflict
    if (!oldSlot.isEmpty && hasTeacherConflict(oldSlot.teacherId!, newRow, newCol)) {
      // Revert
      schedule[oldRow][oldCol].value = oldSlot;
      schedule[newRow][newCol].value = newSlot;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate("conflict_teacher_busy")), backgroundColor: Colors.red));
      return;
    }

    if (!newSlot.isEmpty && hasTeacherConflict(newSlot.teacherId!, oldRow, oldCol)) {
      // Revert
      schedule[oldRow][oldCol].value = oldSlot;
      schedule[newRow][newCol].value = newSlot;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate("conflict_teacher_busy")), backgroundColor: Colors.red));
      return;
    }

    // Recalculate maps logic
    teacherAssignmentCounts.clear();
    int currentRow = 0;
    for (int dayIndex = 0; dayIndex < dayConfigs.length; dayIndex++) {
      if (!dayConfigs[dayIndex].isActive) continue;
      final slotsPerDay = dayConfigs[dayIndex].slots;
      for (int slotNum = 1; slotNum <= slotsPerDay; slotNum++) {
        final rowIndex = currentRow + slotNum - 1;
        for (int colIndex = 0; colIndex < classes.length; colIndex++) {
          final slot = schedule[rowIndex][colIndex].value;
          if (!slot.isEmpty) {
            String key = '${slot.teacherId}:${slot.subjectId}:${slot.classroomId}';
            teacherAssignmentCounts[key] = (teacherAssignmentCounts[key] ?? 0) + 1;
          }
        }
      }
      currentRow += slotsPerDay;
    }
    refreshTeacherPool();
  }

  void deleteSlot(int rowIndex, int colIndex) {
    if (!schedule[rowIndex][colIndex].value.isEmpty) {
      final slot = schedule[rowIndex][colIndex].value;
      schedule[rowIndex][colIndex].value = ScheduleSlot();

      String key = '${slot.teacherId}:${slot.subjectId}:${slot.classroomId}';
      if (teacherAssignmentCounts.containsKey(key)) {
        teacherAssignmentCounts[key] = max(0, teacherAssignmentCounts[key]! - 1);
      }
      refreshTeacherPool();
    }
  }

  // --- AUTO ORDER: FILLS GAPS WITHOUT WIPING GRID ---
  Future<void> autoOrderSchedule(BuildContext context) async {
    if (isLoadingOperation.value) return;

    isLoadingOperation.value = true;
    operationStatus.value = AppHelper.translate("analyzing_schedule_filling_gaps");

    await Future.delayed(const Duration(milliseconds: 250));

    try {
      int totalRows = getTotalRows();

      // 1. ANALYZE EXISTING GRID (Instead of Clearing it)
      teacherAssignmentCounts.clear();
      for (var assignment in allAssignments) {
        String key = '${assignment.teacherId}:${assignment.subjectId}:${assignment.classroomId}';
        teacherAssignmentCounts[key] = 0;
      }

      Map<String, Set<int>> teacherOccupiedRows = {};
      for (var teacherId in teachers.keys) {
        teacherOccupiedRows[teacherId] = {};
      }

      // Scan existing
      for (int r = 0; r < totalRows; r++) {
        for (int c = 0; c < classes.length; c++) {
          final slot = schedule[r][c].value;

          if (!slot.isEmpty) {
            if (slot.teacherId != null) {
              teacherOccupiedRows.putIfAbsent(slot.teacherId!, () => {});
              teacherOccupiedRows[slot.teacherId]!.add(r);
            }
            if (slot.teacherId != null && slot.classroomId != null && slot.subjectId != null) {
              String key = '${slot.teacherId}:${slot.subjectId}:${slot.classroomId}';
              teacherAssignmentCounts[key] = (teacherAssignmentCounts[key] ?? 0) + 1;
            }
          }
        }
      }

      // 2. HELPER: Block Strategy based on remaining hours
      List<int> getSessionBlocks(int remainingHours) {
        if (remainingHours <= 0) return [];
        if (remainingHours == 6) return [3, 3];
        if (remainingHours == 5) return [3, 2];
        if (remainingHours == 4) return [2, 2];
        if (remainingHours == 3) return [3];
        if (remainingHours == 2) return [2];
        if (remainingHours == 1) return [1];

        List<int> blocks = [];
        int temp = remainingHours;
        while (temp > 0) {
          if (temp >= 3) {
            blocks.add(3);
            temp -= 3;
          } else if (temp >= 2) {
            blocks.add(2);
            temp -= 2;
          } else {
            blocks.add(1);
            temp -= 1;
          }
        }
        blocks.sort((a, b) => b.compareTo(a));
        return blocks;
      }

      // 3. IDENTIFY REMAINING WORK
      List<TeachingAssignmentModel> queue = [];
      for (var assignment in allAssignments) {
        String key = '${assignment.teacherId}:${assignment.subjectId}:${assignment.classroomId}';
        int currentCount = teacherAssignmentCounts[key] ?? 0;
        int totalNeeded = assignment.weeklyMeetings ?? 0;

        if (currentCount < totalNeeded) {
          queue.add(assignment);
        }
      }

      queue.sort((a, b) {
        int remA = (a.weeklyMeetings ?? 0) - (teacherAssignmentCounts['${a.teacherId}:${a.subjectId}:${a.classroomId}'] ?? 0);
        int remB = (b.weeklyMeetings ?? 0) - (teacherAssignmentCounts['${b.teacherId}:${b.subjectId}:${b.classroomId}'] ?? 0);
        return remB.compareTo(remA);
      });

      Map<int, int> dayStartRows = {};
      int cRow = 0;
      for (int i = 0; i < dayConfigs.length; i++) {
        dayStartRows[i] = cRow;
        if (dayConfigs[i].isActive) cRow += dayConfigs[i].slots;
      }

      // 4. FILL GAPS
      for (var assignment in queue) {
        final teacherId = assignment.teacherId!;
        final classroomId = assignment.classroomId!;
        final colIndex = classes.indexOf(classrooms[classroomId]?.name ?? 'Unknown');

        if (colIndex == -1) continue;

        int currentCount = teacherAssignmentCounts['$teacherId:${assignment.subjectId}:$classroomId'] ?? 0;
        int remainingHours = (assignment.weeklyMeetings ?? 0) - currentCount;

        if (remainingHours <= 0) continue;

        List<int> blocksToAssign = getSessionBlocks(remainingHours);
        Set<String> usedDays = {};

        for (int blockSize in blocksToAssign) {
          bool placed = false;

          List<int> dayIndices = [];
          for (int i = 0; i < dayConfigs.length; i++) {
            if (dayConfigs[i].isActive) dayIndices.add(i);
          }

          dayIndices.shuffle(); // Spread load

          for (int dayIndex in dayIndices) {
            if (placed) break;

            final startRow = dayStartRows[dayIndex]!;
            final slotsCount = dayConfigs[dayIndex].slots;

            for (int s = 0; s <= slotsCount - blockSize; s++) {
              bool canFit = true;
              List<int> rowsToCheck = [];

              for (int k = 0; k < blockSize; k++) {
                int currentRow = startRow + s + k;
                rowsToCheck.add(currentRow);

                // Check 1: Slot taken by anyone?
                if (!schedule[currentRow][colIndex].value.isEmpty) {
                  canFit = false;
                  break;
                }
                // Check 2: Teacher busy elsewhere?
                if (teacherOccupiedRows[teacherId]?.contains(currentRow) ?? false) {
                  canFit = false;
                  break;
                }
              }

              if (canFit) {
                for (int row in rowsToCheck) {
                  schedule[row][colIndex].value = ScheduleSlot(teacherId: teacherId, subjectId: assignment.subjectId, classroomId: classroomId);
                  if (teacherOccupiedRows[teacherId] == null) teacherOccupiedRows[teacherId] = {};
                  teacherOccupiedRows[teacherId]!.add(row);
                }
                usedDays.add(dayConfigs[dayIndex].day);
                placed = true;
                break;
              }
            }
          }
        }
      }

      // 5. FINAL REFRESH
      teacherAssignmentCounts.clear();
      int currentRow = 0;
      for (int dayIndex = 0; dayIndex < dayConfigs.length; dayIndex++) {
        if (!dayConfigs[dayIndex].isActive) continue;
        final slotsPerDay = dayConfigs[dayIndex].slots;
        for (int slotNum = 1; slotNum <= slotsPerDay; slotNum++) {
          final rowIndex = currentRow + slotNum - 1;
          for (int col = 0; col < classes.length; col++) {
            final slot = schedule[rowIndex][col].value;
            if (!slot.isEmpty) {
              String key = '${slot.teacherId}:${slot.subjectId}:${slot.classroomId}';
              teacherAssignmentCounts[key] = (teacherAssignmentCounts[key] ?? 0) + 1;
            }
          }
        }
        currentRow += slotsPerDay;
      }

      refreshTeacherPool();
      update();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppHelper.translate("gaps_filled_successfully")),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      debugPrint("Auto Schedule Error: $e");
    } finally {
      isLoadingOperation.value = false;
      operationStatus.value = '';
    }
  }

  Future<void> saveDayConfigsToFirestore() async {
    if (runningYear == null) return;
    try {
      await firestoreRefs.scheduleRef.doc(runningYear).set({
        'dayConfigs': dayConfigs.map((config) => config.toJson()).toList(),
      }, SetOptions(merge: true));
      debugPrint('Day configurations saved to Firestore');
    } catch (e) {
      debugPrint('Error saving day configs: $e');
    }
  }

  Future<void> updateScheduleBasedOnDayConfigs() async {
    isLoading.value = true;
    try {
      schedule.value = RxList<RxList<Rx<ScheduleSlot>>>.from(
        List<RxList<Rx<ScheduleSlot>>>.generate(
          getTotalRows(),
          (_) => RxList<Rx<ScheduleSlot>>.from(
            List<Rx<ScheduleSlot>>.generate(
              classes.length,
              (_) => Rx<ScheduleSlot>(ScheduleSlot()),
            ),
          ),
        ),
      );
      originalSchedule = List.generate(
        getTotalRows(),
        (_) => List.generate(classes.length, (_) => ScheduleSlot()),
      );

      QuerySnapshot scheduleSnapshot = await firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot').get();
      Map<String, MapEntry<String, ScheduleSlot>> slotMap = {};
      for (var doc in scheduleSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final day = data['day'] as String;
        final slotNum = data['slotNumber'] as int;
        final classroomId = data['classroomId'] as String;
        final slot = ScheduleSlot.fromJson(data);
        slotMap['$day:$slotNum:$classroomId'] = MapEntry(doc.id, slot);
      }

      int currentRow = 0;
      for (int dayIndex = 0; dayIndex < dayConfigs.length; dayIndex++) {
        if (!dayConfigs[dayIndex].isActive) continue;
        final day = dayConfigs[dayIndex].day;
        final slotsPerDay = dayConfigs[dayIndex].slots;

        for (int slotNum = 1; slotNum <= slotsPerDay; slotNum++) {
          final rowIndex = currentRow + slotNum - 1;
          for (int colIndex = 0; colIndex < classes.length; colIndex++) {
            final classroomId = classrooms.keys.firstWhere(
              (id) => classrooms[id]?.name == classes[colIndex],
              orElse: () => 'default',
            );
            final slotKey = '$day:$slotNum:$classroomId';
            final slotEntry = slotMap[slotKey];

            if (slotEntry != null) {
              final slot = slotEntry.value;
              schedule[rowIndex][colIndex].value = slot;
              originalSchedule[rowIndex][colIndex] = ScheduleSlot(
                teacherId: slot.teacherId,
                subjectId: slot.subjectId,
                classroomId: slot.classroomId,
              );
              slotDocIds['${rowIndex}_$colIndex'] = slotEntry.key;
              if (!slot.isEmpty) {
                String key = '${slot.teacherId}:${slot.subjectId}:${slot.classroomId}';
                teacherAssignmentCounts[key] = (teacherAssignmentCounts[key] ?? 0) + 1;
              }
            }
          }
        }
        currentRow += slotsPerDay;
      }

      slotDocIds.removeWhere((key, value) {
        final parts = key.split('_');
        final rowIndex = int.parse(parts[0]);
        final colIndex = int.parse(parts[1]);
        return rowIndex >= getTotalRows() || colIndex >= classes.length;
      });

      refreshTeacherPool();
      update();
      debugPrint('Schedule updated based on day configs');
    } catch (e) {
      debugPrint('Error updating schedule: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Map<String, dynamic> _buildScheduleContext() {
    // 1. Identify Remaining Work (Assignments not yet filled)
    List<Map<String, dynamic>> remainingTasks = [];

    // Recalculate current counts just to be safe
    Map<String, int> currentCounts = {};
    int totalRows = getTotalRows();

    // Map existing teacher busy times: teacherId -> Set of Row Indices
    Map<String, Set<int>> teacherBusyRows = {};

    for (int r = 0; r < totalRows; r++) {
      for (int c = 0; c < classes.length; c++) {
        final slot = schedule[r][c].value;
        if (!slot.isEmpty) {
          // Track counts
          String key = '${slot.teacherId}:${slot.subjectId}:${slot.classroomId}';
          currentCounts[key] = (currentCounts[key] ?? 0) + 1;

          // Track busy rows for conflict checks
          if (slot.teacherId != null) {
            teacherBusyRows.putIfAbsent(slot.teacherId!, () => {});
            teacherBusyRows[slot.teacherId]!.add(r);
          }
        }
      }
    }

    // Filter assignments that still need slots
    for (var assignment in allAssignments) {
      String key = '${assignment.teacherId}:${assignment.subjectId}:${assignment.classroomId}';
      int current = currentCounts[key] ?? 0;
      int needed = assignment.weeklyMeetings ?? 0;
      int remaining = needed - current;

      if (remaining > 0) {
        remainingTasks.add({
          'teacherId': assignment.teacherId,
          'subjectId': assignment.subjectId,
          'classroomId': assignment.classroomId,
          'className': classrooms[assignment.classroomId]?.name,
          'teacherName': teachers[assignment.teacherId]?.name,
          'sessionsNeeded': remaining,
        });
      }
    }

    // 2. Map Available Slots per Class
    // Format: { "Class A": [0, 1, 4, 5], "Class B": [2, 3] } (List of empty Row Indices)
    Map<String, List<int>> emptySlotsPerClass = {};
    for (int c = 0; c < classes.length; c++) {
      String className = classes[c];
      emptySlotsPerClass[className] = [];
      for (int r = 0; r < totalRows; r++) {
        if (schedule[r][c].value.isEmpty) {
          emptySlotsPerClass[className]!.add(r);
        }
      }
    }

    // 3. Serialize Busy Rows for AI Constraint Checking
    Map<String, List<int>> serializedBusyRows = {};
    teacherBusyRows.forEach((key, value) {
      serializedBusyRows[key] = value.toList();
    });

    return {
      'remainingTasks': remainingTasks,
      'emptySlotsPerClass': emptySlotsPerClass,
      'teacherBusyRows': serializedBusyRows,
      'totalRows': totalRows,
    };
  }

  int getTotalHours(String teacherId, String classroomId) {
    final assignment = allAssignments.firstWhereOrNull(
      (a) => a.teacherId == teacherId && a.classroomId == classroomId,
    );
    return assignment?.weeklyMeetings ?? 0;
  }

  int get totalSlotsCount => getTotalRows() * classes.length;

  int get occupiedSlotsCount {
    int count = 0;
    for (var row in schedule) {
      for (var slot in row) {
        if (!slot.value.isEmpty) count++;
      }
    }
    return count;
  }

  int get remainingSlotsCount => totalSlotsCount - occupiedSlotsCount;

  // Helper to get total/remaining for a specific teacher across ALL their assignments
  Map<String, int> getTeacherTotalProgress(String teacherId) {
    int total = 0;
    int remaining = 0;
    final teacherAssignments = allAssignments.where((a) => a.teacherId == teacherId);
    for (var a in teacherAssignments) {
      total += a.weeklyMeetings ?? 0;
      remaining += getRemainingHours(teacherId, a.subjectId!, a.classroomId!);
    }
    return {'total': total, 'remaining': remaining};
  }
}
