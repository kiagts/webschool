import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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

class StudentAdmissionListController extends GetxController {
  final BuildContext context;
  StudentAdmissionListController({required this.context});

  final selectedClassroom = Rxn<ClassroomModel>();
  final dbRefs = Get.find<FirestoreReferences>();
  final runningYears = RxList<String>([]);
  final selectedRunningYear = Rxn<String>();
  final selectedAdmissionStatus = Rxn<String>();
  final searchQuery = ''.obs; // Reactive variable for search query
  String _lastSearchQuery = ''; // Track last search query to detect changes

  final displayItems = RxList<StudentAdmissionModel>([]);
  final classrooms = RxList<ClassroomModel>([]);
  final students = RxList<UserModel>([]);
  DocumentSnapshot? _lastDocument; // For server-side pagination

  // Statistics
  final totalStudentsInClassroom = RxInt(0);
  final activeStudents = RxInt(0);
  final terminatedStudents = RxInt(0);
  final graduatedStudents = RxInt(0);

  int pageSize = 20; // Match QuestionListController
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  final firstLoading = RxBool(true);
  final isLoading = RxBool(false);
  final exporting = RxBool(false);

  final selectedAdmissions = <String>[].obs; // <-- NEW
  final isBulkDeleting = false.obs; // <-- NEW

