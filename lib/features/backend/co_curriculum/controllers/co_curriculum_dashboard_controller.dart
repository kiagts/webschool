import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_extended_model.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import 'co_curriculum_certificate_pdf_builder.dart';

class _CoCurriculumDashCache {
  final String userId;
  final String role;
  final DateTime cachedAt;
  final List<CoCurriculumModel> activities;
  final Set<String> joinedProgramIds;
  final Map<String, int> stepsCountByProgram;
  final List<CoCurriculumCertificateModel> certificates;

  _CoCurriculumDashCache({
    required this.userId,
    required this.role,
    required this.cachedAt,
    required this.activities,
    required this.joinedProgramIds,
    required this.stepsCountByProgram,
    required this.certificates,
  });

  bool isFreshFor(String uid, String r) => userId == uid && role == r && DateTime.now().difference(cachedAt).inMinutes < 2;
}

class CoCurriculumDashboardController extends GetxController {
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final UserController userController = Get.find<UserController>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  static _CoCurriculumDashCache? _cache;

  // --- State ---
  final isLoading = true.obs;
  final isDownloadingCert = false.obs;
  final activeTab = 0.obs; // 0 = Program & Klub, 1 = Sertifikat, 2 = Analitik

  final userRole = 'student'.obs;
  String get currentUserId => userController.userData.value?.id ?? '';
  bool get isAdmin => userRole.value == 'admin';
  bool get isMentorOrStaff => userRole.value == 'teacher' || userRole.value == 'staff';
  bool get isStudent => !isAdmin && !isMentorOrStaff;

  // --- Data Collections (Strictly Role-Scoped) ---
  final activities = <CoCurriculumModel>[].obs;
  final joinedProgramIds = <String>{}.obs;
  final certificates = <CoCurriculumCertificateModel>[].obs;

  // --- Filters ---
  final searchQuery = ''.obs;
  final selectedCategory = 'all'.obs;
  final selectedStatusFilter = 'all'.obs; // 'all' | 'active' | 'inactive'
  final certSearchQuery = ''.obs;

  // --- Filtered Outputs ---
  final filteredActivities = <CoCurriculumModel>[].obs;
  final filteredCertificates = <CoCurriculumCertificateModel>[].obs;
  final uniqueCategories = <String>[].obs;
  final Map<String, int> stepsCountByProgram = <String, int>{}.obs;
  final Map<String, int> certsCountByProgram = <String, int>{}.obs;
  final Map<String, int> participationByCategory = <String, int>{}.obs;

  // --- KPI Counters ---
  final totalActivities = 0.obs;
  final activeActivitiesCount = 0.obs;
  final totalParticipants = 0.obs;
  final totalStepsCount = 0.obs;
  final totalCertificatesCount = 0.obs;

  @override
  void onInit() {
    super.onInit();
    userRole.value = (userController.userData.value?.role ?? 'student').toLowerCase();
    loadDashboardData();
  }

  /// Helper untuk membagi list ID ke potongan max 10 (batas Firestore `whereIn`)
  List<List<String>> _chunkIds(List<String> ids) {
    final List<List<String>> chunks = [];
    for (int i = 0; i < ids.length; i += 10) {
      chunks.add(ids.sublist(i, i + 10 > ids.length ? ids.length : i + 10));
    }
    return chunks;
  }

