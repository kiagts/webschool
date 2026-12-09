import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:universal_web/web.dart' as web;

class FirestoreReferences extends GetxController {
  static FirestoreReferences get instance => Get.find<FirestoreReferences>();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth auth = FirebaseAuth.instance;

  // Reactive Variables
  final schoolId = RxnString();
  final RxBool isPublicMode = false.obs;
  final RxBool isInitialized = false.obs;
  String? _lastUserUid;

  static const String _publicModeKey = 'is_public_mode';

  // --- NEW: Saved Schools History List ---
  // Stores: {id, domain, name, code, logo}
  final RxList<Map<String, String>> savedSchools = <Map<String, String>>[].obs;
  static const String _savedSchoolsKey = 'saved_schools_list';

  // Base School Reference
  late final CollectionReference schoolsRef = _firestore.collection('school');

  // ===========================================================================
  // INITIALIZATION & AUTH LOGIC
  // ===========================================================================

  Future<void> init() async {
    if (isInitialized.value) return;

    // 1. Load the history of saved schools
    await _loadSavedSchools();

    // 2. Determine School ID based on Platform
    if (kIsWeb) {
      String? domain = getDomainName();
      debugPrint('Web domain: $domain');

      if (domain == 'localhost') {
        schoolId.value = defaultSchoolId;
      } else {
        // Fetch school ID based on the web domain
        try {
          QuerySnapshot querySnapshot = await schoolsRef.where('domain', isEqualTo: domain).limit(1).get();
          if (querySnapshot.size > 0) {
            schoolId.value = querySnapshot.docs.first.id;
          }
        } catch (e) {
          debugPrint('Error fetching school by domain: $e');
        }
      }
    } else {
      // Mobile/Desktop: Load last active school or public mode from SharedPreferences
      String? storedSchoolId = await getSchoolIdFromPrefs();
      if (storedSchoolId != null && storedSchoolId.isNotEmpty) {
        schoolId.value = storedSchoolId;
        isPublicMode.value = false;
        debugPrint('Using stored schoolId from SharedPreferences: $storedSchoolId');
      } else {
        isPublicMode.value = await getPublicModeFromPrefs();
        debugPrint('Using public mode from SharedPreferences: ${isPublicMode.value}');
      }
    }

    // 3. Handle User Authentication State
    User? currentUser = auth.currentUser;
    if (currentUser != null) {
      await _handleUser(currentUser);
      _lastUserUid = currentUser.uid;
    } else {
      isInitialized.value = true;
      debugPrint('No user signed in initially');
    }

    // Listen for Auth Changes
    auth.authStateChanges().listen((User? user) async {
      if (user != null) {
        if (_lastUserUid != user.uid) {
          await _handleUser(user);
          _lastUserUid = user.uid;
        } else {
          debugPrint('Same user detected, skipping re-initialization');
        }
      } else {
        if (_lastUserUid != null) {
          // User logged out
          isInitialized.value = true;
          _lastUserUid = null;
          debugPrint('User logged out');
        }
      }
    });

    isInitialized.value = true;
  }

  Future<void> _handleUser(User user) async {
    try {
      // Force refresh token to get latest claims
      IdTokenResult tokenResult = await user.getIdTokenResult(true);

      // Optionally override schoolId from custom claims if your structure supports it
      // schoolId.value = tokenResult.claims?['schoolId'] as String?;

      isInitialized.value = true;
      debugPrint('User logged in. School ID: ${schoolId.value}');
    } catch (e) {
      isInitialized.value = true;
      debugPrint('Error handling user: $e');
    }
  }

  // ===========================================================================
  // SCHOOL SWITCHING & HISTORY MANAGEMENT
  // ===========================================================================

  /// Loads the list of saved schools from SharedPreferences
  Future<void> _loadSavedSchools() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonString = prefs.getString(_savedSchoolsKey);