  InstitutionSettingController setting = Get.find();

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    selectedRunningYear.value = setting.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
    // Listen for search query changes to reset pagination
    searchQuery.listen((query) {
      if (query != _lastSearchQuery) {
        _lastSearchQuery = query;
        currentPage.value = 1;
        _lastDocument = null;
        displayItems.clear();
        firstLoading.value = true;
        getData();
      }
    });
    getData();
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

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.studentAdmissionRef.orderBy('user_id');
      if (selectedRunningYear.value != null) {
        query = query.where('running_year', isEqualTo: selectedRunningYear.value);
      }
      if (selectedClassroom.value?.id != null) {
        query = query.where('classroom_id', isEqualTo: selectedClassroom.value?.id);
      }
      if (selectedAdmissionStatus.value != null) {
        query = query.where('admission_status', isEqualTo: selectedAdmissionStatus.value);
      }
      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      }

      // Apply server-side pagination
      query = query.limit(pageSize);
      if (_lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }

      // Fetch statistics
      await _fetchStatistics();

      // Fetch paginated data
      QuerySnapshot querySnapshot = await query.get();
      debugPrint('Fetched ${querySnapshot.docs.length} student admissions');

      List<StudentAdmissionModel> newItems = querySnapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();
      _lastDocument = querySnapshot.docs.isNotEmpty ? querySnapshot.docs.last : null;
      hasMorePages.value = querySnapshot.docs.length == pageSize;

      // Fetch related data for current page
      List<String> studentIds = newItems.map((item) => item.userId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();
      List<String> classroomIds = newItems.map((item) => item.classroomId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();

      List<UserModel> newStudents = [];
      List<ClassroomModel> newClassrooms = [];
      if (studentIds.isNotEmpty) {
        final existingStudentIds = students.map((student) => student.id).toSet();
        final newStudentIds = studentIds.where((id) => !existingStudentIds.contains(id)).toList();
        if (newStudentIds.isNotEmpty) {
          newStudents = await UserService.getUserByListId(newStudentIds);
          students.addAll(newStudents);
        }
      }

      // Check and update name and searchIndex
      await _updateNamesAndSearchIndex(newItems, newStudents);
      // Update display items (replace for numbered pagination)
      displayItems.assignAll(newItems);

      firstLoading.value = false;
      isLoading.value = false;

      if (classroomIds.isNotEmpty) {
        final existingClassroomIds = classrooms.map((classroom) => classroom.id).toSet();
        final newClassroomIds = classroomIds.where((id) => !existingClassroomIds.contains(id)).toList();
        if (newClassroomIds.isNotEmpty) {
          newClassrooms = await AcademyService.getClassroomByListId(newClassroomIds);
          classrooms.addAll(newClassrooms);
        }
      }
    } catch (e) {
      debugPrint('Error fetching data: $e');
      firstLoading.value = false;
      isLoading.value = false;
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
      }
    }
  }

  Future<void> _updateNamesAndSearchIndex(List<StudentAdmissionModel> items, List<UserModel> newStudents) async {
    WriteBatch batch = FirebaseFirestore.instance.batch();
    bool hasUpdates = false;

    for (var item in items) {
      final student = newStudents.firstWhereOrNull((s) => s.id == item.userId) ?? students.firstWhereOrNull((s) => s.id == item.userId);
      if (student != null && (item.name != student.name || item.searchIndex == null || item.searchIndex!.isEmpty)) {
        final updatedAdmission = item.copyWith(
          name: student.name,
          searchIndex: AppHelper.searchIndexGenerator(student.name ?? ''),
        );
        batch.update(dbRefs.studentAdmissionRef.doc(item.id), updatedAdmission.toFirestore(exceptNull: true));
        hasUpdates = true;
      }
    }

    if (hasUpdates) {
      try {
        await batch.commit();
        debugPrint('Batch updated names and searchIndex for student admissions');
      } catch (e) {
        debugPrint('Error during batch update: $e');
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('error_updating_names').toSentenceCase());
        }
      }
    }
  }

  Future<void> _fetchStatistics() async {
    Query baseQuery = dbRefs.studentAdmissionRef;
    if (selectedRunningYear.value != null) {
      baseQuery = baseQuery.where('running_year', isEqualTo: selectedRunningYear.value);
    }
    if (selectedClassroom.value?.id != null) {
      baseQuery = baseQuery.where('classroom_id', isEqualTo: selectedClassroom.value?.id);
    }
    if (selectedAdmissionStatus.value != null) {
      baseQuery = baseQuery.where('admission_status', isEqualTo: selectedAdmissionStatus.value);
    }
    if (searchQuery.value.trim().isNotEmpty) {
      baseQuery = baseQuery.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
    }

    QuerySnapshot totalSnapshot = await baseQuery.get();
    totalStudentsInClassroom.value = totalSnapshot.size;

    debugPrint('Stats: Total=${totalStudentsInClassroom.value}, Active=${activeStudents.value}, Terminated=${terminatedStudents.value}, Graduated=${graduatedStudents.value}');
  }

  Future<void> refreshData({bool reset = false}) async {
    isLoading.value = false;
    firstLoading.value = true;
    currentPage.value = 1;
    _lastDocument = null;
    displayItems.clear();
    students.clear();
    classrooms.clear();
    if (reset) searchQuery.value = '';
    await getData();
  }

  void nextPage() {
    if (hasMorePages.value) {
      currentPage.value++;
      getData();
    }
  }

  void previousPage() {
    if (currentPage.value > 1) {
      currentPage.value--;
      _lastDocument = null; // Reset to fetch from start
      displayItems.clear();
      getData();
    }
  }

  Future<bool> deleteData({required StudentAdmissionModel data, required BuildContext context}) async {
    try {
      await dbRefs.studentAdmissionRef.doc(data.id).delete();
      return true;
    } catch (e) {
      debugPrint('Error deleting student admission: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_student').toSentenceCase());
      }
      return false;
    }
  }

  Future<void> terminateStudent(String admissionId, BuildContext context) async {
    try {
      isLoading.value = true;
      await dbRefs.studentAdmissionRef.doc(admissionId).update({'admission_status': 'terminated'});
      await refreshData();
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('student_terminated_successfully').toSentenceCase());
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, '$e');
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> activateStudent(String admissionId, BuildContext context) async {
    try {
      isLoading.value = true;
      await dbRefs.studentAdmissionRef.doc(admissionId).update({'admission_status': 'active'});
      await refreshData();
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('student_activated_successfully').toSentenceCase());
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, '$e');
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> exportToExcel(BuildContext context) async {
    if (exporting.value) return;
    exporting.value = true;

    try {
      // Build query with filters but without pagination
      Query query = dbRefs.studentAdmissionRef.orderBy('user_id');
      if (selectedRunningYear.value != null) {
        query = query.where('running_year', isEqualTo: selectedRunningYear.value);
      }
      if (selectedClassroom.value?.id != null) {
        query = query.where('classroom_id', isEqualTo: selectedClassroom.value?.id);
      }
      if (selectedAdmissionStatus.value != null) {
        query = query.where('admission_status', isEqualTo: selectedAdmissionStatus.value);
      }
      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      }

      // Fetch all filtered admissions
      QuerySnapshot querySnapshot = await query.get();
      List<StudentAdmissionModel> tempAdmissions = querySnapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();
      debugPrint('Fetched ${tempAdmissions.length} student admissions for export');

      // Fetch related classroom data
      List<String> classroomIds = tempAdmissions.map((item) => item.classroomId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();
      List<ClassroomModel> tempClassrooms = [];
      if (classroomIds.isNotEmpty) {
        tempClassrooms = await AcademyService.getClassroomByListId(classroomIds);
      }

      // Create Excel file
      var excel = Excel.createExcel();
      Sheet sheet = excel[excel.getDefaultSheet()!];

      List<String> headers = [
        AppHelper.translate('student_name'),
        AppHelper.translate('classroom'),
        AppHelper.translate('running_year'),
        AppHelper.translate('admission_status'),
      ];
      for (var i = 0; i < headers.length; i++) {
        var cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.cellStyle = CellStyle(
          backgroundColorHex: ExcelColor.fromHexString('#D2D2D2'),
          fontSize: 10,
          bold: true,
        );
        cell.value = TextCellValue(headers[i]);
      }

      int rowIndex = 1;
      for (var item in tempAdmissions) {
        ClassroomModel? classroom = tempClassrooms.firstWhereOrNull((c) => c.id == item.classroomId);
        List<String> rowData = [
          item.name ?? '',
          classroom?.name ?? '',
          item.runningYear ?? '',
          AppHelper.translate(item.admissionStatus ?? ''),
        ];
        sheet.appendRow(rowData.map((data) => TextCellValue(data)).toList());

        for (var i = 0; i < rowData.length; i++) {
          var cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: rowIndex));
          cell.cellStyle = CellStyle(fontSize: 10);
        }
        rowIndex++;
      }

      for (var i = 0; i < headers.length; i++) {
        sheet.setColumnAutoFit(i);
      }

      String fileNamePrefix = 'Student_Admissions';
      String fileName = '$fileNamePrefix${selectedClassroom.value?.name ?? ''}_${DateTime.now().millisecondsSinceEpoch}';
      var fileBytes = excel.encode();

      if (fileBytes == null) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('excel_encoding_failed').toSentenceCase());
        }
        return;
      }

      // Convert List<int> to Uint8List
      Uint8List uint8list = Uint8List.fromList(fileBytes);

      if (kIsWeb) {
        await FileSaver.instance.saveFile(
          name: 'student_admission',
          bytes: uint8list,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      } else {
        final saveAs = await FileSaver.instance.saveAs(
          name: 'student_admission',
          bytes: uint8list,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );

        if (saveAs == null) return;
      }

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('exported_excel').toSentenceCase());
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, '$e');
      }
    } finally {
      exporting.value = false;
    }
  }

  void toggleAdmissionSelection(String admissionId) {
    if (selectedAdmissions.contains(admissionId)) {
      selectedAdmissions.remove(admissionId);
    } else {
      selectedAdmissions.add(admissionId);
    }
  }

  void toggleSelectAll(bool selectAll) {
    if (selectAll) {
      selectedAdmissions.assignAll(
        displayItems.map((e) => e.id!).toList(),
      );
    } else {
      selectedAdmissions.clear();
    }
  }

  // ──────────────────────────────────────────────────────
  //  Bulk delete (already present – keep it)
  Future<void> bulkDeleteSelected(BuildContext context) async {
    if (selectedAdmissions.isEmpty || isBulkDeleting.value) return;

    isBulkDeleting.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();

      for (final id in selectedAdmissions) {
        batch.delete(dbRefs.studentAdmissionRef.doc(id));
      }

      await batch.commit();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('admissions_deleted_successfully', args: [selectedAdmissions.length.toString()]).toSentenceCase(),
        );
      }

      selectedAdmissions.clear();
      await refreshData();
    } catch (e) {
      debugPrint('Bulk delete error: $e');
      if (context.mounted) {
        AppSnackbar.error(context, '$e');
      }
    } finally {
      isBulkDeleting.value = false;
    }
  }
}
