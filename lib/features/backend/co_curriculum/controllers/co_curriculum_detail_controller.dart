import 'dart:convert';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb, Uint8List, ByteData;
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_extended_model.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_member_model.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import 'co_curriculum_certificate_pdf_builder.dart';
import 'co_curriculum_dashboard_controller.dart';

class AttendanceSessionSummary {
  final String sessionId;
  final String sessionTitle;
  final int sessionDateMs;
  final String stepId;
  final String stepTitle;
  final int presentCount;
  final int totalCount;

  const AttendanceSessionSummary({
    required this.sessionId,
    required this.sessionTitle,
    required this.sessionDateMs,
    this.stepId = '',
    this.stepTitle = '',
    this.presentCount = 0,
    this.totalCount = 0,
  });
}

class MemberProgressSummary {
  final CoCurriculumMemberModel member;
  final int attendedSteps;
  final int totalRecordedSteps;
  final int attendanceRatePct;
  final double averageScore;
  final CoCurriculumCertificateModel? validCertificate;

  const MemberProgressSummary({
    required this.member,
    required this.attendedSteps,
    required this.totalRecordedSteps,
    required this.attendanceRatePct,
    required this.averageScore,
    this.validCertificate,
  });
}

class CoCurriculumDetailController extends GetxController {
  final String coCurriculumId;
  CoCurriculumDetailController({required this.coCurriculumId});

  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final UserController userController = Get.find<UserController>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  // --- Core State ---
  final isLoading = true.obs;
  final isSaving = false.obs;
  final isGeneratingPdf = false.obs;
  final activeTab = 0.obs; // 0 = Overview, 1 = Step Materi, 2 = Kehadiran Per-Materi, 3 = Sertifikat & Template, 4 = Anggota

  final coCurriculum = Rxn<CoCurriculumModel>();
  final supervisors = <UserModel>[].obs;
  final members = <CoCurriculumMemberModel>[].obs;
  final steps = <CoCurriculumStepModel>[].obs;
  final attendanceRecords = <CoCurriculumStepAttendanceModel>[].obs;
  final certificates = <CoCurriculumCertificateModel>[].obs;

  // --- Attendance Editor State (Multi-Session + Optional Link to Step Materi) ---
  final attendanceSessions = <AttendanceSessionSummary>[].obs;
  final selectedSessionId = ''.obs;
  final selectedSessionTitle = ''.obs;
  final selectedSessionDateMs = DateTime.now().millisecondsSinceEpoch.obs;
  final selectedAttendanceStepId = ''.obs; // Opsional: '' = Pertemuan Umum, atau ID Step Materi
  final draftAttendanceMap = <String, CoCurriculumStepAttendanceModel>{}.obs;

  // --- Certificate Template Editor State (Like ID Card Generator) ---
  final certSubTab = 0.obs; // 0 = Terbitkan & Daftar Sertifikat, 1 = Editor Template Sertifikat
  final template = Rx<CoCurriculumCertificateTemplateModel>(
    CoCurriculumCertificateTemplateModel.fromPreset(coCurriculumId: '', presetKey: 'royal_gold'),
  );
  final selectedElementKey = 'student_name'.obs;
  final useCustomIssueDate = false.obs;
  final customIssueDate = DateTime.now().obs;
  final minAttendanceEligibility = 75.obs;

  // --- Computed Analytics ---
  final memberSummaries = <MemberProgressSummary>[].obs;
  final overallAttendancePct = 0.obs;
  final completedStepsCount = 0.obs;

  UserModel? get currentUser => userController.userData.value;
  String get currentUserId => currentUser?.id ?? '';
  bool get isAdmin => (currentUser?.role ?? '').toLowerCase() == 'admin';
  bool get isMentorOrStaff {
    final r = (currentUser?.role ?? '').toLowerCase();
    return r == 'teacher' || r == 'staff';
  }

  bool get isStudent => !isAdmin && !isMentorOrStaff;

  bool get canManage {
    if (isAdmin) return true;
    final cc = coCurriculum.value;
    if (cc == null) return false;
    return cc.adminIds.contains(currentUserId);
  }

  /// Keamanan akses ketat: Admin = semua; Guru Pembina = hanya klub binaan; Siswa = hanya klub yang diikuti
  bool get hasViewAccess {
    if (isAdmin) return true;
    final cc = coCurriculum.value;
    if (cc == null) return false;
    if (cc.adminIds.contains(currentUserId)) return true;
    if (isStudent) {
      return members.any((m) => m.userId == currentUserId);
    }
    return false;
  }

  CoCurriculumCertificateModel? get myValidCertificate => certificates.firstWhereOrNull((c) => c.studentId == currentUserId && c.isValid);

  MemberProgressSummary? get myProgressSummary => memberSummaries.firstWhereOrNull((m) => m.member.userId == currentUserId);

  @override
  void onInit() {
    super.onInit();
    fetchDetailData();
  }

