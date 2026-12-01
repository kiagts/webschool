import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';
import 'package:skulhub/models/polling/polling_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class PollingManagementController extends GetxController {
  final BuildContext context;
  PollingManagementController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final selectedStatus = Rxn<String>();
  final searchQuery = ''.obs;
  String _lastSearchQuery = '';

  final displayItems = RxList<PollingModel>([]);
  DocumentSnapshot? _lastDocument;
  final totalPollings = RxInt(0);
  int pageSize = 20;
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  final firstLoading = RxBool(true);
  final isLoading = RxBool(false);
  final exporting = RxBool(false);

  @override
  void onInit() {
    super.onInit();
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

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.pollingRef.orderBy('created_at', descending: true);

      if (selectedStatus.value != null) {
        query = query.where('status', isEqualTo: selectedStatus.value);
      }

      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      }

      if (currentPage.value == 1) {
        QuerySnapshot totalSnapshot = await query.get();
        totalPollings.value = totalSnapshot.size;
      }

      query = query.limit(pageSize);
      if (_lastDocument != null && currentPage.value > 1) {
        query = query.startAfterDocument(_lastDocument!);
      }

      QuerySnapshot querySnapshot = await query.get();
      List<PollingModel> newItems = querySnapshot.docs.map((doc) => PollingModel.fromFirestore(doc)).toList();

      if (querySnapshot.docs.isNotEmpty) {
        _lastDocument = querySnapshot.docs.last;
        hasMorePages.value = querySnapshot.docs.length == pageSize;
      } else {
        if (currentPage.value == 1) _lastDocument = null;
        hasMorePages.value = false;
      }

      if (currentPage.value == 1) {
        displayItems.assignAll(newItems);
      } else {
        displayItems.addAll(newItems);
      }
    } catch (e) {
      debugPrint('Error fetching pollings: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_fetch_polling_data"));
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  // --- LOGIKA UPDATE STATUS DARI DIALOG ---
  Future<void> changeStatus(PollingModel polling, PollingStatus newStatus, DateTime? newCountedAt, BuildContext context) async {
    try {
      isLoading.value = true;
      Timestamp? countedAtTs;

      if (newStatus == PollingStatus.completed) {
        if (newCountedAt != null) {
          countedAtTs = Timestamp.fromDate(newCountedAt);
        } else {
          DateTime? netTime = await AppService.getInternetTime();
          countedAtTs = Timestamp.fromDate(netTime ?? DateTime.now());
        }
      }

      Map<String, dynamic> updates = {
        'status': PollingModel.pollingStatusString(newStatus),
      };

      // Jika bukan completed, hapus property counted_at dari database
      if (newStatus != PollingStatus.completed) {
        updates['counted_at'] = FieldValue.delete();
      } else {
        updates['counted_at'] = countedAtTs;
      }

      await dbRefs.pollingRef.doc(polling.id).update(updates);

      if (context.mounted) AppSnackbar.success(context, 'Status berhasil diperbarui');
      refreshData();
    } catch (e) {
      debugPrint('Error updating status: $e');
      if (context.mounted) AppSnackbar.error(context, 'Gagal memperbarui status');
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> deleteData({required PollingModel data, required BuildContext context}) async {
    try {
      await dbRefs.pollingRef.doc(data.id).delete();
      return true;
    } catch (e) {
      debugPrint('Error deleting polling: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_delete_data_id"));
      return false;
    }
  }

  Future<void> refreshData({bool reset = false}) async {
    firstLoading.value = true;
    isLoading.value = false;
    currentPage.value = 1;
    _lastDocument = null;
    displayItems.clear();
    if (reset) searchQuery.value = '';
    await getData();
  }

  void loadMore() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      getData();
    }
  }

  Future<void> exportToExcel(BuildContext context) async {
    if (exporting.value) return;
    exporting.value = true;

    try {
      Query query = dbRefs.pollingRef.orderBy('created_at', descending: true);
      QuerySnapshot querySnapshot = await query.get();
      List<PollingModel> items = querySnapshot.docs.map((doc) => PollingModel.fromFirestore(doc)).toList();

      var excel = Excel.createExcel();
      Sheet sheet = excel[excel.getDefaultSheet()!];

      List<String> headers = ['Title', 'Start Date', AppHelper.translate("end_date"), 'Status', 'Total Candidates'];
      for (var i = 0; i < headers.length; i++) {
        var cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.cellStyle = CellStyle(backgroundColorHex: ExcelColor.fromHexString('#D2D2D2'), fontSize: 10, bold: true);
        cell.value = TextCellValue(headers[i]);
      }

      int rowIndex = 1;
      for (var item in items) {
        List<String> rowData = [
          item.title ?? '',
          AppHelper.dateFormat(timestamp: item.startDate, format: 'dd MMM yyyy'),
          AppHelper.dateFormat(timestamp: item.endDate, format: 'dd MMM yyyy'),
          AppHelper.translate(PollingModel.pollingStatusString(item.status) ?? ''),
          (item.options?.length ?? 0).toString(),
        ];
        sheet.appendRow(rowData.map((data) => TextCellValue(data)).toList());
        rowIndex++;
      }

      String fileName = 'Pollings_${DateTime.now().millisecondsSinceEpoch}';
      var fileBytes = excel.encode();

      if (fileBytes != null) {
        Uint8List uint8list = Uint8List.fromList(fileBytes);
        if (kIsWeb) {
          await FileSaver.instance.saveFile(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        } else {
          await FileSaver.instance.saveAs(name: fileName, bytes: uint8list, fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
        }
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate("successfully_exported_excel"));
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, '$e');
    } finally {
      exporting.value = false;
    }
  }
}