  /// Fetch ultra-cepat berbasis role (Zero full-collection scan untuk Guru Pembina & Siswa!)
  Future<void> loadDashboardData({bool forceRefresh = false}) async {
    final role = (userController.userData.value?.role ?? 'student').toLowerCase();
    final uid = currentUserId;
    userRole.value = role;

    if (!forceRefresh && _cache != null && _cache!.isFreshFor(uid, role)) {
      activities.assignAll(_cache!.activities);
      joinedProgramIds.assignAll(_cache!.joinedProgramIds);
      stepsCountByProgram.assignAll(_cache!.stepsCountByProgram);
      certificates.assignAll(_cache!.certificates);
      _recomputeAll();
      isLoading.value = false;
      return;
    }

    isLoading.value = true;
    try {
      List<CoCurriculumModel> loadedActs = [];
      Set<String> loadedJoined = {};
      Map<String, int> loadedStepsMap = {};
      List<CoCurriculumCertificateModel> loadedCerts = [];

      if (role == 'admin') {
        // ADMIN: Paralel 3 koleksi saja (tanpa scan seluruh co_curriculum_members!)
        final results = await Future.wait<QuerySnapshot>([
          dbRefs.coCurriculumRef.get(),
          dbRefs.coCurriculumStepsRef.get(),
          dbRefs.coCurriculumCertificatesRef.orderBy('issued_at_ms', descending: true).limit(200).get(),
        ]);
        loadedActs = results[0].docs.map((d) => CoCurriculumModel.fromFirestore(d)).toList();
        for (final doc in results[1].docs) {
          final cid = ((doc.data() as Map<String, dynamic>?)?['co_curriculum_id'] ?? '').toString();
          if (cid.isNotEmpty) loadedStepsMap[cid] = (loadedStepsMap[cid] ?? 0) + 1;
        }
        loadedCerts = results[2].docs.map((d) => CoCurriculumCertificateModel.fromFirestore(d)).toList();
      } else if (role == 'teacher' || role == 'staff') {
        // GURU PEMBINA: HANYA program yang ia bina (admin_ids arrayContains uid)
        if (uid.isNotEmpty) {
          final actSnap = await dbRefs.coCurriculumRef.where('admin_ids', arrayContains: uid).get();
          loadedActs = actSnap.docs.map((d) => CoCurriculumModel.fromFirestore(d)).toList();

          final programIds = loadedActs.map((a) => a.id ?? '').where((id) => id.isNotEmpty).toList();
          if (programIds.isNotEmpty) {
            final chunks = _chunkIds(programIds);
            final futures = <Future<QuerySnapshot>>[];
            for (final ch in chunks) {
              futures.add(dbRefs.coCurriculumStepsRef.where('co_curriculum_id', whereIn: ch).get());
              futures.add(dbRefs.coCurriculumCertificatesRef.where('co_curriculum_id', whereIn: ch).get());
            }
            final res = await Future.wait<QuerySnapshot>(futures);
            for (int i = 0; i < res.length; i += 2) {
              for (final doc in res[i].docs) {
                final cid = ((doc.data() as Map<String, dynamic>?)?['co_curriculum_id'] ?? '').toString();
                if (cid.isNotEmpty) loadedStepsMap[cid] = (loadedStepsMap[cid] ?? 0) + 1;
              }
              loadedCerts.addAll(res[i + 1].docs.map((d) => CoCurriculumCertificateModel.fromFirestore(d)));
            }
            loadedCerts.sort((a, b) => b.issuedAtMs.compareTo(a.issuedAtMs));
          }
        }
      } else {
        // SISWA: HANYA program yang benar-benar diikuti & sertifikat miliknya sendiri!
        if (uid.isNotEmpty) {
          final baseRes = await Future.wait<QuerySnapshot>([
            dbRefs.coCurriculumMembersRef.where('user_id', isEqualTo: uid).get(),
            dbRefs.coCurriculumCertificatesRef.where('student_id', isEqualTo: uid).get(),
          ]);

          for (final d in baseRes[0].docs) {
            final cid = ((d.data() as Map<String, dynamic>?)?['co_curriculum_id'] ?? '').toString();
            if (cid.isNotEmpty) loadedJoined.add(cid);
          }
          loadedCerts = baseRes[1].docs.map((d) => CoCurriculumCertificateModel.fromFirestore(d)).toList()..sort((a, b) => b.issuedAtMs.compareTo(a.issuedAtMs));

          if (loadedJoined.isNotEmpty) {
            final chunks = _chunkIds(loadedJoined.toList());
            final futures = <Future<QuerySnapshot>>[];
            for (final ch in chunks) {
              futures.add(dbRefs.coCurriculumRef.where(FieldPath.documentId, whereIn: ch).get());
              futures.add(dbRefs.coCurriculumStepsRef.where('co_curriculum_id', whereIn: ch).get());
            }
            final res = await Future.wait<QuerySnapshot>(futures);
            for (int i = 0; i < res.length; i += 2) {
              loadedActs.addAll(res[i].docs.map((d) => CoCurriculumModel.fromFirestore(d)));
              for (final doc in res[i + 1].docs) {
                final cid = ((doc.data() as Map<String, dynamic>?)?['co_curriculum_id'] ?? '').toString();
                if (cid.isNotEmpty) loadedStepsMap[cid] = (loadedStepsMap[cid] ?? 0) + 1;
              }
            }
          }
        }
      }

      loadedActs.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

      activities.assignAll(loadedActs);
      joinedProgramIds.assignAll(loadedJoined);
      stepsCountByProgram.assignAll(loadedStepsMap);
      certificates.assignAll(loadedCerts);

      _cache = _CoCurriculumDashCache(
        userId: uid,
        role: role,
        cachedAt: DateTime.now(),
        activities: loadedActs,
        joinedProgramIds: loadedJoined,
        stepsCountByProgram: loadedStepsMap,
        certificates: loadedCerts,
      );
      _recomputeAll();
    } catch (e) {
      debugPrint('Error loading CoCurriculumDashboardController: $e');
    } finally {
      isLoading.value = false;
    }
  }

  static void invalidateCache() {
    _cache = null;
  }

  bool isJoinedByCurrentStudent(String? programId) {
    if (programId == null || programId.isEmpty) return false;
    return joinedProgramIds.contains(programId);
  }

  bool isSupervisedByCurrentUser(CoCurriculumModel program) {
    return isAdmin || program.adminIds.contains(currentUserId);
  }

