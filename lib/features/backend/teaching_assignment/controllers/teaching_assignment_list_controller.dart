import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class TeachingAssignmentListController extends GetxController {
  final BuildContext context;
  TeachingAssignmentListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();

  // Flat List Item
  final items = RxList<TeachingAssignmentModel>([]);

  // Filter Selections
  final selectedClassroom = Rxn<ClassroomModel>();
  final selectedTeacher = Rxn<UserModel>();
  final selectedSubject = Rxn<SubjectModel>();
  final searchQuery = ''.obs;

  // State & Pagination Database-Level
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  DocumentSnapshot? _lastDocument;
  int pageSize = 20;
  final hasMorePages = RxBool(false);
  final currentPage = 1.obs;

  // Dynamic Statistics (Cukup Total Row)
  final totalAssignments = RxInt(0);

  Rxn<UserModel> user = Get.find<UserController>().userData;
  final InstitutionSettingController setting = Get.find();

  @override
  void onInit() {
    super.onInit();
    searchQuery.listen((_) {
      refreshData();
    });
    // Langsung muat data dan statistik saat pertama kali
    refreshData();
  }

  // --- BACKGROUND STATISTIC CALCULATOR (Cepat & Murah) ---
  Future<void> fetchFilteredStatistics() async {
    try {
      Query query = dbRefs.teachingAssignmentRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear);

      if (selectedTeacher.value?.id != null) {
        query = query.where('teacher_id', isEqualTo: selectedTeacher.value?.id);
      }
      if (selectedClassroom.value?.id != null) {
        query = query.where('classroom_id', isEqualTo: selectedClassroom.value?.id);
      }
      if (selectedSubject.value?.id != null) {
        query = query.where('subject_id', isEqualTo: selectedSubject.value?.id);
      }
      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      }

      // Hanya menghitung jumlah dokumen tanpa mengambil isinya
      final countSnap = await query.count().get();
      totalAssignments.value = countSnap.count ?? 0;
    } catch (e) {
      debugPrint('Error fetching filtered stats: $e');
    }
  }

  // --- SERVER-SIDE INFINITE PAGINATION FOR UI ---
  Future<void> getData({bool isLoadMore = false}) async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      if (!isLoadMore) {
        items.clear();
        _lastDocument = null;
        currentPage.value = 1;
      }

      Query query = dbRefs.teachingAssignmentRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear);

      if (selectedTeacher.value?.id != null) {
        query = query.where('teacher_id', isEqualTo: selectedTeacher.value?.id);
      }
      if (selectedClassroom.value?.id != null) {
        query = query.where('classroom_id', isEqualTo: selectedClassroom.value?.id);
      }
      if (selectedSubject.value?.id != null) {
        query = query.where('subject_id', isEqualTo: selectedSubject.value?.id);
      }

      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      } else {
        query = query.orderBy('name'); // name diset ke nama guru saat denormalisasi
      }

      query = query.limit(pageSize);

      if (isLoadMore && _lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }

      QuerySnapshot querySnapshot = await query.get();

      if (querySnapshot.docs.isNotEmpty) {
        _lastDocument = querySnapshot.docs.last;
        hasMorePages.value = querySnapshot.docs.length == pageSize;

        List<TeachingAssignmentModel> fetchedItems = querySnapshot.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc)).toList();

        // Self-healing check
        bool needsMigration = fetchedItems.any((item) => item.teacherName == null || item.subjectName == null || item.className == null || item.searchIndex == null || item.searchIndex!.isEmpty);
        if (needsMigration) {
          await _runDenormalizationBatch(fetchedItems);
        }

        items.addAll(fetchedItems); // APPEND DATA MURNI
      } else {
        hasMorePages.value = false;
      }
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

  Future<void> _runDenormalizationBatch(List<TeachingAssignmentModel> currentList) async {
    final teacherIdsToFetch = currentList.where((p) => p.teacherName == null).map((p) => p.teacherId ?? '').where((id) => id.isNotEmpty).toSet().toList();
    final subjectIdsToFetch = currentList.where((p) => p.subjectName == null).map((p) => p.subjectId ?? '').where((id) => id.isNotEmpty).toSet().toList();
    final classIdsToFetch = currentList.where((p) => p.className == null).map((p) => p.classroomId ?? '').where((id) => id.isNotEmpty).toSet().toList();

    List<UserModel> fetchedTeachers = teacherIdsToFetch.isNotEmpty ? await UserService.getUserByListId(teacherIdsToFetch) : [];
    Map<String, String> teacherMap = {for (var t in fetchedTeachers) t.id!: t.name ?? 'Unknown Teacher'};

    List<SubjectModel> fetchedSubjects = subjectIdsToFetch.isNotEmpty ? await AcademyService.getSubjectByListId(subjectIdsToFetch) : [];
    Map<String, String> subjectMap = {for (var s in fetchedSubjects) s.id!: s.name ?? 'Unknown Subject'};

    List<ClassroomModel> fetchedClasses = classIdsToFetch.isNotEmpty ? await AcademyService.getClassroomByListId(classIdsToFetch) : [];
    Map<String, String> classMap = {for (var c in fetchedClasses) c.id!: c.name ?? 'Unknown Class'};

    var batch = FirebaseFirestore.instance.batch();
    int count = 0;

    for (int i = 0; i < currentList.length; i++) {
      var p = currentList[i];
      bool changed = false;

      String newTeacher = p.teacherName ?? teacherMap[p.teacherId] ?? 'Unknown Teacher';
      String newSubject = p.subjectName ?? subjectMap[p.subjectId] ?? 'Unknown Subject';
      String newClass = p.className ?? classMap[p.classroomId] ?? 'Unknown Class';

      if (p.teacherName == null || p.subjectName == null || p.className == null) changed = true;

      List<String> newIndex = _generateSearchIndex('$newTeacher $newSubject $newClass');
      if (p.searchIndex == null || p.searchIndex!.isEmpty) changed = true;

      if (changed) {
        currentList[i] = p.copyWith(
          teacherName: newTeacher,
          subjectName: newSubject,
          className: newClass,
          name: newTeacher,
          searchIndex: newIndex,
        );

        batch.update(dbRefs.teachingAssignmentRef.doc(p.id), {
          'teacherName': newTeacher,
          'subjectName': newSubject,
          'className': newClass,
          'name': newTeacher,
          'search_index': newIndex,
        });
        count++;
      }

      if (count >= 400) {
        await batch.commit();
        batch = FirebaseFirestore.instance.batch();
        count = 0;
      }
    }
    if (count > 0) await batch.commit();
  }

  List<String> _generateSearchIndex(String text) {
    final Set<String> index = {};
    final words = text.toLowerCase().split(RegExp(r'\s+'));
    for (var word in words) {
      word = word.replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (word.isEmpty) continue;
      index.add(word);
      if (word.length >= 3) {
        for (int i = 3; i <= word.length; i++) {
          index.add(word.substring(0, i));
        }
      }
    }
    return index.toList();
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    fetchFilteredStatistics();
    await getData(isLoadMore: false);
  }

  void loadMore() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      getData(isLoadMore: true);
    }
  }

  Future<bool> deleteData({required TeachingAssignmentModel data, required BuildContext context}) async {
    try {
      await dbRefs.teachingAssignmentRef.doc(data.id).delete();
      items.removeWhere((item) => item.id == data.id); // Update UI
      totalAssignments.value--; // Update Statistik
      return true;
    } catch (e) {
      debugPrint('Error deleting teaching assignment: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_teaching_assignment').toSentenceCase());
      }
      return false;
    }
  }
}
