import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class ClassroomListController extends GetxController {
  final BuildContext context;
  ClassroomListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<ClassroomModel>([]);
  final faculties = RxList<FacultyModel>([]);
  final departments = RxList<DepartmentModel>([]);
  final trackMajors = RxList<TrackMajorModel>([]);
  final sections = RxList<SectionModel>([]);
  final studyYears = RxList<StudyYearModel>([]);
  final displayItems = RxList<ClassroomModel>([]);
  final documents = RxList<DocumentSnapshot>([]);

  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final isDuplicating = RxBool(false);

  final searchText = TextEditingController();
  Rxn<UserModel> user = Get.find<UserController>().userData;

  // Fitur Filter Tahun Ajaran
  final runningYears = <String>[].obs;
  final selectedRunningYear = Rx<String?>(null);

  // Fitur Checkbox & Mass Action
  final selectedClassrooms = <String>[].obs;

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    InstitutionSettingController setting = Get.find();
    selectedRunningYear.value = setting.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();

    // Auto-fetch saat filter tahun ajaran berubah
    ever(selectedRunningYear, (_) {
      refreshData();
    });

    getData();
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -2; i <= 3; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      runningYears.add('$startYear-$endYear');
    }
  }

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      final institutionId = Get.find<InstitutionSettingController>().schoolSetting.value?.id;
      if (institutionId == null) {
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate('no_institution_selected').toSentenceCase());
        return;
      }

      QuerySnapshot querySnapshot = await dbRefs.classroomRef.where('running_year', isEqualTo: selectedRunningYear.value).get();
      items.assignAll(querySnapshot.docs.map((doc) => ClassroomModel.fromFirestore(doc)).toList());
      documents.assignAll(querySnapshot.docs);

      List trackMajorIds = items.map((e) => e.trackMajorId).toList()..removeWhere((e) => e == null || e == '');
      List sectionIds = items.map((e) => e.sectionId).toList()..removeWhere((e) => e == null || e == '');
      List studyYearIds = items.map((e) => e.studyYearId).toList()..removeWhere((e) => e == null || e == '');

      if (trackMajorIds.isNotEmpty) {
        trackMajors.assignAll(await FirebaseService.getItemsByListId<TrackMajorModel>(collectionRef: dbRefs.trackMajorRef, listIds: trackMajorIds, fromFirestore: (doc) => TrackMajorModel.fromFirestore(doc)));
      }

      if (sectionIds.isNotEmpty) {
        sections.assignAll(await FirebaseService.getItemsByListId<SectionModel>(collectionRef: dbRefs.sectionRef, listIds: sectionIds, fromFirestore: (doc) => SectionModel.fromFirestore(doc)));
      }

      if (studyYearIds.isNotEmpty) {
        studyYears.assignAll(await FirebaseService.getItemsByListId<StudyYearModel>(collectionRef: dbRefs.studyYearRef, listIds: studyYearIds, fromFirestore: (doc) => StudyYearModel.fromFirestore(doc)));
      }

      if (Get.find<InstitutionSettingController>().schoolSetting.value?.type == 'university') {
        List facultyIds = items.map((e) => e.facultyId).toList()..removeWhere((e) => e == null || e == '');
        List departmentIds = items.map((e) => e.departmentId).toList()..removeWhere((e) => e == null || e == '');

        if (facultyIds.isNotEmpty) {
          faculties.assignAll(await FirebaseService.getItemsByListId<FacultyModel>(collectionRef: dbRefs.facultyRef, listIds: facultyIds, fromFirestore: (doc) => FacultyModel.fromFirestore(doc)));
        }

        if (departmentIds.isNotEmpty) {
          departments.assignAll(await FirebaseService.getItemsByListId<DepartmentModel>(collectionRef: dbRefs.departmentsRef, listIds: departmentIds, fromFirestore: (doc) => DepartmentModel.fromFirestore(doc)));
        }
      }

      updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  void updateDisplayItems() {
    final query = searchText.text.toLowerCase().trim();
    List<ClassroomModel> tempItems = query.isEmpty ? List.from(items) : items.where((classroom) => (classroom.name ?? '').toLowerCase().contains(query)).toList();

    tempItems.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
    displayItems.assignAll(tempItems);
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    isLoading.value = false;
    documents.clear();
    searchText.clear();
    selectedClassrooms.clear();
    await getData();
  }

  // --- SELECTION LOGIC ---
  void toggleSelection(String id) {
    if (selectedClassrooms.contains(id)) {
      selectedClassrooms.remove(id);
    } else {
      selectedClassrooms.add(id);
    }
  }

  void toggleSelectAll(bool selectAll) {
    if (selectAll) {
      selectedClassrooms.assignAll(displayItems.map((e) => e.id!).toList());
    } else {
      selectedClassrooms.clear();
    }
  }

  // --- DUPLICATE LOGIC ---
  Future<void> duplicateToYear(String targetYear) async {
    if (selectedClassrooms.isEmpty) return;
    if (targetYear == selectedRunningYear.value) {
      AppSnackbar.warning(context, 'Tahun ajaran tujuan tidak boleh sama dengan tahun ajaran asal.');
      return;
    }

    isDuplicating.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      int successCount = 0;
      int skippedCount = 0;

      // 1. Ambil nama kelas yang sudah ada di tahun target untuk mencegah nama ganda
      final targetSnap = await dbRefs.classroomRef.where('running_year', isEqualTo: targetYear).get();
      final existingNames = targetSnap.docs.map((d) => (d.data() as Map<String, dynamic>)['name']?.toString().toLowerCase()).toSet();

      final classesToDuplicate = displayItems.where((c) => selectedClassrooms.contains(c.id)).toList();

      for (var c in classesToDuplicate) {
        if (existingNames.contains((c.name ?? '').toLowerCase())) {
          skippedCount++;
          continue; // Skip jika nama kelas sudah ada di tahun tersebut
        }

        final newDocRef = dbRefs.classroomRef.doc();
        final newClass = ClassroomModel(
          id: newDocRef.id,
          name: c.name,
          code: c.code,
          image: c.image, // Pakai gambar yang sama
          runningYear: targetYear, // Ganti dengan tahun ajaran tujuan
          status: 'active',
          note: 'Diduplikasi dari tahun ajaran ${c.runningYear}',
          searchIndex: c.searchIndex,
          departmentId: c.departmentId,
          facultyId: c.facultyId,
          trackMajorId: c.trackMajorId,
          sectionId: c.sectionId,
          studyYearId: c.studyYearId,
        );

        batch.set(newDocRef, newClass.toFirestore(exceptNull: true));
        successCount++;
      }

      if (successCount > 0) {
        await batch.commit();
      }

      selectedClassrooms.clear();

      if (context.mounted) {
        if (skippedCount > 0 && successCount > 0) {
          AppSnackbar.warning(context, '$successCount berhasil diduplikasi. $skippedCount dilewati karena nama kelas sudah ada di target.');
        } else if (successCount > 0) {
          AppSnackbar.success(context, 'Berhasil menduplikasi $successCount kelas ke tahun ajaran $targetYear!');
        } else {
          AppSnackbar.warning(context, 'Tidak ada yang diduplikasi (semua kelas sudah ada di target).');
        }
      }
    } catch (e) {
      debugPrint('Error duplicating classrooms: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_duplicate_class"));
    } finally {
      isDuplicating.value = false;
    }
  }

  Future<bool> deleteData({required ClassroomModel data, required BuildContext context}) async {
    QuerySnapshot admissionSnapshot = await dbRefs.studentAdmissionRef.where('classroom_id', isEqualTo: data.id).get();
    QuerySnapshot teachingAssignmentSnapshot = await dbRefs.teachingAssignmentRef.where('classroom_id', isEqualTo: data.id).get();

    if (admissionSnapshot.size > 0 || teachingAssignmentSnapshot.size > 0) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('classroom_has_teaching_assignment').toSentenceCase());
      return false;
    }

    try {
      await dbRefs.classroomRef.doc(data.id).delete();
      if ((data.image ?? '') != '') {
        await FirebaseStorage.instance.refFromURL(data.image!).delete();
      }
      return true;
    } catch (e) {
      debugPrint('Error deleting classroom: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('error_deleting_classroom').toSentenceCase());
      return false;
    }
  }
}
