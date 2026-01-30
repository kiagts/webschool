import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class OnlineExamFormController extends GetxController {
  final BuildContext context;
  final String eventId;
  final String? examId;

  OnlineExamFormController({
    required this.context,
    required this.eventId,
    this.examId,
  });

  final GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  final isLoading = RxBool(false);
  final isSaving = RxBool(false);

  // Data Sources
  final parentEvent = Rxn<ExamEventModel>();

  final subjects = RxList<Map<String, dynamic>>([]);
  final availableClasses = RxList<Map<String, dynamic>>([]);
  final teachers = RxList<Map<String, dynamic>>([]);

  // Form Initial Data
  Map<String, dynamic> initialValues = {};

  // Dropdown States
  final selectedSubject = RxnString();
  final selectedCategory = RxnString();

  // UI Logic
  final isSuspicionProtectionEnabled = RxBool(true);

  // Advanced Configuration per Class
  final selectedClassIds = RxList<String>([]);
  final customClassSchedules = RxMap<String, ExamTimeWindow>({});
  final customClassProctors = RxMap<String, List<String>>({});

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    try {
      await _fetchParentEvent();
      await Future.wait([
        _fetchSubjects(),
        _fetchEligibleClasses(),
        _fetchTeachers(),
      ]);

      if (examId != null) {
        await _loadExamData();
      } else {
        _setDefaults();
      }
    } catch (e) {
      debugPrint('Error initializing exam form: $e');
      AppSnackbar.error(context, 'Failed to load initial data');
    } finally {
      isLoading.value = false;
    }
  }

  void _setDefaults() {
    isSuspicionProtectionEnabled.value = true;

    initialValues = {
      'durationMinutes': '90',
      'passingGrade': '75',
      'maxAttempts': '1',
      'isRandomQuestion': true,

      'enableSuspiciousProtection': true,
      'suspiciousTolerance': '3',
      'disableScreenCapture': false,
      'supportedPlatforms': ['Web', 'Android', 'iOS', 'Windows'],

      'startDate': parentEvent.value?.startDate,
      'endDate': parentEvent.value?.endDate,
      'category': parentEvent.value?.type ?? 'UAS',
      'submissionAllowedInLastMinutes': '0',
    };
    selectedCategory.value = parentEvent.value?.type ?? 'UAS';
  }

  // --- Fetch Data Methods ---

  Future<void> _fetchParentEvent() async {
    final doc = await dbRefs.onlineExamEventRef.doc(eventId).get();
    if (doc.exists) {
      parentEvent.value = ExamEventModel.fromSnapshot(doc);
    } else {
      throw Exception("Parent Event not found");
    }
  }

  Future<void> _fetchSubjects() async {
    try {
      final result = await AcademyService.getSubject('');
      subjects.assignAll(
        result
            .map(
              (s) => {
                'id': s.id,
                'name': s.name,
              },
            )
            .toList(),
      );
    } catch (e) {
      debugPrint("Err subjects: $e");
    }
  }

  Future<void> _fetchTeachers() async {
    try {
      final result = await UserService.getUserByType('teacher');
      teachers.assignAll(
        result.map((u) => {'id': u.id, 'name': u.name}).toList(),
      );
    } catch (e) {
      debugPrint("Err teachers: $e");
    }
  }

  Future<void> _fetchEligibleClasses() async {
    if (parentEvent.value == null) return;
    try {
      final targetIds = parentEvent.value!.targetClassIds;
      if (targetIds.isEmpty) return;

      final snapshot = await dbRefs.classroomRef.where(FieldPath.documentId, whereIn: targetIds.take(10).toList()).get();

      final classes = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'id': doc.id,
          'name': data['name'] ?? 'Unknown Class',
        };
      }).toList();

      classes.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
      availableClasses.assignAll(classes);
    } catch (e) {
      debugPrint("Err classes: $e");
    }
  }

  Future<void> _loadExamData() async {
    final doc = await dbRefs.onlineExamRef.doc(examId).get();
    if (doc.exists) {
      final data = doc.data() as Map<String, dynamic>;
      final exam = OnlineExamModel.fromMap(data, doc.id);

      selectedSubject.value = exam.subjectId;
      selectedCategory.value = exam.category;
      isSuspicionProtectionEnabled.value = exam.enableSuspiciousProtection;

      selectedClassIds.assignAll(exam.assignedClassIds);
      customClassSchedules.assignAll(exam.classSchedules);
      customClassProctors.assignAll(exam.classProctors);

      DateTime? globalStart;
      DateTime? globalEnd;
      if (exam.classSchedules.isNotEmpty) {
        final first = exam.classSchedules.values.first;
        globalStart = first.start;
        globalEnd = first.end;
      }

      initialValues = {
        'title': exam.title,
        'code': exam.code,
        'description': exam.description,
        'durationMinutes': exam.durationMinutes.toString(),
        'passingGrade': exam.passingGrade.toString(),
        'maxAttempts': exam.maxAttempts.toString(),
        'isRandomQuestion': exam.isRandomQuestion,
        'assignedClassIds': exam.assignedClassIds,
        'startDate': globalStart,
        'endDate': globalEnd,

        'enableSuspiciousProtection': exam.enableSuspiciousProtection,
        'suspiciousTolerance': exam.suspiciousTolerance.toString(),
        'disableScreenCapture': exam.disableScreenCapture,
        'supportedPlatforms': exam.supportedPlatforms,

        'startToken': exam.startToken,
        'endToken': exam.endToken,
        'submissionAllowedInLastMinutes': exam.submissionAllowedInLastMinutes?.toString(),
      };
    }
  }

  // --- Logic Helper ---

  void generateToken(String fieldName) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random();
    String token = String.fromCharCodes(Iterable.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));

    formKey.currentState?.fields[fieldName]?.didChange(token);
  }

  // Fungsi untuk konfigurasi Kelas (Jadwal + Pengawas)
  void editClassConfiguration(String classId, String className) {
    final globalStart = formKey.currentState?.fields['startDate']?.value as DateTime?;
    final globalEnd = formKey.currentState?.fields['endDate']?.value as DateTime?;

    ExamTimeWindow schedule = customClassSchedules[classId] ?? ExamTimeWindow(start: globalStart ?? DateTime.now(), end: globalEnd ?? DateTime.now());

    DateTime tempStart = schedule.start;
    DateTime tempEnd = schedule.end;

    List<String> currentProctors = List.from(customClassProctors[classId] ?? []);

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text("Konfigurasi Kelas: $className"),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- Bagian Jadwal ---
                    const Text("Jadwal Ujian", style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text("Mulai"),
                      // FIXED: Corrected method name & added time format
                      subtitle: Text(AppHelper.formatDate(tempStart, format: 'dd MMM yyyy HH:mm')),
                      trailing: const Icon(Icons.calendar_today, size: 20),
                      onTap: () async {
                        final picked = await _pickDateTime(context, tempStart);
                        if (picked != null) setState(() => tempStart = picked);
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text("Selesai"),
                      // FIXED: Corrected method name & added time format
                      subtitle: Text(AppHelper.formatDate(tempEnd, format: 'dd MMM yyyy HH:mm')),
                      trailing: const Icon(Icons.calendar_today, size: 20),
                      onTap: () async {
                        final picked = await _pickDateTime(context, tempEnd);
                        if (picked != null) setState(() => tempEnd = picked);
                      },
                    ),
                    const Divider(height: 24),

                    // --- Bagian Pengawas ---
                    const Text("Pengawas (Proctors)", style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    teachers.isEmpty
                        ? const Text("Tidak ada data guru.")
                        : Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: teachers.map((teacher) {
                              final isSelected = currentProctors.contains(teacher['id']);
                              return FilterChip(
                                label: Text(teacher['name']),
                                selected: isSelected,
                                onSelected: (selected) {
                                  setState(() {
                                    if (selected) {
                                      currentProctors.add(teacher['id']);
                                    } else {
                                      currentProctors.remove(teacher['id']);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  customClassSchedules.remove(classId);
                  customClassProctors.remove(classId);
                  Navigator.pop(context);
                },
                child: const Text("Reset Default", style: TextStyle(color: Colors.red)),
              ),
              ElevatedButton(
                onPressed: () {
                  customClassSchedules[classId] = ExamTimeWindow(start: tempStart, end: tempEnd);
                  if (currentProctors.isNotEmpty) {
                    customClassProctors[classId] = currentProctors;
                  } else {
                    customClassProctors.remove(classId);
                  }
                  Navigator.pop(context);
                },
                child: const Text("Simpan"),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<DateTime?> _pickDateTime(BuildContext context, DateTime initial) async {
    final date = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime(2030));
    if (date == null) return null;
    if (!context.mounted) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  // --- SAVE ---

  Future<void> saveData() async {
    if (formKey.currentState?.saveAndValidate() != true) {
      AppSnackbar.error(context, 'Please correct the errors in the form.');
      return;
    }

    final formData = formKey.currentState!.value;

    if (selectedSubject.value == null) {
      AppSnackbar.error(context, 'Please select a Subject');
      return;
    }

    final DateTime globalStart = formData['startDate'];
    final DateTime globalEnd = formData['endDate'];

    if (globalEnd.isBefore(globalStart)) {
      AppSnackbar.error(context, 'End date cannot be before start date');
      return;
    }

    isSaving.value = true;
    try {
      final List<String> finalClassIds = List<String>.from(formData['assignedClassIds'] ?? []);

      Map<String, ExamTimeWindow> finalSchedules = {};
      Map<String, List<String>> finalProctors = {};

      for (var cid in finalClassIds) {
        // Schedule
        if (customClassSchedules.containsKey(cid)) {
          finalSchedules[cid] = customClassSchedules[cid]!;
        } else {
          finalSchedules[cid] = ExamTimeWindow(start: globalStart, end: globalEnd);
        }
        // Proctors
        if (customClassProctors.containsKey(cid)) {
          finalProctors[cid] = customClassProctors[cid]!;
        }
      }

      final model = OnlineExamModel(
        id: examId ?? '',
        examEventId: eventId,
        title: formData['title'],
        code: formData['code'],
        description: formData['description'],
        academicYear: parentEvent.value!.academicYear,
        semester: parentEvent.value!.semester,
        category: selectedCategory.value ?? 'UAS',
        subjectId: selectedSubject.value!,
        teacherId: 'CURRENT_USER_ID',

        classProctors: finalProctors,
        proctorIds: [],

        startToken: formData['startToken'],
        endToken: formData['endToken'],
        submissionAllowedInLastMinutes: int.tryParse(formData['submissionAllowedInLastMinutes'].toString()),

        classSchedules: finalSchedules,
        durationMinutes: int.tryParse(formData['durationMinutes'].toString()) ?? 90,
        passingGrade: int.tryParse(formData['passingGrade'].toString()) ?? 75,
        maxAttempts: int.tryParse(formData['maxAttempts'].toString()) ?? 1,
        isRandomQuestion: formData['isRandomQuestion'] ?? false,
        enableSuspiciousProtection: formData['enableSuspiciousProtection'] ?? false,
        suspiciousTolerance: int.tryParse(formData['suspiciousTolerance'].toString()) ?? 3,
        disableScreenCapture: formData['disableScreenCapture'] ?? false,
        supportedPlatforms: List<String>.from(formData['supportedPlatforms'] ?? []),
        questions: null,
      );

      if (examId == null) {
        final docRef = dbRefs.onlineExamRef.doc();
        await docRef.set(model.toMap()..['id'] = docRef.id);
        AppSnackbar.success(context, AppHelper.translate('Exam created successfully').toSentenceCase());
      } else {
        await dbRefs.onlineExamRef.doc(examId).update(model.toMap());
        AppSnackbar.success(context, AppHelper.translate('Exam updated successfully').toSentenceCase());
      }

      if (context.mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Error saving exam: $e');
      AppSnackbar.error(context, 'Failed to save exam: $e');
    } finally {
      isSaving.value = false;
    }
  }
}