  // ===========================================================================
  // 1. FETCH ALL DETAIL DATA (PARALLEL)
  // ===========================================================================
  Future<void> fetchDetailData() async {
    isLoading.value = true;
    try {
      final bool studentScoped = isStudent && currentUserId.isNotEmpty;
      final results = await Future.wait([
        dbRefs.coCurriculumRef.doc(coCurriculumId).get(),
        dbRefs.coCurriculumMembersRef.where('co_curriculum_id', isEqualTo: coCurriculumId).get(),
        dbRefs.coCurriculumStepsRef.where('co_curriculum_id', isEqualTo: coCurriculumId).get(),
        studentScoped ? dbRefs.coCurriculumAttendanceRef.where('co_curriculum_id', isEqualTo: coCurriculumId).where('user_id', isEqualTo: currentUserId).get() : dbRefs.coCurriculumAttendanceRef.where('co_curriculum_id', isEqualTo: coCurriculumId).get(),
        dbRefs.coCurriculumCertTemplatesRef.doc('tpl_$coCurriculumId').get(),
        studentScoped ? dbRefs.coCurriculumCertificatesRef.where('co_curriculum_id', isEqualTo: coCurriculumId).where('student_id', isEqualTo: currentUserId).get() : dbRefs.coCurriculumCertificatesRef.where('co_curriculum_id', isEqualTo: coCurriculumId).get(),
      ]);

      final ccDoc = results[0] as DocumentSnapshot;
      if (ccDoc.exists) {
        coCurriculum.value = CoCurriculumModel.fromFirestore(ccDoc);
      }

      final memSnap = results[1] as QuerySnapshot;
      final loadedMembers = memSnap.docs.map((d) => CoCurriculumMemberModel.fromFirestore(d)).toList()..sort((a, b) => (a.userName ?? '').toLowerCase().compareTo((b.userName ?? '').toLowerCase()));
      members.assignAll(loadedMembers);

      final stepSnap = results[2] as QuerySnapshot;
      final loadedSteps = stepSnap.docs.map((d) => CoCurriculumStepModel.fromFirestore(d)).toList()..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
      steps.assignAll(loadedSteps);

      final attSnap = results[3] as QuerySnapshot;
      final loadedAtt = attSnap.docs.map((d) => CoCurriculumStepAttendanceModel.fromFirestore(d)).toList();
      attendanceRecords.assignAll(loadedAtt);

      final certSnap = results[5] as QuerySnapshot;
      final loadedCerts = certSnap.docs.map((d) => CoCurriculumCertificateModel.fromFirestore(d)).toList()..sort((a, b) => b.issuedAtMs.compareTo(a.issuedAtMs));
      certificates.assignAll(loadedCerts);

      // Load Supervisors
      final adminIds = coCurriculum.value?.adminIds ?? [];
      if (adminIds.isNotEmpty) {
        final supSnap = await dbRefs.userRef.where(FieldPath.documentId, whereIn: adminIds.take(10).toList()).get();
        supervisors.assignAll(supSnap.docs.map((d) => UserModel.fromFirestore(d)).toList());
      } else {
        supervisors.clear();
      }

      // Load or initialize Certificate Template
      final tplDoc = results[4] as DocumentSnapshot;
      if (tplDoc.exists) {
        template.value = CoCurriculumCertificateTemplateModel.fromFirestore(tplDoc);
      } else {
        template.value = CoCurriculumCertificateTemplateModel.fromPreset(
          coCurriculumId: coCurriculumId,
          presetKey: 'royal_gold',
          signerLeftName: 'Kepala Sekolah',
          signerRightName: supervisors.isNotEmpty ? (supervisors.first.name ?? 'Guru Pembimbing') : 'Guru Pembimbing',
        );
      }

      _rebuildAttendanceSessions();
      if (selectedSessionId.value.isNotEmpty) {
        selectAttendanceSession(selectedSessionId.value);
      } else if (attendanceSessions.isNotEmpty) {
        selectAttendanceSession(attendanceSessions.first.sessionId);
      } else {
        startNewAttendanceSession(
          title: steps.isNotEmpty ? 'Pertemuan 1 - ${steps.first.title}' : 'Pertemuan 1',
          date: DateTime.now(),
          stepId: steps.isNotEmpty ? steps.first.id : '',
        );
      }

      _recomputeProgress();
    } catch (e) {
      debugPrint('Error loading CoCurriculumDetailController: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void _recomputeProgress() {
    completedStepsCount.value = steps.where((s) => s.isCompleted).length;
    final int totalSteps = steps.length;

    int totalAttendedAll = 0;
    int totalPossibleAll = 0;
    final List<MemberProgressSummary> summaries = [];

    final int totalSessions = attendanceSessions.length;
    for (final m in members) {
      final uid = m.userId ?? '';
      final studentAtts = attendanceRecords.where((a) => a.studentId == uid).toList();
      final attended = studentAtts.where((a) => a.isAttended).length;
      final denom = totalSessions > 0 ? totalSessions : (totalSteps > 0 ? totalSteps : studentAtts.length);
      final pct = denom > 0 ? ((attended / denom) * 100).round().clamp(0, 100) : 0;

      final scored = studentAtts.where((a) => a.score > 0).toList();
      final avgScore = scored.isNotEmpty ? scored.fold<int>(0, (s, e) => s + e.score) / scored.length : 0.0;

      totalAttendedAll += attended;
      totalPossibleAll += denom;

      final validCert = certificates.firstWhereOrNull((c) => c.studentId == uid && c.isValid);
      summaries.add(
        MemberProgressSummary(
          member: m,
          attendedSteps: attended,
          totalRecordedSteps: studentAtts.length,
          attendanceRatePct: pct,
          averageScore: avgScore,
          validCertificate: validCert,
        ),
      );
    }

    memberSummaries.assignAll(summaries);
    overallAttendancePct.value = totalPossibleAll > 0 ? ((totalAttendedAll / totalPossibleAll) * 100).round().clamp(0, 100) : 0;
  }

  // ===========================================================================
  // 2. STEP MATERI / SILABUS CRUD
  // ===========================================================================
  Future<bool> saveStep({
    required BuildContext context,
    CoCurriculumStepModel? existing,
    required String title,
    required String description,
    required String learningOutcome,
    required String materialUrl,
    required int durationMinutes,
    int? scheduledDateMs,
    bool isCompleted = false,
  }) async {
    if (isSaving.value) return false;
    if (title.trim().isEmpty) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return false;
    }

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final docRef = existing != null ? dbRefs.coCurriculumStepsRef.doc(existing.id) : dbRefs.coCurriculumStepsRef.doc();
      final nextOrder = existing?.orderIndex ?? (steps.isEmpty ? 1 : (steps.map((s) => s.orderIndex).reduce((a, b) => a > b ? a : b) + 1));

      final model = CoCurriculumStepModel(
        id: docRef.id,
        coCurriculumId: coCurriculumId,
        orderIndex: nextOrder,
        title: title.trim(),
        description: description.trim(),
        learningOutcome: learningOutcome.trim(),
        materialUrl: materialUrl.trim(),
        scheduledDateMs: scheduledDateMs ?? existing?.scheduledDateMs ?? nowMs,
        durationMinutes: durationMinutes > 0 ? durationMinutes : 90,
        isCompleted: isCompleted,
        completedAtMs: isCompleted ? (existing?.completedAtMs ?? nowMs) : 0,
        createdById: existing?.createdById.isNotEmpty == true ? existing!.createdById : currentUserId,
        createdByName: existing?.createdByName.isNotEmpty == true ? existing!.createdByName : (currentUser?.name ?? 'Pembimbing'),
        createdAtMs: existing?.createdAtMs ?? nowMs,
        updatedAtMs: nowMs,
      );

      await docRef.set(model.toFirestore(), SetOptions(merge: true));
      final idx = steps.indexWhere((s) => s.id == model.id);
      if (idx >= 0) {
        steps[idx] = model;
      } else {
        steps.add(model);
      }
      steps.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

      _recomputeProgress();
      CoCurriculumDashboardController.invalidateCache();

      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> toggleStepCompleted(BuildContext context, CoCurriculumStepModel step) async {
    if (isSaving.value) return;
    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final nextDone = !step.isCompleted;
      final updated = step.copyWith(
        isCompleted: nextDone,
        completedAtMs: nextDone ? nowMs : 0,
        updatedAtMs: nowMs,
      );
      await dbRefs.coCurriculumStepsRef.doc(step.id).set(updated.toFirestore(), SetOptions(merge: true));
      final idx = steps.indexWhere((s) => s.id == step.id);
      if (idx >= 0) steps[idx] = updated;
      _recomputeProgress();
      CoCurriculumDashboardController.invalidateCache();
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> deleteStep(BuildContext context, CoCurriculumStepModel step) async {
    if (isSaving.value) return;
    isSaving.value = true;
    try {
      await dbRefs.coCurriculumStepsRef.doc(step.id).delete();
      steps.removeWhere((s) => s.id == step.id);
      if (selectedAttendanceStepId.value == step.id) {
        selectedAttendanceStepId.value = '';
      }
      _recomputeProgress();
      CoCurriculumDashboardController.invalidateCache();
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('cc_step_deleted'));
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 3. KEHADIRAN MULTI-SESI (OPSIONAL TERHUBUNG KE STEP MATERI, BISA >1 SESI PER MATERI)
  // ===========================================================================
  void _rebuildAttendanceSessions() {
    final Map<String, List<CoCurriculumStepAttendanceModel>> grouped = {};
    for (final rec in attendanceRecords) {
      final sid = rec.sessionId.isNotEmpty ? rec.sessionId : (rec.stepId.isNotEmpty ? 'STEP_${rec.stepId}' : 'GENERAL');
      grouped.putIfAbsent(sid, () => []).add(rec);
    }

    final List<AttendanceSessionSummary> list = [];
    for (final entry in grouped.entries) {
      final rows = entry.value;
      final first = rows.first;
      final linkedStep = first.stepId.isNotEmpty ? steps.firstWhereOrNull((s) => s.id == first.stepId) : null;
      list.add(
        AttendanceSessionSummary(
          sessionId: entry.key,
          sessionTitle: first.sessionTitle.isNotEmpty ? first.sessionTitle : (linkedStep?.title ?? (first.stepTitle.isNotEmpty ? first.stepTitle : AppHelper.translate('cc_general_session'))),
          sessionDateMs: first.sessionDateMs > 0 ? first.sessionDateMs : first.recordedAtMs,
          stepId: first.stepId,
          stepTitle: linkedStep?.title ?? first.stepTitle,
          presentCount: rows.where((r) => r.isAttended).length,
          totalCount: rows.length,
        ),
      );
    }
    list.sort((a, b) => b.sessionDateMs.compareTo(a.sessionDateMs));
    attendanceSessions.assignAll(list);
  }

  int sessionsCountForStep(String stepId) => attendanceSessions.where((s) => s.stepId == stepId).length;

  void startNewAttendanceSession({
    required String title,
    required DateTime date,
    String stepId = '',
  }) {
    final String sid = 'SES_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}';
    final linkedStep = stepId.isNotEmpty ? steps.firstWhereOrNull((s) => s.id == stepId) : null;
    final cleanTitle = title.trim().isNotEmpty ? title.trim() : (linkedStep != null ? '${linkedStep.title} #${sessionsCountForStep(stepId) + 1}' : '${AppHelper.translate("cc_general_session")} #${attendanceSessions.length + 1}');

    selectedSessionId.value = sid;
    selectedSessionTitle.value = cleanTitle;
    selectedSessionDateMs.value = date.millisecondsSinceEpoch;
    selectedAttendanceStepId.value = stepId;

    final Map<String, CoCurriculumStepAttendanceModel> map = {};
    for (final m in members) {
      final uid = m.userId ?? '';
      if (uid.isEmpty) continue;
      map[uid] = CoCurriculumStepAttendanceModel(
        id: '${coCurriculumId}_${sid}_$uid',
        coCurriculumId: coCurriculumId,
        sessionId: sid,
        sessionTitle: cleanTitle,
        sessionDateMs: date.millisecondsSinceEpoch,
        stepId: stepId,
        stepTitle: linkedStep?.title ?? '',
        studentId: uid,
        studentName: m.userName ?? '-',
        studentClass: m.userClass ?? '',
        studentIdNumber: m.studentIdNumber ?? '',
        status: 'present',
        score: 0,
        notes: '',
      );
    }
    draftAttendanceMap.assignAll(map);
  }

  void selectAttendanceSession(String sessionId) {
    final summary = attendanceSessions.firstWhereOrNull((s) => s.sessionId == sessionId);
    selectedSessionId.value = sessionId;
    selectedSessionTitle.value = summary?.sessionTitle ?? AppHelper.translate('cc_general_session');
    selectedSessionDateMs.value = summary?.sessionDateMs ?? DateTime.now().millisecondsSinceEpoch;
    selectedAttendanceStepId.value = summary?.stepId ?? '';

    final Map<String, CoCurriculumStepAttendanceModel> map = {};
    for (final m in members) {
      final uid = m.userId ?? '';
      if (uid.isEmpty) continue;
      final existing = attendanceRecords.firstWhereOrNull((a) => a.sessionId == sessionId && a.studentId == uid);
      if (existing != null) {
        map[uid] = existing;
      } else {
        map[uid] = CoCurriculumStepAttendanceModel(
          id: '${coCurriculumId}_${sessionId}_$uid',
          coCurriculumId: coCurriculumId,
          sessionId: sessionId,
          sessionTitle: selectedSessionTitle.value,
          sessionDateMs: selectedSessionDateMs.value,
          stepId: selectedAttendanceStepId.value,
          stepTitle: summary?.stepTitle ?? '',
          studentId: uid,
          studentName: m.userName ?? '-',
          studentClass: m.userClass ?? '',
          studentIdNumber: m.studentIdNumber ?? '',
          status: 'present',
          score: 0,
          notes: '',
        );
      }
    }
    draftAttendanceMap.assignAll(map);
  }

  void setStudentAttendanceStatus(String studentId, String status) {
    final cur = draftAttendanceMap[studentId];
    if (cur == null) return;
    draftAttendanceMap[studentId] = cur.copyWith(status: status);
    draftAttendanceMap.refresh();
  }

  void setStudentAttendanceScoreAndNote(String studentId, {required int score, required String notes}) {
    final cur = draftAttendanceMap[studentId];
    if (cur == null) return;
    draftAttendanceMap[studentId] = cur.copyWith(score: score.clamp(0, 100), notes: notes);
    draftAttendanceMap.refresh();
  }

  void markAllPresentForCurrentStep() {
    for (final key in draftAttendanceMap.keys.toList()) {
      final cur = draftAttendanceMap[key];
      if (cur != null) {
        draftAttendanceMap[key] = cur.copyWith(status: 'present');
      }
    }
    draftAttendanceMap.refresh();
  }

  Future<bool> saveStepAttendance(BuildContext context) async {
    if (isSaving.value) return false;
    final sid = selectedSessionId.value;
    if (sid.isEmpty || draftAttendanceMap.isEmpty) return false;

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final actorId = currentUserId;
      final actorName = currentUser?.name ?? 'Pembimbing';
      final stepId = selectedAttendanceStepId.value;
      final step = stepId.isNotEmpty ? steps.firstWhereOrNull((s) => s.id == stepId) : null;
      final sTitle = selectedSessionTitle.value.trim().isNotEmpty ? selectedSessionTitle.value.trim() : (step?.title ?? AppHelper.translate('cc_general_session'));
      final sDateMs = selectedSessionDateMs.value > 0 ? selectedSessionDateMs.value : nowMs;

      final batch = FirebaseFirestore.instance.batch();
      final List<CoCurriculumStepAttendanceModel> savedList = [];

      for (final entry in draftAttendanceMap.values) {
        final rec = CoCurriculumStepAttendanceModel(
          id: entry.id,
          coCurriculumId: coCurriculumId,
          sessionId: sid,
          sessionTitle: sTitle,
          sessionDateMs: sDateMs,
          stepId: stepId,
          stepTitle: step?.title ?? '',
          studentId: entry.studentId,
          studentName: entry.studentName,
          studentClass: entry.studentClass,
          studentIdNumber: entry.studentIdNumber,
          status: entry.status,
          score: entry.score,
          notes: entry.notes,
          recordedById: actorId,
          recordedByName: actorName,
          recordedAtMs: nowMs,
        );
        batch.set(dbRefs.coCurriculumAttendanceRef.doc(rec.id), rec.toFirestore(), SetOptions(merge: true));
        savedList.add(rec);
      }

      if (step != null && !step.isCompleted) {
        final doneStep = step.copyWith(isCompleted: true, completedAtMs: nowMs, updatedAtMs: nowMs);
        batch.set(dbRefs.coCurriculumStepsRef.doc(step.id), doneStep.toFirestore(), SetOptions(merge: true));
        final sIdx = steps.indexWhere((s) => s.id == step.id);
        if (sIdx >= 0) steps[sIdx] = doneStep;
      }

      await batch.commit();

      attendanceRecords.removeWhere((a) => a.sessionId == sid);
      attendanceRecords.addAll(savedList);
      _rebuildAttendanceSessions();
      _recomputeProgress();
      CoCurriculumDashboardController.invalidateCache();

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('cc_attendance_saved'));
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 4. VISUAL CERTIFICATE TEMPLATE EDITOR (LIKE ID CARD GENERATOR)
  // ===========================================================================
  void applyTemplatePreset(String presetKey) {
    final cur = template.value;
    final next =
        CoCurriculumCertificateTemplateModel.fromPreset(
          coCurriculumId: coCurriculumId,
          presetKey: presetKey,
          signerLeftName: cur.signerLeftName,
          signerRightName: cur.signerRightName,
        ).copyWith(
          headerTitle: cur.headerTitle,
          subtitleText: cur.subtitleText,
          bodyTemplate: cur.bodyTemplate,
          signerLeftTitle: cur.signerLeftTitle,
          signerRightTitle: cur.signerRightTitle,
          showQrVerification: cur.showQrVerification,
          showIntegrityHash: cur.showIntegrityHash,
        );
    final preservedCustom = cur.elements.where((e) => e.isCustom || e.isCustomImage).toList();
    template.value = next.copyWith(elements: [...next.elements, ...preservedCustom]);
  }

  void updateTemplateMeta({
    String? borderStyle,
    String? bgColorHex,
    String? primaryColorHex,
    String? accentColorHex,
    String? headerTitle,
    String? subtitleText,
    String? bodyTemplate,
    String? signerLeftName,
    String? signerLeftTitle,
    String? signerRightName,
    String? signerRightTitle,
    bool? showSchoolLogo,
    bool? showQrVerification,
    bool? showIntegrityHash,
  }) {
    template.value = template.value.copyWith(
      borderStyle: borderStyle,
      bgColorHex: bgColorHex,
      primaryColorHex: primaryColorHex,
      accentColorHex: accentColorHex,
      headerTitle: headerTitle,
      subtitleText: subtitleText,
      bodyTemplate: bodyTemplate,
      signerLeftName: signerLeftName,
      signerLeftTitle: signerLeftTitle,
      signerRightName: signerRightName,
      signerRightTitle: signerRightTitle,
      showSchoolLogo: showSchoolLogo,
      showQrVerification: showQrVerification,
      showIntegrityHash: showIntegrityHash,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  void updateSelectedElement({
    String? label,
    double? x,
    double? y,
    double? fontSize,
    String? colorHex,
    bool? isBold,
    bool? isVisible,
    String? textAlign,
    String? customText,
    String? imageUrl,
    double? width,
    double? height,
  }) {
    final key = selectedElementKey.value;
    final updatedEls = template.value.elements.map((el) {
      if (el.key != key) return el;
      return el.copyWith(
        label: label,
        x: x?.clamp(0.05, 0.95),
        y: y?.clamp(0.05, 0.95),
        fontSize: fontSize?.clamp(7.0, 88.0),
        colorHex: colorHex,
        isBold: isBold,
        isVisible: isVisible,
        textAlign: textAlign,
        customText: customText,
        imageUrl: imageUrl,
        width: width?.clamp(18.0, 260.0),
        height: height?.clamp(18.0, 260.0),
      );
    }).toList();
    template.value = template.value.copyWith(elements: updatedEls, updatedAtMs: DateTime.now().millisecondsSinceEpoch);
  }

  void addCustomTextElement({
    required String label,
    required String customText,
    String? colorHex,
    double fontSize = 11.5,
    bool isBold = false,
    String textAlign = 'center',
  }) {
    final key = 'custom_${DateTime.now().millisecondsSinceEpoch}';
    final el = CertificateElementConfig(
      key: key,
      label: label.trim().isNotEmpty ? label.trim() : 'Custom Text',
      x: 0.50,
      y: 0.78,
      fontSize: fontSize.clamp(7.0, 48.0),
      colorHex: colorHex ?? template.value.primaryColorHex,
      isBold: isBold,
      isVisible: true,
      textAlign: textAlign,
      customText: customText.trim(),
    );
    template.value = template.value.copyWith(
      elements: [...template.value.elements, el],
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    selectedElementKey.value = key;
  }

  Future<String?> pickImageAsDataUrl(BuildContext context) async {
    try {
      final PlatformFile? file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) return null;

      final Uint8List bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;

      // Resize ke max 320px PNG agar ringan di Firestore & tajam di PDF
      final ui.Codec codec = await ui.instantiateImageCodec(bytes, targetWidth: 320);
      final ui.FrameInfo frame = await codec.getNextFrame();
      final ByteData? pngBytes = await frame.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      frame.image.dispose();
      codec.dispose();

      if (pngBytes == null) return null;
      final Uint8List outBytes = pngBytes.buffer.asUint8List();
      if (outBytes.length > 350 * 1024) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('cc_image_too_large'));
        }
        return null;
      }
      return 'data:image/png;base64,${base64Encode(outBytes)}';
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return null;
    }
  }

  void addCustomImageElement({
    required String label,
    required String imageUrl,
    double width = 76,
    double height = 76,
  }) {
    final key = 'img_${DateTime.now().millisecondsSinceEpoch}';
    final el = CertificateElementConfig(
      key: key,
      label: label.trim().isNotEmpty ? label.trim() : 'Image',
      x: 0.76,
      y: 0.76,
      fontSize: 12,
      colorHex: template.value.primaryColorHex,
      isVisible: true,
      imageUrl: imageUrl.trim(),
      width: width.clamp(18.0, 260.0),
      height: height.clamp(18.0, 260.0),
    );
    template.value = template.value.copyWith(
      elements: [...template.value.elements, el],
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    selectedElementKey.value = key;
  }

  void deleteCustomElement(String key) {
    if (!key.startsWith('custom_') && !key.startsWith('img_')) return;
    final remaining = template.value.elements.where((e) => e.key != key).toList();
    template.value = template.value.copyWith(
      elements: remaining,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    if (selectedElementKey.value == key) {
      selectedElementKey.value = 'student_name';
    }
  }

  Future<bool> saveCertificateTemplate(BuildContext context) async {
    if (isSaving.value) return false;
    isSaving.value = true;
    try {
      final tpl = template.value.copyWith(updatedAtMs: DateTime.now().millisecondsSinceEpoch);
      await dbRefs.coCurriculumCertTemplatesRef.doc('tpl_$coCurriculumId').set(tpl.toMap(), SetOptions(merge: true));
      template.value = tpl;
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('cc_template_saved'));
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // 5. TRUSTED CERTIFICATE GENERATION (CUSTOM/AUTO DATE + IMMUTABLE SNAPSHOT)
  // ===========================================================================
  String _nextCertificateNumber() {
    final year = DateTime.now().year;
    final prefix = 'CERT-CC-$year-';
    int maxSeq = 0;
    for (final c in certificates) {
      if (c.certificateNumber.startsWith(prefix)) {
        final n = int.tryParse(c.certificateNumber.substring(prefix.length));
        if (n != null && n > maxSeq) maxSeq = n;
      }
    }
    return '$prefix${(maxSeq + 1).toString().padLeft(4, '0')}';
  }

  Future<CoCurriculumCertificateModel?> issueCertificateForMember({
    required BuildContext context,
    required MemberProgressSummary summary,
    bool autoDownloadPdf = false,
  }) async {
    if (isSaving.value) return null;
    final cc = coCurriculum.value;
    if (cc == null) return null;

    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final issueDateMs = useCustomIssueDate.value ? customIssueDate.value.millisecondsSinceEpoch : nowMs;
      final schoolName = settingController.schoolSetting.value?.name ?? 'SkulHub';
      final schoolId = dbRefs.schoolId.value ?? 'school';
      final certNo = _nextCertificateNumber();
      final studentId = summary.member.userId ?? '';

      final hash = CoCurriculumTrustEngine.computeIntegrityHash(
        certificateNumber: certNo,
        schoolId: schoolId,
        coCurriculumId: coCurriculumId,
        studentId: studentId,
        issueDateMs: issueDateMs,
        attendanceRatePct: summary.attendanceRatePct,
        issuedById: currentUserId,
      );
      final verCode = CoCurriculumTrustEngine.generateVerificationCode(hash);
      final predicate = CoCurriculumTrustEngine.computePredicate(summary.attendanceRatePct, summary.averageScore);

      final docRef = dbRefs.coCurriculumCertificatesRef.doc();
      final cert = CoCurriculumCertificateModel(
        id: docRef.id,
        certificateNumber: certNo,
        verificationCode: verCode,
        integrityHash: hash,
        coCurriculumId: coCurriculumId,
        coCurriculumName: cc.name,
        coCurriculumCategory: cc.category,
        schoolName: schoolName,
        schoolLogoUrl: settingController.schoolSetting.value?.logo ?? '',
        studentId: studentId,
        studentName: summary.member.userName ?? '-',
        studentClass: summary.member.userClass ?? '',
        studentIdNumber: summary.member.studentIdNumber ?? '',
        attendanceRatePct: summary.attendanceRatePct,
        completedStepsCount: summary.attendedSteps,
        totalStepsCount: steps.length,
        predicate: predicate,
        issueDateMs: issueDateMs,
        issuedAtMs: nowMs,
        issuedById: currentUserId,
        issuedByName: currentUser?.name ?? 'Pembimbing',
        status: 'valid',
        templateSnapshot: template.value.toMap(),
      );

      await docRef.set(cert.toFirestore());
      certificates.insert(0, cert);
      _recomputeProgress();
      CoCurriculumDashboardController.invalidateCache();

      if (context.mounted) {
        AppSnackbar.success(context, '${AppHelper.translate("cc_cert_issued_success")} ($certNo)');
      }
      if (autoDownloadPdf && context.mounted) {
        await downloadCertificatePdf(context, cert);
      }
      return cert;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  Future<int> issueBatchEligibleCertificates(BuildContext context) async {
    if (isSaving.value) return 0;
    final eligible = memberSummaries.where((m) => m.validCertificate == null && m.attendanceRatePct >= minAttendanceEligibility.value).toList();
    if (eligible.isEmpty) {
      if (context.mounted) AppSnackbar.info(context, AppHelper.translate('cc_no_eligible_students'));
      return 0;
    }

    isSaving.value = true;
    int issued = 0;
    try {
      final cc = coCurriculum.value!;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final issueDateMs = useCustomIssueDate.value ? customIssueDate.value.millisecondsSinceEpoch : nowMs;
      final schoolName = settingController.schoolSetting.value?.name ?? 'SkulHub';
      final schoolId = dbRefs.schoolId.value ?? 'school';
      final year = DateTime.now().year;
      final prefix = 'CERT-CC-$year-';
      int maxSeq = 0;
      for (final c in certificates) {
        if (c.certificateNumber.startsWith(prefix)) {
          final n = int.tryParse(c.certificateNumber.substring(prefix.length));
          if (n != null && n > maxSeq) maxSeq = n;
        }
      }

      final batch = FirebaseFirestore.instance.batch();
      final List<CoCurriculumCertificateModel> created = [];

      for (final summary in eligible) {
        maxSeq++;
        final certNo = '$prefix${maxSeq.toString().padLeft(4, '0')}';
        final studentId = summary.member.userId ?? '';
        final hash = CoCurriculumTrustEngine.computeIntegrityHash(
          certificateNumber: certNo,
          schoolId: schoolId,
          coCurriculumId: coCurriculumId,
          studentId: studentId,
          issueDateMs: issueDateMs,
          attendanceRatePct: summary.attendanceRatePct,
          issuedById: currentUserId,
        );
        final docRef = dbRefs.coCurriculumCertificatesRef.doc();
        final cert = CoCurriculumCertificateModel(
          id: docRef.id,
          certificateNumber: certNo,
          verificationCode: CoCurriculumTrustEngine.generateVerificationCode(hash),
          integrityHash: hash,
          coCurriculumId: coCurriculumId,
          coCurriculumName: cc.name,
          coCurriculumCategory: cc.category,
          schoolName: schoolName,
          schoolLogoUrl: settingController.schoolSetting.value?.logo ?? '',
          studentId: studentId,
          studentName: summary.member.userName ?? '-',
          studentClass: summary.member.userClass ?? '',
          studentIdNumber: summary.member.studentIdNumber ?? '',
          attendanceRatePct: summary.attendanceRatePct,
          completedStepsCount: summary.attendedSteps,
          totalStepsCount: steps.length,
          predicate: CoCurriculumTrustEngine.computePredicate(summary.attendanceRatePct, summary.averageScore),
          issueDateMs: issueDateMs,
          issuedAtMs: nowMs,
          issuedById: currentUserId,
          issuedByName: currentUser?.name ?? 'Pembimbing',
          status: 'valid',
          templateSnapshot: template.value.toMap(),
        );
        batch.set(docRef, cert.toFirestore());
        created.add(cert);
        issued++;
      }

      await batch.commit();
      certificates.insertAll(0, created.reversed);
      _recomputeProgress();
      CoCurriculumDashboardController.invalidateCache();

      if (context.mounted) {
        AppSnackbar.success(context, '$issued ${AppHelper.translate("cc_batch_certs_issued")}');
      }
      return issued;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
      return 0;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> revokeCertificate(BuildContext context, CoCurriculumCertificateModel cert, String reason) async {
    if (isSaving.value) return;
    isSaving.value = true;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final updated = cert.copyWith(status: 'revoked', revokedReason: reason.trim(), revokedAtMs: nowMs);
      await dbRefs.coCurriculumCertificatesRef.doc(cert.id).set({
        'status': 'revoked',
        'revoked_reason': reason.trim(),
        'revoked_at_ms': nowMs,
      }, SetOptions(merge: true));
      final idx = certificates.indexWhere((c) => c.id == cert.id);
      if (idx >= 0) certificates[idx] = updated;
      _recomputeProgress();
      CoCurriculumDashboardController.invalidateCache();
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('cc_cert_revoked'));
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> downloadCertificatePdf(BuildContext context, CoCurriculumCertificateModel cert) async {
    if (isGeneratingPdf.value) return;
    isGeneratingPdf.value = true;
    await Future.delayed(const Duration(milliseconds: 40));
    try {
      final bytes = await PureDartCertificatePdfBuilder.buildCertificatePdfAsync(certificate: cert, fallbackSchoolLogoUrl: settingController.schoolSetting.value?.logo);
      final safeName = cert.studentName.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_');
      final fileName = 'Sertifikat_${cert.certificateNumber}_$safeName';
      if (kIsWeb) {
        await FileSaver.instance.saveFile(name: fileName, bytes: bytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      } else {
        await FileSaver.instance.saveAs(name: fileName, bytes: bytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      }
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('cc_cert_downloaded_success'));
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isGeneratingPdf.value = false;
    }
  }

  Future<void> downloadSampleTemplatePdf(BuildContext context) async {
    if (isGeneratingPdf.value) return;
    isGeneratingPdf.value = true;
    await Future.delayed(const Duration(milliseconds: 40));
    try {
      final cc = coCurriculum.value;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final issueDateMs = useCustomIssueDate.value ? customIssueDate.value.millisecondsSinceEpoch : nowMs;
      final sample = CoCurriculumCertificateModel(
        id: 'sample',
        certificateNumber: 'CERT-CC-${DateTime.now().year}-0001',
        verificationCode: 'VER-SAMPLE01',
        integrityHash: 'A9F4C2E810B7D351',
        coCurriculumId: coCurriculumId,
        coCurriculumName: cc?.name ?? 'Robotics & AI Club',
        coCurriculumCategory: cc?.category ?? 'Clubs & Societies',
        schoolName: settingController.schoolSetting.value?.name ?? 'SkulHub Academy',
        schoolLogoUrl: settingController.schoolSetting.value?.logo ?? '',
        studentId: 'sample_student',
        studentName: 'Ahmad Fadhil Pratama',
        studentClass: 'XI IPA 1',
        attendanceRatePct: 96,
        completedStepsCount: steps.isNotEmpty ? steps.length : 8,
        totalStepsCount: steps.isNotEmpty ? steps.length : 8,
        predicate: 'With Distinction',
        issueDateMs: issueDateMs,
        issuedAtMs: nowMs,
        issuedByName: currentUser?.name ?? 'Guru Pembimbing',
        templateSnapshot: template.value.toMap(),
      );
      final bytes = await PureDartCertificatePdfBuilder.buildCertificatePdfAsync(certificate: sample, overrideTemplate: template.value, fallbackSchoolLogoUrl: settingController.schoolSetting.value?.logo);
      final fileName = 'Preview_Template_${(cc?.name ?? "CoCurriculum").replaceAll(RegExp(r'[^a-zA-Z0-9]+'), "_")}';
      if (kIsWeb) {
        await FileSaver.instance.saveFile(name: fileName, bytes: bytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      } else {
        await FileSaver.instance.saveAs(name: fileName, bytes: bytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      }
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('cc_cert_downloaded_success'));
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isGeneratingPdf.value = false;
    }
  }

  String formatDateMs(int ms) {
    if (ms <= 0) return '-';
    return DateFormat('dd MMM yyyy').format(DateTime.fromMillisecondsSinceEpoch(ms));
  }
}