      if (jsonString != null) {
        List<dynamic> jsonList = jsonDecode(jsonString);
        savedSchools.value = jsonList.map((e) => Map<String, String>.from(e)).toList();
      }
    } catch (e) {
      debugPrint('Error loading saved schools history: $e');
    }
  }

  /// Saves or Updates a school in the local history
  Future<void> saveSchoolToHistory(String id, String domain, String name, {String? code, String? logo}) async {
    if (id.isEmpty) return;

    final newEntry = {
      'id': id,
      'domain': domain,
      'name': name,
      'code': code ?? '',
      'logo': logo ?? '',
    };

    // Check if ID exists to prevent duplicates
    final index = savedSchools.indexWhere((element) => element['id'] == id);

    if (index != -1) {
      // Update existing entry
      savedSchools[index] = newEntry;
    } else {
      // Add new entry
      savedSchools.add(newEntry);
    }

    // Persist to disk
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_savedSchoolsKey, jsonEncode(savedSchools));
  }

  /// Removes a school from the local history
  Future<void> removeSchoolFromHistory(String id) async {
    savedSchools.removeWhere((element) => element['id'] == id);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_savedSchoolsKey, jsonEncode(savedSchools));

    // If we just deleted the school we are currently logged into, log out of it
    if (schoolId.value == id) {
      await clearCurrentSchool();
    }

    // Force UI update
    update();
  }

  /// "Logs out" of the school/public workspace (triggers GlobalWrapper selector screen)
  Future<void> clearCurrentSchool() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('schoolDomain');
    await prefs.remove('schoolId');
    await prefs.setBool(_publicModeKey, false);

    // Setting schoolId to null & isPublicMode to false triggers GlobalWrapper to show the workspace selector screen
    schoolId.value = null;
    isPublicMode.value = false;
    debugPrint('Current school cleared');
  }

  /// Switches to Public / General User mode (no school selected)
  Future<void> setPublicMode() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('schoolDomain');
    await prefs.remove('schoolId');
    await prefs.setBool(_publicModeKey, true);

    schoolId.value = null;
    isPublicMode.value = true;
    debugPrint('Switched to Public User mode');
  }

  /// Sets the active school
  Future<void> setSchoolId(String schoolId, String domain) async {
    this.schoolId.value = schoolId;
    isPublicMode.value = false;
    await saveDomainToPrefs(domain, schoolId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_publicModeKey, false);
    debugPrint('School ID set to: $schoolId for domain: $domain');
  }

  // ===========================================================================
  // PREFERENCES HELPERS
  // ===========================================================================

  Future<bool> getPublicModeFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_publicModeKey) ?? false;
    } catch (e) {
      return false;
    }
  }

  Future<String?> getDomainFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('schoolDomain');
    } catch (e) {
      return null;
    }
  }

  Future<void> saveDomainToPrefs(String domain, String schoolId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('schoolDomain', domain);
      await prefs.setString('schoolId', schoolId);
    } catch (e) {
      debugPrint('Error saving to SharedPreferences: $e');
    }
  }

  Future<String?> getSchoolIdFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('schoolId');
    } catch (e) {
      return null;
    }
  }

  String getDomainName() {
    debugPrint('get domain');
    try {
      String targetUrl = web.window.location.href;
      Uri uri = Uri.parse(targetUrl);
      return uri.host;
    } catch (e) {
      return "Invalid URL";
    }
  }

  // ===========================================================================
  // FIRESTORE GETTERS (COLLECTION REFERENCES)
  // ===========================================================================

  bool get hasSchool => schoolId.value != null && schoolId.value!.isNotEmpty;
  bool get hasWorkspace => hasSchool || isPublicMode.value;
  bool get isAuthenticated => hasSchool;

  void _checkInitialization() {
    if (!isInitialized.value) debugPrint('FirestoreReferences not yet initialized.');
    if (schoolId.value == null) debugPrint('No school ID available.');
  }

  DocumentReference _getSchoolRef() {
    _checkInitialization();
    // Fallback to a dummy ID if null to prevent crashes, though GlobalWrapper handles this.
    return schoolsRef.doc(schoolId.value ?? 'unknown');
  }

  CollectionReference _getSubcollectionRef(String collectionName) {
    return _getSchoolRef().collection(collectionName);
  }

  // --- Main References ---
  DocumentReference get settingRef => _getSchoolRef();

  // Global Collections (Not nested under school)
  CollectionReference get userRef => _firestore.collection('users');
  CollectionReference get globalSettingRef => _firestore.collection('setting');
  CollectionReference get userFcmTokenRef => _firestore.collection('user_fcm_token');
  CollectionReference get slideDeckRef => _firestore.collection('slide_deck');
  CollectionReference get packageRef => _firestore.collection('package');
  CollectionReference get globalTransactionsRef => _firestore.collection('global_transactions');
  CollectionReference get globalUserSubscriptionsRef => _firestore.collection('user_subscriptions');
  CollectionReference get eWalletRef => _firestore.collection('e_wallets');
  CollectionReference get badgesRef => _firestore.collection('badges');

  // School Sub-collections
  CollectionReference get classroomRef => _getSubcollectionRef('classroom');
  CollectionReference get subjectRef => _getSubcollectionRef('subject');
  CollectionReference get studentAdmissionRef => _getSubcollectionRef('student_admission');
  CollectionReference get studentParentRef => _getSubcollectionRef('student_parent');
  CollectionReference get noticeboardRef => _getSubcollectionRef('noticeboard');
  CollectionReference get teachingAssignmentRef => _getSubcollectionRef('teaching_assignment');
  CollectionReference get eventRef => _getSubcollectionRef('event');
  CollectionReference get scheduleRef => _getSubcollectionRef('academic_schedule');
  CollectionReference get homeSliderRef => _getSubcollectionRef('home_slider');
  CollectionReference get pageRef => _getSubcollectionRef('page');
  CollectionReference get questionRef => _getSubcollectionRef('question');
  CollectionReference get questionGroupRef => _getSubcollectionRef('question_group');

  /// Koleksi Sesi Live Share Soal (Kode 6-Digit dengan Konfirmasi Penerima)
  /// Path: `school/{schoolId}/question_share_sessions`
  CollectionReference get questionShareSessionsRef => _getSubcollectionRef('question_share_sessions');
  CollectionReference get quizAssignmentRef => _getSubcollectionRef('quiz_assignment');
  CollectionReference get quizRef => _getSubcollectionRef('quiz');
  CollectionReference get quizResultRef => _getSubcollectionRef('quiz_result');
  CollectionReference get chatRoomRef => _getSubcollectionRef('chat_room');
  CollectionReference get subjectAttendanceRef => _getSubcollectionRef('subject_attendance');

  /// Koleksi Jurnal Kelas & Absensi Per Jam Mata Pelajaran oleh Petugas Kelas
  /// Path: `school/{schoolId}/classroom_journals`
  CollectionReference get classroomJournalRef => _getSubcollectionRef('classroom_journals');

  CollectionReference get teacherAttendanceRef => _getSubcollectionRef('teacher_attendance');
  CollectionReference get courseRef => _getSubcollectionRef('course');
  CollectionReference get courseSectionRef => _getSubcollectionRef('course_section');
  CollectionReference get courseLessonRef => _getSubcollectionRef('course_lesson');
  CollectionReference get courseAssignmentRef => _getSubcollectionRef('course_assignment');
  CollectionReference get tasksRef => _getSubcollectionRef('task');
  CollectionReference get taskAssignmentsRef => _getSubcollectionRef('task_assignment');
  CollectionReference get taskSubmissionsRef => _getSubcollectionRef('task_submission');
  CollectionReference get frontendSettingsRef => _getSubcollectionRef('frontend_setting');
  CollectionReference get facultyRef => _getSubcollectionRef('faculty');
  CollectionReference get departmentsRef => _getSubcollectionRef('departments');
  CollectionReference get trackMajorRef => _getSubcollectionRef('track_major');
  CollectionReference get studyYearRef => _getSubcollectionRef('study_year');
  CollectionReference get sectionRef => _getSubcollectionRef('section');
  CollectionReference get supportTopicRef => _getSubcollectionRef('support_topics');
  CollectionReference get learningCentersRef => _getSubcollectionRef('learning_center');
  CollectionReference get learningCenterAdmissionRef => _getSubcollectionRef('learning_center_admission');
  CollectionReference get supportTicketsRef => _getSubcollectionRef('supports');
  CollectionReference get userCourseLogsRef => _getSubcollectionRef('user_course_logs');
  CollectionReference get studentProfilesRef => _getSubcollectionRef('student_profiles');
  CollectionReference get teacherProfilesRef => _getSubcollectionRef('teacher_profiles');
  CollectionReference get userProfilesRef => _getSubcollectionRef('user_profiles');

  // --- CO-CURRICULUM REFERENCES ---
  CollectionReference get coCurriculumRef => _getSubcollectionRef('co_curriculum');
  CollectionReference get coCurriculumMembersRef => _getSubcollectionRef('co_curriculum_members');
  CollectionReference get coCurriculumAttendanceRef => _getSubcollectionRef('co_curriculum_attendance');
  CollectionReference get coCurriculumAchievementsRef => _getSubcollectionRef('co_curriculum_achievements');
  CollectionReference get coCurriculumStepsRef => _getSubcollectionRef('co_curriculum_steps');
  CollectionReference get coCurriculumCertTemplatesRef => _getSubcollectionRef('co_curriculum_cert_templates');
  CollectionReference get coCurriculumCertificatesRef => _getSubcollectionRef('co_curriculum_certificates');

  // --- FORUM GLOBAL ---
  CollectionReference get forumTopicRef => _firestore.collection('forum_topics');
  CollectionReference get forumPostsRef => _firestore.collection('forum_posts');
  CollectionReference get forumAnswersRef => _firestore.collection('forum_answers');
  CollectionReference get forumCommentsRef => _firestore.collection('forum_comments');
  CollectionReference get tagsRef => _firestore.collection('tags');
  CollectionReference get tagMetricsRef => _firestore.collection('tag_metrics');

  CollectionReference get aiCreationRef => _getSubcollectionRef('ai_creation');
  CollectionReference get assignmentGraderSubmissionsRef => _getSubcollectionRef('assignment_grader_submission');
  CollectionReference get studyProgramRef => _getSubcollectionRef('study_program');
  CollectionReference get studentStudyProgramRelationRef => _getSubcollectionRef('student_study_program_relations');
  CollectionReference get learningModuleRef => _getSubcollectionRef('learning_module');
  CollectionReference get learningUnitRef => _getSubcollectionRef('learning_unit');
  CollectionReference get activityRef => _getSubcollectionRef('activity');
  CollectionReference get notificationRef => _getSubcollectionRef('notification');
  CollectionReference get whiteboardRef => _getSubcollectionRef('whiteboard');
  CollectionReference get transactionsRef => _getSubcollectionRef('transactions');
  CollectionReference get institutionInvoicesRef => _getSubcollectionRef('institution_invoices');
  CollectionReference get invoicePaymentsRef => _getSubcollectionRef('invoice_payments');
  CollectionReference get articlesRef => _getSubcollectionRef('article');

  CollectionReference get studentMarksRef => _getSubcollectionRef('student_marks');

  // Online Exam
  CollectionReference get onlineExamEventRef => _getSubcollectionRef('online_exam_event');
  CollectionReference get onlineExamRef => _getSubcollectionRef('online_exam');
  CollectionReference get examResultsRef => _getSubcollectionRef('exam_results');

  CollectionReference get studentPermissionRef => _getSubcollectionRef('student_permissions');

  // Parent collection for daily attendance summaries
  CollectionReference get dailyAttendanceRef => _getSubcollectionRef('daily_attendance');

  CollectionReference get userFacesRef => _getSubcollectionRef('user_faces');

  // Dynamic reference for the records subcollection of a specific day
  CollectionReference dailyAttendanceRecordsRef({required String dateId}) {
    return _getSubcollectionRef('daily_attendance/$dateId/records');
  }

  // --- NEW: ATTENDANCE REFERENCES ---
  // Referensi untuk Master Aturan Absensi (Single Document)
  DocumentReference get attendanceRuleRef {
    _checkInitialization();
    // Kita simpan di subcollection 'settings' dengan doc id 'attendance_rule'
    return _getSchoolRef().collection('settings').doc('attendance_rule');
  }

  DocumentReference get attendanceDeviceSettingRef {
    _checkInitialization();
    return _getSchoolRef().collection('settings').doc('attendance_device_settings');
  }

  CollectionReference get attendanceOfficerRef => _getSubcollectionRef('attendance_officers');

  // Referensi untuk Special Cases (Libur, Pulang Cepat, dll)
  CollectionReference get attendanceSpecialCasesRef => _getSubcollectionRef('attendance_special_cases');

  // Referensi untuk Custom Attendance / Event
  CollectionReference get customAttendancesRef => _getSubcollectionRef('custom_attendances');

  CollectionReference get institutionAttendanceRecapRef => _getSubcollectionRef('institution_attendance_recaps');

  /// Koleksi Buku Besar Poin Siswa General (Kehadiran Harian/Kegiatan, Prestasi/Reward +, & Sanksi/Pelanggaran -)
  /// Path: `school/{schoolId}/student_points`
  CollectionReference get studentPointsRef => _getSubcollectionRef('student_points');

  /// Alias kompatibilitas
  CollectionReference get studentAttendancePointsRef => studentPointsRef;

  /// Koleksi Profil & Riwayat Siklus Menstruasi Siswi untuk Deteksi Keabsahan Izin Haid
  /// Path: `school/{schoolId}/student_menstruation_cycles`
  CollectionReference get studentMenstruationCyclesRef => _getSubcollectionRef('student_menstruation_cycles');

  /// Referensi dokumen siklus menstruasi per siswi (`studentId`)
  DocumentReference studentMenstruationCycleDocRef(String studentId) {
    return studentMenstruationCyclesRef.doc(studentId.trim());
  }

  // Dynamic reference untuk record absensi pada suatu event/custom attendance
  CollectionReference customAttendanceRecordsRef({required String sessionId}) {
    return _getSubcollectionRef('custom_attendances/$sessionId/records');
  }

  // Dynamic reference untuk subcollection perizinan khusus pada suatu sesi custom attendance
  // Path: school/{schoolId}/custom_attendances/{sessionId}/permissions
  CollectionReference customAttendancePermissionsRef({required String sessionId}) {
    return _getSubcollectionRef('custom_attendances/$sessionId/permissions');
  }

  // Dynamic References
  CollectionReference chatMessagesRef({required String roomId}) {
    return _getSubcollectionRef('chat_room/$roomId/messages');
  }

  //Public Questions
  CollectionReference get publicQuestionRef => _firestore.collection('question');
  CollectionReference get publicQuestionGroupRef => _firestore.collection('question_group');

  // Public Content References
  //COMPETITION
  CollectionReference get publicCompetitionRef => _firestore.collection('competitions');
  CollectionReference competitionStageRef(String competitionId) {
    return _firestore.collection('competitions').doc(competitionId).collection('stages');
  }

  CollectionReference competitionParticipantRef(String competitionId) {
    return _firestore.collection('competitions').doc(competitionId).collection('participants');
  }

  CollectionReference competitionVoucherRef(String competitionId) {
    return _firestore.collection('competitions').doc(competitionId).collection('vouchers');
  }

  CollectionReference publicStageRoomRef(String competitionId, String stageId) {
    return _firestore.collection('competitions').doc(competitionId).collection('stages').doc(stageId).collection('rooms');
  }

  CollectionReference competitionStageResultRef(String competitionId, String stageId) {
    return _firestore.collection('competitions').doc(competitionId).collection('stages').doc(stageId).collection('results');
  }

  CollectionReference competitionTeamRef(String competitionId, String stageId) {
    return _firestore.collection('competitions').doc(competitionId).collection('stages').doc(stageId).collection('teams');
  }

  //COURSE
  CollectionReference get publicCourseRef => _firestore.collection('courses');
  CollectionReference publicCourseSectionRef(String courseId) => publicCourseRef.doc(courseId).collection('sections');
  CollectionReference publicCourseLessonRef(String courseId) => publicCourseRef.doc(courseId).collection('lessons');

  //EBOOK
  CollectionReference get publicEbookRef => _firestore.collection('ebooks');
  CollectionReference get publicEbookCategoryRef => _firestore.collection('ebook_categories');
  CollectionReference get publicEbookReaderRef => _firestore.collection('ebook_readers');

  //ADDON (LAB & GAME) — materi diunduh ke perangkat saat dipasang
  CollectionReference get addonRef => _firestore.collection('addons');
  CollectionReference get userAddonRef => _firestore.collection('user_addons'); // id: {uid}_{addonId}
  DocumentReference get addonSettingRef => globalSettingRef.doc('addon_settings'); // force_free_all (teraschool)

  // --- SARANA & PRASARANA SEKOLAH (SCHOOL FACILITIES & INVENTORY) ---
  CollectionReference get facilityAssetsRef => _getSubcollectionRef('facility_assets');
  CollectionReference get facilityCategoriesRef => _getSubcollectionRef('facility_categories');
  CollectionReference get facilityLoansRef => _getSubcollectionRef('facility_loans');
  CollectionReference get facilityLogsRef => _getSubcollectionRef('facility_logs');

  // Referensi utama untuk koleksi Polling
  CollectionReference get pollingRef => _getSubcollectionRef('polling');

  // Dynamic reference untuk subcollection voters pada polling tertentu
  CollectionReference pollingVotersRef({required String pollingId}) {
    return pollingRef.doc(pollingId).collection('voters');
  }

  // Initialization Helper
  Future<void> waitForInitialization() async {
    if (isInitialized.value) return;
    await Future.doWhile(() async {
      await Future.delayed(const Duration(milliseconds: 100));
      return !isInitialized.value;
    });
  }
}
