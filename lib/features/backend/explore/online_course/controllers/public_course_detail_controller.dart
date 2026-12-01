import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/course/public_course_lesson_model.dart';
import 'package:skulhub/models/marketplace/course/public_course_model.dart';
import 'package:skulhub/models/marketplace/course/public_course_section_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class PublicCourseDetailController extends GetxController {
  final String courseId;
  PublicCourseDetailController({required this.courseId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  final course = Rxn<PublicCourseModel>();
  final sections = RxList<PublicCourseSectionModel>([]);
  final expandedSections = RxSet<String>();

  final isLoading = true.obs;
  final isEnrolling = false.obs;
  final hasEnrolled = false.obs;

  StreamSubscription? _courseSubscription;
  StreamSubscription? _sectionsSubscription;
  StreamSubscription? _enrollmentSubscription;

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  @override
  void onClose() {
    _courseSubscription?.cancel();
    _sectionsSubscription?.cancel();
    _enrollmentSubscription?.cancel();
    super.onClose();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    _listenToCourseDetail();
    _listenToSections();
    _listenToEnrollmentStatus();

    await Future.delayed(const Duration(milliseconds: 300));
    isLoading.value = false;
  }

  void _listenToCourseDetail() {
    _courseSubscription?.cancel();
    _courseSubscription = dbRefs.publicCourseRef.doc(courseId).snapshots().listen(
      (doc) {
        if (doc.exists) {
          course.value = PublicCourseModel.fromFirestore(doc);
        }
      },
      onError: (e) => debugPrint('Error listening to course detail: $e'),
    );
  }

  void _listenToSections() {
    _sectionsSubscription?.cancel();
    _sectionsSubscription = dbRefs.publicCourseSectionRef(courseId).orderBy('section_number').snapshots().listen(
      (snapshot) {
        final parsed = snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          return PublicCourseSectionModel.fromMap({'id': doc.id, ...data});
        }).toList();

        sections.value = parsed;
        // Buka section pertama secara default
        if (parsed.isNotEmpty && expandedSections.isEmpty) {
          expandedSections.add(parsed.first.id);
        }
      },
      onError: (e) => debugPrint('Error listening to sections: $e'),
    );
  }

  void _listenToEnrollmentStatus() {
    if (userId == null) return;
    _enrollmentSubscription?.cancel();
    _enrollmentSubscription = dbRefs.publicCourseRef.doc(courseId).collection('enrollments').doc(userId).snapshots().listen(
      (doc) {
        hasEnrolled.value = doc.exists;
      },
      onError: (e) => debugPrint('Error checking enrollment: $e'),
    );
  }

  void toggleSection(String sectionId) {
    if (expandedSections.contains(sectionId)) {
      expandedSections.remove(sectionId);
    } else {
      expandedSections.add(sectionId);
    }
  }

  int get totalLessonsCount {
    return sections.fold(0, (sum, sec) => sum + sec.lessons.length);
  }

  String get totalDurationFormatted {
    final totalSec = sections.fold<int>(0, (sum, sec) => sum + sec.totalDurationInSeconds);
    if (totalSec <= 0) return course.value?.estimatedDuration ?? 'Self-paced';

    final hours = totalSec ~/ 3600;
    final minutes = (totalSec % 3600) ~/ 60;
    if (hours > 0) return '${hours}j ${minutes}m';
    return '${minutes} menit';
  }

  Future<void> enrollCourse(BuildContext context) async {
    final user = userController.userData.value;
    if (user == null || user.id == null) {
      _showFeedbackDialog(
        context: context,
        title: 'Akses Masuk Diperlukan',
        message: 'Silakan login terlebih dahulu untuk mendaftar kursus ini.',
        isSuccess: false,
      );
      return;
    }

    if (hasEnrolled.value) {
      _showFeedbackDialog(
        context: context,
        title: 'Sudah Terdaftar',
        message: 'Anda sudah memiliki akses ke seluruh materi kursus ini.',
        isSuccess: true,
      );
      return;
    }

    isEnrolling.value = true;
    try {
      final enrollmentRef = dbRefs.publicCourseRef.doc(courseId).collection('enrollments').doc(user.id);

      await enrollmentRef.set({
        'user_id': user.id,
        'user_name': user.name,
        'user_email': user.email,
        'enrolled_at': FieldValue.serverTimestamp(),
        'progress_percentage': 0,
        'status': 'active',
      });

      hasEnrolled.value = true;

      if (context.mounted) {
        _showFeedbackDialog(
          context: context,
          title: 'Pendaftaran Berhasil',
          message: 'Selamat belajar! Materi kursus kini dapat Anda akses sepenuhnya.',
          isSuccess: true,
        );
      }
    } catch (e) {
      debugPrint('Error enrolling course: $e');
      if (context.mounted) {
        _showFeedbackDialog(
          context: context,
          title: 'Pendaftaran Gagal',
          message: 'Terjadi kendala saat mendaftar kursus. Silakan coba lagi.',
          isSuccess: false,
        );
      }
    } finally {
      isEnrolling.value = false;
    }
  }

  void _showFeedbackDialog({
    required BuildContext context,
    required String title,
    required String message,
    required bool isSuccess,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).primaryColor;
    final danger = const Color(0xFFE56A63);

    showDialog(
      context: context,
      builder: (ctx) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: (isSuccess ? primary : danger).withOpacity(0.3)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (isSuccess ? primary : danger).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isSuccess ? Remix.checkbox_circle_fill : Remix.error_warning_fill,
                      color: isSuccess ? primary : danger,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, height: 1.4, color: isDark ? Colors.white70 : Colors.black54),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSuccess ? primary : danger,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => ctx.pop(),
                      child: const Text('OK', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
