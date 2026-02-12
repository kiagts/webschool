// firestore_reference.dart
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

  final schoolId = RxnString();
  final RxBool isInitialized = false.obs;
  String? _lastUserUid;

  late final CollectionReference schoolsRef = _firestore.collection('school');

  Future<String?> getDomainFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('schoolDomain');
    } catch (e) {
      debugPrint('Error accessing SharedPreferences: $e');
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
      debugPrint('Error accessing SharedPreferences: $e');
      return null;
    }
  }

  Future<void> setSchoolId(String schoolId, String domain) async {
    this.schoolId.value = schoolId;
    await saveDomainToPrefs(domain, schoolId);
    debugPrint('School ID set to: $schoolId for domain: $domain');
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

  Future<void> init() async {
    if (isInitialized.value) return;

    if (kIsWeb) {
      String? domain = getDomainName();
      debugPrint('Web domain: $domain');
      if (domain == 'localhost') {
        schoolId.value = defaultSchoolId;
      } else {
        QuerySnapshot querySnapshot = await schoolsRef.where('domain', isEqualTo: domain).limit(1).get();
        if (querySnapshot.size > 0) {
          schoolId.value = querySnapshot.docs.first.id;
          //await saveDomainToPrefs(domain, schoolId.value!);
        }
      }
    } else {
      String? storedSchoolId = await getSchoolIdFromPrefs();
      if (storedSchoolId != null) {
        schoolId.value = storedSchoolId;
        debugPrint('Using stored schoolId from SharedPreferences: $storedSchoolId');
      }
    }

    User? currentUser = auth.currentUser;
    if (currentUser != null) {
      await _handleUser(currentUser);
      _lastUserUid = currentUser.uid;
    } else {
      isInitialized.value = true;
      debugPrint('No user signed in initially');
    }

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
      // 'true' forces a network call which fails on slow internet.
      IdTokenResult tokenResult = await user.getIdTokenResult(false);

      schoolId.value = tokenResult.claims?['schoolId'] as String?;
      isInitialized.value = true;

      if (schoolId.value == null) {
        debugPrint('No school ID available. User might not be authenticated or school_id claim is missing');
      }
      debugPrint('User logged in with schoolId: ${schoolId.value}');
    } catch (e) {
      isInitialized.value = true;
      debugPrint('Error getting school ID (keeping existing state): $e');
    }
  }

  void _checkInitialization() {
    if (!isInitialized.value) {
      debugPrint('FirestoreReferences not yet initialized. Please wait for auth state to settle.');
    }
    if (schoolId.value == null) {
      debugPrint('No school ID available. User might not be authenticated or school_id claim is missing.');
    }
  }

  CollectionReference _getSubcollectionRef(String collectionName) {
    _checkInitialization();
    return schoolsRef.doc(schoolId.value!).collection(collectionName);
  }

  DocumentReference _getSchoolRef() {
    _checkInitialization();
    return schoolsRef.doc(schoolId.value!);
  }

  DocumentReference get settingRef => _getSchoolRef();

  // Collection references (unchanged)
  CollectionReference get userRef => _firestore.collection('users');
  CollectionReference get userFcmTokenRef => _firestore.collection('user_fcm_token');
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
  CollectionReference get quizAssignmentRef => _getSubcollectionRef('quiz_assignment');
  CollectionReference get quizRef => _getSubcollectionRef('quiz');
  CollectionReference get quizResultRef => _getSubcollectionRef('quiz_result');
  CollectionReference get chatRoomRef => _getSubcollectionRef('chat_room');
  CollectionReference get subjectAttendanceRef => _getSubcollectionRef('subject_attendance');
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
  CollectionReference get forumTopicRef => _getSubcollectionRef('forum_topics');
  CollectionReference get userProfilesRef => _getSubcollectionRef('user_profiles');
  CollectionReference get forumPostsRef => _getSubcollectionRef('forum_posts');
  CollectionReference get forumAnswersRef => _getSubcollectionRef('forum_answers');
  CollectionReference get forumCommentsRef => _getSubcollectionRef('forum_comments');
  CollectionReference get tagsRef => _getSubcollectionRef('tags');
  CollectionReference get tagMetricsRef => _getSubcollectionRef('tag_metrics');
  CollectionReference get aiCreationRef => _getSubcollectionRef('ai_creation');
  CollectionReference get assignmentGraderSubmissionsRef => _getSubcollectionRef('assignment_grader_submission');
  CollectionReference get slideDeckRef => _firestore.collection('slide_deck');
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

  // --- NEW REFERENCES FOR ONLINE EXAM ---
  CollectionReference get onlineExamEventRef => _getSubcollectionRef('online_exam_event');
  CollectionReference get onlineExamRef => _getSubcollectionRef('online_exam');
  // ---------------------------------------

  CollectionReference chatMessagesRef({required String roomId}) {
    _checkInitialization();
    return _firestore.collection('schools/${schoolId.value}/chat_room/$roomId/messages');
  }

  bool get isAuthenticated => schoolId.value != null;

  Future<void> waitForInitialization() async {
    if (isInitialized.value) return;
    await Future.doWhile(() async {
      await Future.delayed(const Duration(milliseconds: 100));
      return !isInitialized.value;
    });
  }
}
