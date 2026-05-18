import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_pkg;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/setting/id_card_template_model.dart';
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
  DocumentSnapshot? _lastDocument;
  int pageSize = 25;
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  final firstLoading = RxBool(true);
  final isLoading = RxBool(false);
  final exporting = RxBool(false);
  final selectedAdmissions = <String>[].obs;
  final isBulkDeleting = false.obs;

  // Print ID Card State
  final isPrinting = RxBool(false);
  final Rxn<IdCardTemplateModel> idCardTemplate = Rxn<IdCardTemplateModel>();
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

  // --- ID CARD PRINTING LOGIC ---

  Future<void> fetchIdCardTemplate() async {
    try {
      final doc = await dbRefs.settingRef.collection('settings').doc('id_card_template').get();
      if (doc.exists) {
        idCardTemplate.value = IdCardTemplateModel.fromMap(doc.data() as Map<String, dynamic>);
      }
    } catch (e) {
      debugPrint('Error fetching ID Card template: $e');
    }
  }

  Future<void> saveTemplateAndPrintIdCards(BuildContext context, Map<String, dynamic> templateData) async {
    if (isPrinting.value) return;

    List<StudentAdmissionModel> targetAdmissions = [];
    if (selectedAdmissions.isNotEmpty) {
      targetAdmissions = displayItems.where((s) => selectedAdmissions.contains(s.id)).toList();
    } else {
      targetAdmissions = displayItems.toList();
    }

    if (targetAdmissions.isEmpty) {
      AppSnackbar.error(context, "Tidak ada data siswa untuk dicetak.");
      return;
    }

    isPrinting.value = true;

    try {
      await dbRefs.settingRef.collection('settings').doc('id_card_template').set(templateData, SetOptions(merge: true));
      idCardTemplate.value = IdCardTemplateModel.fromMap(templateData);

      // Fetch User Data secara massal agar tidak membebani database
      List<String> userIds = targetAdmissions.map((e) => e.userId ?? '').where((id) => id.isNotEmpty).toSet().toList();
      List<UserModel> users = await UserService.getUserByListId(userIds);
      Map<String, UserModel> userMap = {for (var u in users) u.id!: u};

      await _generateIdCardPdf(context, targetAdmissions, userMap, idCardTemplate.value!);
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal mencetak kartu: $e');
    } finally {
      isPrinting.value = false;
    }
  }

  Future<void> _generateIdCardPdf(BuildContext context, List<StudentAdmissionModel> admissions, Map<String, UserModel> userMap, IdCardTemplateModel template) async {
    final doc = pw.Document();
    String schoolName = setting.schoolSetting.value?.name ?? "NAMA SEKOLAH";
    pw.ImageProvider? schoolLogoProvider;

    if (setting.schoolSetting.value?.logo != null && setting.schoolSetting.value!.logo!.isNotEmpty) {
      try {
        schoolLogoProvider = await networkImage(setting.schoolSetting.value!.logo!);
      } catch (e) {
        debugPrint("Failed to fetch logo for PDF: $e");
      }
    }

    List<pw.Widget> allCards = [];

    // 1. MENGGUNAKAN WARNA DARI APP THEME (Soft Royal Blue)
    final primaryColor = PdfColor.fromHex('#6A82FB');

    for (var admission in admissions) {
      final user = userMap[admission.userId];
      pw.ImageProvider? avatarImage;

      if (user?.image != null && user!.image!.isNotEmpty) {
        try {
          avatarImage = await networkImage(user.image!);
        } catch (e) {
          debugPrint("Failed to load user image: $e");
        }
      }

      allCards.add(
        _buildSingleIdCardPdf(
          admission: admission,
          user: user,
          schoolName: schoolName,
          schoolLogoProvider: schoolLogoProvider,
          avatarImage: avatarImage,
          template: template,
          primaryColor: primaryColor,
        ),
      );
    }

    const int cardsPerPage = 8;
    for (var i = 0; i < allCards.length; i += cardsPerPage) {
      final chunk = allCards.skip(i).take(cardsPerPage).toList();
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(16),
          build: (pw.Context context) {
            return pw.Wrap(spacing: 16, runSpacing: 16, children: chunk);
          },
        ),
      );
    }

    await Printing.layoutPdf(
      format: PdfPageFormat.a4,
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'ID_Card_Students',
    );
  }

  pw.Widget _buildSingleIdCardPdf({
    required StudentAdmissionModel admission,
    UserModel? user,
    required String schoolName,
    required pw.ImageProvider? schoolLogoProvider,
    required pw.ImageProvider? avatarImage,
    required IdCardTemplateModel template,
    required PdfColor primaryColor,
  }) {
    // Dimensi Standar CR80 (5.4 x 8.6 cm)
    bool isVertical = template.orientation == 'vertical';
    double cardWidth = isVertical ? 153 : 244;
    double cardHeight = isVertical ? 244 : 153;

    // 2. WATERMARK FULL & CLIPPED (Mengatasi sudut yang kosong)
    final watermark = pw.Positioned.fill(
      child: pw.ClipRect(
        child: pw.Center(
          child: pw.Transform.rotateBox(
            angle: 0.5,
            child: pw.Container(
              // Buat kontainer sangat besar agar saat dirotasi menutupi seluruh sudut
              width: 500,
              height: 500,
              alignment: pw.Alignment.center,
              child: pw.Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: pw.WrapAlignment.center,
                crossAxisAlignment: pw.WrapCrossAlignment.center,
                children: List.generate(
                  400, // Jumlah elemen diperbanyak
                  (index) => pw.Text(
                    schoolName.toUpperCase(),
                    style: pw.TextStyle(
                      color: PdfColor.fromHex('#F0F2FB'), // Warna samar biru sangat muda
                      fontSize: 5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // 3. HEADER FLAT
    final header = pw.Container(
      height: isVertical ? 38 : 34,
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 0),
      decoration: pw.BoxDecoration(
        color: primaryColor,
      ),
      child: pw.Row(
        mainAxisAlignment: isVertical ? pw.MainAxisAlignment.center : pw.MainAxisAlignment.start,
        children: [
          pw.Container(
            width: 18,
            height: 18,
            child: schoolLogoProvider != null ? pw.Image(schoolLogoProvider, fit: pw.BoxFit.contain) : pw.Text("LOGO", style: const pw.TextStyle(fontSize: 5, color: PdfColors.white)),
          ),
          pw.SizedBox(width: 6),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                template.title.toUpperCase(),
                style: pw.TextStyle(color: PdfColors.white, fontSize: 8.5, fontWeight: pw.FontWeight.bold, letterSpacing: 0.3),
              ),
              pw.SizedBox(height: 0.5),
              pw.Text(
                schoolName.toUpperCase(),
                style: pw.TextStyle(color: PdfColors.white, fontSize: 5.5, fontWeight: pw.FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );

    // 4. FOTO FLAT
    final photoWidget = pw.Container(
      width: 40,
      height: 53,
      decoration: const pw.BoxDecoration(
        color: PdfColors.grey200,
      ),
      child: avatarImage != null
          ? pw.Image(avatarImage, fit: pw.BoxFit.cover)
          : pw.Center(
              child: pw.Text(
                'FOTO\n3x4',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 6, color: PdfColors.grey600),
              ),
            ),
    );

    // 5. COMPACT QR CODE
    final qrWidget = pw.Container(
      height: 32,
      width: 32,
      child: pw.BarcodeWidget(
        barcode: pw.Barcode.qrCode(),
        data: admission.userId ?? admission.id ?? 'NO_ID',
        drawText: false,
        color: PdfColors.black,
      ),
    );

    // 6. BLOK TANDA TANGAN (SIGNATURE) - Disesuaikan agar mudah rata tengah
    final signature = pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(template.issuePlaceDate, style: const pw.TextStyle(fontSize: 5.5)),
        pw.Text(template.signerRole, style: const pw.TextStyle(fontSize: 5.5)),
        pw.SizedBox(height: 14),
        pw.Text(
          template.signerName,
          style: pw.TextStyle(fontSize: 5.5, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline),
        ),
        pw.Text(template.signerNip, style: const pw.TextStyle(fontSize: 5.5)),
      ],
    );

    // --- RENDER VERTIKAL (RATA TENGAH SEMUA) ---
    if (isVertical) {
      return pw.Container(
        width: cardWidth,
        height: cardHeight,
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
        ),
        child: pw.Stack(
          children: [
            watermark,
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center, // Rata Tengah!
              children: [
                header,
                pw.Spacer(flex: 2),
                photoWidget,
                pw.SizedBox(height: 6),

                // Data Siswa Rata Tengah
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 4),
                  child: pw.Text(
                    admission.name?.toUpperCase() ?? '-',
                    style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: primaryColor),
                    textAlign: pw.TextAlign.center,
                    maxLines: 2,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text("NISN: ${user?.regId ?? '-'}", style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey800)),
                pw.Text("Kelas: ${admission.className ?? '-'}", style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey800)),

                pw.Spacer(flex: 2),
                qrWidget,
                pw.Spacer(flex: 2),
                signature,
                pw.SizedBox(height: 8),
              ],
            ),
          ],
        ),
      );
    }
    // --- RENDER HORIZONTAL (Tetap Kiri-Kanan) ---
    else {
      pw.Widget dataRow(String label, String value) {
        return pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 2),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: 28,
                child: pw.Text(label, style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700)),
              ),
              pw.Text(': ', style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700)),
              pw.Expanded(
                child: pw.Text(
                  value,
                  style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                  maxLines: 2,
                ),
              ),
            ],
          ),
        );
      }

      final studentDetailsHorizontal = pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text(
            admission.name?.toUpperCase() ?? '-',
            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: primaryColor),
            maxLines: 2,
          ),
          pw.SizedBox(height: 4),
          dataRow("NISN", user?.regId ?? '-'),
          dataRow("Kelas", admission.className ?? '-'),
          dataRow("Gender", user?.gender == 'male' ? 'L' : (user?.gender == 'female' ? 'P' : '-')),
          dataRow("Alamat", user?.address ?? '-'),
        ],
      );

      return pw.Container(
        width: cardWidth,
        height: cardHeight,
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
        ),
        child: pw.Stack(
          children: [
            watermark,
            pw.Column(
              children: [
                header,
                pw.Expanded(
                  child: pw.Padding(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        // Kiri: Foto dan QR
                        pw.Column(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            photoWidget,
                            qrWidget,
                          ],
                        ),
                        pw.SizedBox(width: 10),
                        // Kanan: Detail & TTD
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              studentDetailsHorizontal,
                              pw.Spacer(),
                              pw.Align(
                                alignment: pw.Alignment.bottomRight,
                                child: signature,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }
  }

  // ... (Sisa fungsi background statistic, pagination, denormalization, delete, dll tetap sama) ...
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
        displayItems.addAll(fetchedItems);
      } else {
        hasMorePages.value = false;
      }
    } catch (e) {
      debugPrint('Error fetching data: $e');
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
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
      return false;
    }
  }

  Future<void> terminateStudent(String admissionId, BuildContext context) async {
    try {
      isLoading.value = true;
      await dbRefs.studentAdmissionRef.doc(admissionId).update({'admission_status': 'terminated'});
      await refreshData();
    } catch (e) {
      debugPrint('$e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> activateStudent(String admissionId, BuildContext context) async {
    try {
      isLoading.value = true;
      await dbRefs.studentAdmissionRef.doc(admissionId).update({'admission_status': 'active'});
      await refreshData();
    } catch (e) {
      debugPrint('$e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> exportToExcel(BuildContext context) async {
    if (exporting.value) return;
    exporting.value = true;
    try {
      Query query = dbRefs.studentAdmissionRef.orderBy('name');
      QuerySnapshot querySnapshot = await query.get();
      List<StudentAdmissionModel> tempAdmissions = querySnapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

      var excel = excel_pkg.Excel.createExcel();
      excel_pkg.Sheet sheet = excel[excel.getDefaultSheet()!];
      List<String> headers = ['Name', 'Classroom', 'Year', 'Status'];
      for (var i = 0; i < headers.length; i++) {
        var cell = sheet.cell(excel_pkg.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = excel_pkg.TextCellValue(headers[i]);
      }
      int rowIndex = 1;
      for (var item in tempAdmissions) {
        sheet.appendRow([item.name ?? '-', item.className ?? '-', item.runningYear ?? '', item.admissionStatus ?? ''].map((e) => excel_pkg.TextCellValue(e)).toList());
        rowIndex++;
      }
      var fileBytes = excel.encode();
      if (fileBytes != null) {
        await FileSaver.instance.saveFile(name: 'Admissions_${DateTime.now().millisecondsSinceEpoch}', bytes: Uint8List.fromList(fileBytes), fileExtension: 'xlsx', mimeType: MimeType.microsoftExcel);
      }
    } catch (e) {
      debugPrint('$e');
    } finally {
      exporting.value = false;
    }
  }

  void toggleAdmissionSelection(String admissionId) {
    if (selectedAdmissions.contains(admissionId))
      selectedAdmissions.remove(admissionId);
    else
      selectedAdmissions.add(admissionId);
  }

  void toggleSelectAll(bool selectAll) {
    if (selectAll)
      selectedAdmissions.assignAll(displayItems.map((e) => e.id!).toList());
    else
      selectedAdmissions.clear();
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
      selectedAdmissions.clear();
      await refreshData();
    } catch (e) {
      debugPrint('$e');
    } finally {
      isBulkDeleting.value = false;
    }
  }
}
