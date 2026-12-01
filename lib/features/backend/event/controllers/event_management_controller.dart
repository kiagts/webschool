import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';
import 'package:skulhub/models/event/event_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class EventManagementController extends GetxController {
  final BuildContext context;
  EventManagementController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final selectedStatus = Rxn<String>();
  final searchQuery = ''.obs;
  String _lastSearchQuery = '';
  final displayItems = RxList<EventModel>([]);
  DocumentSnapshot? _lastDocument;
  final totalEvents = RxInt(0);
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
      Query query = dbRefs.eventRef.orderBy('created_at', descending: true);
      if (selectedStatus.value != null) {
        query = query.where('status', isEqualTo: selectedStatus.value);
      }
      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      }

      // Fetch statistics (Hanya pada halaman pertama untuk efisiensi)
      if (currentPage.value == 1) {
        await _fetchStatistics(query);
      }

      // Apply server-side pagination
      query = query.limit(pageSize);
      if (_lastDocument != null && currentPage.value > 1) {
        query = query.startAfterDocument(_lastDocument!);
      }

      QuerySnapshot querySnapshot = await query.get();
      debugPrint('Fetched ${querySnapshot.docs.length} events');

      List<EventModel> newItems = querySnapshot.docs.map((doc) => EventModel.fromFirestore(doc)).toList();

      if (querySnapshot.docs.isNotEmpty) {
        _lastDocument = querySnapshot.docs.last;
        hasMorePages.value = querySnapshot.docs.length == pageSize;
      } else {
        if (currentPage.value == 1) _lastDocument = null;
        hasMorePages.value = false;
      }

      // Infinite Pagination: AddAll jika bukan halaman 1
      if (currentPage.value == 1) {
        displayItems.assignAll(newItems);
      } else {
        displayItems.addAll(newItems);
      }
    } catch (e) {
      debugPrint('Error fetching events: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_events').toSentenceCase());
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  Future<void> _fetchStatistics(Query baseQuery) async {
    // Menghapus orderBy dan limit untuk mendapatkan total size
    QuerySnapshot totalSnapshot = await baseQuery.get();
    totalEvents.value = totalSnapshot.size;
    debugPrint('Stats: Total Events=${totalEvents.value}');
  }

  Future<bool> deleteData({required EventModel data, required BuildContext context}) async {
    try {
      await dbRefs.eventRef.doc(data.id).delete();
      if ((data.image ?? '') != '') {
        await FirebaseStorage.instance.refFromURL(data.image!).delete();
      }
      return true;
    } catch (e) {
      debugPrint('Error deleting event: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_event').toSentenceCase());
      }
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

  // Dipanggil saat tombol "Load More" ditekan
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
      Query query = dbRefs.eventRef.orderBy('start_at', descending: true);
      if (selectedStatus.value != null) {
        query = query.where('status', isEqualTo: selectedStatus.value);
      }
      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      }

      QuerySnapshot querySnapshot = await query.get();
      List<EventModel> tempEvents = querySnapshot.docs.map((doc) => EventModel.fromFirestore(doc)).toList();
      debugPrint('Fetched ${tempEvents.length} events for export');

      var excel = Excel.createExcel();
      Sheet sheet = excel[excel.getDefaultSheet()!];

      List<String> headers = [
        AppHelper.translate('event_title'),
        AppHelper.translate('start_date'),
        AppHelper.translate('end_date'),
        AppHelper.translate('status'),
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
      for (var item in tempEvents) {
        List<String> rowData = [
          item.title ?? '',
          AppHelper.dateFormat(timestamp: item.startAt, format: 'dd MMM yyyy HH:mm'),
          AppHelper.dateFormat(timestamp: item.endAt, format: 'dd MMM yyyy HH:mm'),
          AppHelper.translate(item.status ?? ''),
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

      String fileName = 'Events_${DateTime.now().millisecondsSinceEpoch}';
      var fileBytes = excel.encode();

      if (fileBytes == null) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('excel_encoding_failed').toSentenceCase());
        }
        return;
      }

      Uint8List uint8list = Uint8List.fromList(fileBytes);

      if (kIsWeb) {
        await FileSaver.instance.saveFile(
          name: 'events',
          bytes: uint8list,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      } else {
        final saveAs = await FileSaver.instance.saveAs(
          name: 'events',
          bytes: uint8list,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );

        if (saveAs == null) return;
      }

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('exported_to_excel').toSentenceCase());
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, '$e');
      }
    } finally {
      exporting.value = false;
    }
  }
}
