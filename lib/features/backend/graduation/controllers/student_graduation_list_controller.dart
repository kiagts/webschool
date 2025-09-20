import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/school_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class GraduationListController extends GetxController {
  final BuildContext context;
  GraduationListController({required this.context});

  final SchoolSettingController setting = Get.find();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  final displayItems = RxList<StudentAdmissionModel>([]);
  final selectedStudents = <String>[].obs;
  final classroomMap = <String, ClassroomModel>{}.obs;
  final runningYears = <String>[].obs;
  final selectedRunningYear = Rxn<String>();
  final selectedClassroom = Rxn<ClassroomModel>();
  final searchQuery = ''.obs;
  String _lastSearchQuery = '';
  final totalStudents = RxInt(0);
  int pageSize = 20;
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  final firstLoading = RxBool(true);
  final isLoading = RxBool(false);
  DocumentSnapshot? _lastDocument;

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    selectedRunningYear.value = setting.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
    searchQuery.listen((query) {
      if (query != _lastSearchQuery) {
        _lastSearchQuery = query;
        currentPage.value = 1;
        _lastDocument = null;
        displayItems.clear();
        firstLoading.value = true;
        fetchActiveStudents();
      }
    });
    fetchActiveStudents();
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -2; i <= 2; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      runningYears.add('$startYear-$endYear');
    }
  }

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  Future<void> fetchActiveStudents() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.studentAdmissionRef.where('admission_status', isEqualTo: StudentAdmissionModel.studentAdmissionStatusString(StudentAdmissionStatus.active)).orderBy('user_id');
      if (selectedRunningYear.value != null) {
        query = query.where('running_year', isEqualTo: selectedRunningYear.value);
      }
      if (selectedClassroom.value != null) {
        query = query.where('classroom_id', isEqualTo: selectedClassroom.value!.id);
      }
      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      }

      // Apply server-side pagination
      query = query.limit(pageSize);
      if (_lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }

      // Fetch total count for pagination
      Query countQuery = dbRefs.studentAdmissionRef.where(
        'admission_status',
        isEqualTo: StudentAdmissionModel.studentAdmissionStatusString(StudentAdmissionStatus.active),
      );
      if (selectedRunningYear.value != null) {
        countQuery = countQuery.where('running_year', isEqualTo: selectedRunningYear.value);
      }
      if (selectedClassroom.value != null) {
        countQuery = countQuery.where('classroom_id', isEqualTo: selectedClassroom.value!.id);
      }
      if (searchQuery.value.trim().isNotEmpty) {
        countQuery = countQuery.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      }
      QuerySnapshot countSnapshot = await countQuery.get();
      totalStudents.value = countSnapshot.size;

      // Fetch paginated data
      QuerySnapshot snapshot = await query.get();
      debugPrint('Fetched ${snapshot.docs.length} active students');

      List<StudentAdmissionModel> newItems = snapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();
      _lastDocument = snapshot.docs.isNotEmpty ? snapshot.docs.last : null;
      hasMorePages.value = snapshot.docs.length == pageSize;

      // Fetch classroom details
      final classroomIds = newItems.map((s) => s.classroomId!).toSet().toList();
      if (classroomIds.isNotEmpty) {
        final existingClassroomIds = classroomMap.keys.toSet();
        final newClassroomIds = classroomIds.where((id) => !existingClassroomIds.contains(id)).toList();
        if (newClassroomIds.isNotEmpty) {
          List<ClassroomModel> classrooms = await AcademyService.getClassroomByListId(newClassroomIds);
          classroomMap.addAll({for (var classroom in classrooms) classroom.id!: classroom});
        }
      }

      displayItems.assignAll(newItems);
      selectedStudents.retainWhere((id) => displayItems.any((s) => s.id == id));
    } catch (e) {
      debugPrint('Error fetching students: $e');
      if (context.mounted) {
        AppSnackbar.error(context, tr('error_fetching_data').toSentenceCase());
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
      update();
    }
  }

  void toggleSelection(String studentId) {
    if (selectedStudents.contains(studentId)) {
      selectedStudents.remove(studentId);
    } else {
      selectedStudents.add(studentId);
    }
  }

  void toggleSelectAll(bool selectAll) {
    if (selectAll) {
      selectedStudents.assignAll(displayItems.map((s) => s.id!));
    } else {
      selectedStudents.clear();
    }
  }

  Future<void> graduateSelectedStudents(BuildContext context) async {
    if (selectedStudents.isEmpty || isLoading.value) return;

    isLoading.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (String studentId in selectedStudents) {
        final ref = dbRefs.studentAdmissionRef.doc(studentId);
        batch.update(ref, {
          'admission_status': StudentAdmissionModel.studentAdmissionStatusString(StudentAdmissionStatus.graduated),
          'graduation_date': Timestamp.now(),
        });
      }

      await batch.commit();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          tr('students_graduated_successfully', args: [selectedStudents.length.toString()]).toSentenceCase(),
        );
      }

      selectedStudents.clear();
      await refreshData();
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, '$e');
      }
      debugPrint('Error graduating students: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshData({bool reset = false}) async {
    firstLoading.value = true;
    currentPage.value = 1;
    _lastDocument = null;
    displayItems.clear();
    selectedStudents.clear();
    classroomMap.clear();
    if (reset) searchQuery.value = '';
    await fetchActiveStudents();
  }

  void nextPage() {
    if (hasMorePages.value) {
      currentPage.value++;
      fetchActiveStudents();
    }
  }

  void previousPage() {
    if (currentPage.value > 1) {
      currentPage.value--;
      _lastDocument = null;
      displayItems.clear();
      fetchActiveStudents();
    }
  }
}