  void _recomputeAll() {
    final Set<String> cats = {};
    final Map<String, int> catParticipants = {};

    int activeCnt = 0;
    int partCnt = 0;
    for (final a in activities) {
      if (a.isActive) activeCnt++;
      partCnt += a.participantsCount;
      final c = a.category.trim().isNotEmpty ? a.category.trim() : 'Others';
      cats.add(c);
      catParticipants[c] = (catParticipants[c] ?? 0) + a.participantsCount;
    }

    final Map<String, int> cMap = {};
    int validCertCnt = 0;
    for (final ct in certificates) {
      if (ct.isValid) {
        validCertCnt++;
        cMap[ct.coCurriculumId] = (cMap[ct.coCurriculumId] ?? 0) + 1;
      }
    }
    certsCountByProgram.assignAll(cMap);

    final int sumSteps = stepsCountByProgram.values.fold(0, (s, v) => s + v);

    totalActivities.value = activities.length;
    activeActivitiesCount.value = activeCnt;
    totalParticipants.value = partCnt;
    totalStepsCount.value = sumSteps;
    totalCertificatesCount.value = validCertCnt;

    uniqueCategories.assignAll(cats.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())));
    participationByCategory.assignAll(catParticipants);

    applyFilters();
    applyCertFilters();
  }

  void applyFilters() {
    final q = searchQuery.value.trim().toLowerCase();
    final cat = selectedCategory.value;
    final st = selectedStatusFilter.value;

    final res = activities.where((a) {
      if (cat != 'all' && a.category.trim() != cat) return false;
      if (st == 'active' && !a.isActive) return false;
      if (st == 'inactive' && a.isActive) return false;
      if (q.isNotEmpty) {
        final hay = '${a.name} ${a.category} ${a.location ?? ""} ${a.schedule ?? ""}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    filteredActivities.assignAll(res);
  }

  void applyCertFilters() {
    final q = certSearchQuery.value.trim().toLowerCase();
    final res = certificates.where((c) {
      if (q.isEmpty) return true;
      final hay = '${c.certificateNumber} ${c.verificationCode} ${c.studentName} ${c.coCurriculumName} ${c.predicate}'.toLowerCase();
      return hay.contains(q);
    }).toList();

    filteredCertificates.assignAll(res);
  }

  /// Verifikasi keaslian sertifikat: cek cache lokal dulu, lalu fallback query langsung ke Firestore
  Future<CoCurriculumCertificateModel?> verifyCertificateAsync(String rawInput) async {
    final clean = rawInput.trim().toUpperCase();
    if (clean.isEmpty) return null;

    String searchVer = clean;
    if (clean.startsWith('SKULHUB-CERT|')) {
      final parts = clean.split('|');
      if (parts.length >= 3) searchVer = parts[2].trim();
    }

    final local = certificates.firstWhereOrNull(
      (c) => c.verificationCode.toUpperCase() == searchVer || c.certificateNumber.toUpperCase() == clean || c.integrityHash.toUpperCase() == clean,
    );
    if (local != null) return local;

    // Fallback query langsung ke Firestore agar verifikasi QR tetap akurat untuk semua role
    try {
      final byVer = await dbRefs.coCurriculumCertificatesRef.where('verification_code', isEqualTo: searchVer).limit(1).get();
      if (byVer.docs.isNotEmpty) return CoCurriculumCertificateModel.fromFirestore(byVer.docs.first);
      final byNo = await dbRefs.coCurriculumCertificatesRef.where('certificate_number', isEqualTo: clean).limit(1).get();
      if (byNo.docs.isNotEmpty) return CoCurriculumCertificateModel.fromFirestore(byNo.docs.first);
    } catch (e) {
      debugPrint('Error verifying certificate: $e');
    }
    return null;
  }

  /// Download PDF sertifikat terpercaya
  Future<void> downloadCertificatePdf(BuildContext context, CoCurriculumCertificateModel cert) async {
    if (isDownloadingCert.value) return;
    isDownloadingCert.value = true;
    await Future.delayed(const Duration(milliseconds: 40));
    try {
      final bytes = await PureDartCertificatePdfBuilder.buildCertificatePdfAsync(certificate: cert, fallbackSchoolLogoUrl: settingController.schoolSetting.value?.logo);
      final safeStudent = cert.studentName.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_');
      final fileName = 'Sertifikat_${cert.certificateNumber}_$safeStudent';
      if (kIsWeb) {
        await FileSaver.instance.saveFile(name: fileName, bytes: bytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      } else {
        await FileSaver.instance.saveAs(name: fileName, bytes: bytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      }
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('cc_cert_downloaded_success'));
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, e.toString());
    } finally {
      isDownloadingCert.value = false;
    }
  }

  String formatDateMs(int ms) {
    if (ms <= 0) return '-';
    return DateFormat('dd MMM yyyy').format(DateTime.fromMillisecondsSinceEpoch(ms));
  }
}
