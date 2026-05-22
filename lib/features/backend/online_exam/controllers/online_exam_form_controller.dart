import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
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
  final isAiProctoringEnabled = RxBool(false); // <-- State untuk AI Proctoring

  // Advanced Configuration per Class
  final selectedClassIds = RxList<String>([]);
  final customClassSchedules = RxMap<String, ExamTimeWindow>({});
  final customClassProctors = RxMap<String, List<String>>({});

  // Questions Configuration
  final numberOfQuestionsController = TextEditingController();
  final examQuestions = RxList<dynamic>([]);

  // Helper: Get Sorted Class IDs for UI Display (A-Z)
  List<String> get sortedSelectedClassIds {
    final selectedObjects = availableClasses.where((c) => selectedClassIds.contains(c['id'])).toList();
    selectedObjects.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
    return selectedObjects.map((c) => c['id'] as String).toList();
  }

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  @override
  void onClose() {
    numberOfQuestionsController.dispose();
    super.onClose();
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
    isAiProctoringEnabled.value = false; // <-- Default AI Mati

    initialValues = {
      'durationMinutes': '90',
      'passingGrade': '75',
      'maxAttempts': '1',
      'isRandomQuestion': true,
      'enableSuspiciousProtection': true,
      'suspiciousTolerance': '3',
      'enableAiProctoring': false, // <-- Inisialisasi Default
      'aiProctoringTolerance': '2', // <-- Inisialisasi Default
      'disableScreenCapture': false,
      'kioskMode': false,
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
      subjects.assignAll(result.map((s) => {'id': s.id, 'name': s.name}).toList());
    } catch (e) {
      debugPrint("Err subjects: $e");
    }
  }

  Future<void> _fetchTeachers() async {
    try {
      final result = await UserService.getUserByType('teacher');
      final fetchedTeachers = result.map((u) => {'id': u.id, 'name': u.name}).toList();

      fetchedTeachers.sort((a, b) => (a['name'] as String).toLowerCase().compareTo((b['name'] as String).toLowerCase()));

      teachers.assignAll(fetchedTeachers);
    } catch (e) {
      debugPrint("Err teachers: $e");
    }
  }

  Future<void> _fetchEligibleClasses() async {
    if (parentEvent.value == null) return;

    try {
      final targetIds = parentEvent.value!.targetClassIds;
      if (targetIds.isEmpty) return;

      List<Map<String, dynamic>> allClasses = [];
      List<List<String>> chunks = [];

      // 1. Pecah targetIds menjadi chunk per 10 elemen
      int chunkSize = 10;
      for (var i = 0; i < targetIds.length; i += chunkSize) {
        int end = (i + chunkSize < targetIds.length) ? i + chunkSize : targetIds.length;
        chunks.add(targetIds.sublist(i, end).cast<String>());
      }

      // 2. Siapkan list futures untuk query setiap chunk
      final futures = chunks.map((chunk) {
        return dbRefs.classroomRef.where(FieldPath.documentId, whereIn: chunk).get();
      });

      // 3. Eksekusi semua query secara paralel
      final snapshots = await Future.wait(futures);

      // 4. Gabungkan hasil dari semua snapshot
      for (var snapshot in snapshots) {
        final classes = snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return {'id': doc.id, 'name': data['name'] ?? 'Unknown Class'};
        }).toList();

        allClasses.addAll(classes);
      }

      // 5. Urutkan berdasarkan nama
      allClasses.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));

      // 6. Assign ke state
      availableClasses.assignAll(allClasses);
    } catch (e) {
      debugPrint("Err classes: $e");
    }
  }

  Future<void> _loadExamData() async {
    final doc = await dbRefs.onlineExamRef.doc(examId).get();
    if (doc.exists) {
      final exam = OnlineExamModel.fromFirestore(doc);

      selectedSubject.value = exam.subjectId;
      selectedCategory.value = exam.category;
      isSuspicionProtectionEnabled.value = exam.enableSuspiciousProtection;
      isAiProctoringEnabled.value = exam.enableAiProctoring; // <-- Load State
      selectedClassIds.assignAll(exam.assignedClassIds);
      customClassSchedules.assignAll(exam.classSchedules);
      customClassProctors.assignAll(exam.classProctors);

      numberOfQuestionsController.text = exam.numberOfQuestions?.toString() ?? '';
      if (exam.questions != null) {
        examQuestions.assignAll(exam.questions!);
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
        'startDate': exam.classSchedules.isNotEmpty ? exam.classSchedules.values.first.start : null,
        'endDate': exam.classSchedules.isNotEmpty ? exam.classSchedules.values.first.end : null,
        'enableSuspiciousProtection': exam.enableSuspiciousProtection,
        'suspiciousTolerance': exam.suspiciousTolerance.toString(),
        'enableAiProctoring': exam.enableAiProctoring, // <-- Load AI Proctoring
        'aiProctoringTolerance': exam.aiProctoringTolerance.toString(), // <-- Load AI Tolerance
        'disableScreenCapture': exam.disableScreenCapture,
        'kioskMode': exam.kioskMode,
        'supportedPlatforms': exam.supportedPlatforms,
        'startToken': exam.startToken,
        'endToken': exam.endToken,
        'submissionAllowedInLastMinutes': exam.submissionAllowedInLastMinutes?.toString(),
      };
    }
  }

  // --- Logic Helpers ---
  void generateToken(String fieldName) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random();
    String token = String.fromCharCodes(Iterable.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
    formKey.currentState?.fields[fieldName]?.didChange(token);
  }

  String getTeacherName(String id) {
    final t = teachers.firstWhereOrNull((e) => e['id'] == id);
    return t != null ? t['name'] : 'Unknown';
  }

  // --- STATE MODIFICATION METHODS (called by UI) ---
  void updateClassConfig(String classId, ExamTimeWindow schedule, List<String>? proctors) {
    customClassSchedules[classId] = schedule;
    if (proctors != null && proctors.isNotEmpty) {
      customClassProctors[classId] = proctors;
    } else {
      customClassProctors.remove(classId);
    }
  }

  void removeClassConfig(String classId) {
    customClassSchedules.remove(classId);
    customClassProctors.remove(classId);
  }

  ExamTimeWindow getClassScheduleOrGlobal(String classId) {
    if (customClassSchedules.containsKey(classId)) {
      return customClassSchedules[classId]!;
    }
    final globalStart = formKey.currentState?.fields['startDate']?.value as DateTime?;
    final globalEnd = formKey.currentState?.fields['endDate']?.value as DateTime?;
    return ExamTimeWindow(start: globalStart ?? DateTime.now(), end: globalEnd ?? DateTime.now());
  }

  List<String> getClassProctors(String classId) {
    return customClassProctors[classId] ?? [];
  }

  void onGlobalScheduleChanged() {
    Future.microtask(() {
      final start = formKey.currentState?.fields['startDate']?.value as DateTime?;
      final end = formKey.currentState?.fields['endDate']?.value as DateTime?;

      if (start != null && end != null) {
        for (var classId in selectedClassIds) {
          customClassSchedules[classId] = ExamTimeWindow(start: start, end: end);
        }
      }
    });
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
        if (customClassSchedules.containsKey(cid)) {
          finalSchedules[cid] = customClassSchedules[cid]!;
        } else {
          finalSchedules[cid] = ExamTimeWindow(start: globalStart, end: globalEnd);
        }
        if (customClassProctors.containsKey(cid)) {
          finalProctors[cid] = customClassProctors[cid]!;
        }
      }

      Set<String> uniqueProctorIds = {};
      for (var proctors in finalProctors.values) {
        uniqueProctorIds.addAll(proctors);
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
        teacherId: 'CURRENT_USER_ID', // Replace with Actual ID
        classProctors: finalProctors,
        proctorIds: uniqueProctorIds.toList(),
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
        enableAiProctoring: formData['enableAiProctoring'] ?? false, // <-- Mapping Form Data
        aiProctoringTolerance: int.tryParse(formData['aiProctoringTolerance'].toString()) ?? 2, // <-- Mapping Form Data
        disableScreenCapture: formData['disableScreenCapture'] ?? false,
        kioskMode: formData['kioskMode'] ?? false,
        supportedPlatforms: List<String>.from(formData['supportedPlatforms'] ?? []),
        numberOfQuestions: int.tryParse(numberOfQuestionsController.text),
        questions: examQuestions.toList(),
      );

      if (examId == null) {
        final docRef = dbRefs.onlineExamRef.doc();
        await docRef.set(model.toFirestore()..['id'] = docRef.id);
        AppSnackbar.success(context, AppHelper.translate('Exam created successfully'));
      } else {
        await dbRefs.onlineExamRef.doc(examId).update(model.toFirestore());
        AppSnackbar.success(context, AppHelper.translate('Exam updated successfully'));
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
