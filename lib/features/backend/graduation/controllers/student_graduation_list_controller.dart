import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class GraduationListController extends GetxController {
  final BuildContext context;
  GraduationListController({required this.context});

  final InstitutionSettingController setting = Get.find();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  final displayItems = RxList<StudentAdmissionModel>([]);
  final selectedStudents = <String>[].obs;

  // Tab State ('active' atau 'graduated')
  final currentTab = 'active'.obs;

  // Filters
  final runningYears = <String>[].obs;
  final selectedRunningYear = Rxn<String>();
  final selectedClassroom = Rxn<ClassroomModel>();
  final searchQuery = ''.obs;

  // Statistics
  final totalStudents = RxInt(0);

  // Pagination & State
  int pageSize = 50;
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
      refreshData(reset: false);
    });

    refreshData(reset: false);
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

  void switchTab(String tab) {
    if (currentTab.value != tab) {
      currentTab.value = tab;
      refreshData(reset: true);
    }
  }

  // --- BACKGROUND STATISTIC CALCULATOR ---
  Future<void> fetchFilteredStatistics() async {
    try {
      Query query = dbRefs.studentAdmissionRef.where('admission_status', isEqualTo: currentTab.value);

      if (selectedRunningYear.value != null) {
        query = query.where('running_year', isEqualTo: selectedRunningYear.value);
      }
      if (selectedClassroom.value != null) {
        query = query.where('classroom_id', isEqualTo: selectedClassroom.value!.id);
      }
      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      }

      final countSnap = await query.count().get();
      totalStudents.value = countSnap.count ?? 0;
    } catch (e) {
      debugPrint('Error fetching stats: $e');
    }
  }

  // --- SERVER-SIDE INFINITE PAGINATION ---
  Future<void> getData({bool isLoadMore = false}) async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      if (!isLoadMore) {
        displayItems.clear();
        _lastDocument = null;
        currentPage.value = 1;
      }

      Query query = dbRefs.studentAdmissionRef.where('admission_status', isEqualTo: currentTab.value);

      if (selectedRunningYear.value != null) {
        query = query.where('running_year', isEqualTo: selectedRunningYear.value);
      }
      if (selectedClassroom.value != null) {
        query = query.where('classroom_id', isEqualTo: selectedClassroom.value!.id);
      }
      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      } else {
        query = query.orderBy('name');
      }

      query = query.limit(pageSize);

      if (isLoadMore && _lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }

      QuerySnapshot snapshot = await query.get();

      if (snapshot.docs.isNotEmpty) {
        _lastDocument = snapshot.docs.last;
        hasMorePages.value = snapshot.docs.length == pageSize;

        List<StudentAdmissionModel> fetchedItems = snapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

        // Check for Self-Healing
        bool needsMigration = fetchedItems.any((item) => item.name == null || item.className == null || item.searchIndex == null || item.searchIndex!.isEmpty);
        if (needsMigration) {
          await _runDenormalizationBatch(fetchedItems);
        }

        displayItems.addAll(fetchedItems); // APPEND DATA
      } else {
        hasMorePages.value = false;
      }
    } catch (e) {
      debugPrint('Error fetching students: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  // --- BATCH PROCESS: SELF-HEALING DENORMALIZATION ---
  Future<void> _runDenormalizationBatch(List<StudentAdmissionModel> currentList) async {
    final studentIds = currentList.where((p) => p.name == null).map((p) => p.userId ?? '').where((id) => id.isNotEmpty).toSet().toList();
    final classIds = currentList.where((p) => p.className == null).map((p) => p.classroomId ?? '').where((id) => id.isNotEmpty).toSet().toList();

    List<UserModel> fetchedStudents = studentIds.isNotEmpty ? await UserService.getUserByListId(studentIds) : [];
    Map<String, String> studentMap = {for (var s in fetchedStudents) s.id!: s.name ?? 'Unknown Student'};

    List<ClassroomModel> fetchedClasses = classIds.isNotEmpty ? await AcademyService.getClassroomByListId(classIds) : [];
    Map<String, String> classMap = {for (var c in fetchedClasses) c.id!: c.name ?? 'Unknown Class'};

    var batch = FirebaseFirestore.instance.batch();
    int count = 0;

    for (int i = 0; i < currentList.length; i++) {
      var p = currentList[i];
      bool changed = false;

      String newName = p.name ?? studentMap[p.userId] ?? 'Unknown Student';
      String newClass = p.className ?? classMap[p.classroomId] ?? 'Unknown Class';

      if (p.name == null || p.className == null) changed = true;

      List<String> newIndex = _generateSearchIndex('$newName $newClass ${p.runningYear} ${p.admissionStatus}');
      if (p.searchIndex == null || p.searchIndex!.isEmpty) changed = true;

      if (changed) {
        currentList[i] = p.copyWith(name: newName, className: newClass, searchIndex: newIndex);
        batch.update(dbRefs.studentAdmissionRef.doc(p.id), {
          'name': newName,
          'className': newClass,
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
          AppHelper.translate('students_graduated_successfully', args: [selectedStudents.length.toString()]).toSentenceCase(),
        );
      }

      selectedStudents.clear();
      isLoading.value = false;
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

  // Revert Alumni kembali menjadi Active
  Future<void> revertToActive(String studentId, BuildContext context) async {
    try {
      isLoading.value = true;
      final ref = dbRefs.studentAdmissionRef.doc(studentId);
      await ref.update({
        'admission_status': 'active',
        'graduation_date': FieldValue.delete(), // Hapus field graduation_date
      });

      if (context.mounted) {
        AppSnackbar.success(context, "Student reverted to active status successfully.");
      }
      await refreshData();
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, '$e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshData({bool reset = false}) async {
    firstLoading.value = true;
    selectedStudents.clear();
    if (reset) searchQuery.value = '';
    fetchFilteredStatistics();
    await getData(isLoadMore: false);
  }

  void loadMore() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      getData(isLoadMore: true);
    }
  }
}
