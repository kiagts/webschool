import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_pkg;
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

  final dbRefs = Get.find<FirestoreReferences>();
  final displayItems = RxList<StudentAdmissionModel>([]);

  // Filters
  final selectedClassroom = Rxn<ClassroomModel>();
  final runningYears = RxList<String>([]);
  final selectedRunningYear = Rxn<String>();
  final selectedAdmissionStatus = Rxn<String>();
  final searchQuery = ''.obs;

  // Statistics
  final totalAdmissions = RxInt(0);

  // Pagination Database-Level
  DocumentSnapshot? _lastDocument;
  int pageSize = 25;
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);

  // State
  final firstLoading = RxBool(true);
  final isLoading = RxBool(false);
  final exporting = RxBool(false);

  // Bulk Actions
  final selectedAdmissions = <String>[].obs;
  final isBulkDeleting = false.obs;
  final isSyncing = false.obs;

  InstitutionSettingController setting = Get.find();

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

  Future<void> fetchFilteredStatistics() async {
    try {
      Query query = dbRefs.studentAdmissionRef;
      if (selectedRunningYear.value != null) query = query.where('running_year', isEqualTo: selectedRunningYear.value);
      if (selectedClassroom.value?.id != null) query = query.where('classroom_id', isEqualTo: selectedClassroom.value?.id);
      if (selectedAdmissionStatus.value != null) query = query.where('admission_status', isEqualTo: selectedAdmissionStatus.value);
      if (searchQuery.value.trim().isNotEmpty) query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());

      final countSnap = await query.count().get();
      totalAdmissions.value = countSnap.count ?? 0;
    } catch (e) {
      debugPrint('Error fetching stats: $e');
    }
  }

  Future<void> getData({bool isLoadMore = false}) async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      if (!isLoadMore) {
        displayItems.clear();
        _lastDocument = null;
        currentPage.value = 1;
      }

      Query query = dbRefs.studentAdmissionRef;

      if (selectedRunningYear.value != null) query = query.where('running_year', isEqualTo: selectedRunningYear.value);
      if (selectedClassroom.value?.id != null) query = query.where('classroom_id', isEqualTo: selectedClassroom.value?.id);
      if (selectedAdmissionStatus.value != null) query = query.where('admission_status', isEqualTo: selectedAdmissionStatus.value);
      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      } else {
        query = query.orderBy('name');
      }

      query = query.limit(pageSize);

      if (isLoadMore && _lastDocument != null) query = query.startAfterDocument(_lastDocument!);

      QuerySnapshot querySnapshot = await query.get();

      if (querySnapshot.docs.isNotEmpty) {
        _lastDocument = querySnapshot.docs.last;
        hasMorePages.value = querySnapshot.docs.length == pageSize;

        List<StudentAdmissionModel> fetchedItems = querySnapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

        bool needsMigration = fetchedItems.any((item) => item.name == null || item.className == null || item.searchIndex == null || item.searchIndex!.isEmpty);
        if (needsMigration) {
          await _runDenormalizationBatch(fetchedItems);
        }

        displayItems.addAll(fetchedItems);
      } else {
        hasMorePages.value = false;
      }
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  Future<void> syncDisplayedRecords() async {
    if (displayItems.isEmpty || isSyncing.value) return;

    isSyncing.value = true;
    try {
      // Pass the current display items and force sync to true
      await _runDenormalizationBatch(displayItems.toList(), forceSync: true);

      if (context.mounted) {
        AppSnackbar.success(context, 'Student records synchronized successfully.');
      }
      // Refresh to reflect changes in UI
      await refreshData(reset: false);
    } catch (e) {
      debugPrint('Sync Error: $e');
      if (context.mounted) {
        AppSnackbar.error(context, 'Failed to synchronize data: $e');
      }
    } finally {
      isSyncing.value = false;
    }
  }

  // UPDATED: Modified to accept forceSync and handle studentImage
  Future<void> _runDenormalizationBatch(List<StudentAdmissionModel> currentList, {bool forceSync = false}) async {
    final studentIds = currentList.map((p) => p.userId ?? '').where((id) => id.isNotEmpty).toSet().toList();
    final classIds = currentList.map((p) => p.classroomId ?? '').where((id) => id.isNotEmpty).toSet().toList();

    List<UserModel> fetchedStudents = studentIds.isNotEmpty ? await UserService.getUserByListId(studentIds) : [];
    // CHANGED: Map to the full UserModel instead of just the String name
    Map<String, UserModel> studentMap = {for (var s in fetchedStudents) s.id!: s};

    List<ClassroomModel> fetchedClasses = classIds.isNotEmpty ? await AcademyService.getClassroomByListId(classIds) : [];
    Map<String, String> classMap = {for (var c in fetchedClasses) c.id!: c.name ?? 'Unknown Class'};

    var batch = FirebaseFirestore.instance.batch();
    int count = 0;

    for (int i = 0; i < currentList.length; i++) {
      var p = currentList[i];
      bool changed = forceSync; // If triggered manually, evaluate updates

      UserModel? user = studentMap[p.userId];
      String newName = user?.name ?? p.name ?? 'Unknown Student';
      String? newImage = user?.image; // Grab the fresh image from the user profile
      String newClass = classMap[p.classroomId] ?? p.className ?? 'Unknown Class';

      // Check if any denormalized field needs updating
      if (p.name != newName || p.className != newClass || p.studentImage != newImage) {
        changed = true;
      }

      // Check for automatic migration requirements
      if (p.name == null || p.className == null) changed = true;

      List<String> newIndex = _generateSearchIndex('$newName $newClass ${p.runningYear} ${p.admissionStatus}');
      if (p.searchIndex == null || p.searchIndex!.isEmpty || forceSync) changed = true;

      if (changed) {
        currentList[i] = p.copyWith(name: newName, className: newClass, studentImage: newImage, searchIndex: newIndex);

        batch.update(dbRefs.studentAdmissionRef.doc(p.id), {
          'name': newName,
          'className': newClass,
          'student_image': newImage,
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

  Future<void> refreshData({bool reset = false}) async {
    firstLoading.value = true;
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

  Future<bool> deleteData({required StudentAdmissionModel data, required BuildContext context}) async {
    try {
      await dbRefs.studentAdmissionRef.doc(data.id).delete();
      displayItems.removeWhere((item) => item.id == data.id);
      totalAdmissions.value--;
      return true;
    } catch (e) {
      debugPrint('Error deleting student admission: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('error_deleting_student').toSentenceCase());
      return false;
    }
  }

  Future<void> terminateStudent(String admissionId, BuildContext context) async {
    try {
      isLoading.value = true;
      await dbRefs.studentAdmissionRef.doc(admissionId).update({'admission_status': 'terminated'});
      await refreshData();
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('student_terminated_successfully').toSentenceCase());
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, '$e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> activateStudent(String admissionId, BuildContext context) async {
    try {
      isLoading.value = true;
      await dbRefs.studentAdmissionRef.doc(admissionId).update({'admission_status': 'active'});
      await refreshData();
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('student_activated_successfully').toSentenceCase());
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, '$e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> exportToExcel(BuildContext context) async {
    if (exporting.value) return;
    exporting.value = true;

    try {
      Query query = dbRefs.studentAdmissionRef.orderBy('name');
      if (selectedRunningYear.value != null) query = query.where('running_year', isEqualTo: selectedRunningYear.value);
      if (selectedClassroom.value?.id != null) query = query.where('classroom_id', isEqualTo: selectedClassroom.value?.id);
      if (selectedAdmissionStatus.value != null) query = query.where('admission_status', isEqualTo: selectedAdmissionStatus.value);
      if (searchQuery.value.trim().isNotEmpty) query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());

      QuerySnapshot querySnapshot = await query.get();
      List<StudentAdmissionModel> tempAdmissions = querySnapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

      var excel = excel_pkg.Excel.createExcel();
      excel_pkg.Sheet sheet = excel[excel.getDefaultSheet()!];

      List<String> headers = [
        AppHelper.translate('student_name'),
        AppHelper.translate('classroom'),
        AppHelper.translate('running_year'),
        AppHelper.translate('admission_status'),
      ];
      for (var i = 0; i < headers.length; i++) {
        var cell = sheet.cell(excel_pkg.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.cellStyle = excel_pkg.CellStyle(backgroundColorHex: excel_pkg.ExcelColor.fromHexString('#D2D2D2'), fontSize: 10, bold: true);
        cell.value = excel_pkg.TextCellValue(headers[i]);
      }

      int rowIndex = 1;
      for (var item in tempAdmissions) {
        List<String> rowData = [
          item.name ?? 'Unknown Student',
          item.className ?? 'Unknown Class',
          item.runningYear ?? '',
          AppHelper.translate(item.admissionStatus ?? ''),
        ];
        sheet.appendRow(rowData.map((data) => excel_pkg.TextCellValue(data)).toList());
        for (var i = 0; i < rowData.length; i++) {
          sheet.cell(excel_pkg.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: rowIndex)).cellStyle = excel_pkg.CellStyle(fontSize: 10);
        }
        rowIndex++;
      }

      for (var i = 0; i < headers.length; i++) sheet.setColumnAutoFit(i);

      String fileName = 'Student_Admissions_${DateTime.now().millisecondsSinceEpoch}';
      var fileBytes = excel.encode();

      if (fileBytes == null) {
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate('excel_encoding_failed').toSentenceCase());
        return;
      }

      Uint8List uint8list = Uint8List.fromList(fileBytes);
      if (kIsWeb) {
        await FileSaver.instance.saveFile(name: fileName, bytes: uint8list, fileExtension: 'csv', mimeType: MimeType.microsoftExcel);
      } else {
        await FileSaver.instance.saveAs(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
      }

      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('exported_excel').toSentenceCase());
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, '$e');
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
      selectedAdmissions.assignAll(displayItems.map((e) => e.id!).toList());
    } else {
      selectedAdmissions.clear();
    }
  }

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
        AppSnackbar.success(context, AppHelper.translate('admissions_deleted_successfully', args: [selectedAdmissions.length.toString()]).toSentenceCase());
      }
      selectedAdmissions.clear();
      await refreshData();
    } catch (e) {
      debugPrint('Bulk delete error: $e');
      if (context.mounted) AppSnackbar.error(context, '$e');
    } finally {
      isBulkDeleting.value = false;
    }
  }
}
