import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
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

  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  final isLoading = RxBool(false);
  final isSaving = RxBool(false);

  // --- MANUAL CONTROLLERS (MENGGANTIKAN FORM BUILDER) ---
  final titleCtrl = TextEditingController();
  final codeCtrl = TextEditingController();
  final startTokenCtrl = TextEditingController();
  final endTokenCtrl = TextEditingController();
  final allowedTimeCtrl = TextEditingController(text: '0');
  final suspiciousTolCtrl = TextEditingController(text: '3');
  final aiProctoringTolCtrl = TextEditingController(text: '2');
  final durationCtrl = TextEditingController(text: '90');
  final numberOfQuestionsController = TextEditingController();
  final passingGradeCtrl = TextEditingController(text: '75'); // 🔹 FITUR BARU: Passing Grade

  // --- RX STATES ---
  final selectedPlatforms = RxList<String>(['web', 'android', 'ios', 'windows']); // 🔹 Lowercase Standar
  final startDate = Rx<DateTime?>(null);
  final endDate = Rx<DateTime?>(null);
  final isRandomQuestion = RxBool(true);
  final kioskMode = RxBool(false);
  final disableScreenCapture = RxBool(false);
  final viewStatisticAfterExamFinish = RxBool(false); // 🔹 FITUR BARU: Toggle Statistik

  // Data Sources
  final parentEvent = Rxn<ExamEventModel>();
  final subjects = RxList<Map<String, dynamic>>([]);
  final availableClasses = RxList<Map<String, dynamic>>([]);
  final teachers = RxList<Map<String, dynamic>>([]);

  // Dropdown States
  final selectedSubject = RxnString();
  final selectedCategory = RxnString();

  // UI Toggles State
  final isSuspicionProtectionEnabled = RxBool(true);
  final isAiProctoringEnabled = RxBool(false);

  // Advanced Configuration per Class
  final selectedClassIds = RxList<String>([]);
  final customClassSchedules = RxMap<String, ExamTimeWindow>({});

  // Pemisahan 3 Role Per Kelas
  final customClassTeachers = RxMap<String, List<String>>({});
  final customClassProctors = RxMap<String, List<String>>({});
  final customClassPengawas = RxMap<String, List<String>>({});

  // Questions Configuration
  final examQuestions = RxList<dynamic>([]);

  // Default hidden values
  final int _defaultMaxAttempts = 1;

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
    titleCtrl.dispose();
    codeCtrl.dispose();
    startTokenCtrl.dispose();
    endTokenCtrl.dispose();
    allowedTimeCtrl.dispose();
    suspiciousTolCtrl.dispose();
    aiProctoringTolCtrl.dispose();
    durationCtrl.dispose();
    numberOfQuestionsController.dispose();
    passingGradeCtrl.dispose(); // 🔹 Dispose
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
      AppSnackbar.error(context, AppHelper.translate("failed_load_initial_data"));
    } finally {
      isLoading.value = false;
    }
  }

  void _setDefaults() {
    isSuspicionProtectionEnabled.value = true;
    isAiProctoringEnabled.value = false;
    isRandomQuestion.value = true;
    kioskMode.value = false;
    disableScreenCapture.value = false;
    viewStatisticAfterExamFinish.value = false;

    durationCtrl.text = '90';
    passingGradeCtrl.text = '75';
    allowedTimeCtrl.text = '0';
    suspiciousTolCtrl.text = '3';
    aiProctoringTolCtrl.text = '2';

    // Set nilai default dengan huruf kecil
    selectedPlatforms.assignAll(['web', 'android', 'ios', 'windows']);

    startDate.value = parentEvent.value?.startDate;
    endDate.value = parentEvent.value?.endDate;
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

      int chunkSize = 10;
      for (var i = 0; i < targetIds.length; i += chunkSize) {
        int end = (i + chunkSize < targetIds.length) ? i + chunkSize : targetIds.length;
        chunks.add(targetIds.sublist(i, end).cast<String>());
      }

      final futures = chunks.map((chunk) {
        return dbRefs.classroomRef.where(FieldPath.documentId, whereIn: chunk).get();
      });

      final snapshots = await Future.wait(futures);

      for (var snapshot in snapshots) {
        final classes = snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return {'id': doc.id, 'name': data['name'] ?? 'Unknown Class'};
        }).toList();
        allClasses.addAll(classes);
      }

      allClasses.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
      availableClasses.assignAll(allClasses);
    } catch (e) {
      debugPrint("Err classes: $e");
    }
  }

  Future<void> _loadExamData() async {
    final doc = await dbRefs.onlineExamRef.doc(examId).get();
    if (doc.exists) {
      final exam = OnlineExamModel.fromFirestore(doc);

      // Setup controllers text
      titleCtrl.text = exam.title;
      codeCtrl.text = exam.code ?? '';
      startTokenCtrl.text = exam.startToken ?? '';
      endTokenCtrl.text = exam.endToken ?? '';
      durationCtrl.text = exam.durationMinutes.toString();
      passingGradeCtrl.text = exam.passingGrade.toString();
      allowedTimeCtrl.text = exam.submissionAllowedInLastMinutes?.toString() ?? '0';
      suspiciousTolCtrl.text = exam.suspiciousTolerance.toString();
      aiProctoringTolCtrl.text = exam.aiProctoringTolerance.toString();
      numberOfQuestionsController.text = exam.numberOfQuestions?.toString() ?? '';

      // Setup Rx states
      selectedSubject.value = exam.subjectId;
      selectedCategory.value = exam.category;
      isSuspicionProtectionEnabled.value = exam.enableSuspiciousProtection;
      isAiProctoringEnabled.value = exam.enableAiProctoring;
      kioskMode.value = exam.kioskMode;
      disableScreenCapture.value = exam.disableScreenCapture;
      isRandomQuestion.value = exam.isRandomQuestion;
      viewStatisticAfterExamFinish.value = exam.viewStatisticAfterExamFinish;

      // 🔹 Normalisasi platform kotor bawaan database lama
      List<String> cleanPlatforms = [];
      for (var p in exam.supportedPlatforms) {
        String lower = p.toLowerCase();
        if (lower.contains('web')) {
          cleanPlatforms.add('web');
        } else if (lower.contains('android')) {
          cleanPlatforms.add('android');
        } else if (lower.contains('ios') || lower.contains('apple')) {
          cleanPlatforms.add('ios');
        } else if (lower.contains('windows')) {
          cleanPlatforms.add('windows');
        }
      }
      selectedPlatforms.assignAll(cleanPlatforms.toSet().toList());

      selectedClassIds.assignAll(exam.assignedClassIds);

      customClassSchedules.assignAll(exam.classSchedules);
      customClassTeachers.assignAll(exam.classTeachers);
      customClassProctors.assignAll(exam.classProctors);
      customClassPengawas.assignAll(exam.classPengawas);

      startDate.value = exam.classSchedules.isNotEmpty ? exam.classSchedules.values.first.start : null;
      endDate.value = exam.classSchedules.isNotEmpty ? exam.classSchedules.values.first.end : null;

      if (exam.questions != null) {
        examQuestions.assignAll(exam.questions!);
      }
    }
  }

  // --- Logic Helpers ---
  void generateToken(TextEditingController ctrl) {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random();
    String token = String.fromCharCodes(Iterable.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
    ctrl.text = token;
  }

  String getTeacherName(String id) {
    final t = teachers.firstWhereOrNull((e) => e['id'] == id);
    return t != null ? t['name'] : 'Unknown';
  }

  void togglePlatform(String platform) {
    if (selectedPlatforms.contains(platform)) {
      selectedPlatforms.remove(platform);
    } else {
      selectedPlatforms.add(platform);
    }
  }

  // --- STATE MODIFICATION METHODS (called by UI) ---
  void updateClassConfig(String classId, ExamTimeWindow schedule, List<String>? tIds, List<String>? pIds, List<String>? pwIds) {
    customClassSchedules[classId] = schedule;

    if (tIds != null && tIds.isNotEmpty) {
      customClassTeachers[classId] = tIds;
    } else {
      customClassTeachers.remove(classId);
    }

    if (pIds != null && pIds.isNotEmpty) {
      customClassProctors[classId] = pIds;
    } else {
      customClassProctors.remove(classId);
    }

    if (pwIds != null && pwIds.isNotEmpty) {
      customClassPengawas[classId] = pwIds;
    } else {
      customClassPengawas.remove(classId);
    }
  }

  void removeClassConfig(String classId) {
    customClassSchedules.remove(classId);
    customClassTeachers.remove(classId);
    customClassProctors.remove(classId);
    customClassPengawas.remove(classId);
  }

  ExamTimeWindow getClassScheduleOrGlobal(String classId) {
    if (customClassSchedules.containsKey(classId)) {
      return customClassSchedules[classId]!;
    }
    return ExamTimeWindow(start: startDate.value ?? DateTime.now(), end: endDate.value ?? DateTime.now());
  }

  List<String> getClassTeachers(String classId) => customClassTeachers[classId] ?? [];
  List<String> getClassProctors(String classId) => customClassProctors[classId] ?? [];
  List<String> getClassPengawas(String classId) => customClassPengawas[classId] ?? [];

  void onGlobalScheduleChanged() {
    Future.microtask(() {
      if (startDate.value != null && endDate.value != null) {
        for (var classId in selectedClassIds) {
          customClassSchedules[classId] = ExamTimeWindow(start: startDate.value!, end: endDate.value!);
        }
      }
    });
  }

  // --- SAVE DATA WITH MANUAL VALIDATION ---
  Future<void> saveData() async {
    if (titleCtrl.text.trim().isEmpty) {
      AppSnackbar.error(context, AppHelper.translate("exam_title_is_required"));
      return;
    }
    if (selectedSubject.value == null || selectedSubject.value!.isEmpty) {
      AppSnackbar.error(context, 'Please select a Subject');
      return;
    }
    if (startDate.value == null || endDate.value == null) {
      AppSnackbar.error(context, 'Please set Default Start and End Date');
      return;
    }
    if (endDate.value!.isBefore(startDate.value!)) {
      AppSnackbar.error(context, AppHelper.translate("end_date_cannot_be_before_start"));
      return;
    }
    if (durationCtrl.text.trim().isEmpty) {
      AppSnackbar.error(context, AppHelper.translate("duration_is_required"));
      return;
    }

    isSaving.value = true;
    try {
      final List<String> finalClassIds = selectedClassIds.toList();

      Map<String, ExamTimeWindow> finalSchedules = {};
      Map<String, List<String>> finalTeachers = {};
      Map<String, List<String>> finalProctors = {};
      Map<String, List<String>> finalPengawas = {};

      for (var cid in finalClassIds) {
        if (customClassSchedules.containsKey(cid)) {
          finalSchedules[cid] = customClassSchedules[cid]!;
        } else {
          finalSchedules[cid] = ExamTimeWindow(start: startDate.value!, end: endDate.value!);
        }
        if (customClassTeachers.containsKey(cid)) finalTeachers[cid] = customClassTeachers[cid]!;
        if (customClassProctors.containsKey(cid)) finalProctors[cid] = customClassProctors[cid]!;
        if (customClassPengawas.containsKey(cid)) finalPengawas[cid] = customClassPengawas[cid]!;
      }

      Set<String> uniqueTeacherIds = {};
      for (var t in finalTeachers.values) {
        uniqueTeacherIds.addAll(t);
      }

      Set<String> uniqueProctorIds = {};
      for (var p in finalProctors.values) {
        uniqueProctorIds.addAll(p);
      }

      Set<String> uniquePengawasIds = {};
      for (var pw in finalPengawas.values) {
        uniquePengawasIds.addAll(pw);
      }

      final model = OnlineExamModel(
        id: examId ?? '',
        examEventId: eventId,
        title: titleCtrl.text.trim(),
        code: codeCtrl.text.trim().isNotEmpty ? codeCtrl.text.trim() : null,
        description: null,
        academicYear: parentEvent.value!.academicYear,
        semester: parentEvent.value!.semester,
        category: selectedCategory.value ?? 'UAS',
        subjectId: selectedSubject.value!,

        teacherIds: uniqueTeacherIds.toList(),
        classTeachers: finalTeachers,

        proctorIds: uniqueProctorIds.toList(),
        classProctors: finalProctors,

        pengawasIds: uniquePengawasIds.toList(),
        classPengawas: finalPengawas,

        startToken: startTokenCtrl.text.trim().isNotEmpty ? startTokenCtrl.text.trim() : null,
        endToken: endTokenCtrl.text.trim().isNotEmpty ? endTokenCtrl.text.trim() : null,
        submissionAllowedInLastMinutes: int.tryParse(allowedTimeCtrl.text),
        classSchedules: finalSchedules,
        durationMinutes: int.tryParse(durationCtrl.text) ?? 90,
        passingGrade: int.tryParse(passingGradeCtrl.text) ?? 75, // 🔹 Update data
        maxAttempts: _defaultMaxAttempts,
        isRandomQuestion: isRandomQuestion.value,
        enableSuspiciousProtection: isSuspicionProtectionEnabled.value,
        suspiciousTolerance: int.tryParse(suspiciousTolCtrl.text) ?? 3,
        enableAiProctoring: isAiProctoringEnabled.value,
        aiProctoringTolerance: int.tryParse(aiProctoringTolCtrl.text) ?? 2,
        disableScreenCapture: disableScreenCapture.value,
        kioskMode: kioskMode.value,
        viewStatisticAfterExamFinish: viewStatisticAfterExamFinish.value, // 🔹 Update data
        // Simpan langsung karena state ini sudah lowercase dan unik dari awal load/set
        supportedPlatforms: selectedPlatforms.toSet().toList(),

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
