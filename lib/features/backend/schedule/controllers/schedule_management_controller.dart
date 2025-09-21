import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/school_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../../../models/schedule/teacher_schedule_model.dart';

class ScheduleManagementController extends GetxController {
  final firestoreRefs = FirestoreReferences.instance;
  final SchoolSettingController schoolSettingController = Get.find<SchoolSettingController>();
  final List<String> days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  final RxList<DayConfig> dayConfigs = <DayConfig>[].obs;
  final RxList<String> classes = <String>[].obs;
  final RxMap<String, ClassroomModel> classrooms = <String, ClassroomModel>{}.obs;
  final RxMap<String, UserModel> teachers = <String, UserModel>{}.obs;
  final RxMap<String, SubjectModel> subjects = <String, SubjectModel>{}.obs;
  final RxMap<String, Color> teacherSubjectColors = <String, Color>{}.obs;
  late RxList<RxList<Rx<ScheduleSlot>>> schedule;
  final RxBool isLoading = true.obs;
  final RxBool isLoadingOperation = false.obs;
  final RxMap<String, int> teacherAssignmentCounts = <String, int>{}.obs;
  final RxList<TeachingAssignmentModel> availableAssignments = <TeachingAssignmentModel>[].obs;
  final List<TeachingAssignmentModel> allAssignments = [];
  String? runningYear;
  final RxMap<String, String> slotDocIds = <String, String>{}.obs;
  late List<List<ScheduleSlot>> originalSchedule;

  @override
  void onReady() {
    super.onReady();
    dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
    runningYear = schoolSettingController.schoolSetting.value?.runningYear ?? '';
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
    return TimeRange(startTime: TimeOfDay(hour: 7, minute: 0), endTime: TimeOfDay(hour: 7, minute: 40));
  }

  Color _generateColor(String teacherId, String subjectId) {
    final key = '$teacherId:$subjectId';
    if (teacherSubjectColors.containsKey(key)) return teacherSubjectColors[key]!;

    final hash = key.hashCode;
    int r = (hash & 0xFF0000) >> 16;
    int g = (hash & 0x00FF00) >> 8;
    int b = hash & 0x0000FF;

    const double darkenFactor = 0.9;
    r = (r * darkenFactor).clamp(0, 255).toInt();
    g = (g * darkenFactor).clamp(0, 255).toInt();
    b = (b * darkenFactor).clamp(0, 255).toInt();

    final color = Color.fromRGBO(r, g, b, 1.0);
    teacherSubjectColors[key] = color;
    return color;
  }

  Future<void> fetchDataFromFirestore() async {
    try {
      isLoading.value = true;
      await firestoreRefs.waitForInitialization();
      if (!firestoreRefs.isAuthenticated) {
        debugPrint('User not authenticated, cannot fetch data');
        isLoading.value = false;
        return;
      }
      if (runningYear == null || runningYear!.isEmpty) {
        debugPrint('Running year not found');
        runningYear = 'default';
      }

      // Fetch day configurations
      DocumentSnapshot settingsDoc = await firestoreRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          List<dynamic> configs = data['dayConfigs'];
          dayConfigs.value = configs.map((json) => DayConfig.fromJson(json)).toList();
          for (var config in dayConfigs) {
            config.ensureTimeRanges();
          }
        } else {
          dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
          for (var config in dayConfigs) {
            config.ensureTimeRanges();
          }
        }
      } else {
        dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
        for (var config in dayConfigs) {
          config.ensureTimeRanges();
        }
      }

      // Fetch classrooms with runningYear filter
      QuerySnapshot classroomSnapshot = await firestoreRefs.classroomRef.where('running_year', isEqualTo: runningYear).get();
      classrooms.value = {for (var doc in classroomSnapshot.docs) doc.id: ClassroomModel.fromFirestore(doc)};
      classes.value = classrooms.values.map((classroom) => classroom.name ?? 'Unknown').toList();
      classes.sort((a, b) => a.compareTo(b));
      if (classes.isEmpty) {
        classes.value = ['Default Class'];
        classrooms.value = {'default': ClassroomModel(id: 'default', name: 'Default Class', runningYear: runningYear)};
      }

      // Fetch teachers
      QuerySnapshot teacherSnapshot = await firestoreRefs.userRef.where('schoolId', isEqualTo: firestoreRefs.schoolId.value).where('role', isEqualTo: 'teacher').get();
      teachers.value = {for (var doc in teacherSnapshot.docs) doc.id: UserModel.fromFirestore(doc)};

