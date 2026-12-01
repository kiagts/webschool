import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class SubjectListController extends GetxController {
  final BuildContext context;
  final String? classroomId;
  SubjectListController({required this.context, this.classroomId});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<SubjectModel>([]);
  final displayItems = RxList<SubjectModel>([]);
  final documents = RxList<DocumentSnapshot>([]);

  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final isDuplicating = RxBool(false);

  final searchText = TextEditingController();
  Rxn<UserModel> user = Get.find<UserController>().userData;

  // Fitur Filter Tahun Ajaran
  final runningYears = RxList<String>([]);
  final selectedRunningYear = Rx<String?>(null);

  // Fitur Checkbox & Mass Action
  final selectedSubjects = <String>[].obs;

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

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    runningYears.clear();
    for (int i = -2; i <= 3; i++) {
      final year = currentYear + i;
      runningYears.add('$year-${year + 1}');
    }
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.subjectRef.where('running_year', isEqualTo: selectedRunningYear.value).orderBy('name');
      if (classroomId != null && classroomId!.isNotEmpty) {
        query = query.where('classroomId', isEqualTo: classroomId);
      }

      QuerySnapshot querySnapshot = await query.get();
      items.assignAll(querySnapshot.docs.map((doc) => SubjectModel.fromFirestore(doc)).toList());
      documents.assignAll(querySnapshot.docs);

      updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  void updateDisplayItems() {
    final searchQuery = searchText.text.toLowerCase().trim();
    List<SubjectModel> tempItems;

    if (searchQuery.isEmpty) {
      tempItems = List.from(items);
    } else {
      tempItems = items.where((subject) => (subject.name ?? '').toLowerCase().contains(searchQuery)).toList();
    }

    tempItems.sort((a, b) {
      final codeA = (a.code ?? '').toLowerCase();
      final codeB = (b.code ?? '').toLowerCase();
      return codeA.compareTo(codeB);
    });

    displayItems.assignAll(tempItems);
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    isLoading.value = false;
    documents.clear();
    searchText.clear();
    selectedSubjects.clear();
    await getData();
  }

  // --- SELECTION LOGIC ---
  void toggleSelection(String id) {
    if (selectedSubjects.contains(id)) {
      selectedSubjects.remove(id);
    } else {
      selectedSubjects.add(id);
    }
  }

  void toggleSelectAll(bool selectAll) {
    if (selectAll) {
      selectedSubjects.assignAll(displayItems.map((e) => e.id!).toList());
    } else {
      selectedSubjects.clear();
    }
  }

  // --- DUPLICATE LOGIC ---
  Future<void> duplicateToYear(String targetYear) async {
    if (selectedSubjects.isEmpty) return;
    if (targetYear == selectedRunningYear.value) {
      AppSnackbar.warning(context, 'Tahun ajaran tujuan tidak boleh sama dengan tahun ajaran asal.');
      return;
    }

    isDuplicating.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      int successCount = 0;
      int skippedCount = 0;

      // Ambil kode mata pelajaran yang sudah ada di tahun target untuk mencegah kode ganda
      final targetSnap = await dbRefs.subjectRef.where('running_year', isEqualTo: targetYear).get();
      final existingCodes = targetSnap.docs.map((d) => (d.data() as Map<String, dynamic>)['code']?.toString().toLowerCase()).toSet();

      final subjectsToDuplicate = displayItems.where((s) => selectedSubjects.contains(s.id)).toList();

      for (var s in subjectsToDuplicate) {
        if (existingCodes.contains((s.code ?? '').toLowerCase())) {
          skippedCount++;
          continue; // Skip jika kode mapel sudah ada di tahun target
        }

        final newDocRef = dbRefs.subjectRef.doc();

        // MENGGUNAKAN SUBJECT MODEL AGAR LEBIH AMAN (TYPE-SAFE)
        final newSubject = SubjectModel(
          id: newDocRef.id, // ID Baru
          name: s.name,
          code: s.code,
          image: s.image,
          runningYear: targetYear, // Tahun Ajaran Baru (Target)
          status: s.status,
          note: s.note,
          searchIndex: s.searchIndex,
        );

        // Convert kembali ke JSON hanya saat akan disimpan ke Firestore
        batch.set(newDocRef, newSubject.toFirestore(exceptNull: true));
        successCount++;
      }

      if (successCount > 0) {
        await batch.commit();
      }

      selectedSubjects.clear();

      if (context.mounted) {
        if (skippedCount > 0 && successCount > 0) {
          AppSnackbar.warning(context, '$successCount berhasil diduplikasi. $skippedCount dilewati karena kode subject sudah ada.');
        } else if (successCount > 0) {
          AppSnackbar.success(context, 'Berhasil menduplikasi $successCount mata pelajaran ke tahun ajaran $targetYear!');
        } else {
          AppSnackbar.warning(context, 'Tidak ada yang diduplikasi (semua subject sudah ada di target).');
        }
      }
    } catch (e) {
      debugPrint('Error duplicating subjects: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_duplicate_subject"));
    } finally {
      isDuplicating.value = false;
    }
  }

  Future<bool> deleteData({required SubjectModel data, required BuildContext context}) async {
    try {
      QuerySnapshot teachingAssignmentSnapshot = await dbRefs.teachingAssignmentRef.where('subjectId', isEqualTo: data.id).get();

      if (teachingAssignmentSnapshot.size > 0) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('subject_has_teaching_assignment_active').toSentenceCase());
        }
        return false;
      }

      await dbRefs.subjectRef.doc(data.id).delete();
      if ((data.image ?? '') != '') {
        await FirebaseStorage.instance.refFromURL(data.image!).delete();
      }
      return true;
    } catch (e) {
      debugPrint('Error deleting subject: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_subject').toSentenceCase());
      }
      return false;
    }
  }
}