      // Fetch subjects with runningYear filter
      QuerySnapshot subjectSnapshot = await firestoreRefs.subjectRef.where('running_year', isEqualTo: runningYear).get();
      subjects.value = {for (var doc in subjectSnapshot.docs) doc.id: SubjectModel.fromFirestore(doc)};

      // Initialize schedule
      schedule.value = List.generate(
        getTotalRows(),
        (_) => List.generate(classes.length, (_) => Rx<ScheduleSlot>(ScheduleSlot())).obs,
      ).obs;
      originalSchedule = List.generate(
        getTotalRows(),
        (_) => List.generate(classes.length, (_) => ScheduleSlot()),
      );

      // Fetch teaching assignments
      QuerySnapshot assignmentSnapshot = await firestoreRefs.teachingAssignmentRef.where('running_year', isEqualTo: runningYear).get();
      allAssignments.clear();
      for (var doc in assignmentSnapshot.docs) {
        TeachingAssignmentModel assignment = TeachingAssignmentModel.fromFirestore(doc);
        allAssignments.add(assignment);
        String key = '${assignment.teacherId}:${assignment.classroomId}';
        teacherAssignmentCounts[key] = 0;
        _generateColor(assignment.teacherId!, assignment.subjectId!);
      }

      // Fetch schedule slots
      QuerySnapshot scheduleSnapshot = await firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot').get();
      for (var doc in scheduleSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final day = data['day'] as String;
        final slotNum = data['slotNumber'] as int;
        final classroomId = data['classroomId'] as String;
        final colIndex = classes.indexOf(classrooms[classroomId]?.name ?? 'Unknown');
        final dayConfig = dayConfigs.firstWhereOrNull((config) => config.day == day && config.isActive);
        if (dayConfig == null || colIndex == -1 || slotNum < 1 || slotNum > dayConfig.slots) {
          await doc.reference.delete();
          debugPrint('Deleted invalid slot ${doc.id}: day $day not active or invalid position');
          continue;
        }
        final dayIndex = activeDays.indexOf(day);
        final rowOffset = dayConfigs.take(dayIndex).fold(0, (sum, config) => sum + (config.isActive ? config.slots : 0));
        final rowIndex = rowOffset + slotNum - 1;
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
            String key = '${slot.teacherId}:${slot.classroomId}';
            teacherAssignmentCounts[key] = (teacherAssignmentCounts[key] ?? 0) + 1;
          }
        }
      }

      refreshTeacherPool();
      debugPrint('Data fetched: ${classes.length} classes, ${activeDays.length} active days, ${availableAssignments.length} teachers available');
    } catch (e) {
      debugPrint('Error fetching data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> saveAllSlotsToFirestore(BuildContext context) async {
    if (isLoadingOperation.value) return;
    if (!firestoreRefs.isAuthenticated || runningYear == null) return;
    isLoadingOperation.value = true;

    try {
      final collectionRef = firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot');
      WriteBatch batch = FirebaseFirestore.instance.batch();
      int batchOperationCount = 0;
      const int maxBatchSize = 500;

      teacherAssignmentCounts.clear();
      for (var assignment in allAssignments) {
        String key = '${assignment.teacherId}:${assignment.classroomId}';
        teacherAssignmentCounts[key] = 0;
      }

      int changedSlots = 0;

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
              changedSlots++;
              if (slot.isEmpty && !originalSlot.isEmpty) {
                final docId = slotDocIds[slotKey];
                if (docId != null) {
                  batch.delete(collectionRef.doc(docId));
                  batchOperationCount++;
                  debugPrint('Queued deletion of slot at $docId');
                }
              } else if (!slot.isEmpty) {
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
                debugPrint('Queued save of slot at ${docRef.id}');
                if (slotDocIds[slotKey] == null) {
                  slotDocIds[slotKey] = docRef.id;
                }
              }

              if (batchOperationCount >= maxBatchSize) {
                await batch.commit();
                debugPrint('Committed batch with $batchOperationCount operations');
                batch = FirebaseFirestore.instance.batch();
                batchOperationCount = 0;
              }
            }

            if (!slot.isEmpty) {
              String key = '${slot.teacherId}:${slot.classroomId}';
              teacherAssignmentCounts[key] = (teacherAssignmentCounts[key] ?? 0) + 1;
            }
          }
        }
        currentRow += slotsPerDay;
      }

      if (batchOperationCount > 0) {
        await batch.commit();
        debugPrint('Committed final batch with $batchOperationCount operations');
      }

      // Update originalSchedule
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
      debugPrint('Saved $changedSlots changed slots to Firestore');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Schedule saved successfully!'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      debugPrint('Error saving slots: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save schedule: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
    } finally {
      isLoadingOperation.value = false;
    }
  }

  void resetSchedule(BuildContext context) {
    if (isLoadingOperation.value) return;
    isLoadingOperation.value = true;

    int currentRow = 0;
    for (int dayIndex = 0; dayIndex < dayConfigs.length; dayIndex++) {
      if (!dayConfigs[dayIndex].isActive) continue;
      final slotsPerDay = dayConfigs[dayIndex].slots;
      for (int slotNum = 1; slotNum <= slotsPerDay; slotNum++) {
        final rowIndex = currentRow + slotNum - 1;
        for (int colIndex = 0; colIndex < classes.length; colIndex++) {
          schedule[rowIndex][colIndex].value = ScheduleSlot();
        }
      }
      currentRow += slotsPerDay;
    }

    teacherAssignmentCounts.clear();
    for (var assignment in allAssignments) {
      String key = '${assignment.teacherId}:${assignment.classroomId}';
      teacherAssignmentCounts[key] = 0;
    }
    refreshTeacherPool();
    update();
    debugPrint('Schedule reset to empty');

    isLoadingOperation.value = false;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Schedule reset to empty.'),
        backgroundColor: Colors.blue,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void refreshTeacherPool() {
    availableAssignments.clear();
    availableAssignments.addAll(allAssignments);
    debugPrint('Refreshed teacher pool: ${availableAssignments.length} teachers available');
  }

  int getRemainingHours(String teacherId, String classroomId) {
    final assignment = allAssignments.firstWhereOrNull(
      (a) => a.teacherId == teacherId && a.classroomId == classroomId,
    );
    int maxMeetings = assignment?.weeklyMeetings ?? 0;
    int currentCount = teacherAssignmentCounts['$teacherId:$classroomId'] ?? 0;
    return maxMeetings - currentCount;
  }

  bool hasTeacherConflict(String teacherId, int rowIndex, int colIndex) {
    int currentRow = 0;
    for (int dayIndex = 0; dayIndex < dayConfigs.length; dayIndex++) {
      if (!dayConfigs[dayIndex].isActive) continue;
      final slotsPerDay = dayConfigs[dayIndex].slots;
      final startOfDay = currentRow;
      final endOfDay = currentRow + slotsPerDay;

      if (rowIndex >= startOfDay && rowIndex < endOfDay) {
        final slotNum = (rowIndex - startOfDay) + 1;
        for (int i = startOfDay; i < endOfDay; i++) {
          for (int j = 0; j < classes.length; j++) {
            if (i == rowIndex && j == colIndex) continue;
            final slot = schedule[i][j].value;
            if (!slot.isEmpty && slot.teacherId == teacherId && (i - startOfDay) + 1 == slotNum) {
              debugPrint('Conflict found at row: $i, col: $j, teacher: ${slot.teacherId}, slot: ${(i - startOfDay) + 1}');
              return true;
            }
          }
        }
      }
      currentRow += slotsPerDay;
    }
    debugPrint('No conflict found for teacherId: $teacherId');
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
    final oldClassroomId = classrooms.keys.firstWhere(
      (id) => classrooms[id]?.name == classes[oldCol],
      orElse: () => 'default',
    );
    final newClassroomId = classrooms.keys.firstWhere(
      (id) => classrooms[id]?.name == classes[newCol],
      orElse: () => 'default',
    );

    if (oldClassroomId != newClassroomId) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cannot reorder between different classrooms (${classes[oldCol]} to ${classes[newCol]})'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
      debugPrint('Rejected reorder: $oldClassroomId != $newClassroomId');
      return;
    }

    schedule[oldRow][oldCol].value = newSlot;
    schedule[newRow][newCol].value = oldSlot;

    if (!oldSlot.isEmpty && hasTeacherConflict(oldSlot.teacherId!, newRow, newCol)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Teacher ${teachers[oldSlot.teacherId!]?.name ?? 'Unknown'} has a scheduling conflict',
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
      debugPrint('Rejected reorder: Teacher conflict for ${oldSlot.teacherId}');
      schedule[oldRow][oldCol].value = oldSlot;
      schedule[newRow][newCol].value = newSlot;
      return;
    }
    if (!newSlot.isEmpty && hasTeacherConflict(newSlot.teacherId!, oldRow, oldCol)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Teacher ${teachers[newSlot.teacherId!]?.name ?? 'Unknown'} has a scheduling conflict',
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
      debugPrint('Rejected reorder: Teacher conflict for ${newSlot.teacherId}');
      schedule[oldRow][oldCol].value = oldSlot;
      schedule[newRow][newCol].value = newSlot;
      return;
    }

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
            String key = '${slot.teacherId}:${slot.classroomId}';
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
      schedule[rowIndex][colIndex].value = ScheduleSlot();
      teacherAssignmentCounts.clear();
      int currentRow = 0;
      for (int dayIndex = 0; dayIndex < dayConfigs.length; dayIndex++) {
        if (!dayConfigs[dayIndex].isActive) continue;
        final slotsPerDay = dayConfigs[dayIndex].slots;
        for (int slotNum = 1; slotNum <= slotsPerDay; slotNum++) {
          final row = currentRow + slotNum - 1;
          for (int col = 0; col < classes.length; col++) {
            final slot = schedule[row][col].value;
            if (!slot.isEmpty) {
              String key = '${slot.teacherId}:${slot.classroomId}';
              teacherAssignmentCounts[key] = (teacherAssignmentCounts[key] ?? 0) + 1;
            }
          }
        }
        currentRow += slotsPerDay;
      }
      refreshTeacherPool();
      update();
      debugPrint('Deleted slot at row: $rowIndex, col: $colIndex');
    }
  }

  void showSettingsDialog(BuildContext context) {
    final List<bool> isDaySelected = List.generate(days.length, (index) => dayConfigs[index].isActive);
    final List<int> slotCounts = List.generate(days.length, (index) => dayConfigs[index].slots);
    final List<List<TimeRange>> timeRangesPerDay = List.generate(days.length, (index) => List.from(dayConfigs[index].timeRanges));
    final List<List<BreakConfig>> breaksPerDay = List.generate(days.length, (index) => List.from(dayConfigs[index].breaks));

    // showDialog(
    //   context: context,
    //   builder: (context) => AlertDialog(
    //     title: Text(AppHelper.translate('schedule_settings').toTitleCase()),
    //     content: SingleChildScrollView(
    //       child: Column(
    //         mainAxisSize: MainAxisSize.min,
    //         children: [
    //           ...List.generate(days.length, (index) {
    //             return Column(
    //               crossAxisAlignment: CrossAxisAlignment.start,
    //               children: [
    //                 Row(
    //                   children: [
    //                     Checkbox(
    //                       value: isDaySelected[index],
    //                       onChanged: (value) {
    //                         setState(() {
    //                           isDaySelected[index] = value ?? false;
    //                           if (!isDaySelected[index]) {
    //                             slotCounts[index] = 0;
    //                             timeRangesPerDay[index].clear();
    //                             breaksPerDay[index].clear();
    //                           } else if (slotCounts[index] == 0) {
    //                             slotCounts[index] = 10;
    //                             timeRangesPerDay[index] = List.generate(
    //                               slotCounts[index],
    //                               (i) => TimeRange(
    //                                 startTime: TimeOfDay(hour: 7 + (i ~/ 2), minute: i % 2 == 0 ? 0 : 30),
    //                                 endTime: TimeOfDay(hour: 7 + ((i + 1) ~/ 2), minute: (i + 1) % 2 == 0 ? 0 : 30),
    //                               ),
    //                             );
    //                           }
    //                         });
    //                       },
    //                     ),
    //                     Text(days[index]),
    //                     const SizedBox(width: 16),
    //                     if (isDaySelected[index])
    //                       SizedBox(
    //                         width: 100,
    //                         child: TextField(
    //                           decoration: const InputDecoration(
    //                             labelText: 'Slots',
    //                             border: OutlineInputBorder(),
    //                           ),
    //                           keyboardType: TextInputType.number,
    //                           controller: TextEditingController(text: slotCounts[index].toString()),
    //                           textDirection: TextDirection.ltr,
    //                           onChanged: (value) {
    //                             int? slots = int.tryParse(value);
    //                             if (slots != null && slots > 0 && slots <= 20) {
    //                               setState(() {
    //                                 slotCounts[index] = slots;
    //                                 while (timeRangesPerDay[index].length < slots) {
    //                                   final lastTime = timeRangesPerDay[index].isEmpty ? TimeOfDay(hour: 7, minute: 0) : timeRangesPerDay[index].last.endTime;
    //                                   timeRangesPerDay[index].add(
    //                                     TimeRange(
    //                                       startTime: lastTime,
    //                                       endTime: TimeOfDay(
    //                                         hour: lastTime.hour + (lastTime.minute + 40) ~/ 60,
    //                                         minute: (lastTime.minute + 40) % 60,
    //                                       ),
    //                                     ),
    //                                   );
    //                                 }
    //                                 timeRangesPerDay[index] = timeRangesPerDay[index].take(slots).toList();
    //                                 breaksPerDay[index].removeWhere((b) => b.afterSlot >= slots);
    //                               });
    //                             }
    //                           },
    //                         ),
    //                       ),
    //                   ],
    //                 ),
    //                 if (isDaySelected[index]) ...[
    //                   ...List.generate(slotCounts[index], (slotIndex) {
    //                     return Padding(
    //                       padding: const EdgeInsets.only(left: 16.0, top: 8.0),
    //                       child: Row(
    //                         children: [
    //                           Text('Slot ${slotIndex + 1}: '),
    //                           TextButton(
    //                             onPressed: () async {
    //                               final newStartTime = await showTimePicker(
    //                                 context: context,
    //                                 initialTime: timeRangesPerDay[index][slotIndex].startTime,
    //                               );
    //                               if (newStartTime != null) {
    //                                 setState(() {
    //                                   timeRangesPerDay[index][slotIndex] = TimeRange(
    //                                     startTime: newStartTime,
    //                                     endTime: timeRangesPerDay[index][slotIndex].endTime,
    //                                   );
    //                                 });
    //                               }
    //                             },
    //                             child: Text(timeRangesPerDay[index][slotIndex].startTime.format(context)),
    //                           ),
    //                           const Text(' - '),
    //                           TextButton(
    //                             onPressed: () async {
    //                               final newEndTime = await showTimePicker(
    //                                 context: context,
    //                                 initialTime: timeRangesPerDay[index][slotIndex].endTime,
    //                               );
    //                               if (newEndTime != null) {
    //                                 setState(() {
    //                                   timeRangesPerDay[index][slotIndex] = TimeRange(
    //                                     startTime: timeRangesPerDay[index][slotIndex].startTime,
    //                                     endTime: newEndTime,
    //                                   );
    //                                 });
    //                               }
    //                             },
    //                             child: Text(timeRangesPerDay[index][slotIndex].endTime.format(context)),
    //                           ),
    //                         ],
    //                       ),
    //                     );
    //                   }),
    //                   Padding(
    //                     padding: const EdgeInsets.only(left: 16.0, top: 8.0),
    //                     child: Column(
    //                       crossAxisAlignment: CrossAxisAlignment.start,
    //                       children: [
    //                         const Text('Breaks:'),
    //                         ...breaksPerDay[index].map((breakConfig) {
    //                           final TextEditingController breakNameController = TextEditingController(text: breakConfig.name);
    //                           return Row(
    //                             children: [
    //                               Expanded(
    //                                 child: TextField(
    //                                   decoration: const InputDecoration(labelText: 'Break Name'),
    //                                   controller: breakNameController,
    //                                   textDirection: TextDirection.ltr,
    //                                 ),
    //                               ),
    //                               const SizedBox(width: 8),
    //                               IconButton(
    //                                 icon: const Icon(Icons.check),
    //                                 onPressed: () {
    //                                   setState(() {
    //                                     breaksPerDay[index][breaksPerDay[index].indexOf(breakConfig)] = BreakConfig(
    //                                       afterSlot: breakConfig.afterSlot,
    //                                       name: breakNameController.text,
    //                                       color: breakConfig.color,
    //                                     );
    //                                   });
    //                                 },
    //                               ),
    //                               const SizedBox(width: 8),
    //                               DropdownButton<int>(
    //                                 value: breakConfig.afterSlot,
    //                                 items: List.generate(
    //                                   slotCounts[index],
    //                                   (i) => DropdownMenuItem<int>(
    //                                     value: i,
    //                                     child: Text('After Slot ${i + 1}'),
    //                                   ),
    //                                 ),
    //                                 onChanged: (value) {
    //                                   if (value != null && !breaksPerDay[index].any((b) => b.afterSlot == value && b != breakConfig)) {
    //                                     setState(() {
    //                                       breaksPerDay[index][breaksPerDay[index].indexOf(breakConfig)] = BreakConfig(
    //                                         afterSlot: value,
    //                                         name: breakNameController.text,
    //                                         color: breakConfig.color,
    //                                       );
    //                                     });
    //                                   }
    //                                 },
    //                               ),
    //                               const SizedBox(width: 8),
    //                               GestureDetector(
    //                                 onTap: () async {
    //                                   final newColor = await showDialog<Color>(
    //                                     context: context,
    //                                     builder: (context) => AlertDialog(
    //                                       title: const Text('Pick a color'),
    //                                       content: SingleChildScrollView(
    //                                         child: MaterialPicker(
    //                                           pickerColor: breakConfig.color,
    //                                           onColorChanged: (color) => Navigator.pop(context, color),
    //                                         ),
    //                                       ),
    //                                       actions: [
    //                                         TextButton(
    //                                           onPressed: () => Navigator.pop(context),
    //                                           child: const Text('Cancel'),
    //                                         ),
    //                                       ],
    //                                     ),
    //                                   );
    //                                   if (newColor != null) {
    //                                     setState(() {
    //                                       breaksPerDay[index][breaksPerDay[index].indexOf(breakConfig)] = BreakConfig(
    //                                         afterSlot: breakConfig.afterSlot,
    //                                         name: breakNameController.text,
    //                                         color: newColor,
    //                                       );
    //                                     });
    //                                   }
    //                                 },
    //                                 child: Container(
    //                                   width: 24,
    //                                   height: 24,
    //                                   color: breakConfig.color,
    //                                 ),
    //                               ),
    //                               IconButton(
    //                                 icon: const Icon(Icons.delete),
    //                                 onPressed: () {
    //                                   setState(() {
    //                                     breaksPerDay[index].remove(breakConfig);
    //                                   });
    //                                 },
    //                               ),
    //                             ],
    //                           );
    //                         }),
    //                         TextButton(
    //                           onPressed: () {
    //                             if (breaksPerDay[index].length < slotCounts[index]) {
    //                               setState(() {
    //                                 int nextSlot = 0;
    //                                 while (breaksPerDay[index].any((b) => b.afterSlot == nextSlot)) {
    //                                   nextSlot++;
    //                                 }
    //                                 breaksPerDay[index].add(
    //                                   BreakConfig(
    //                                     afterSlot: nextSlot,
    //                                     name: 'Break ${breaksPerDay[index].length + 1}',
    //                                     color: Colors.grey[400]!,
    //                                   ),
    //                                 );
    //                               });
    //                             }
    //                           },
    //                           child: const Text('Add Break'),
    //                         ),
    //                       ],
    //                     ),
    //                   ),
    //                 ],
    //               ],
    //             );
    //           }),
    //           const SizedBox(height: 20),
    //           Row(
    //             mainAxisAlignment: MainAxisAlignment.end,
    //             children: [
    //               TextButton(
    //                 onPressed: () => Navigator.of(context).pop(),
    //                 child: const Text('Cancel'),
    //               ),
    //               TextButton(
    //                 onPressed: () async {
    //                   for (int i = 0; i < days.length; i++) {
    //                     dayConfigs[i].isActive = isDaySelected[i];
    //                     dayConfigs[i].slots = slotCounts[i];
    //                     dayConfigs[i].timeRanges = timeRangesPerDay[i];
    //                     dayConfigs[i].breaks = breaksPerDay[i];
    //                   }
    //                   await saveDayConfigsToFirestore();
    //                   Navigator.of(context).pop();
    //                   await updateScheduleBasedOnDayConfigs();
    //                   ScaffoldMessenger.of(context).showSnackBar(
    //                     const SnackBar(
    //                       content: Text('Settings updated!'),
    //                       backgroundColor: Colors.green,
    //                       duration: Duration(seconds: 2),
    //                     ),
    //                   );
    //                 },
    //                 child: const Text('Save'),
    //               ),
    //             ],
    //           ),
    //         ],
    //       ),
    //     ),
    //   ),
    // );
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
                String key = '${slot.teacherId}:${slot.classroomId}';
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

  void autoOrderSchedule(BuildContext context) {
    // Placeholder for auto-ordering logic
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Auto-ordering schedule... (Not implemented)'),
        backgroundColor: Colors.blue,
        duration: Duration(seconds: 2),
      ),
    );
  }
}
